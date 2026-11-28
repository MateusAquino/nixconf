{ lib }:
let
  modulesRoot = ../modules;

  readDir = path: builtins.readDir path;

  hasNixModules =
    path:
    let
      entries = readDir path;
    in
    builtins.any (
      name:
      let
        type = entries.${name};
      in
      (type == "regular" && lib.hasSuffix ".nix" name)
      || (type == "directory" && hasNixModules (path + "/${name}"))
    ) (builtins.attrNames entries);

  ownModule =
    name: path:
    let
      entries = readDir path;
    in
    if entries ? "${name}.nix" then
      name
    else if entries ? "default.nix" then
      name
    else
      null;

  mkLeaf = name: {
    module = name;
    children = { };
  };

  mkNode =
    name: path:
    let
      entries = readDir path;
      files = lib.filterAttrs (
        fileName: type:
        type == "regular"
        && lib.hasSuffix ".nix" fileName
        && fileName != "default.nix"
        && fileName != "${name}.nix"
        && fileName != "options.nix"
      ) entries;
      dirs = lib.filterAttrs (
        childName: type: type == "directory" && hasNixModules (path + "/${childName}")
      ) entries;
    in
    {
      module = ownModule name path;
      children =
        lib.mapAttrs' (
          fileName: _:
          lib.nameValuePair (lib.removeSuffix ".nix" fileName) (mkLeaf (lib.removeSuffix ".nix" fileName))
        ) files
        // lib.mapAttrs' (
          childName: _: lib.nameValuePair childName (mkNode childName (path + "/${childName}"))
        ) dirs;
    };

  featuresPath = modulesRoot + "/features";
  featureEntries = readDir featuresPath;
  featureNodes =
    lib.mapAttrs'
      (
        name: type:
        if type == "directory" && hasNixModules (featuresPath + "/${name}") then
          lib.nameValuePair name (mkNode name (featuresPath + "/${name}"))
        else if type == "regular" && lib.hasSuffix ".nix" name && name != "options.nix" then
          lib.nameValuePair (lib.removeSuffix ".nix" name) (mkLeaf (lib.removeSuffix ".nix" name))
        else
          lib.nameValuePair name { }
      )
      (
        lib.filterAttrs (
          name: type:
          (type == "directory" && hasNixModules (featuresPath + "/${name}"))
          || (type == "regular" && lib.hasSuffix ".nix" name && name != "options.nix")
        ) featureEntries
      );

  tree = featureNodes // {
    gaming = mkNode "gaming" (modulesRoot + "/gaming");
  };

  collect =
    path: node:
    (if node.module != null then { ${node.module} = path; } else { })
    // lib.foldl' (acc: name: acc // collect (path ++ [ name ]) node.children.${name}) { } (
      lib.attrNames node.children
    );

  modulePaths = lib.foldl' (acc: name: acc // collect [ name ] tree.${name}) { } (lib.attrNames tree);
in
{
  inherit tree modulePaths;
}
