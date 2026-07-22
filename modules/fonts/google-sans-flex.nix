{ self, ... }: {
  flake.nixosModules.google-sans-flex =
    { pkgs, ... }:
    let
      font-google-sans-flex = pkgs.runCommandLocal "google-sans-flex" { } ''
        mkdir -p $out/share/fonts/truetype
        cp ${self}/assets/user/fonts/Google-Sans-Flex.ttf $out/share/fonts/truetype
      '';
    in
    {
      fonts.packages = [ font-google-sans-flex ];
    };
}
