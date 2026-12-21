<h1 align="center">
  <a name="top" href="#octocat-hi-there-thanks-for-visiting">
    <picture>
         <source media="(prefers-color-scheme: dark)" srcset="assets/repo/header-dark.png">
         <img height="60%" width="100%" src="assets/repo/header-light.png" align="center"></img>
    </picture>
  </a>
</h1>

https://github.com/user-attachments/assets/4f1b3378-76e8-4de5-9235-c77424a39fc2

##

### :octocat: Hi there! Thanks for visiting!

<img src="assets/repo/themes.png" alt="minimal" align="right" width="370px"/>

This is my **personal** dendritic NixOS configuration for my favorite Umbriel Wayland compositor
with Noctalia shell and some apps too.

I hope you understand everything here <img alt="😉" title=":derp:" src="assets/repo/derp.gif">

Here are some details about my setup:

- **Wayland Compositor** • [Umbriel](https://github.com/noctalia-dev/umbriel) 🔥 scrollable-tilings!
- **Desktop Shell** • [Noctalia](https://noctalia.dev/) 🦉 for wayland!
- **Terminal Shell** • [Fish](https://fishshell.com/) 🐟 with [starship](https://starship.rs/) 🚀 prompt!
- **Terminal** • [Ghostty](https://ghostty.org/) 👻 spooky!
- **Bootloader** • [Limine](https://github.com/limine-bootloader/limine) 🪐 fast!
- **Web Browsing** • [Zen](https://zen-browser.app/) 🌎 calmer!
- **Coding** • [OpenCode](https://opencode.ai/), [Code](https://code.visualstudio.com/), [Antigravity](https://antigravity.google/) 🖥️ work!
- **File Manager** • [Luciole](https://github.com/noctalia-dev/luciole) 🔖 folders!
- **Video Player** • [Celluloid](https://celluloid-player.github.io/) 🎥 mpv frontend!
- **Music Player** • [Riff](https://flathub.org/en/apps/dev.diegovsky.Riff) 🎧 spotify!
- **Knowledge Base** • [Obsidian](https://obsidian.md/) 📚 note-taking!

<i>..., and it's still being improved.</i>

## <img alt="🍋‍🟩" title=":typing:" src="assets/repo/typing.gif"> Install

On a fresh [minimal](https://nixos.org/download/#nixos-iso) NixOS install:

```bash
git clone https://github.com/MateusAquino/nixconf.git ~/nixconf
cd ~/nixconf
./install
```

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

```rust
sudo nixos-rebuild switch
```

## <img alt="🛠️" title=":repair:" src="assets/repo/repair.gif"> Repair

Run `./install` again. Existing values are loaded from the current configuration,
the generated host file is shown as a diff, and the previous file is kept as
`.bak`.

```rust
./install
```

Optional overrides:

```text
--host HOST       Create or repair hosts/HOST.
--nixos-dir DIR   Base configuration source (default: /etc/nixos).
--vm              Preset VM display defaults.
```

## <img alt="🔒" title=":secrets:" src="assets/repo/secrets.gif"> Secret provider

This nixconf uses [SecretSpec](https://secretspec.dev/) for managing secrets in the NixOS configuration. It supports multiple providers, including SOPS, Bitwarden, OpenBao and [many more](https://secretspec.dev/concepts/providers/#available-providers).
Configure or change the provider without recreating the host files:

```rust
nix run .#setup -- --provider-only
```

Note `GITHUB_TOKEN` can be required for setting up modules from GitHub. After changing a credential in the provider:

```rust
nix run .#secretspec -- nixos refresh
```

You can also set secrets using the SecretSpec CLI:

```rust
// Set GitHub token
nix run .#secretspec -- set GITHUB_TOKEN <token>

// Set GPG private key from a file
gpg --armor --export-secret-keys <secret-key-id> |
  nix run .#secretspec -- nixos exec -- \
    secretspec set GPG_PRIVATE_KEY --from-file -
```

`/etc/secretspec/plan.json` is installed by `nixos-rebuild switch`, so both
commands work after the first switch. Before that, pass `--plan <path>`
explicitly.

## <img alt="🧩" title=":features:" src="assets/repo/features.gif"> Features and Hosts

### Features

This nixconf was designed using dendritic and dynamic principles, where `dotfiles.features` is generated from the `modules/features` and `modules/gaming`
trees. Disabling a group disables all of its children:

```nix
{
  config.dotfiles.features.gaming.enable = false;
  config.dotfiles.features.ai.llama-cpp.enable = false;
}
```

The setup TUI uses `[x]`, `[ ]`, and `[-]` states. Space toggles, Enter
applies, Esc cancels, and toggling a group updates all children.

You can also create your own `.nix` feature and add it with `git add` to be included in the next switch, all features are <b>automatically discovered</b>.

A DSL for `tmpfiles` is also available inside feature modules to be used in your features for enforcing (creating), seeding and linking files and directories.

### Hosts

Similarly, hosts are <b>automatically discovered</b> from the `./hosts/` tree, so the same setup can be used across different machines. This nixconf <b>was not designed for multiple users</b> though. The install TUI should guide you through setting up a new host, but you can also move your own `configuration.nix` and `hardware-configuration.nix` to a new host directory, and a template `dotfiles-configuration.nix` can be found in my current `nixos` directory.

As this is my **personal configuration**, you might want to change some of the features and assets (eg.: `./assets/user/PFP.png`).

## <img alt="📟" title=":commands:" src="assets/repo/commands.gif"> Commands

If you've made unreproducible changes to the configuration, you can export the current state of Umbriel, Noctalia, Code and Antigravity to a fork of this repository for your own use.

```rust
nix run .#export-umbriel
nix run .#export-noctalia
nix run .#export-luciole
nix run .#export-vscode
nix run .#export-antigravity
```

`export-noctalia` also exports the Luciole `config.toml`/`settings.toml` seeds. All app configs are seeded on first activation and not overwritten afterwards, so manual edits survive rebuilds.

You can also run a disposable snapshot of the current configuration, or create a VM image in the current directory for testing your configuration in a fresh environment. The VM can be run with SDL and OpenGL support:

```rust
nix run .#demo # disposable snapshot
nix run .#vm   # creates a qcow2 in the current directory
nix run .#vm -- -display sdl,gl=on
```

## <img alt="🤓" title=":plugins:" src="assets/repo/plugins.gif"> Noctalia Plugins

### Keybinds and Noctalia Plugins

Every keybinding is defined in Umbriel's config at `~/.config/umbriel/config.toml` (seeded from `modules/features/umbriel/config.toml`). Press `F1` to open the [Umbriel Keybinds](https://noctalia.dev/plugins/community/umbriel-keybinds) panel. The deprecated Keymap plugin only supports Niri/Hyprland/MangoWC, so it was removed.

### Other Utilities

| Plugin                                                                    | Image                                                                                    |
| ------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------- |
| [Nix Monitor](https://noctalia.dev/plugins/community/nix-monitor)         | <img src="assets/repo/nix-monitor.png" alt="minimal" align="center" height="170px"/>     |
| [Color Picker](https://noctalia.dev/plugins/community/color_picker)       | <img src="assets/repo/color-picker.png" alt="minimal" align="center" height="170px"/>    |
| [Pomodoro](https://noctalia.dev/plugins/community/pomodoro)               | <img src="assets/repo/pomodoro.png" alt="minimal" align="center" height="170px"/>        |
| [Screen Toolkit](https://noctalia.dev/plugins/community/screen-toolkit)   | <img src="assets/repo/screen-toolkit.png" alt="minimal" align="center" height="170px"/>  |
| [Screen Recorder](https://noctalia.dev/plugins/community/screen_recorder) | <img src="assets/repo/screen-recorder.png" alt="minimal" align="center" height="170px"/> |
| [To Do](https://noctalia.dev/plugins/community/todo)                      | <img src="assets/repo/todo.png" alt="minimal" align="center" height="170px"/>            |

## <img alt="🍚" title=":rice:" src="assets/repo/rice.gif"> Themed Stuff

Most of the applications in this repository are themed with Noctalia's [theming engine](https://docs.noctalia.dev/noctalia/theming/) and templates, below is a list with some of them:

- Zen
- Code
- Ghostty
- Fastfetch
- Discord
- Steam (Millenium)
- Obsidian
- Starship
- Umbriel
- Luciole
- Yazi
- Gum
- Bat
- OBS
- GNOME apps / GTK 3 and 4 (from Noctalia's Templates), eg.: Riff (spotify), Celluloid, etc.

<i>Maybe I might improve this section with a gallery later :)</i>

## Pre-release note

The SecretSpec NixOS integration is under review in
[PR #569](https://github.com/cachix/secretspec/pull/569). `flake.nix` points at
the fork branch:

```nix
inputs.secretspec.url =
  "github:MateusAquino/secretspec?ref=feat/nixos-integration";
```

Pin a commit for reproducible rebuilds. After the PR is merged, switch to
`github:cachix/secretspec` and refresh `flake.lock`.
