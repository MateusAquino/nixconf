# mafios NixOS dotfiles

NixOS configuration for `mafios`, built with flake-parts.

## Install

On a fresh NixOS install:

```bash
git clone https://github.com/MateusAquino/nixconf.git ~/nixconf
cd ~/nixconf
./install
```

The pre-release flake points at `/home/mafios/GitHub/secretspec`. Clone
SecretSpec there or change `inputs.secretspec` first; see the pre-release note.

`./install` runs the `.#setup` flake app with the tools it needs (`git`, `gum`,
`jq`, `micro`, `sops`, `age`, `nixos-generate-config`, and so on). It:

- reads the running `/etc/nixos`, or generates a base configuration when the
  files are missing;
- writes `hosts/<host>/configuration.nix` and
  `hosts/<host>/hardware-configuration.nix`;
- asks for identity, displays, features, GPG signing, and the SecretSpec
  provider;
- imports `GPG_PRIVATE_KEY` from SecretSpec when available, otherwise creates
  a key and prints it for GitHub;
- writes `hosts/<host>/dotfiles-configuration.nix`;
- offers to link `/etc/nixos` to this checkout, keeping the previous directory
  as `/etc/nixos.before-dotfiles`;
- opens the generated host file in `micro` for review.

Then switch:

```bash
sudo nixos-rebuild switch --flake .#<host>
```

The flake input is a local `git+file` checkout, so `target/` and other ignored
build output are not copied into the Nix store. New files in the SecretSpec
checkout must be staged with `git add -N` or committed before Nix sees them.

## Repair

Run `./install` again. Existing values are loaded from the current configuration,
the generated host file is shown as a diff, and the previous file is kept as
`.bak`.

```bash
./install
```

Optional overrides:

```text
--host HOST       Create or repair hosts/HOST.
--nixos-dir DIR   Base configuration source (default: /etc/nixos).
--vm              Preset VM display defaults.
```

## Secret provider

Configure or change the provider without recreating the host files:

```bash
nix run .#setup -- --provider-only
```

It writes `/var/lib/secretspec/provider.toml`, seals credentials with
`systemd-creds`, and prints the matching host settings. `nixos link` prompts
once per credential item even when several aliases share it.

`GITHUB_TOKEN` is fetched from the provider and rendered into `/run`. The token
include is read by `nix-daemon` through its own `NIX_CONFIG`, not by
`/etc/nix/nix.conf`, so a root-only token file cannot break flake parsing for
normal users. `nix-daemon` only weakly depends on `secretspec.service`, so a
provider outage still leaves Nix usable for repair.

After changing a credential in the provider:

```bash
nix run .#setup -- --provider-only
nix run .#secretspec -- nixos refresh
```

Provider commands can use the installed plan and its sealed credentials without
exporting `BWS_ACCESS_TOKEN` or installing `bws` globally:

```bash
nix run .#secretspec -- nixos exec -- secretspec set GPG_PRIVATE_KEY --from-file -
```

`/etc/secretspec/plan.json` is installed by `nixos-rebuild switch`, so both
commands work after the first switch. Before that, pass `--plan <path>`
explicitly.

## Features

`dotfiles.features` is generated from the `modules/features` and `modules/gaming`
trees. Disabling a group disables all of its children:

```nix
{
  config.dotfiles.features.gaming.enable = false;
  config.dotfiles.features.ai.llama-cpp.enable = false;
}
```

The setup TUI uses `[x]`, `[ ]`, and `[-]` states. Space toggles, Enter
applies, Esc cancels, and toggling a group updates all children.

## Commands

```bash
nix run .#export-niri
nix run .#export-noctalia
nix run .#export-vscode

nix run .#demo # disposable snapshot
nix run .#vm   # creates a qcow2 in the current directory
nix run .#vm -- -display sdl,gl=on
```

## Pre-release note

The SecretSpec NixOS integration is unreleased. `flake.nix` points at
`git+file:///home/mafios/GitHub/secretspec`; on another machine, point
`inputs.secretspec` at the same checkout, a fork, or a PR branch:

```nix
inputs.secretspec.url = "github:cachix/secretspec/<branch>";
# or:
inputs.secretspec.url = "github:<user>/secretspec/<rev>";
```

Pin a commit for reproducible rebuilds. After merging, use
`github:cachix/secretspec`.
