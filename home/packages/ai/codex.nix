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
  # Matched by pname: herdr ships patched, so it is not the nurPkgs derivation.
  herdrEnabled = lib.any (p: (p.pname or "") == "herdr") config.home.packages;
  hook = command: {
    type = "command";
    inherit command;
    timeout = 10;
  };
in {
  home.file.".codex/herdr-agent-state.sh" = lib.mkIf herdrEnabled {
    source = "${inputs.herdr-fork}/src/integration/assets/codex/herdr-agent-state.sh";
    executable = true;
    force = true;
  };

  # The same rule Claude Code enforces with permissions.deny.
  home.file.".codex/rules/kill.rules".text = ''
    prefix_rule(pattern=["pkill"], decision="forbidden", justification="Find the PID and kill that one process.")
    prefix_rule(pattern=["killall"], decision="forbidden", justification="Find the PID and kill that one process.")
  '';

  # Nix owns the hook registration as well as the pinned Herdr asset.
  # `force` replaces files previously written by the integration installer.
  # Codex asks to trust a new hook on first run and records the answer in
  # config.toml: pin that hash under `hooks.state` below afterwards, or the
  # question comes back at every switch.
  home.file.".codex/hooks.json" = {
    force = true;
    text = builtins.toJSON {
      hooks = lib.optionalAttrs herdrEnabled {
        SessionStart = [{hooks = [(hook "bash '${codexHome}/herdr-agent-state.sh' session")];}];
      };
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
        # The hash covers the command, which names the home directory.
        trusted_hash =
          if pkgs.stdenv.hostPlatform.isDarwin
          then "sha256:4167dc7691a7b44db36e4b20a0cf5ffae824133f8bfcd02cfa15b2caae716a76"
          else "sha256:d2c6eed58fa503f3119c20fe12d3d95a8354a96602fb1a30c5efb076fd212929";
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
