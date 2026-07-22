{ ... }: {
  flake.nixosModules.screen-toolkit = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      slurp
      grim
      imagemagick
      zbar
      curl
      jq
      satty
      translate-shell
      tesseract
    ];
  };
}
