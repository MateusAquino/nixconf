{ ... }: {
  flake.nixosModules.nvidia = { config, lib, ... }: {
    config = lib.mkIf (config.nvidiaSetup && !config.display.isVM) {
      boot = {
        initrd.kernelModules = [
          "nvidia"
          "nvidia_modeset"
          "nvidia_uvm"
          "nvidia_drm"
        ];

        kernelParams = [
          "nvidia-drm.modeset=1"
          "nvidia-drm.fbdev=1"
          "nvidia.NVreg_PreserveVideoMemoryAllocations=1"
          "nvidia.NVreg_UseKernelSuspendNotifiers=1"
        ];
      };

      services.xserver.videoDrivers = [ "nvidia" ];

      hardware.graphics.enable = true;
      hardware.i2c.enable = true;

      hardware.nvidia = {
        modesetting.enable = true;
        powerManagement.enable = true;
        powerManagement.finegrained = false;
        open = false;
        nvidiaSettings = true;
      };

      environment.sessionVariables = {
        LD_LIBRARY_PATH = [ "${config.hardware.nvidia.package}/lib" ];
      };
    };
  };
}
