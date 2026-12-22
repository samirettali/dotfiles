{
  config,
  lib,
  vars,
  pkgs,
  ...
}: {
  programs.zed-editor = {
    enable = lib.mkDefault true;
    mutableUserSettings = false;
    mutableUserTasks = false;
    mutableUserKeymaps = false;
    extensions = [
      "csharp"
      "csv"
      "docker-compose"
      "dockerfile"
      "env"
      "fleet-themes"
      "lua"
      "nix"
      "rainbow-csv"
      "ruff"
      "sql"
      "terraform"
      "zig"
    ];
    userSettings = {
      auto_update = false;
      buffer_font_family = vars.font.name;
      buffer_font_features = {
        "calt" = false;
      };
      buffer_font_size = 14;
      buffer_font_weight = 500;
      cursor_blink = false;
      inlay_hints = {
        "enabled" = false;
      };
      journal = {
        "hour_format" = "hour24";
      };
      debugger = {
        dock = "bottom";
      };
      outline_panel = {
        "dock" = "right";
      };
      scrollbar = {
        "git_diff" = false;
      };
      format_on_save = "on";
      lsp_results_location = "picker";
      # The server settings Neovim sends too, from dotfiles.lspSettings.
      lsp = lib.mapAttrs (_: settings: {initialization_options = settings;}) config.dotfiles.lspSettings;
      tab_size = 4;
      tab_bar = {
        "show_nav_history_buttons" = false;
      };
      telemetry = {
        diagnostics = false;
        metrics = false;
      };
      tabs = {
        # file_icons = true;
        git_status = true;
        show_diagnostics = "errors";
      };
      theme = {
        mode = "system";
        light = "Gruvbox Light Soft";
        dark = "Fleet Dark";
      };
      theme_overrides = {
        # Fleet Dark colours inlay hints like plain text; use its own hint grey.
        "Fleet Dark".syntax.hint.color = "#6E747B";
      };
      title_bar = {
        show = "never";
      };
      toolbar = {
        quick_actions = false;
      };
      redact_private_values = true;
      relative_line_numbers = "enabled";
      ui_font_family = vars.font.name;
      ui_font_size = 16;
      vim_mode = true;
      soft_wrap = "editor_width";
      inlay_hints = {
        show_value_hints = false;
      };
      notification_panel = {
        dock = "left";
      };
      project_panel = {
        dock = "right";
        indent_size = 16;
        git_status = true;
      };
      vertical_scroll_margin = 20;
      scrollbar = {
        show = "never";
      };
      indent_guides = {
        enabled = false;
      };
      agent = {
        enabled = true;
        button = true;
        dock = "right";
        default_width = 640;
        default_height = 320;
        default_view = "thread";
        default_model = {
          provider = "anthropic";
          model = "claude-opus-5-5";
        };
        tool_permissions = {
          default = "allow";
        };
        single_file_review = true;
        expand_terminal_card = false;
      };
      agent_servers = {
        "Claude Code" = {
          type = "custom";
          # Wraps the claude-code configured here, not a second copy from nixpkgs.
          command = lib.getExe (pkgs.claude-agent-acp.override {claude-code = config.programs.claude-code.package;});
          args = [];
        };
      };
      file_types = {
        Dockerfile = ["Dockerfile" "Dockerfile.*"];
      };
      file_scan_exclusions = [
        "**/.git"
        "**/.svn"
        "**/.hg"
        "**/CVS"
        "**/.DS_Store"
        "**/Thumbs.db"
        "**/.classpath"
        "**/.settings"
        # above is default from Zed
        "**/out"
        "**/dist"
        "**/.husky"
        "**/.turbo"
        "**/.vscode-test"
        "**/.vscode"
        "**/.next"
        "**/.storybook"
        "**/.tap"
        "**/.nyc_output"
        "**/report"
        "**/node_modules"
      ];
    };
    userTasks = [
      {
        label = "LazyGit";
        command = "lazygit";
        shell = {
          program = "sh";
        };
        hide = "on_success";
        reveal_target = "center";
        show_summary = false;
        show_command = false;
        allow_concurrent_runs = true;
        use_new_terminal = true;
      }
    ];
    userKeymaps = [
      {
        # Frees cmd-h, which hides the app, for cmd-k cmd-h (call hierarchy).
        # Not a null binding: that would also disable cmd-h in the pickers.
        unbind = {
          cmd-h = "zed::Hide";
        };
      }
      {
        # The same pickers as in Neovim.
        context = "vim_mode == normal && !menu || !Editor && !Terminal";
        bindings = {
          ctrl-f = "file_finder::Toggle";
        };
      }
      {
        # The Git panel has its own ctrl-g chords: fetch, push, pull.
        context = "vim_mode == normal && !menu || !Editor && !Terminal && !GitPanel";
        bindings = {
          ctrl-g = "text_finder::Toggle";
        };
      }
      {
        context = "Pane";
        bindings = {
          ctrl-shift-tab = "pane::ActivatePreviousItem";
          ctrl-tab = "pane::ActivateNextItem";
        };
      }
      {
        context = "Workspace";
        bindings = {
          cmd-shift-g = [
            "task::Spawn"
            {
              task_name = "LazyGit";
              reveal_target = "center";
            }
          ];
        };
      }
    ];
  };
}
