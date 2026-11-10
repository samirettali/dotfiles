{
  config,
  lib,
  pkgs,
  ...
}: let
  # Chromium shows an extension popup before the page sets its title, and
  # on-window-detected reads the title only once, so wait for it here.
  floatRabbyNotification = pkgs.writeShellApplication {
    name = "aerospace-float-rabby-notification";
    runtimeInputs = [config.programs.aerospace.package pkgs.coreutils pkgs.gnugrep];
    text = ''
      for _ in $(seq 20); do
        if aerospace list-windows --all --format '%{window-id}|%{window-title}' |
          grep -q "^$AEROSPACE_WINDOW_ID|.*Rabby Wallet Notification"; then
          exec aerospace layout floating --window-id "$AEROSPACE_WINDOW_ID"
        fi
        sleep 0.1
      done
    '';
  };
in {
  programs.aerospace = {
    enable = true;
    settings = {
      config-version = 2;
      accordion-padding = 30;
      automatically-unhide-macos-hidden-apps = false;
      persistent-workspaces = ["1" "2" "3" "4"];

      default-root-container-layout = "tiles"; # TODO: this is not working
      gaps = {
        inner.horizontal = 0;
        inner.vertical = 0;
        outer.left = 0;
        outer.bottom = 0;
        outer.right = 0;
        outer.top = [
          {
            monitor = {
              "^built-in retina display$" = 0;
            };
          }
          32
        ];
      };
      mode.main.binding = {
        alt-h = "focus left";
        alt-j = "focus down";
        alt-k = "focus up";
        alt-l = "focus right";

        alt-shift-h = "move left";
        alt-shift-j = "move down";
        alt-shift-k = "move up";
        alt-shift-l = "move right";

        alt-f = "fullscreen";
        alt-s = "layout tiles accordion";
        alt-shift-space = "layout floating tiling";
        alt-slash = "layout tiles horizontal vertical";

        alt-1 = "workspace 1";
        alt-2 = "workspace 2";
        alt-3 = "workspace 3";
        alt-4 = "workspace 4";

        alt-shift-1 = "move-node-to-workspace 1";
        alt-shift-2 = "move-node-to-workspace 2";
        alt-shift-3 = "move-node-to-workspace 3";
        alt-shift-4 = "move-node-to-workspace 4";

        alt-tab = "workspace-back-and-forth";
        alt-shift-tab = "move-workspace-to-monitor --wrap-around next";
        alt-shift-q = "close";

        alt-comma = "focus-monitor --wrap-around next";
        alt-shift-comma = "move-node-to-monitor --wrap-around next";

        alt-ctrl-h = "resize width -50";
        alt-ctrl-j = "resize height +50";
        alt-ctrl-k = "resize height -50";
        alt-ctrl-l = "resize width +50";
        alt-shift-minus = "resize smart -100";
        alt-shift-equal = "resize smart +100";

        alt-shift-semicolon = "mode service";
      };
      mode.service.binding = {
        esc = ["reload-config" "mode main"];
        r = ["flatten-workspace-tree" "mode main"];
        alt-shift-h = ["join-with left" "mode main"];
        alt-shift-j = ["join-with down" "mode main"];
        alt-shift-k = ["join-with up" "mode main"];
        alt-shift-l = ["join-with right" "mode main"];
      };
      on-window-detected = [
        # Workspace assignments. `~=` is a case insensitive regex, so one anchored
        # alternation replaces a callback per bundle id.
        {
          check-further-callbacks = true;
          "if" = "test %{app-bundle-id} = com.mitchellh.ghostty";
          run = ["move-node-to-workspace 3"];
        }
        {
          check-further-callbacks = true;
          "if" = "test %{app-bundle-id} ~= '^(com\\.hnc\\.discord|ru\\.keepcoder\\.Telegram|com\\.spotify\\.client|com\\.tdesktop\\.Telegram)$'";
          run = ["move-node-to-workspace 4"];
        }
        # Floating
        {
          check-further-callbacks = true;
          "if" = "test %{app-bundle-id} ~= '^(com\\.apple\\.calculator|com\\.apple\\.systempreferences|com\\.apple\\.finder|cc\\.ffitch\\.shottr|com\\.riotgames\\.LeagueofLegends\\.LeagueClientUx|com\\.riotgames\\.RiotGames\\.RiotClient)$'";
          run = ["layout floating"];
        }
        {
          check-further-callbacks = true;
          "if" = "test %{app-name} ~= 'Archive Utility'";
          run = ["layout floating"];
        }
        {
          check-further-callbacks = true;
          "if" = "test %{app-bundle-id} = net.imput.helium";
          run = ["exec-and-forget ${lib.getExe floatRabbyNotification}"];
        }
      ];
    };
    launchd = {
      enable = true;
      keepAlive = true;
    };
  };

  # Launch the copy at a stable path, not the store path. AeroSpace is ad-hoc
  # signed with no Team ID, so TCC pins the accessibility grant to the binary's
  # path — a store path grant dies on any rebuild that moves it, even one that
  # doesn't change AeroSpace, and the tiling silently stops. targets.darwin.copyApps
  # rsyncs a real (non-symlink) copy here, and --checksum leaves the file alone
  # while the binary is unchanged, so the grant survives. Upgrading AeroSpace
  # itself still needs it re-granted once.
  launchd.agents.aerospace.config.Program =
    lib.mkForce
    "${config.home.homeDirectory}/${config.targets.darwin.copyApps.directory}/AeroSpace.app/Contents/MacOS/AeroSpace";
}
