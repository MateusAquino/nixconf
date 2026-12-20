{ self, ... }: {
  flake.nixosModules.antigravity = { config, pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      antigravity-ide
      antigravity-cli
    ];

    systemd.tmpfiles.rules =
      with self.tmpfiles;
      let
        # Antigravity IDE is a VS Code fork, so its user data lives in
        # ~/.config/<nameShort> and its argv/extensions live under
        # <dataFolderName> in $HOME.
        userDir = ".config/Antigravity IDE";
        dataDir = ".antigravity-ide";

        # Reuse the extensions already vendored for VS Code.
        extensions = map (name: link (../vscode/extensions + "/${name}")) (
          builtins.attrNames (builtins.readDir ../vscode/extensions)
        );

        theme = ../vscode/noctalia-theme;
      in
      install config.normalUsers [
        (directory ".config/noctalia/templates/antigravity" [
          (enforce 0644 "${self}/assets/user/templates/vscode/NoctaliaTheme-color-theme.json")
        ])

        (directory "${userDir}/User" [
          (seedAs 0644 ./settings.jsonc "settings.json")
          (seedAs 0644 ./keybindings.jsonc "keybindings.json")
        ])

        (directory dataDir [
          (seed 0644 ./argv.json)

          (directory "extensions" [
            extensions

            (directory "noctalia.noctaliatheme-0.0.5" [
              (seed 0644 "${theme}/noctalialogo.png")
              (seed 0644 "${theme}/package.json")
              (directory "themes" [
                (seed 0644 "${theme}/themes/NoctaliaTheme-color-theme.json")
              ])
            ])
          ])
        ])
      ];
  };

  perSystem = { pkgs, ... }: {
    apps.export-antigravity = {
      type = "app";
      program = pkgs.writeShellApplication {
        name = "export-antigravity";
        text = ''
          set -euo pipefail
          sout="/etc/nixos/modules/features/antigravity/settings.jsonc"
          kout="/etc/nixos/modules/features/antigravity/keybindings.jsonc"
          argsout="/etc/nixos/modules/features/antigravity/argv.json"

          cp "$HOME/.config/Antigravity IDE/User/settings.json" "$sout"
          cp "$HOME/.config/Antigravity IDE/User/keybindings.json" "$kout"
          cp "$HOME/.antigravity-ide/argv.json" "$argsout"

          echo "Exported Antigravity config to:"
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
