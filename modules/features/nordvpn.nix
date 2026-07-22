{ ... }: {
  flake.nixosModules.nordvpn =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      services.nordvpn.enable = true;

      environment.systemPackages = with pkgs; [ nordvpn ];
      systemd.packages = with pkgs; [ nordvpn ];

      users.groups.nordvpn = { };

      system.activationScripts.nordvpn.text = lib.concatStringsSep "\n" (
        lib.mapAttrsToList (_: user: ''
          usermod -aG nordvpn ${user.name}
          mkdir -m 700 -p /var/lib/nordvpn

          if [ -z "$(ls -A /var/lib/nordvpn)" ]; then
            cp -r ${pkgs.nordvpn}/var/lib/nordvpn/* /var/lib/nordvpn
          fi
        '') config.normalUsers
      );
    };
}
