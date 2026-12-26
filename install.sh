#!/usr/bin/env bash
set -euo pipefail

repo=$(cd "$(dirname "$0")" && pwd)
target=${DOTFILES_TARGET:-$HOME}
mode=install
case "${1:-}" in
    --dry-run|--delete) mode=${1#--}; shift ;;
    --help)
        echo "Usage: ./install.sh [--dry-run|--delete] [packages...]"
        echo "Links configs, moving existing files to ~/.dotfiles-backup.*."
        exit 0 ;;
esac

command -v stow >/dev/null || { echo "Install GNU Stow first (brew install stow / sudo apt install stow)." >&2; exit 1; }
[[ -d "$target" ]] || { echo "Target directory does not exist: $target" >&2; exit 1; }
target=$(cd "$target" && pwd)
if [[ $# -eq 0 ]]; then
    set -- vim nvim tmux git
    [[ $(uname -s) != Darwin ]] || set -- "$@" kitty
fi
for package in "$@"; do
    case "$package" in
        vim|nvim|tmux|git|kitty|alacritty) ;;
        *) echo "Unknown package: $package" >&2; exit 1 ;;
    esac
done

args=(--dir="$repo" --target="$target" --verbose)
if [[ "$mode" == delete ]]; then
    exec stow "${args[@]}" --delete "$@"
fi

backup=
ready=() # Packages with nothing in the way, which Stow can simulate.
for package in "$@"; do
    conflict=false
    sources=("$repo/$package"/.[!.]*)
    if [[ -d "$repo/$package/.config" ]]; then
        sources=("$repo/$package/.config"/*)
    fi
    for source in "${sources[@]}"; do
        relative=${source#"$repo/$package/"}
        destination="$target/$relative"
        if [[ ( -e "$destination" || -L "$destination" ) && ! "$destination" -ef "$source" ]]; then
            conflict=true
            if [[ "$mode" == dry-run ]]; then
                echo "Would back up and replace: $destination"
                continue
            fi
            if [[ -z "$backup" ]]; then
                backup=$(mktemp -d "$target/.dotfiles-backup.XXXXXX")
                echo "Backup: $backup"
            fi
            mkdir -p "$backup/$(dirname "$relative")"
            mv "$destination" "$backup/$relative"
        fi
    done
    $conflict || ready+=("$package")
done

if [[ "$mode" == dry-run ]]; then
    [[ ${#ready[@]} -eq 0 ]] || stow "${args[@]}" --simulate "${ready[@]}"
    exit 0
fi
stow "${args[@]}" --simulate "$@"
exec stow "${args[@]}" "$@"
