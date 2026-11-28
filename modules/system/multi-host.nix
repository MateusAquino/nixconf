{ self, inputs, ... }:
let
  lib = inputs.nixpkgs.lib;
  entries = builtins.readDir "${self}/hosts";
  hosts = builtins.attrNames (lib.filterAttrs (_: type: type == "directory") entries);

  # Feature paths are derived from modules/features and modules/gaming. There
  # is no separate module-key mapping to maintain.
  featureTree = import ../../lib/feature-tree.nix { inherit lib; };

  wrapModule =
    name: module:
    args@{
      config,
      lib,
      pkgs,
      inputs,
      self,
      options,
      modulesPath,
      ...
    }:
    let
      path = featureTree.modulePaths.${name} or null;
      enabled =
        if path == null then
          true
        else
          lib.all (
            index:
            let
              prefix = lib.take (index + 1) path;
            in
            (lib.getAttrFromPath prefix config.dotfiles.features).enable
          ) (lib.range 0 (lib.length path - 1));
      result = module args;
      direct = removeAttrs result [
        "config"
        "imports"
        "options"
        "_class"
        "_file"
      ];
    in
    if result ? config || result ? imports || result ? options then
      {
        imports = result.imports or [ ];
        options = result.options or { };
        config = lib.mkIf enabled ((result.config or { }) // direct);
      }
    else
      lib.mkIf enabled result;

  featureModule =
    name: module:
    if builtins.isFunction module then
      wrapModule name module
    else if builtins.isAttrs module && module ? imports then
      module
      // {
        imports = map (featureModule name) module.imports;
      }
    else
      module;
in
{
  flake.tmpfiles = import "${self}/lib/tmpfiles.nix" {
    inherit lib;
  };

  flake.featureTree = featureTree.tree;

  flake.nixosConfigurations = lib.genAttrs hosts (
    host:
    lib.nixosSystem {
      modules = [
        "${self}/modules/system/options.nix"
        "${self}/hosts/${host}/configuration.nix"
        "${self}/hosts/${host}/dotfiles-configuration.nix"
        ({ config, ... }: {
          config.nixpkgs.config.allowUnfree = lib.mkForce true;
          config.normalUsers = lib.filterAttrs (_: u: u.isNormalUser or false) config.users.users;
          config.normalUserNames = lib.mapAttrsToList (_: user: user.name) config.normalUsers;

          imports = builtins.filter (x: builtins.isFunction x || builtins.isAttrs x) (
            builtins.attrValues (lib.mapAttrs featureModule self.nixosModules)
          );
        })
      ];
    }
  );
}
