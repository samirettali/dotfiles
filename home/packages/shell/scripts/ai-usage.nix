{
  pkgs,
  lib,
  # What the command it runs needs: codex, antigravity-cli, sketchybar.
  runtimePackages ? [],
  ...
}:
pkgs.writeShellScriptBin "ai-usage" ''
  set -euo pipefail

  # A launchd agent and a systemd unit inherit almost no environment.
  export PATH=${lib.makeBinPath runtimePackages}:"$PATH"

  exec ${pkgs.python3}/bin/python3 ${./ai-usage.py} "$@"
''
