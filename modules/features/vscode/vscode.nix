{ self, ... }: {
  flake.nixosModules.vscode = { config, pkgs, ... }: {
    environment.systemPackages = with pkgs; [ vscode ];

    programs.vscode = {
      extensions = with pkgs.vscode-extensions; [
        catppuccin.catppuccin-vsc-icons
        sumneko.lua
        jnoortheen.nix-ide
        esbenp.prettier-vscode
        naumovs.color-highlight
        tamasfe.even-better-toml
      ];
    };

    systemd.tmpfiles.rules =
      with self.tmpfiles;
      let
        extensions = map (name: link (./extensions + "/${name}")) (
          builtins.attrNames (builtins.readDir ./extensions)
        );
      in
      install config.normalUsers [
        (directory ".config/noctalia/templates/vscode" [
          (enforce 0644 "${self}/assets/user/templates/vscode/NoctaliaTheme-color-theme.json")
        ])

        (directory ".config/Code/User" [
          (seedAs 0644 ./settings.jsonc "settings.json")
          (seedAs 0644 ./keybindings.jsonc "keybindings.json")
        ])

        (directory ".vscode" [
          (seed 0644 ./argv.json)

          (directory "extensions" [
            extensions

            (directory "noctalia.noctaliatheme-0.0.5" [
              (seed 0644 ./noctalia-theme/noctalialogo.png)
              (seed 0644 ./noctalia-theme/package.json)
              (directory "themes" [ (seed 0644 ./noctalia-theme/themes/NoctaliaTheme-color-theme.json) ])
            ])
          ])
        ])
      ];
  };

  perSystem = { pkgs, ... }: {
    apps.export-vscode = {
      type = "app";
      program = pkgs.writeShellApplication {
        name = "export-vscode";
        text = ''
          set -euo pipefail
          sout="/etc/nixos/modules/features/vscode/settings.jsonc"
          kout="/etc/nixos/modules/features/vscode/keybindings.jsonc"
          argsout="/etc/nixos/modules/features/vscode/argv.json"

          cp ~/.config/Code/User/settings.json "$sout"
          cp ~/.config/Code/User/keybindings.json "$kout"
          cp ~/.vscode/argv.json "$argsout"

          echo "Exported VSCode config to:"
          echo "  $sout"
          echo "  $kout"
          echo "  $argsout"
          echo
          echo "- Note: extensions are not exported automatically"
        '';
      };
    };
  };
}
