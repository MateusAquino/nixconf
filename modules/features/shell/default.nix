{ ... }: {
  flake.nixosModules.shell = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      gnumake
      ripgrep
      unzip
      htop
      tlrc
      dust
      eza
      duf
    ];

    programs = {
      bat = {
        enable = true;
        settings.theme = "ansi";
      };

      zoxide.enable = true;
      direnv.enable = true;
    };
  };
}
