{ ... }: {
  flake.nixosModules.hibernation =
    { config, lib, ... }:
    let
      resumeDevice =
        if config.swapDevices != [ ] then (builtins.head config.swapDevices).device else null;
      hasSwapDevice = resumeDevice != null && (lib.hasPrefix "/dev/" resumeDevice); # avoid swapfile
    in
    {
      config = lib.mkIf hasSwapDevice {
        powerManagement.enable = true;
        boot.resumeDevice = resumeDevice;
        systemd.services."systemd-suspend".serviceConfig.Environment =
          "SYSTEMD_SLEEP_FREEZE_USER_SESSIONS=false";
        systemd.services."systemd-hibernate".serviceConfig.Environment =
          "SYSTEMD_SLEEP_FREEZE_USER_SESSIONS=false";
      };
    };
}
