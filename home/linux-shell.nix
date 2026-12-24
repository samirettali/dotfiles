# The shell of an Ubuntu host where home-manager owns only the user profile
# (andromeda, vega, orion): bash as Ubuntu set it up, reached over SSH from Ghostty.
{pkgs, ...}: {
  # The Ubuntu side of home-manager; among other things every interactive
  # shell, not only a login one, loads the session variables.
  targets.genericLinux = {
    enable = true;
    gpu.enable = false;
  };

  programs = {
    home-manager.enable = true;

    bash = {
      enable = true;
      historySize = 100000;
      historyFileSize = 100000;
      historyControl = ["ignoreboth"];

      # rbw puts its socket under XDG_RUNTIME_DIR and falls back to $TMPDIR, which
      # `nix develop` rewrites per shell: without this every devshell got its own
      # agent, and a locked one hung `rbw get` in direnv on cd. systemd only
      # exports the variable for login sessions.
      bashrcExtra = ''
        if [ -z "$XDG_RUNTIME_DIR" ] && [ -d "/run/user/$(id -u)" ]; then
            export XDG_RUNTIME_DIR="/run/user/$(id -u)"
        fi
      '';

      # Ubuntu's stock prompt and colors, which the hand-kept .bashrc had.
      initExtra = ''
        PS1='\[\033[01;32m\]\u@\h\[\033[00m\]:\[\033[01;34m\]\w\[\033[00m\]\$ '

        # rbw-pinentry prompts only with this variable. fish.nix has the same
        # function, but the servers have no fish.
        rbw() {
          PINENTRY_USER_DATA=rbw-interactive command rbw "$@"
        }
      '';

      shellAliases = {
        ls = "ls --color=auto";
        grep = "grep --color=auto";
      };
    };
  };

  home.packages = [pkgs.ghostty.terminfo];

  # genericLinux sets TERMINFO_DIRS only for systemd, which SSH
  # shells never read; ncurses always looks in ~/.terminfo. Nix's ncurses never
  # reads /usr/share/terminfo, where rex's apt package puts its entry, so
  # pinentry (rbw unlock) failed under TERM=rex: rex's entry is compiled here,
  # and it also reaches the hosts without rex.
  home.file.".terminfo".source = pkgs.symlinkJoin {
    name = "terminfo";
    paths = [
      "${pkgs.ghostty.terminfo}/share/terminfo"
      (pkgs.runCommand "rex-terminfo" {nativeBuildInputs = [pkgs.ncurses];} ''
        mkdir -p $out
        tic -x -o $out ${./terminfo/rex.terminfo}
      '')
    ];
  };
}
