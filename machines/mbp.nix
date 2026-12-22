{
  config,
  lib,
  pkgs,
  ...
}: {
  programs = {
    zsh.enable = false;
    fish = {
      enable = true;
      useBabelfish = true;
    };
  };

  networking = {
    hostName = "mbp";
    knownNetworkServices = ["Wi-Fi"];
    dns = [
      "1.1.1.1"
      "1.0.0.1"
    ];
    applicationFirewall = {
      enable = true;
      enableStealthMode = true;
    };
  };

  services = {
    tailscale.enable = true;
    openssh.enable = false;
  };

  fonts = {
    packages = with pkgs; [
      nerd-fonts.jetbrains-mono
    ];
  };

  environment = {
    shells = [
      config.programs.fish.package
    ];

    systemPackages = with pkgs; [
      duti
    ];
  };

  time.timeZone = "Europe/Rome";

  security.pam.services.sudo_local.touchIdAuth = true;

  system.activationScripts.postActivation.text = lib.mkAfter (let
    user = config.system.primaryUser;
    heliumBundleId = "net.imput.helium";
  in ''
    user_uid="$(/usr/bin/id -u ${user})"
    user_cmd=(/bin/launchctl asuser "$user_uid" /usr/bin/sudo -u ${user} --set-home)

    # Make Helium the default browser. Home Manager's activation, which runs
    # before this, has already registered its copy with LaunchServices.
    # macOS may reject programmatic browser changes until the user approves the
    # browser's own default-browser prompt once, so keep this best-effort, and
    # skip a scheme Helium already handles: macOS rejects even that with -54.
    for scheme in http https; do
      if [[ "$("''${user_cmd[@]}" ${lib.getExe pkgs.duti} -d "$scheme")" != ${heliumBundleId} ]]; then
        "''${user_cmd[@]}" ${lib.getExe pkgs.duti} -s ${heliumBundleId} "$scheme" || true
      fi
    done

    # users.users.<name>.shell only reaches users in users.knownUsers, which
    # must not hold the admin user, so the login shell is set here.
    /usr/bin/dscl . -create /Users/${user} UserShell /run/current-system/sw/bin/fish

    # Low Power Mode off, on battery as well as on AC.
    /usr/bin/pmset -a lowpowermode 0
  '');

  # Hack: system.keyboard.remapCapsLockToControl only runs hidutil once at
  # activation, and macOS drops that transient mapping (reboot/wake/reconnect),
  # so caps->ctrl stops working sometime after a rebuild. Reapply it at load and
  # periodically to keep it stuck.
  launchd.daemons.remap-capslock-to-control = {
    serviceConfig = {
      ProgramArguments = [
        "/usr/bin/hidutil"
        "property"
        "--set"
        ''{"UserKeyMapping":[{"HIDKeyboardModifierMappingSrc":30064771129,"HIDKeyboardModifierMappingDst":30064771296}]}''
      ];
      RunAtLoad = true;
      StartInterval = 60;
    };
  };

  system = {
    keyboard = {
      enableKeyMapping = true;
      remapCapsLockToControl = true;
    };
    defaults = {
      WindowManager = {
        EnableStandardClickToShowDesktop = false;
        StandardHideWidgets = true;
        StageManagerHideWidgets = true;
      };
      dock = {
        autohide = true;
        autohide-delay = 0.0;
        autohide-time-modifier = 0.0;
        mru-spaces = false; # Don't rearrange spaces based on most recently used
        expose-group-apps = true; # for aerospace it should be set to true
        launchanim = false;
        expose-animation-duration = 0.0;
        show-recents = false;
        static-only = true;
        mineffect = "scale";
        minimize-to-application = true;
        scroll-to-open = true;
        wvous-bl-corner = 1;
        wvous-br-corner = 1;
      };
      finder = {
        AppleShowAllExtensions = true;
        FXEnableExtensionChangeWarning = false;
        FXPreferredViewStyle = "Nlsv";
        ShowPathbar = false;
        ShowStatusBar = false;
        "_FXSortFoldersFirst" = true;
        "_FXSortFoldersFirstOnDesktop" = true;
        CreateDesktop = true;
        NewWindowTarget = "Home";
      };
      # `true` turns "Displays have separate Spaces" off, as AeroSpace advises:
      # with it on, focus and window moves between monitors misbehave.
      # Sketchybar then treats the display under the mouse as the active one,
      # so a popup opens on the display it was clicked on.
      spaces = {
        spans-displays = true;
      };
      ".GlobalPreferences" = {
        "com.apple.mouse.scaling" = 3.0;
      };
      NSGlobalDomain = {
        InitialKeyRepeat = 15;
        KeyRepeat = 1;
        ApplePressAndHoldEnabled = false;
        AppleKeyboardUIMode = 3;
        AppleShowScrollBars = "Always";
        AppleInterfaceStyle = "Dark";
        _HIHideMenuBar = true;
        NSWindowShouldDragOnGesture = true;
        NSAutomaticWindowAnimationsEnabled = false;
        NSAutomaticInlinePredictionEnabled = false;
        NSAutomaticPeriodSubstitutionEnabled = false;
        NSAutomaticQuoteSubstitutionEnabled = false;
        NSAutomaticCapitalizationEnabled = false;
        NSAutomaticDashSubstitutionEnabled = false;
        NSAutomaticSpellingCorrectionEnabled = false;
        NSDocumentSaveNewDocumentsToCloud = false;
        NSNavPanelExpandedStateForSaveMode = true;
        # NSMenuEnableActionImages = false; # TODO: wait for PR to be merged
        "com.apple.mouse.tapBehavior" = null;
        "com.apple.swipescrolldirection" = false;
        "com.apple.trackpad.scaling" = 3.0;
      };
      # Explicit: dropping the old `false` would leave it written in the defaults.
      LaunchServices.LSQuarantine = true;
      menuExtraClock = {
        Show24Hour = true;
        ShowSeconds = true;
      };
      screensaver = {
        askForPassword = true;
        askForPasswordDelay = 0;
      };
      trackpad = {
        Clicking = true;
        Dragging = true;
        TrackpadRightClick = true;
      };

      CustomUserPreferences = {
        # The interface is in American English only, with Italy's formats for
        # dates, numbers and currency. nix-darwin's NSGlobalDomain has no option
        # for either.
        NSGlobalDomain = {
          AppleLanguages = ["en-US"];
          AppleLocale = "en_US@rg=itzzzz";
        };
        # The keyboard layouts in the input menu. AppleLanguages sets the
        # language of the interface, not these.
        "com.apple.HIToolbox".AppleEnabledInputSources = [
          {
            InputSourceKind = "Keyboard Layout";
            "KeyboardLayout ID" = 223;
            "KeyboardLayout Name" = "Italian - Pro";
          }
          {
            InputSourceKind = "Keyboard Layout";
            "KeyboardLayout ID" = 0;
            "KeyboardLayout Name" = "U.S.";
          }
        ];
        "com.apple.symbolichotkeys" = {
          AppleSymbolicHotKeys = {
            "60" = {enabled = false;}; # Disable "Select the previous input source" (Ctrl+Space)
            "61" = {enabled = false;}; # Disable "Select next source in input menu" (Ctrl+Option+Space)
            "64" = {enabled = false;}; # Disable Spotlight
          };
        };
      };
    };
  };
}
