{ self, ... }:

{
  flake.nixosModules.scripts =
    { pkgs, lib, ... }:
    let
      mkScript =
        file:
        let
          name = lib.removeSuffix ".fish" (lib.removeSuffix ".sh" file);
          shell = if lib.hasSuffix ".fish" file then "${pkgs.fish}/bin/fish" else "${pkgs.bash}/bin/bash";
        in
        pkgs.writeShellScriptBin name ''exec ${shell} ${scriptDir}/${file} "$@"'';

      scriptDir = "${self}/assets/user/scripts";
      entries = lib.filterAttrs (_: type: type == "regular") (builtins.readDir scriptDir);
      supported = builtins.filter (file: lib.hasSuffix ".sh" file || lib.hasSuffix ".fish" file) (
        builtins.attrNames entries
      );
      scripts = map mkScript supported;
    in
    {
      environment.systemPackages = [
        (pkgs.symlinkJoin {
          name = "shell-scripts";
          paths = scripts;
        })
      ];
    };
}
