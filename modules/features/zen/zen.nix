{ self, inputs, ... }:
let
  prefs = {
    "browser.uiCustomization.state" = ''
      {"placements":{"widget-overflow-fixed-list":[],"unified-extensions-area":["ublock0_raymondhill_net-browser-action","_53082585-3a43-4ec7-989c-57d0f23b22da_-browser-action"],"nav-bar":["back-button","forward-button","stop-reload-button","vertical-spacer","urlbar-container","_446900e4-71c2-419f-a6a7-df9c091e268b_-browser-action","unified-extensions-button"],"toolbar-menubar":["menubar-items"],"TabsToolbar":["tabbrowser-tabs"],"vertical-tabs":[],"PersonalToolbar":["import-button","personal-bookmarks"],"zen-sidebar-top-buttons":["zen-toggle-compact-mode","history-panelmenu","preferences-button"],"zen-sidebar-foot-buttons":["downloads-button","zen-workspaces-button","zen-create-new-button"]},"seen":["developer-button","screenshot-button"],"dirtyAreaCache":["nav-bar","vertical-tabs","zen-sidebar-foot-buttons","PersonalToolbar","toolbar-menubar","TabsToolbar","zen-sidebar-top-buttons","unified-extensions-area","widget-overflow-fixed-list"],"currentVersion":24,"newElementCount":13}
    '';
    "devtools.everOpened" = true;
    "devtools.netmonitor.persistlog" = true;
    "devtools.toolbox.host" = "right";
    "devtools.toolbox.previousHost" = "bottom";
    "extensions.formatautofill.addresses.enabled" = false;
    "extensions.formatautofill.creditCards.enabled" = false;
    "font.name.sans-serif.x-western" = "Google Sans Flex";
    "general.autoScroll" = true;
    "zen.keyboard.shortcuts.version" = 19;
    "zen.tabs.vertical.right-side" = true;
    "zen.view.compact.enable-at-startup" = false;
    "zen.view.experimental-no-window-controls" = true;
    "zen.view.use-single-toolbar" = false;
    "zen.welcome-screen.seen" = true;

    # FORÇA CODECS DE ÁUDIO/VÍDEO E ACESSO A DRM
    "media.eme.enabled" = true;
    "media.gmp-widevinecdm.enabled" = true;
    "media.gmp-widevinecdm.visible" = true;
    "browser.eme.ui.enabled" = true;
  };

  extension = shortId: guid: {
    name = guid;
    value = {
      install_url = "https://addons.mozilla.org/en-US/firefox/downloads/latest/${shortId}/latest.xpi";
      installation_mode = "normal_installed";
    };
  };

  extensions = [
    (extension "bitwarden-password-manager" "{446900e4-71c2-419f-a6a7-df9c091e268b}")
    (extension "ublock-origin" "uBlock0@raymondhill.net")
  ];
in
{
  flake.nixosModules.zen =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      environment.systemPackages = [
        (
          let
            # TODO: temp fix until Zen Browser is updated to a newer version.
            # baseZen =
            #   pkgs.wrapFirefox
            #     inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.zen-browser-unwrapped
            #     {
            baseZen =
              pkgs.wrapFirefox
                (inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.zen-browser-unwrapped.override {
                  version = "1.23.2b";
                  firefoxVersion = "157.0.1";

                  url = "https://github.com/zen-browser/desktop/releases/download/1.23.2b/zen.linux-x86_64.tar.xz";

                  hash = "sha256-Xmf0+ggbG0NyQ8RkRJ6hvSo7Fbb5Mkh6iqDCWqhRRgA=";
                })
                {
                  extraPrefs = lib.concatLines (
                    lib.mapAttrsToList (
                      name: value: "lockPref(${lib.strings.toJSON name}, ${lib.strings.toJSON value});"
                    ) prefs
                  );

                  extraPolicies = {
                    ExtensionSettings = builtins.listToAttrs extensions;
                    AutofillAddressEnabled = false;
                    AutofillCreditCardEnabled = false;
                    DisableTelemetry = true;
                    DisablePocket = true;
                    OfferToSaveLogins = false;
                    EncryptedMediaExtensionsEnabled = true;

                    EnableTrackingProtection = {
                      Value = true;
                      Locked = true;
                      Cryptomining = true;
                      Fingerprinting = false;
                    };
                  };
                };
          in
          pkgs.symlinkJoin {
            name = "zen-browser-with-codecs";
            paths = [ baseZen ];
            nativeBuildInputs = [ pkgs.makeWrapper ];
            postBuild = ''
              wrapProgram $out/bin/zen \
                --prefix LD_LIBRARY_PATH : "${
                  lib.makeLibraryPath [
                    pkgs.ffmpeg
                    pkgs.libva
                    pkgs.libpulseaudio
                  ]
                }"
            '';
          }
        )
      ];

      systemd.tmpfiles.rules =
        with self.tmpfiles;
        install config.normalUsers [
          (directory ".config/zen" [
            (seed 0644 ./profiles.ini)

            (directory "default" [
              (touch 0644 "prefs.js")
              (seed 0644 ./xulstore.json)
              (seed 0644 ./compatibility.ini)
              (seed 0644 ./zen-keyboard-shortcuts.json)
            ])
          ])
        ];
    };
}
