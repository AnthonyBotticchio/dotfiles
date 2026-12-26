#!/usr/bin/env bash
set -euo pipefail

repo=$(cd "$(dirname "$0")" && pwd)
cluster=false
for arg in "$@"; do
    case "$arg" in
        --cluster) cluster=true ;;
        --help)
            echo "Usage: ./bootstrap.sh [--cluster]"
            echo "Asks what to set up, installs it, and links configs, backing up existing files."
            echo "  --cluster  Use Linux cluster tools on PATH; install missing Stow/Neovim/ripgrep/Tree-sitter/Zsh under ~/.local."
            exit 0 ;;
        *) echo "Unknown option: $arg" >&2; exit 1 ;;
    esac
done

export PATH="$HOME/.local/bin:$PATH"
system=$(uname -s)
if $cluster && [[ "$system" != Linux ]]; then
    echo "--cluster requires Linux." >&2
    exit 1
fi

# Usage: ask QUESTION DEFAULT, where DEFAULT is true or false.
ask() {
    local answer hint='[y/N]'
    if $2; then hint='[Y/n]'; fi
    read -r -p "$1 $hint " answer || answer=
    case "$answer" in
        [Yy]|[Yy][Ee][Ss]) return 0 ;;
        '') $2 ;;
        *) return 1 ;;
    esac
}

# Prompt until there is a value; Enter keeps the current one, if any.
ask_git_setting() {
    local current value=
    current=$(git config --file "$git_local" --get "$1" 2>/dev/null || true)
    while [[ -z "$value" ]]; do
        read -r -p "$2${current:+ [$current]}: " value || return 1
        value=${value:-$current}
    done
    git_setting=$value
}

# Ask everything up front. Unattended runs use these defaults.
kitty=false
alacritty=false
zsh=$cluster
default_zsh=false
git_local="$HOME/.gitconfig.local"
git_name=
git_email=
if [[ -t 0 ]]; then
    if ! $cluster && ask "Install Kitty and its font?" false; then kitty=true; fi
    if [[ "$system" == Linux ]] && ! $cluster && ask "Install Alacritty and its font?" false; then alacritty=true; fi
    if ask "Set up Zsh with Oh My Zsh and Powerlevel10k?" "$zsh"; then zsh=true; else zsh=false; fi
    if $zsh && [[ "${SHELL:-}" != */zsh ]] && ask "Make Zsh your default shell?" false; then
        default_zsh=true
    fi
    if ask "Configure your Git name and email in ~/.gitconfig.local?" false; then
        if ask_git_setting user.name "Your name"; then
            git_name=$git_setting
            if ask_git_setting user.email "Your email"; then git_email=$git_setting; fi
        fi
    fi
fi

packages=(vim nvim tmux git)
case "$system" in
    Darwin)
        command -v brew >/dev/null || { echo "Install Homebrew first: https://brew.sh" >&2; exit 1; }
        command -v git >/dev/null || brew install git
        brew install stow vim neovim tmux curl unzip ripgrep fd cmake node
        if $zsh && ! command -v zsh >/dev/null; then brew install zsh; fi
        if $kitty; then
            brew install --cask kitty font-fira-code-nerd-font
            packages+=(kitty)
            mkdir -p "$HOME/git"
        fi
        ;;
    Linux)
        if $cluster; then
            missing=()
            for tool in git vim tmux curl tar gzip unzip make perl; do
                command -v "$tool" >/dev/null || missing+=("$tool")
            done
            if ! command -v cc >/dev/null && ! command -v gcc >/dev/null && ! command -v clang >/dev/null; then
                missing+=("C compiler")
            fi
            if [[ ${#missing[@]} -gt 0 ]]; then
                printf 'Missing cluster tools: %s\n' "${missing[*]}" >&2
                echo 'Load the site modules or install these in your user account, then retry. See docs/cluster.md.' >&2
                exit 1
            fi
        else
            source /etc/os-release
            sudo_cmd=()
            if [[ $EUID -ne 0 ]]; then
                command -v sudo >/dev/null || { echo "sudo is required to install system packages." >&2; exit 1; }
                sudo_cmd=(sudo)
            fi
            common=(stow vim neovim tmux curl unzip ripgrep fd-find cmake nodejs npm)
            command -v git >/dev/null || common+=(git)
            if $zsh && ! command -v zsh >/dev/null; then common+=(zsh); fi
            if $kitty; then
                common+=(kitty fontconfig)
                packages+=(kitty)
                mkdir -p "$HOME/git"
            fi
            if $alacritty; then
                common+=(alacritty fontconfig)
                packages+=(alacritty)
            fi
            if [[ "$ID" == ubuntu || " ${ID_LIKE:-} " == *" ubuntu "* ]]; then
                ${sudo_cmd[@]+"${sudo_cmd[@]}"} apt update
                ${sudo_cmd[@]+"${sudo_cmd[@]}"} apt install -y "${common[@]}" build-essential clangd clang-format
            else
                command -v dnf >/dev/null || { echo "This distribution needs dnf; automatic setup supports Ubuntu and dnf-based systems." >&2; exit 1; }
                # The package that provides chsh varies by release.
                if $default_zsh && ! command -v chsh >/dev/null; then common+=(/usr/bin/chsh); fi
                ${sudo_cmd[@]+"${sudo_cmd[@]}"} dnf install -y "${common[@]}" gcc gcc-c++ make clang-tools-extra
            fi
        fi
        ;;
    *) echo "Unsupported system: $system" >&2; exit 1 ;;
esac

temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT

if $cluster && ! command -v rg >/dev/null; then
    case "$(uname -m)" in
        x86_64) arch=x86_64 ;;
        aarch64|arm64) arch=aarch64 ;;
        *) echo "Install ripgrep for this architecture, then retry." >&2; exit 1 ;;
    esac
    if [[ -e "$HOME/.local/bin/rg" || -L "$HOME/.local/bin/rg" ]]; then
        echo "Move the existing ~/.local/bin/rg before installing ripgrep." >&2
        exit 1
    fi
    archive="ripgrep-15.2.0-$arch-unknown-linux-musl"
    curl -fL --retry 3 "https://github.com/BurntSushi/ripgrep/releases/download/15.2.0/$archive.tar.gz" -o "$temp/ripgrep.tar.gz"
    tar -xzf "$temp/ripgrep.tar.gz" -C "$temp"
    "$temp/$archive/rg" --version
    mkdir -p "$HOME/.local/opt" "$HOME/.local/bin"
    destination=$(mktemp -d "$HOME/.local/opt/ripgrep.XXXXXX")
    mv "$temp/$archive" "$destination/"
    ln -s "$destination/$archive/rg" "$HOME/.local/bin/rg"
    hash -r
fi

if $cluster && ! command -v stow >/dev/null; then
    curl -fL --retry 3 https://ftp.gnu.org/gnu/stow/stow-2.4.1.tar.gz -o "$temp/stow.tar.gz"
    tar -xzf "$temp/stow.tar.gz" -C "$temp"
    mkdir -p "$HOME/.local/opt" "$HOME/.local/bin"
    destination=$(mktemp -d "$HOME/.local/opt/stow.XXXXXX")
    (
        cd "$temp/stow-2.4.1"
        ./configure --prefix="$destination"
        make -j1
        make -j1 install
    )
    ln -s "$destination/bin/stow" "$HOME/.local/bin/stow"
fi

recent_nvim() {
    nvim --headless -u NONE -i NONE '+lua os.exit(vim.fn.has("nvim-0.12") == 1 and 0 or 1)' >/dev/null 2>&1
}

if ! recent_nvim; then
    [[ "$system" == Linux ]] || { echo "Neovim 0.12+ is required; upgrade your Homebrew Neovim." >&2; exit 1; }
    case "$(uname -m)" in
        x86_64) arch=x86_64 ;;
        aarch64|arm64) arch=arm64 ;;
        *) echo "No automatic Neovim download for this architecture." >&2; exit 1 ;;
    esac
    if [[ -e "$HOME/.local/bin/nvim" && ! -L "$HOME/.local/bin/nvim" ]]; then
        echo "Move the existing ~/.local/bin/nvim before installing a newer version." >&2
        exit 1
    fi
    archive="nvim-linux-$arch"
    curl -fL --retry 3 "https://github.com/neovim/neovim/releases/latest/download/$archive.tar.gz" -o "$temp/nvim.tar.gz"
    tar -xzf "$temp/nvim.tar.gz" -C "$temp"
    "$temp/$archive/bin/nvim" --headless -u NONE -i NONE '+lua os.exit(vim.fn.has("nvim-0.12") == 1 and 0 or 1)'
    mkdir -p "$HOME/.local/opt" "$HOME/.local/bin"
    destination=$(mktemp -d "$HOME/.local/opt/nvim.XXXXXX")
    mv "$temp/$archive" "$destination/"
    ln -sfn "$destination/$archive/bin/nvim" "$HOME/.local/bin/nvim"
    hash -r
fi
recent_nvim || { echo "Neovim 0.12+ is not available on PATH." >&2; exit 1; }

recent_tree_sitter() {
    local version major minor patch
    version=$("${1:-tree-sitter}" --version 2>"${2:-/dev/null}") || return 1
    [[ "$version" =~ ^tree-sitter\ ([0-9]+)\.([0-9]+)\.([0-9]+) ]] || return 1
    major=${BASH_REMATCH[1]} minor=${BASH_REMATCH[2]} patch=${BASH_REMATCH[3]}
    (( major > 0 || minor > 26 || (minor == 26 && patch >= 1) ))
}

if ! recent_tree_sitter; then
    if [[ "$system" == Darwin ]]; then
        brew install tree-sitter-cli
    else
        case "$(uname -m)" in
            x86_64) arch=x64 ;;
            aarch64|arm64) arch=arm64 ;;
            *) echo "Install Tree-sitter CLI 0.26.1+ for this architecture, then retry." >&2; exit 1 ;;
        esac
        if [[ -e "$HOME/.local/bin/tree-sitter" && ! -L "$HOME/.local/bin/tree-sitter" ]]; then
            echo "Move the existing ~/.local/bin/tree-sitter before installing a newer version." >&2
            exit 1
        fi
        curl -fL --retry 3 "https://github.com/tree-sitter/tree-sitter/releases/download/v0.27.1/tree-sitter-linux-$arch.gz" -o "$temp/tree-sitter.gz"
        gzip -dc "$temp/tree-sitter.gz" > "$temp/tree-sitter"
        chmod +x "$temp/tree-sitter"
        if ! recent_tree_sitter "$temp/tree-sitter" "$temp/tree-sitter-error"; then
            cat "$temp/tree-sitter-error" >&2
            echo 'Setup aborted: a working Tree-sitter CLI 0.26.1+ is required.' >&2
            echo 'Install or load a binary compatible with this host, then retry.' >&2
            exit 1
        fi
        mkdir -p "$HOME/.local/opt" "$HOME/.local/bin"
        destination=$(mktemp -d "$HOME/.local/opt/tree-sitter.XXXXXX")
        mv "$temp/tree-sitter" "$destination/"
        ln -sfn "$destination/tree-sitter" "$HOME/.local/bin/tree-sitter"
        hash -r
    fi
fi
if ! recent_tree_sitter tree-sitter "$temp/tree-sitter-error"; then
    cat "$temp/tree-sitter-error" >&2
    echo 'Setup aborted: a working Tree-sitter CLI 0.26.1+ is required on PATH.' >&2
    exit 1
fi

fonts="$HOME/.local/share/fonts"
if $kitty && [[ "$system" == Linux && ! -e "$fonts/FiraCodeNerdFontMono-Regular.ttf" ]]; then
    curl -fL --retry 3 https://github.com/ryanoasis/nerd-fonts/releases/latest/download/FiraCode.zip -o "$temp/FiraCode.zip"
    unzip -q "$temp/FiraCode.zip" 'FiraCodeNerdFontMono-*.ttf' -d "$temp/firacode"
    mkdir -p "$fonts"
    mv "$temp"/firacode/*.ttf "$fonts/"
    fc-cache -f "$fonts"
fi
if $alacritty; then
    mkdir -p "$fonts"
    for style in Regular Bold Italic "Bold Italic"; do
        font="MesloLGS NF $style.ttf"
        [[ ! -e "$fonts/$font" ]] || continue
        curl -fL --retry 3 "https://github.com/romkatv/powerlevel10k-media/raw/master/${font// /%20}" -o "$temp/$font"
        mv "$temp/$font" "$fonts/"
    done
    fc-cache -f "$fonts"
fi

"$repo/install.sh" "${packages[@]}"
if [[ -n "$git_email" ]]; then
    git config --file "$git_local" user.name "$git_name"
    git config --file "$git_local" user.email "$git_email"
    echo "Git identity saved: $git_name <$git_email>"
fi
if $zsh; then
    if $cluster; then "$repo/install-zsh.sh" --cluster; else "$repo/install-zsh.sh"; fi
fi
if $default_zsh; then
    zsh_path=$(command -v zsh)
    echo "Changing your default shell to $zsh_path; you may be asked for your password."
    if chsh -s "$zsh_path"; then
        echo 'Log out and back in to use Zsh by default.'
    else
        echo "Default shell not changed. Check that $zsh_path is listed in /etc/shells, then run: chsh -s $zsh_path" >&2
        if $cluster; then echo 'Clusters often block this; see docs/cluster.md for an alternative.' >&2; fi
    fi
fi
if $cluster; then
    echo 'Cluster setup complete. Open nvim in a compute allocation to install its plugins.'
else
    echo 'Setup complete. Open nvim to install its plugins.'
fi
