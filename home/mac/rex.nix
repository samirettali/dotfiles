{
  lib,
  nurPkgs,
  pkgs,
  ...
}: let
  # Rex derives the active tab's color from the background. On pure black the
  # active tab looks like the others.
  darkTheme = {
    id = "custom-D9C39D0B-CEE3-435F-8CEE-D546F417F9CF";
    name = "Builtin Dark";
    appearance = "dark";
    createdAt = 814917569.844545;
    colors = {
      background = "#040404";
      foreground = "#bbbbbb";
      cursor = "#bbbbbb";
      cursorText = "#ffffff";
      selectionBackground = "#b5d5ff";
      selectionForeground = "#000000";
    };
    ansi = [
      "#000000"
      "#bb0000"
      "#00bb00"
      "#bbbb00"
      "#0d0dc8"
      "#bb00bb"
      "#00bbbb"
      "#bbbbbb"
      "#555555"
      "#ff5555"
      "#55ff55"
      "#ffff55"
      "#5555ff"
      "#ff55ff"
      "#55ffff"
      "#ffffff"
    ];
  };

  themes = pkgs.runCommand "rex-themes.plist" {} ''
    ${lib.getExe pkgs.python3} ${./rex-themes.py} ${(pkgs.formats.json {}).generate "rex-themes.json" [darkTheme]} $out
  '';
in {
  home.packages = [nurPkgs.rex];

  # What Rex's settings window writes. A switch puts these values back, and the
  # app may need a restart to read them. Remote Control is left out on purpose:
  # it lets every connected server drive the app, so it is turned on by hand.
  targets.darwin.defaults."com.superlogical.rex" = {
    # Nix updates the app, so Sparkle must not replace its bundle. Rex sets
    # Sparkle's own SU* keys from the first two at launch.
    RexAppUpdateCheckFrequency = "manual";
    RexAppUpdateAutomation = "notify";
    RexAppUpdateChannel = "preview";
    "rex.server.version-channel" = "preview";
    "rex.server.automatic-restart-enabled" = true;
    "rex.server.block-plugin-reload-enabled" = false;
    "rex.agents.names-sessions" = false;
    "rex.developer-mode-enabled" = true;

    "Workspace.appearance" = "system";
    "Workspace.interfaceStyle" = "useTheme";
    "Workspace.darkThemeID" = darkTheme.id;
    "Workspace.darkUsesExtendedThemePalette" = true;
    "Workspace.lightThemeID" = "peach-veranda";
    "Workspace.appIcon" = "default";
    "Workspace.animationStyle" = "off";
    "Workspace.smoothResizeEnabled" = true;
    "Workspace.notificationPosition" = "top-right";
    "Workspace.playsProgramActivitySounds" = false;
    "Workspace.prefersGeneratedTitles" = true;
    "Workspace.insertPathShowsRecentPaths" = false;
    "Workspace.undoCloseSeconds" = 60;
    "Workspace.usesAdvancedCustomization" = false;
    "Workspace.experiments.isAdvancedAppearanceEnabled" = false;
    "Workspace.usesStandardInactiveWindowPaneStyles" = false;
    "Workspace.windowTransparencyPercent" = 0;

    "Workspace.toolbarBehavior" = "hidden";
    "Workspace.sidebarPosition" = "left";
    "Workspace.sidebarShowsActivity" = false;
    "Workspace.sidebarTextPointSize" = 13.0;
    "Workspace.activityGrouping" = "priority";

    "Workspace.tabStyle" = "vertical";
    "Workspace.tabBarEdge" = "top";
    "Workspace.tabsFillAvailableSpace" = false;
    "Workspace.tabIconCount" = 3;
    "Workspace.tabIconColorMode" = "always";
    "Workspace.tabIconTintMode" = "off";
    "Workspace.shellIconTheme" = "themedAlt";

    "Workspace.paneDensity" = "compact";
    "Workspace.showsPaneHeaders" = true;
    "Workspace.showsActivePaneBorder" = true;
    "Workspace.activePaneBorderColor" = "terminalForeground";
    "Workspace.activePaneBorderOpacity" = 0.4957;
    "Workspace.inactivePaneFadeMode" = "none";
    "Workspace.tintsPanesWithProgramBackground" = true;

    "Workspace.terminalFontName" = "JetBrainsMonoNL Nerd Font Mono";
    "Workspace.terminalFontStyle" = "ExtraLight";
    "Workspace.terminalFontPointSize" = 16.0;
    "Workspace.terminalFontSmoothing" = true;
    "Workspace.terminalAllowsLigatures" = false;
    "Workspace.terminalCellHeightPercent" = 15.0;
    "Workspace.terminalPaddingColor" = "extend";
    "Workspace.terminalBoldBrightColors" = "always";
    "Workspace.terminalImproveTextContrast" = false;
    "Workspace.terminalUseThemePalette" = false;
    "Workspace.terminalUsesDisplayP3" = false;
    "Workspace.terminalCopyOnSelect" = true;
    "Workspace.terminalCopyAnimation" = false;
    "Workspace.terminalSelectionRoundedCorners" = false;
    "Workspace.terminalSmoothScrolling" = false;
    "Workspace.terminalSmoothCursorMovement" = false;
    "Workspace.terminalCursorRounded" = false;
    "Workspace.cursorShadersEnabled" = false;
    "Workspace.cursorShader" = "warp";
  };

  # This replaces the whole list: a theme added in the app is gone after a switch.
  home.activation.setRexThemes = lib.hm.dag.entryAfter ["setDarwinDefaults"] ''
    run /usr/bin/defaults import com.superlogical.rex ${themes}
  '';

  # Rex's settings app writes its own shortcuts to
  # ~/Library/Application Support/com.superlogical.rex/Shortcuts/shortcuts.json,
  # and those win over this file: keep that one empty.
  xdg.configFile."rex/init.lua".onChange = ''
    run ${lib.getExe nurPkgs.rex} --autostart=false config reload || true
  '';
  xdg.configFile."rex/init.lua".text = ''
    rex.bind("ctrl+b>c", "client.tab.new")
    rex.bind("ctrl+b>x", "client.tab.close")
    rex.bind("ctrl+b>z", "pane.zoom")
    rex.bind("ctrl+b>v", "pane.split", { direction = "right" })
    rex.bind("ctrl+b>s", "pane.split", { direction = "down" })
    rex.bind("ctrl+b>b", "client.sidebar.toggle")
    rex.bind("ctrl+b>n", "client.tab.next")
    rex.bind("ctrl+b>p", "client.tab.previous")
    rex.bind("ctrl+b>shift+4", "session.rename")
    rex.unbind("shift+cmd+enter")

    -- Neovim gets ctrl+hjkl and moves between its own windows, then calls `rex focus` at its edge (nvim/lua/keymaps.lua).
    local terminal = "com.superlogical.terminal"
    for key, direction in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
      rex.bind("ctrl+" .. key, function(ctx)
        local ok, p = pcall(rex.block.call, terminal, "process", { block_id = ctx.block_id })
        local fg = ok and p and p.foreground
        if fg and fg.name and fg.name:find("nvim", 1, true) then
          return false
        end
        rex.session.focus_direction{ direction = direction }
        return true
      end)
    end
  '';
}
