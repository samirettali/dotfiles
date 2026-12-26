{
  config,
  lib,
  pkgs,
  ...
}: let
  aiUsage = pkgs.callPackage ../shell/scripts/ai-usage.nix {runtimePackages = [config.programs.codex.package];};
in {
  # The Mac asks Codex for its own account. A machine signed in to another one
  # publishes that account's limits. See docs/sketchybar.md.
  config = lib.mkIf config.dotfiles.programs.codex-usage.enable {
    systemd.user.services.codex-usage = {
      Unit.Description = "Publish the limits of this machine's Codex account";
      Service = {
        Type = "oneshot";
        ExecStart = "${lib.getExe aiUsage} codex";
        TimeoutStartSec = 60;
      };
    };
    systemd.user.timers.codex-usage = {
      Unit.Description = "Publish the limits of this machine's Codex account every 5 minutes";
      Timer.OnCalendar = "*:0/5";
      Install.WantedBy = ["timers.target"];
    };
  };
}
