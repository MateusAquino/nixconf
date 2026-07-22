```bash
nix run .#export-niri
nix run .#export-noctalia
nix run .#export-vscode
```

```bash
nix run .#demo
nix run .#vm # note-> will create .qcow2 file in cwd
nix run .#vm -- -display sdl,gl=on # can also pass flags to qemu
```

FIX GIT ACCESS TOKEN

TMPFILES DSL

/hosts folder
For every host, drop your base `configuration.nix` and `hardware-configuration.nix` files here. There is no need to change anything in the files, just make sure the folder name is the same as the host you're trying to configure (also add `dotfiles-configuration.nix` as suggested by the template).
