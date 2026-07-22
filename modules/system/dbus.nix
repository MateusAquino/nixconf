{ ... }: {
  flake.nixosModules.dbus = { pkgs, ... }: {
    services.dbus.enable = true;
    services.dbus.packages = with pkgs; [
      gnome-keyring
    ];

    security.rtkit.enable = true;
    services.gnome.gnome-keyring.enable = true;
    security.pam.services.greetd.enableGnomeKeyring = true;
  };
}
