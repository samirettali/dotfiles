{
  pkgs,
  lib,
  sketchybar,
  rex,
  ...
}: let
  scripts = pkgs.runCommand "rex-sketchybar-scripts" {} ''
    install -Dm444 ${./rex-sketchybar.py} $out/rex-sketchybar.py
    install -Dm444 ${./rex-agents.lua} $out/rex-agents.lua
  '';
in
  pkgs.writeShellScriptBin "rex-sketchybar" ''
    set -euo pipefail

    # A launchd agent and a click script inherit almost no environment.
    export PATH=${lib.makeBinPath [sketchybar]}:"$PATH"
    export REX=${lib.escapeShellArg rex}

    exec ${pkgs.python3}/bin/python3 ${scripts}/rex-sketchybar.py "$@"
  ''
