{ ... }: {
  flake.nixosModules.nuvio =
    { pkgs, ... }:
    let
      pname = "nuvio";
      version = "0.1.26-alpha";

      src = pkgs.fetchurl {
        url =
          "https://github.com/NuvioMedia/NuvioDesktop/releases/download/${version}/"
          + "Nuvio-Linux-x86_64-${version}.AppImage";

        # Run the prefetch command below and replace this.
        #
        #     nix store prefetch-file --hash-type sha256 https://github.com/NuvioMedia/NuvioDesktop/releases/download/0.1.26-alpha/Nuvio-Linux-x86_64-0.1.26-alpha.AppImage
        #

        hash = "sha256-NnXsPEF99eNZf8pGPwbCcRkXbcZPdbmZLdLGnXVjNHk=";
      };

      appimageContents = pkgs.appimageTools.extract {
        inherit pname version src;
      };

      nuvio = pkgs.appimageTools.wrapType2 {
        inherit pname version src;

        extraPkgs = pkgs: [
          pkgs.mpv
          pkgs.webkitgtk_4_1
          pkgs.gtk3
          pkgs.glib
          pkgs.cairo
          pkgs.libX11
          pkgs.libXcomposite
          pkgs.libXext
          pkgs.stdenv.cc.cc
        ];

        extraInstallCommands = ''
          # Install Nuvio's official icon.
          install -Dm644 \
            "${appimageContents}/lib/Nuvio.png" \
            "$out/share/icons/hicolor/512x512/apps/com.nuvio.media.desktop.png"

          # Install the desktop entry.
          install -Dm644 /dev/stdin \
            "$out/share/applications/nuvio.desktop" <<'EOF'
          [Desktop Entry]
          Type=Application
          Name=Nuvio
          Comment=Nuvio Media Player
          Exec=nuvio %u
          Icon=com.nuvio.media.desktop
          Terminal=false
          Categories=AudioVideo;
          StartupNotify=true
          StartupWMClass=com-nuvio-app-MainKt
          MimeType=x-scheme-handler/nuvio;x-scheme-handler/stremio;
          EOF
        '';

        meta = {
          description = "Nuvio Media Player";
          homepage = "https://github.com/NuvioMedia/NuvioDesktop";
          platforms = [ "x86_64-linux" ];
          mainProgram = "nuvio";
        };
      };
    in
    {
      environment.systemPackages = [ nuvio ];
    };
}
