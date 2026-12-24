{
  lib,
  pkgs,
  ...
}: let
  pinentry = pkgs.writeShellApplication {
    name = "rbw-pinentry";
    runtimeInputs = [pkgs.coreutils pkgs.unixtools.ps];
    text = ''
      # rbw's SSH agent reuses the environment of the last rbw command, so an
      # ssh on a locked vault would prompt on that command's tty, over whatever
      # runs there now. Prompt only where an rbw command is in the foreground,
      # waiting for the answer.
      rbw_waits_on() {
        local stat comm
        while read -r stat comm; do
          if [[ "$stat" == *+* && "''${comm##*/}" == rbw ]]; then
            return 0
          fi
        done < <(ps -t "''${1#/dev/}" -o stat= -o comm= 2>/dev/null)
        return 1
      }

      # rbw passes `--timeout 0`, and pinentry-curses spins forever on a tty
      # that is closed during the prompt; a timeout ends it.
      args=()
      tty=
      while (($#)); do
        case "$1" in
          --timeout)
            args+=(--timeout 60)
            shift 2
            ;;
          --ttyname)
            tty="$2"
            args+=(--ttyname "$2")
            shift 2
            ;;
          *)
            args+=("$1")
            shift
            ;;
        esac
      done

      if [[ "''${PINENTRY_USER_DATA:-}" == "rbw-interactive" && -n "$tty" ]] && rbw_waits_on "$tty"; then
        # Ctrl-C kills rbw but not the prompt, which would stay on the tty and
        # take the keys of the next program. exec keeps the PID to end.
        prompt=$$
        while sleep 0.2 && kill -0 "$prompt"; do
          rbw_waits_on "$tty" || kill "$prompt"
        done </dev/null &>/dev/null &
        exec ${lib.getExe pkgs.pinentry-curses} "''${args[@]}"
      fi

      printf 'OK rbw pinentry guard\n'
      while IFS= read -r request; do
        case "$request" in
          GETPIN*)
            printf 'ERR 83886179 no rbw command is waiting on this terminal\n'
            exit 0
            ;;
          BYE*)
            printf 'OK closing connection\n'
            exit 0
            ;;
          *) printf 'OK\n' ;;
        esac
      done
    '';
  };

  # `rbw get x | pbcopy` puts a plain string on the pasteboard, and every
  # clipboard manager keeps it. This one adds the concealed marker that the
  # managers agree to skip, sottomano included, and drops the trailing newline
  # that would submit the form the password is pasted into. JXA rather than a
  # compiled tool: it starts in a third of a second and needs no toolchain.
  pbconceal = pkgs.writeTextFile {
    name = "pbconceal";
    destination = "/bin/pbconceal";
    executable = true;
    text = ''
      #!/usr/bin/osascript -l JavaScript
      ObjC.import("AppKit")
      const data = $.NSFileHandle.fileHandleWithStandardInput.readDataToEndOfFile
      let text = ObjC.unwrap($.NSString.alloc.initWithDataEncoding(data, $.NSUTF8StringEncoding))
      if (text.endsWith("\n")) text = text.slice(0, -1)
      const board = $.NSPasteboard.generalPasteboard
      board.clearContents
      board.setStringForType(text, $.NSPasteboardTypeString)
      board.setStringForType("", "org.nspasteboard.ConcealedType")
    '';
  };
in {
  home.packages = lib.optionals pkgs.stdenv.hostPlatform.isDarwin [pbconceal];

  programs.rbw = {
    enable = true;
    settings = {
      email = "samir@ettali.com";
      base_url = "https://vw.samirettali.com";
      lock_timeout = 3600;
      # The guard on every host: on the servers an SSH session that closes
      # left pinentry-curses spinning on its gone tty, a core for days.
      inherit pinentry;
    };
  };
}
