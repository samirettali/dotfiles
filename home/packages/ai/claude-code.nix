{
  config,
  lib,
  inputs,
  pkgs,
  ...
}: let
  herdrHook = "${config.home.homeDirectory}/.claude/hooks/herdr-agent-state.sh";
  worktreeHook = "${config.home.homeDirectory}/.claude/hooks/worktree.sh";
  # Matched by pname: herdr ships patched, so it is not the nurPkgs derivation.
  herdrEnabled = lib.any (p: (p.pname or "") == "herdr") config.home.packages;
  # The status line prints nothing: its job is to hand Claude Code's own rate
  # limits to the Sketchybar usage widget, which must not call the usage
  # endpoint itself. See docs/sketchybar.md.
  sketchybarEnabled = lib.attrByPath ["programs" "sketchybar" "enable"] false config;
  usageStatusLine = pkgs.writeShellScriptBin "claude-usage-statusline" ''
    ${lib.optionalString sketchybarEnabled ''export SKETCHYBAR=${lib.getExe config.programs.sketchybar.package}''}
    exec ${pkgs.python3}/bin/python3 ${./claude-usage-statusline.py}
  '';
in {
  # Herdr identifies agents by the pane's foreground process, which breaks as
  # soon as Claude spawns MCP servers. The hook reports the agent explicitly.
  home.file.".claude/hooks/herdr-agent-state.sh" = lib.mkIf herdrEnabled {
    source = "${inputs.herdr-fork}/src/integration/assets/claude/herdr-agent-state.sh";
    executable = true;
  };

  # Claude Code's worktrees go to ~/dev/.worktrees/<repo>/<name>, where herdr and
  # the other agents put theirs, instead of .claude/worktrees in the checkout.
  home.file.".claude/hooks/worktree.sh" = {
    source = ./claude-worktree.sh;
    executable = true;
  };

  programs.claude-code = {
    enable = lib.mkDefault true;
    package = pkgs.callPackage "${inputs.samirettali-nur}/pkgs/claude-code" {}; # TODO: fix
    enableMcpIntegration = true;
    # Only Claude Code can sign in to claude.ai, which Claude Design needs.
    mcpServers.claude-design.url = "https://api.anthropic.com/v1/design/mcp";
    skills = import ./coding-agent-skills.nix {inherit inputs pkgs;};
    settings = {
      model = "claude-opus-5-6";
      effortLevel = "high";
      # a top-level effortLevel skips models newer than the Claude Code build
      modelSettings."claude-opus-5-6".effortLevel = "high";
      attribution.commit = "";
      attribution.pr = "";
      # Remote Control sessions otherwise append a Claude-Session trailer to
      # every commit and a session link to every pull request body.
      attribution.sessionUrl = false;
      theme = "auto";
      skipDangerousModePermissionPrompt = true;
      tui = "fullscreen";
      permissions.defaultMode = "bypassPermissions";
      # a denied tool is dropped from the model's tool list, not only refused
      # pkill -f and killall match other sessions' processes, and the shell
      # running them; this is the rule from agents.md, enforced.
      # Web search and page reads go through Firecrawl, which returns whole
      # pages where WebFetch returns a small model's summary; see
      # docs/ai/firecrawl.md.
      permissions.deny = ["ReportFindings" "Bash(pkill:*)" "Bash(killall:*)" "WebSearch" "WebFetch"];
      # Artifact has its own switch (also drops the artifact-* skills)
      enableArtifact = false;
      autoMemoryEnabled = false;
      # a 400k summary keeps more than one taken at the 1M edge; see
      # ~/dev/benchs/handoff-vs-compaction
      autoCompactWindow = 400000;
      subagentPromptCacheTtl = "1h";
      disableClaudeAiConnectors = true;
      disableWorkflows = true;
      cleanupPeriodDays = 3650;
      # bundled skills: "user-invocable-only" leaves the model's prompt but
      # keeps /name, "off" removes both; dataviz stays, it must self-trigger
      skillOverrides = {
        claude-api = "user-invocable-only";
        init = "user-invocable-only";
        loop = "user-invocable-only";
        run = "user-invocable-only";
        security-review = "user-invocable-only";
        simplify = "user-invocable-only";
        fewer-permission-prompts = "off";
        keybindings-help = "off";
        schedule = "off";
        update-config = "off";
        # Synced from the claude.ai account, not from this repo, and never used;
        # import-memory also goes against keeping memory in AGENTS.md.
        "anthropic-skills:docx" = "off";
        "anthropic-skills:import-memory" = "off";
        "anthropic-skills:morning" = "off";
        "anthropic-skills:pdf" = "off";
        "anthropic-skills:pptx" = "off";
        "anthropic-skills:skill-creator" = "off";
        "anthropic-skills:xlsx" = "off";
      };
      promptSuggestionEnabled = false;
      spinnerVerbs = {
        mode = "replace";
        verbs = ["Thinking" "Processing" "Working"];
      };
      spinnerTipsEnabled = false;
      outputStyle = "Concise";
      statusLine = lib.mkIf sketchybarEnabled {
        type = "command";
        command = lib.getExe usageStatusLine;
      };
      hooks = {
        WorktreeCreate = [
          {
            hooks = [
              {
                type = "command";
                command = "bash '${worktreeHook}' create";
              }
            ];
          }
        ];
        WorktreeRemove = [
          {
            hooks = [
              {
                type = "command";
                command = "bash '${worktreeHook}' remove";
              }
            ];
          }
        ];
        SessionStart =
          lib.optional herdrEnabled {
            matcher = "*";
            hooks = [
              {
                type = "command";
                command = "bash '${herdrHook}' session";
                timeout = 10;
              }
            ];
          }
          ++ [
            # What `rex skill setup` writes, which cannot edit a store file. Rex
            # needs it to resume Claude Code after a server restart, and does not
            # put its CLI on PATH.
            {
              hooks = [
                {
                  type = "command";
                  command = ''[ -z "$REX_BIN_DIR" ] || "$REX_BIN_DIR/rex" __internal session-start --agent claude --feature-session-naming=false 2>/dev/null || true'';
                  timeout = 5;
                }
              ];
            }
          ];
      };
      env = {
        CLAUDE_CODE_IDE_SKIP_AUTO_INSTALL = "1";
        # CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC = "1"; # TODO
        # DISABLE_TELEMETRY = "1";
        DISABLE_ERROR_REPORTING = "1";
        DISABLE_FEEDBACK_COMMAND = "1";
        CLAUDE_CODE_DISABLE_FEEDBACK_SURVEY = "1";
        DISABLE_AUTOUPDATER = "1";
        ENABLE_TOOL_SEARCH = "true";
        CLAUDE_AUTOCOMPACT_PCT_OVERRIDE = "75";
        CLAUDE_CODE_EXPERIMENTAL_CODE_MODE = "0";
      };
    };
  };
}
