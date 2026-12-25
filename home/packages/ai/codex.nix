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
in {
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
      hooks.SessionStart = [{hooks = [rexHook];}];
    };
  };

  programs.codex = {
    enable = lib.mkDefault true;
    package = nurPkgs.codex;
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
      hooks.state."${codexHome}/hooks.json:session_start:0:0" = {
        # Codex's own hash: SHA-256 of the hook as JSON with sorted keys.
        trusted_hash = "sha256:${builtins.hashString "sha256" (builtins.toJSON {
          event_name = "session_start";
          hooks = [(rexHook // {async = false;})];
        })}";
        enabled = true;
      };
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
