{ ... }: {
  flake.nixosModules.riff = { ... }: {
    services.flatpak = {
      packages = [
        "flathub:app/dev.diegovsky.Riff//stable"
      ];

      overrides."dev.diegovsky.Riff".Context.filesystems = [
        "xdg-config/gtk-4.0:ro"
      ];
    };
  };
}
