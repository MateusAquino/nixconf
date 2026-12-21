{ pkgs, ... }:
let
  # Upstream ships a Linux x86_64 binary; avoid compiling the Bitwarden SDK
  # Rust workspace locally. Version follows nixpkgs' bws package.
  bws = pkgs.stdenvNoCC.mkDerivation (finalAttrs: {
    pname = "bws";
    version = pkgs.bws.version;

    src = pkgs.fetchurl {
      url = "https://github.com/bitwarden/sdk-sm/releases/download/bws-v${finalAttrs.version}/bws-x86_64-unknown-linux-gnu-${finalAttrs.version}.zip";
      hash = "sha256-uoIzw6Su5dQ+PHO70E2Z6bxauhO7v9BtibBzq+cyuGA=";
    };

    nativeBuildInputs = [
      pkgs.autoPatchelfHook
      pkgs.unzip
    ];
    buildInputs = [ pkgs.stdenv.cc.cc.lib ];

    unpackPhase = ''
      unzip -q "$src"
    '';
    dontConfigure = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall
      install -Dm755 bws "$out/bin/bws"
      runHook postInstall
    '';

    meta = {
      description = "Bitwarden Secrets Manager CLI (prebuilt upstream binary)";
      homepage = "https://bitwarden.com/help/secrets-manager-cli/";
      license = pkgs.lib.licenses.unfree;
      mainProgram = "bws";
    };
  });
in
{
  config = {
    dotfiles = {
      secretspec = {
        features = [
          "bws"
          "cli"
        ];
        extraPackages = [ bws ];
      };

      ai.allow-local = true;
      features = {
        "ai" = {
          "llama-cpp".enable = false;
          "models".enable = false;
        };
        "kde-connect".enable = false;
      };
    };

    gitSetup = {
      user = {
        name = "MateusAquino";
        email = "mateusaqb@gmail.com";
      };
      signing = {
        enable = true;
        key = "FAA28E85E571D2FA65503C8153410600CA134953";
      };
    };

    nvidiaSetup = true;
    display = {
      primary = "DP-1";
      isVM = false;
      monitors = {
        "DP-1" = {
          width = 2560;
          height = 1440;
          intRefresh = 165;
          floatRefresh = 164.999;
          scale = 1.0;
          position = {
            x = 1920;
            y = 0;
          };
        };
        "HDMI-A-1" = {
          width = 1920;
          height = 1080;
          intRefresh = 60;
          floatRefresh = 60.0;
          scale = 1.0;
          position = {
            x = 0;
            y = 1400;
          };
        };
      };
    };
  };
}
