{ ... }: {
  flake.nixosModules.xdg = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      xwayland-satellite
    ];

    programs.xwayland.enable = true;

    xdg.icons.enable = true;

    xdg.portal = {
      enable = true;
      wlr.enable = true;
      xdgOpenUsePortal = true;
      extraPortals = with pkgs; [ xdg-desktop-portal-gtk ];
      config.common.default = [
        "wlr"
        "gtk"
      ];
    };

    environment.extraOutputsToInstall = [
      "man"
      "share"
      "icons"
    ];

    environment.pathsToLink = [
      "/share/xdg-desktop-portal"
    ];

    environment.sessionVariables = {
      # NIXOS_OZONE_WL = "1";
      WLR_NO_HARDWARE_CURSORS = "1";
    };
  };
}
