#!/usr/bin/env bash
# Instala paquetes, Oh My Zsh y crea los symlinks. Se puede volver a correr sin problema.
#
# Uso: ./install.sh [--optional] [--no-optional] [--link-only]
#   --optional      instala también los paquetes opcionales sin preguntar
#   --no-optional   no instala los opcionales ni pregunta
#   --link-only     solo crea los symlinks (no instala nada)

set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$DOTFILES"

optional=ask
link_only=false
for arg in "$@"; do
    case "$arg" in
        --optional)    optional=yes ;;
        --no-optional) optional=no ;;
        --link-only)   link_only=true ;;
        -h|--help)     sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Opción desconocida: $arg" >&2; exit 1 ;;
    esac
done

log()  { echo; echo "==> $1"; }
warn() { echo "  ! $1" >&2; }

# Lee una lista de paquetes ignorando comentarios y líneas vacías.
read_list() {
    [ -f "$1" ] || return 0
    grep -vE '^\s*(#|$)' "$1" || true
}

install_pacman_packages() {
    local packages
    mapfile -t packages < <(read_list "$1")
    [ ${#packages[@]} -gt 0 ] || return 0
    sudo pacman -S --needed --noconfirm "${packages[@]}"
}

install_aur_packages() {
    local packages
    mapfile -t packages < <(read_list "$1")
    [ ${#packages[@]} -gt 0 ] || return 0
    yay -S --needed "${packages[@]}"
}

install_pipx_packages() {
    local packages pkg
    mapfile -t packages < <(read_list "$1")
    for pkg in "${packages[@]}"; do
        if pipx list --short 2>/dev/null | grep -q "^$pkg "; then
            echo "  $pkg ya está instalado"
        else
            pipx install "$pkg"
        fi
    done
}

install_yay() {
    if command -v yay >/dev/null; then
        echo "  yay ya está instalado"
        return
    fi
    local tmp
    tmp="$(mktemp -d)"
    git clone https://aur.archlinux.org/yay.git "$tmp/yay"
    (cd "$tmp/yay" && makepkg -si --noconfirm)
    rm -rf "$tmp"
}

if [ "$DOTFILES" != "$HOME/dotfiles" ]; then
    warn "El repo está en $DOTFILES, pero varios scripts (theme-switch, theme-new, quickshell) esperan ~/dotfiles."
fi

if ! $link_only; then
    log "Instalando paquetes pacman base..."
    install_pacman_packages packages/base/pacman.txt

    log "Instalando yay..."
    install_yay

    log "Instalando paquetes AUR base..."
    install_aur_packages packages/base/aur.txt

    log "Instalando paquetes pipx base..."
    install_pipx_packages packages/base/pipx.txt

    log "Instalando Oh My Zsh..."
    if [ -d "$HOME/.oh-my-zsh" ]; then
        echo "  Oh My Zsh ya está instalado"
    else
        RUNZSH=no KEEP_ZSHRC=yes CHSH=no \
            sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
    fi

    if [ "$optional" = ask ]; then
        read -rp "¿Querés instalar los paquetes opcionales? [y/N]: " answer
        [[ "$answer" =~ ^[Yy]$ ]] && optional=yes || optional=no
    fi

    if [ "$optional" = yes ]; then
        log "Instalando paquetes opcionales..."
        install_pacman_packages packages/optional/pacman.txt
        install_aur_packages packages/optional/aur.txt
        install_pipx_packages packages/optional/pipx.txt
    else
        log "Omitiendo paquetes opcionales."
    fi
fi

log "Creando carpetas..."
mkdir -p "$HOME/Pictures/Wallpapers" "$HOME/.cache" "$HOME/.local/bin"

log "Creando symlinks..."
"$DOTFILES/link.sh"

log "Revisando wallpapers de los themes..."
for theme in "$DOTFILES"/hypr/themes/*/; do
    if [ ! -e "$theme/wallpaper" ]; then
        warn "$(basename "$theme"): falta $(readlink "$theme/wallpaper" 2>/dev/null || echo "$theme/wallpaper")"
    fi
done

if [ -e "$DOTFILES/hypr/wallpaper" ]; then
    readlink -f "$DOTFILES/hypr/wallpaper" > "$HOME/.cache/current-wallpaper"
else
    warn "No hay wallpaper activo: copiá tus fondos a ~/Pictures/Wallpapers y corré theme-switch <Nombre>."
fi

log "Instalación finalizada."
log "Es necesario reiniciar la sesión."
