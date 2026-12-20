{ lib }:

let
  inherit (lib)
    concatMap
    concatLists
    mapAttrsToList
    splitString
    ;

  usersToList = users: mapAttrsToList (_: user: user) users;

  assertPathExists =
    src:
    assert lib.assertMsg (builtins.pathExists src)
      "(tmpfiles) Path '${toString src}' does not exist or is not tracked by Git.";
    src;

  parentPaths =
    path:
    let
      parts = splitString "/" (lib.removePrefix "/" path);
      build = parts: lib.imap0 (i: _: lib.concatStringsSep "/" (lib.take (i + 1) parts)) parts;
    in
    build parts;

  directory =
    path: contents: user: parent:
    let
      fullPath = if parent == "" then path else "${parent}/${path}";
      dirs = parentPaths fullPath;
      mkDir = dir: "d ${quotePath "${normalizePath user.home}/${dir}"} 0755 ${user.name} ${user.group or "users"} - -";
    in
    map mkDir dirs ++ concatMap (entry: entry user fullPath) (lib.flatten contents);

  normalizePath = path: lib.removeSuffix "/" path;

  # tmpfiles.d fields are whitespace-separated; paths containing whitespace or
  # quotes must be C-style quoted (systemd supports quoted fields).
  quotePath =
    path:
    if builtins.match ".*[[:space:]\"\\\\].*" path != null then
      builtins.toJSON path
    else
      path;

  targetPath =
    user: path: name:
    quotePath "${normalizePath user.home}/${lib.removePrefix "/" path}/${name}";

  file =
    strategy: mode: src: destName: user: path:
    let
      target = targetPath user path (if destName == null then baseNameOf src else destName);
    in
    [
      "${strategy} ${target} ${toString mode} ${user.name} ${user.group or "users"} - ${assertPathExists src}"
    ];

  symlink =
    strategy: src: destName: user: path:
    let
      target = targetPath user path (if destName == null then baseNameOf src else destName);
    in
    [ "${strategy} ${target} - - - - ${src}" ];

  touch =
    mode: destName: user: path:
    let
      target = targetPath user path destName;
    in
    [
      "f ${target} ${toString mode} ${user.name} ${user.group or "users"} -"
    ];

  fileContent =
    strategy: mode: content: destName: user: path:
    let
      target = targetPath user path destName;
      escaped = builtins.replaceStrings [ "\\" "\n" "\r" "\t" ] [ "\\\\" "\\n" "\\r" "\\t" ] content;
    in
    [ "${strategy} ${target} ${toString mode} ${user.name} ${user.group or "users"} - ${escaped}" ];

  seed = mode: src: seedAs mode src null;
  seedAs =
    mode: src: name:
    file "C" mode src name;
  seedContent =
    mode: content: destName:
    fileContent "f" mode content destName;

  enforce = mode: src: enforceAs mode src null;
  enforceAs =
    mode: src: name: user: path:
    let
      target = targetPath user path (if name == null then baseNameOf src else name);
    in
    [ "r ${target} - - - - -" ] ++ file "C" mode src name user path;
  enforceContent =
    mode: content: destName:
    fileContent "f+" mode content destName;

  link = src: linkAs src null;
  linkAs = src: name: symlink "L" src name;

  enforceLink = src: enforceLinkAs src null;
  enforceLinkAs = src: name: symlink "L+" src name;

  install =
    users: entries:
    concatLists (map (user: concatMap (entry: entry user "") entries) (usersToList users));

  installRoot =
    entries:
    concatLists (
      map (user: concatMap (entry: entry user "") entries) [
        {
          home = "";
          name = "root";
          group = "root";
        }
      ]
    );

in
{
  inherit
    install
    installRoot
    directory
    touch
    seed
    seedAs
    seedContent
    enforce
    enforceAs
    enforceContent
    link
    linkAs
    enforceLink
    enforceLinkAs
    ;
}
