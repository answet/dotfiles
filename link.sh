#!/usr/bin/env bash
# Crea los symlinks de los dotfiles. Se puede correr las veces que quieras:
# si en el destino hay un archivo/carpeta real (no un symlink) lo mueve a <nombre>.bak.<fecha>.

set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"

# link <origen> <destino>
link() {
    local src="$1" dst="$2"

    if [ ! -e "$src" ]; then
        echo "  ! Falta $src, lo salteo" >&2
        return
    fi

    mkdir -p "$(dirname "$dst")"

    if [ -L "$dst" ]; then
        rm "$dst"
    elif [ -e "$dst" ]; then
        local bak="$dst.bak.$(date +%Y%m%d-%H%M%S)"
        echo "  ! $dst ya existe, backup en $bak"
        mv "$dst" "$bak"
    fi

    ln -s "$src" "$dst"
    echo "  $dst -> $src"
}

echo "Linkeando configs"
for dir in hypr kitty waybar wofi nsxiv yazi nvim zathura; do
    link "$DOTFILES/$dir" "$CONFIG/$dir"
done

echo "Linkeando quickshell"
link "$DOTFILES/quickshell/super"  "$CONFIG/quickshell/super"
link "$DOTFILES/quickshell/themes" "$CONFIG/quickshell/themes"

echo "Linkeando zsh"
link "$DOTFILES/zsh/.zshrc" "$HOME/.zshrc"

echo "Linkeando scripts"
link "$DOTFILES/scripts" "$HOME/.local/bin/scripts"
