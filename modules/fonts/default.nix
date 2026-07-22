{ self, ... }: {
  flake.nixosModules.fonts = { pkgs, ... }: {
    imports = [
      self.nixosModules.google-sans-flex
    ];
    fonts.packages = with pkgs; [
      rubik
      nerd-fonts.fira-code
      nerd-fonts.droid-sans-mono
      nerd-fonts.symbols-only
    ];
  };
}
