{
  description = "mafios - NixOS configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    # Keep SecretSpec's package nixpkgs pinned: its unreleased NixOS branch
    # builds a large Cargo tree that otherwise rebuilds on every system update.
    # This revision matches the already-built package; refresh it deliberately
    # when updating SecretSpec.
    nixpkgs-secretspec.url = "github:nixos/nixpkgs/a349d4b3ce421fa2a68b233bf13609665ebf0884";

    secretspec = {
      # Unreleased NixOS integration, published for review in
      # https://github.com/cachix/secretspec/pull/569.
      # Switch to github:cachix/secretspec after it is merged.
      url = "github:MateusAquino/secretspec?ref=feat/nixos-integration";
      inputs.nixpkgs.follows = "nixpkgs-secretspec";
    };

    flake-parts.url = "github:hercules-ci/flake-parts";
    import-tree.url = "github:vic/import-tree";

    noctalia.url = "github:noctalia-dev/noctalia";

    umbriel.url = "github:noctalia-dev/umbriel/cachix";

    # Keep its own nixpkgs lock so the prebuilt package matches noctalia.cachix.org.
    noctalia-greeter.url = "github:noctalia-dev/noctalia-greeter";

    zen-browser = {
      url = "github:youwen5/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    flatpaks.url = "github:in-a-dil-emma/declarative-flatpak/latest";

    google-sans-flex = {
      url = "git+file://./assets/user/fonts/Google-Sans-Flex.ttf";
      flake = false;
    };

    harbor = {
      url = "github:axioncs/harbor-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs: inputs.flake-parts.lib.mkFlake { inherit inputs; } (inputs.import-tree ./modules);
}
