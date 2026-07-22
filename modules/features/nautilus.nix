{ ... }: {
  flake.nixosModules.nautilus = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      nautilus
      nautilus-python
      ffmpegthumbnailer
      code-nautilus
      file-roller
      papers
    ];

    environment.sessionVariables = {
      NAUTILUS_4_EXTENSION_DIR = "/run/current-system/sw/lib/nautilus/extensions-4";
    };

    environment.pathsToLink = [
      "/share/nautilus-python/extensions"
    ];
  };
}
