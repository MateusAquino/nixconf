{ inputs, ... }: {
  flake.nixosModules.flatpak = { ... }: {
    imports = [ inputs.flatpaks.nixosModules.default ];

    services.flatpak = {
      enable = true;
      remotes = {
        "flathub" = "https://dl.flathub.org/repo/flathub.flatpakrepo";
      };
    };

    services.flatpak.runWithoutGui = true;
  };
}
