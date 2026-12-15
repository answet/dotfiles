#!/usr/bin/env bash
# Crea los symlinks con GNU Stow. Cada carpeta del repo es un "paquete" que
# replica la estructura de $HOME (ej: hypr/.config/hypr -> ~/.config/hypr).
#
# Uso: ./link.sh [paquete...]      (sin argumentos: todos)
#      ./link.sh -D [paquete...]   (quita los symlinks)
#
# Se puede correr las veces que quieras. Antes de stowear:
#   - borra symlinks viejos que apunten al repo (los del link.sh anterior)
#   - mueve a <nombre>.bak.<fecha> cualquier archivo/carpeta real que choque

set -euo pipefail
shopt -s dotglob nullglob

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET="$HOME"

PACKAGES=(themes hypr kitty waybar wofi nsxiv yazi nvim zathura quickshell zsh scripts)

if ! command -v stow >/dev/null; then
    echo "Falta GNU Stow: sudo pacman -S stow" >&2
    exit 1
fi

action=restow
if [ "${1:-}" = "-D" ]; then
    action=delete
    shift
fi
[ $# -gt 0 ] && PACKAGES=("$@")

# Carpetas que tienen que ser reales: si no existen, stow las convertiría en un
# symlink al primer paquete y todo lo que otra app escriba ahí caería en el repo.
mkdir -p "$TARGET/.config" "$TARGET/.local/bin"

# prepare <origen en el paquete> <destino en $HOME>
# Recorre igual que stow: si el destino es una carpeta real, entra; si no, ese es
# el punto donde va el symlink y hay que dejarlo libre.
prepare() {
    local src="$1" dst="$2" child

    if [ -d "$src" ] && [ ! -L "$src" ] && [ -d "$dst" ] && [ ! -L "$dst" ]; then
        for child in "$src"/*; do
            prepare "$child" "$dst/$(basename "$child")"
        done
        return
    fi

    if [ -L "$dst" ]; then
        # Los symlinks de stow son relativos: esos los maneja stow (--restow).
        # Los absolutos que apuntan al repo son del link.sh viejo: se borran.
        case "$(readlink "$dst")" in
            /*) ;;
            *)  return ;;
        esac
        case "$(readlink -f "$dst" 2>/dev/null)" in
            "$DOTFILES"/*) rm "$dst"; return ;;
        esac
    elif [ ! -e "$dst" ]; then
        return
    fi

    local bak="$dst.bak.$(date +%Y%m%d-%H%M%S)"
    echo "  ! $dst ya existe, backup en $bak"
    mv "$dst" "$bak"
}

for pkg in "${PACKAGES[@]}"; do
    if [ ! -d "$DOTFILES/$pkg" ]; then
        echo "  ! No existe el paquete '$pkg', lo salteo" >&2
        continue
    fi

    if [ "$action" = restow ]; then
        echo "Stoweando $pkg"
        for entry in "$DOTFILES/$pkg"/*; do
            prepare "$entry" "$TARGET/$(basename "$entry")"
        done
        stow --dir="$DOTFILES" --target="$TARGET" --restow "$pkg"
    else
        echo "Quitando $pkg"
        stow --dir="$DOTFILES" --target="$TARGET" --delete "$pkg"
    fi
done
