{
  nurPkgs,
  config,
  lib,
  inputs,
  pkgs,
  ...
}: let
  piCodingAgent = nurPkgs.pi-coding-agent;
  piPackageDir = piCodingAgent + "/share/pi-coding-agent";

  piAutoresearch = pkgs.runCommand "pi-autoresearch-manual-skills" {nativeBuildInputs = [pkgs.yq-go];} ''
    mkdir -p $out
    cp -R ${inputs.pi-autoresearch}/. $out/
    chmod -R u+w $out
    for skill in autoresearch-create autoresearch-finalize autoresearch-hooks; do
      yq --front-matter=process -i '."disable-model-invocation" = true' "$out/skills/$skill/SKILL.md"
    done
  '';

  modelsConfig = builtins.fromJSON (builtins.readFile ./models.json);

  skills = import ../coding-agent-skills.nix {inherit inputs pkgs;};
  skillFiles =
    lib.mapAttrs'
    (name: src: lib.nameValuePair ".pi/agent/skills/${name}" {source = src;})
    (builtins.removeAttrs skills ["x-search"]);
  enabled = config.programs.pi-coding-agent.enable;
in {
  programs.pi-coding-agent = {
    enable = true;
    package = piCodingAgent;

    settings = {
      packages = [
        "${piAutoresearch}"
      ];
      theme = "light/dark";
      quietStartup = true;
      hideThinkingBlock = false;
      defaultProvider = "openai";
      defaultModel = "gpt-6.1-sol";
      defaultThinkingLevel = "medium";
      inherit (modelsConfig) enabledModels;
      tuiMode = "fullscreen";
    };

    models = {inherit (modelsConfig) providers;};

    keybindings = {
      "tui.altScreen.halfPageUp" = "ctrl+u";
      "tui.altScreen.halfPageDown" = "ctrl+d";
    };
  };

  home.sessionVariables = lib.mkIf enabled {
    PI_PACKAGE_DIR = "${config.home.homeDirectory}/.pi/pi-source";
  };

  home.file = lib.mkIf enabled (skillFiles
    // {
      ".pi/pi-source".source = piPackageDir;
      ".pi/agent/mcp.json".source = config.xdg.configFile."mcp/mcp.json".source;

      ".pi/agent/extensions/ask-user-question.ts".source = ./extensions/ask-user-question.ts;
      ".pi/agent/extensions/system-prompt.ts".source = ./extensions/system-prompt.ts;
      ".pi/agent/extensions/theme.ts".source = ./extensions/theme.ts;
      ".pi/agent/extensions/x-search.ts".source = ./extensions/x-search.ts;
    });
}
