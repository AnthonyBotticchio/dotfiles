# Cluster guide

Written for Queen's CAC Frontenac; the setup works on other Linux clusters with Slurm and modules. Run setup, language servers, builds, and tests in an interactive allocation, not on the login node.

## Workflow

On the login node, find the site's modules and start tmux:

```sh
module spider neovim
module spider tmux
tmux new-session -A -s dev
```

Inside tmux, request a compute shell. Adjust the resources, and add `--account` if your allocation needs it:

```sh
srun --ntasks=1 --cpus-per-task=2 --mem=4G --time=01:00:00 --pty bash -l
```

Load your project's modules in that shell, then run the bootstrap once:

```sh
git clone https://github.com/AnthonyBotticchio/dotfiles.git ~/git/dotfiles
cd ~/git/dotfiles
./bootstrap.sh --cluster
export PATH="$HOME/.local/bin:$PATH"
nvim
```

Let the first plugin installation finish, then check `:Lazy`, `:Mason`, and `:checkhealth`. `:Lazy restore` returns to the committed plugin versions.

Detach from tmux with **Ctrl-Space, d** and reconnect with `tmux attach -t dev`. tmux survives a dropped connection, but does not extend a Slurm time limit. Save before the allocation ends.

For quick edits on the login node, use `vim`, or `nvim -u NONE -i NONE` to skip plugins and language servers.

## What the bootstrap needs

- **Must already be available:** Git, Vim, tmux, curl, tar, gzip, unzip, Make, Perl, and a C compiler. The script lists anything missing before changing files.
- **Installed under `~/.local` if missing:** Stow, ripgrep, Neovim 0.12+, Tree-sitter CLI 0.26.1+, and Zsh. Building Zsh also needs `xz` and ncurses development files.
- **Architectures:** ripgrep, Neovim, and Tree-sitter downloads support x86-64 and ARM64. On others, put compatible versions on `PATH` first.
- **Network:** the bootstrap and the first Neovim start download files. If compute nodes have no internet access, follow the site's transfer procedure.

If a downloaded Neovim or Tree-sitter cannot run on the node, setup stops before linking configs. Load or install a compatible version, then retry.

`install.sh` and `install-zsh.sh` link configs into `DOTFILES_TARGET` if it is set, otherwise `HOME`.

## Zsh as the default shell

The bootstrap offers to run `chsh`. This often fails on clusters, because accounts are managed centrally or because a Zsh built under `~/.local` is not in `/etc/shells`. Ask the site's support, or start Zsh from the end of `~/.bash_profile`:

```sh
if [[ $- == *i* ]] && command -v "$HOME/.local/bin/zsh" >/dev/null; then
    export SHELL="$HOME/.local/bin/zsh"
    exec "$SHELL" -l
fi
```

Use the path from `command -v zsh` if the site provides Zsh.

## Editor tools

- Mason downloads the CMake, GLSL, and Rust language servers. Put `clangd`, `clang-format`, and `rustfmt` on `PATH` for the languages you use.
- Node.js is only needed if you install the Ansible language server through Mason.
- Generate `compile_commands.json` on the cluster so clangd sees the site's compiler and MPI paths.
- If clangd's indexing is too heavy, set `Index: { Background: Skip }` in its [configuration](https://clangd.llvm.org/config#index).

## Site references

- [Frontenac overview](https://cac.queensu.ca/systems/traditional-hpc/)
- [Frontenac 2.0 changes](https://cac.queensu.ca/frontenac2/)
- [CAC acceptable use](https://cac.queensu.ca/security-policies/acceptable-usage/)

Module names and limits here have not been checked on Frontenac itself; follow the site's documentation where it differs.
