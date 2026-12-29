# Install

Requires Git and Homebrew (macOS), apt (Ubuntu), or dnf (other supported Linux distributions). For a cluster without administrator access, use `--cluster` below.

```sh
git clone https://github.com/AnthonyBotticchio/dotfiles.git ~/git/dotfiles
cd ~/git/dotfiles
./bootstrap.sh
```

Asks whether to set up Kitty, Alacritty (Linux), Zsh, and your Git identity, then installs dependencies and links the Vim, Neovim, tmux, and Git configs. Existing files move to `~/.dotfiles-backup.*` (shell configs to `~/.zsh-backup.*`). Without a terminal, it skips the questions and those optional parts. Neovim requires 0.12+. Open `nvim` after setup to install plugins.

If you set up Zsh, it also offers to make it your default shell, which takes effect at your next login. Otherwise, run `zsh` to use it. Keep machine-specific shell settings in `~/.zshrc.local`.

## Clusters

On a Linux cluster without administrator access, load the site's development modules, then run in an interactive compute allocation:

```sh
./bootstrap.sh --cluster
export PATH="$HOME/.local/bin:$PATH"
```

This installs missing tools under `~/.local` without `sudo`, and includes Zsh unless you decline. See the [cluster guide](docs/cluster.md).

## Other commands

| macOS / Linux | Windows | What it does |
| --- | --- | --- |
| `./install.sh` | `.\install.ps1` | Link configs without installing software. |
| `./install.sh nvim tmux` | `.\install.ps1 -Packages git,vim` | Link only the named packages. |
| `./install.sh --dry-run` | `.\install.ps1 -WhatIf` | Preview links and backups. |
| `./install.sh --delete` | | Remove the links. |
| `./install-zsh.sh` | | Set up Oh My Zsh, Powerlevel10k, and shell configs; Zsh must be installed. |
| | `.\bootstrap.ps1 -WhatIf` | Preview the full setup. |

## Windows

**WSL:** use the Linux commands above inside your Linux home.

**Native Windows:** requires Git, PowerShell 5.1+, and WinGet. Enable Developer Mode for symlinks with PowerShell 7; PowerShell 5.1 may need an elevated session.

```powershell
git clone https://github.com/AnthonyBotticchio/dotfiles.git "$HOME/git/dotfiles"
cd "$HOME/git/dotfiles"
.\bootstrap.ps1
```

Restart the terminal after installation, then open `nvim` and run `:checkhealth`. Native Windows links Git, Vim, and Neovim. Kitty is for macOS and Linux only.

## Metal shaders (macOS)

Neovim uses the [Metal LSP](https://github.com/TimPapler/metal-lsp) submodule for `.metal` files. With Xcode and Swift available, run from this repository's root:

```sh
git submodule update --init -- nvim/.config/nvim/external/metal-lsp
swift build --package-path nvim/.config/nvim/external/metal-lsp -c release --product metal-lsp
```

Neovim launches the built binary directly; no PATH changes or Mason package are needed. Restart Neovim, open a `.metal` file, and run `:checkhealth vim.lsp` to check attachment. Save to trigger diagnostics. Completion and hover cover built-in Metal symbols; go-to-definition, references, and formatting are not implemented by this server.

## Alacritty

On Linux, `./bootstrap.sh` offers to install Alacritty and its fonts, then links the config. The theme needs Alacritty 0.14+; older distribution packages ignore it.

To link only the config, install Alacritty and MesloLGS Nerd Font Mono (part of the [Meslo download](https://www.nerdfonts.com/font-downloads)) yourself, then run:

```sh
./install.sh alacritty
```

## Terminal fonts

If you choose Kitty or Alacritty, `./bootstrap.sh` installs the FiraCode, JetBrains Mono, and Meslo Nerd Fonts. To switch, uncomment a different font in `kitty.conf` or `alacritty.toml`.

## Git identity

The bootstrap scripts offer to save your name and email in `~/.gitconfig.local`. To set them yourself:

```sh
git config --file "$HOME/.gitconfig.local" user.name "Your Name"
git config --file "$HOME/.gitconfig.local" user.email "you@example.com"
```

Use that file for signing and credential settings too. `git config --global` would edit the shared config in this repo.

Keep local settings, credentials, caches, and backups outside the repo. `lazy-lock.json` and `.p10k.zsh` belong here.
