{ self, inputs, ... }:
let
  lib = inputs.nixpkgs.lib;
  entries = builtins.readDir "${self}/hosts";
  hosts = builtins.attrNames (lib.filterAttrs (_: type: type == "directory") entries);
in
{
  flake.tmpfiles = import "${self}/lib/tmpfiles.nix" {
    inherit lib;
  };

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
            builtins.attrValues self.nixosModules
          );
        })
      ];
    }
  );
}
