{
  lib,
  nurPkgs,
  inputs,
  pkgs,
  config,
  ...
}: let
  myRepos = import ./repos.nix {inherit config;};
  codexHome = "${config.home.homeDirectory}/.codex";
  managedConfig = "${codexHome}/config.toml.nix";
  writableConfig = "${codexHome}/config.toml";
  # What `rex skill setup` writes, which cannot edit a store file: Rex tells
  # Codex which terminal it runs in. Rex puts no CLI on PATH on macOS.
  rexHook = {
    type = "command";
    command = "/bin/sh -c '[ -z \"$REX_BIN_DIR\" ] || \"$REX_BIN_DIR/rex\" __internal session-start --agent codex --feature-session-naming=false 2>/dev/null || true'";
    timeout = 5;
    statusMessage = "Loading Rex terminal context";
  };

  # Codex reports its resume command to the terminal only from inside a
  # sandbox (docs/rex.md), so it notes the open session here instead, in a file
  # named after the pane. It also runs under the name of rexResume, so Rex's
  # rules below start that in the pane.
  sessionHook = {
    type = "command";
    command = lib.getExe (pkgs.writeShellScriptBin "codex-rex-session" ''
      [ -n "''${CODEX_REX_SESSION-}" ] || exit 0
      id=$(${lib.getExe pkgs.jq} -r '.session_id // empty')
      [ -z "$id" ] || echo "resume $id" >"$CODEX_REX_SESSION"
    '');
    timeout = 5;
  };
  rexResume = pkgs.writeShellScriptBin "codex-rex-resume" ''
    args=()
    file="${config.xdg.stateHome}/rex/codex/''${REX_BLOCK#block:}"
    [ ! -f "$file" ] || read -ra args <"$file"
    exec codex "''${args[@]}"
  '';
  # Runs in the wrapper, with Codex's arguments, and notes the session they
  # name until the hook runs, at the first message. A Codex that another Codex
  # starts inherits its REX_BLOCK and must not take over the pane's file.
  # codex_name becomes the process's argv[0].
  trackSession = pkgs.writeText "codex-track-session" ''
    codex_name=codex
    if [ -z "''${CODEX_REX_SESSION+set}" ] && [ -n "''${REX_BLOCK-}" ] && [ -t 0 ] && [ -t 1 ]; then
      export CODEX_REX_SESSION="${config.xdg.stateHome}/rex/codex/''${REX_BLOCK#block:}"
      mkdir -p "''${CODEX_REX_SESSION%/*}"
      rm -f "$CODEX_REX_SESSION"
      codex_name=codex-rex-resume
      codex_action=
      for codex_arg in "$@"; do
        case $codex_action:$codex_arg in
          :resume | :fork)
            codex_action=$codex_arg
            echo "$codex_action" >"$CODEX_REX_SESSION"
            ;;
          resume:????????-????-????-????-???????????? | fork:????????-????-????-????-????????????)
            echo "$codex_action $codex_arg" >"$CODEX_REX_SESSION"
            break
            ;;
        esac
      done
      unset codex_action codex_arg
    else
      export CODEX_REX_SESSION=
    fi
  '';

  hooks = [rexHook sessionHook];
  # Codex's own hash: SHA-256 of the hook as JSON with sorted keys.
  hookHash = hook:
    builtins.hashString "sha256" (builtins.toJSON {
      event_name = "session_start";
      hooks = [(hook // {async = false;})];
    });
in {
  home.packages = [rexResume];

  # Rex repeats the command line, and codex-rex-resume ignores its arguments. A
  # flag that is not listed changes what the session may do, or where, and stops
  # the resume.
  xdg.configFile."rex/init.lua".text = ''
    local function codex(name, command)
      rex.set("resume.trust." .. name, {
        command = command,
        flags = {
          ["--model"] = { "drop", values = 1 },
          ["-m"] = { "drop", values = 1 },
          ["--dangerously-bypass-approvals-and-sandbox"] = "drop",
          ["--yolo"] = "drop",
          ["--no-alt-screen"] = "drop",
          ["--search"] = "drop",
          ["--last"] = "drop",
          ["--all"] = "drop",
        },
        except = {
          "exec", "e", "review", "login", "logout", "mcp", "plugin", "app-server", "remote-control", "app",
          "completion", "update", "doctor", "sandbox", "debug", "queue", "archive", "delete", "unarchive",
          "migrate-rollouts", "migrate-nfs-db", "exec-server", "features", "help", "agents",
        },
        detect = true,
      })
    end
    codex("codex-new", { "codex-rex-resume" })
    codex("codex-prompt", { "codex-rex-resume", rex.match.any })
    codex("codex-resume", { "codex-rex-resume", { "resume", "fork" }, rex.match.any })
  '';

  # The same rule Claude Code enforces with permissions.deny.
  home.file.".codex/rules/kill.rules".text = ''
    prefix_rule(pattern=["pkill"], decision="forbidden", justification="Find the PID and kill that one process.")
    prefix_rule(pattern=["killall"], decision="forbidden", justification="Find the PID and kill that one process.")
  '';

  # Codex asks to trust a new hook on first run and records the answer in
  # config.toml, which every switch replaces: `hooks.state` below records it.
  home.file.".codex/hooks.json" = {
    force = true;
    text = builtins.toJSON {
      hooks.SessionStart = [{inherit hooks;}];
    };
  };

  programs.codex = {
    enable = lib.mkDefault true;
    package = nurPkgs.codex.overrideAttrs (old: {
      postInstall =
        (old.postInstall or "")
        + ''
          substituteInPlace $out/bin/codex \
            --replace-fail 'exec "' $'source ${trackSession}\nexec -a "$codex_name" "'
        '';
    });
    enableMcpIntegration = true;
    skills = import ./coding-agent-skills.nix {inherit inputs pkgs;};
    settings = {
      projects =
        {
          "${config.home.homeDirectory}".trust_level = "trusted";
        }
        // lib.genAttrs myRepos (_: {
          trust_level = "trusted";
        });
      approval_policy = "never";
      sandbox_mode = "danger-full-access";
      # Codex searches the web by default ("cached"); searches go through
      # Firecrawl instead, see docs/ai/firecrawl.md.
      web_search = "disabled";
      features = {
        context_management.experimental_mode = true;
        # The TUI starts a shared background server that wants a complete
        # package (codex-package.json), which the NUR derivation lacks, and
        # that updates itself outside nix.
        daemon_auto_start = false;
      };
      hooks.state = lib.listToAttrs (lib.imap0 (i: hook: {
          name = "${codexHome}/hooks.json:session_start:0:${toString i}";
          value = {
            trusted_hash = "sha256:${hookHash hook}";
            enabled = true;
          };
        })
        hooks);
    };
  };

  # Codex updates hook state in config.toml, so keep the generated source separate.
  home.file.".codex/config.toml" = {
    target = ".codex/config.toml.nix";
    onChange = ''
      tmp=${lib.escapeShellArg "${writableConfig}.tmp"}
      ${pkgs.coreutils}/bin/install -m 0600 ${lib.escapeShellArg managedConfig} "$tmp"
      ${pkgs.coreutils}/bin/mv -f "$tmp" ${lib.escapeShellArg writableConfig}
    '';
  };
}
