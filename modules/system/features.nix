{ lib, ... }:
let
  featureTree = import ../../lib/feature-tree.nix { inherit lib; };

  featureOption =
    path: node:
    lib.mkOption {
      type = lib.types.submodule {
        options = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Enable the ${lib.concatStringsSep "/" path} feature.";
          };
        }
        // lib.mapAttrs (name: child: featureOption (path ++ [ name ]) child) node.children;
      };
    };
in
{
  flake.nixosModules.feature-options = { lib, ... }: {
    options.dotfiles.features = lib.mapAttrs (name: node: featureOption [ name ] node) featureTree.tree;
  };
}
