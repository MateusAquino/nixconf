{ inputs, ... }: {
  flake.nixosModules.vm =
    { lib, ... }:
    let
      vmUser = {
        isNormalUser = true;
        name = "demo-vm";
        home = "/home/demo-vm/";
        description = "Demo VM User";
        extraGroups = [
          "networkmanager"
          "wheel"
        ];
        initialPassword = "";
      };
    in
    {
      config.virtualisation.vmVariant = {
        display.isVM = lib.mkForce true;
        dotfiles.ai.allow-local = lib.mkForce true;

        imports = [
          "${inputs.nixpkgs}/nixos/modules/virtualisation/qemu-vm.nix"
          {
            users.users.demo-vm = vmUser;
            normalUsers = lib.mkForce { demo-vm = vmUser; };

            boot.tmp.useTmpfs = true;
            boot.initrd.kernelModules = [ "virtio_gpu" ];
            boot.kernelModules = [ "virtio_rng" ];
            boot.kernelParams = [
              "random.trust_cpu=on"
              "rng_core.default_quality=1000"
            ];
            boot.kernel.sysctl = {
              "kernel.random.write_wakeup_threshold" = 128;
              "kernel.random.read_wakeup_threshold" = 64;
            };

            services.xserver.videoDrivers = [ "modesetting" ];
            services.qemuGuest.enable = true;
            hardware.graphics.enable = true;
            hardware.graphics.enable32Bit = true;

            environment.sessionVariables.LIBGL_ALWAYS_SOFTWARE = "1";

            virtualisation.memorySize = 3 * 1024;
            virtualisation.diskSize = 5 * 1024;
            virtualisation.cores = 3;
            virtualisation.qemu.options = [
              "-device virtio-vga-gl"
              "-display gtk,gl=on,zoom-to-fit=on,show-menubar=off,grab-on-hover=on"
            ];

            # Disable greeter inside VM
            services.displayManager.noctalia-greeter.enable = lib.mkForce false;
            services.gnome.gnome-keyring.enable = lib.mkForce false;
            services.getty.autologinUser = "demo-vm";
            environment.loginShellInit = ''
              if [ "$(tty)" = "/dev/tty1" ]; then
                exec niri-session -l
              fi
            '';
          }
        ];
      };
    };

  perSystem =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    {
      packages.vm = inputs.self.nixosConfigurations.nixos.config.system.build.vm;

      apps = {
        demo = {
          type = "app";
          program = lib.getExe (
            pkgs.writeShellScriptBin "run-vm" ''
              export NIX_DISK_IMAGE="/run/user/$(id -u)/mafios-disposable-sandbox.qcow2"
              export SDL_VIDEODRIVER="wayland"
              trap 'rm -f "$NIX_DISK_IMAGE"' EXIT INT TERM
              ${config.packages.vm}/bin/run-nixos-vm -snapshot "$@"
            ''
          );
        };

        vm = {
          type = "app";
          program = lib.getExe (
            pkgs.writeShellScriptBin "run-vm" ''
              export SDL_VIDEODRIVER="wayland"
              ${config.packages.vm}/bin/run-nixos-vm "$@"
            ''
          );
        };
      };
    };
}
