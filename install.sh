#!/usr/bin/env bash
# Instala paquetes, Oh My Zsh y crea los symlinks. Se puede volver a correr sin problema.
#
# Uso: ./install.sh [--optional] [--no-optional] [--system] [--link-only]
#   --optional      instala también los paquetes opcionales sin preguntar
#   --no-optional   no instala los opcionales ni pregunta
#   --system        instala también packages/system (kernel, firmware, bootloader)
#   --link-only     solo crea los symlinks y aplica el theme (no instala nada)

set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$DOTFILES"

DEFAULT_THEME=Minima
SERVICES=(NetworkManager.service bluetooth.service sddm.service)

optional=ask
system=false
link_only=false
for arg in "$@"; do
    case "$arg" in
        --optional)    optional=yes ;;
        --no-optional) optional=no ;;
        --system)      system=true ;;
        --link-only)   link_only=true ;;
        -h|--help)     sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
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

enable_services() {
    local svc dm
    for svc in "${SERVICES[@]}"; do
        if [ "$svc" = sddm.service ]; then
            dm="$(readlink /etc/systemd/system/display-manager.service 2>/dev/null || true)"
            if [ -n "$dm" ] && [ "$(basename "$dm")" != sddm.service ]; then
                warn "Ya hay otro gestor de login habilitado ($(basename "$dm")), no habilito sddm."
                continue
            fi
        fi
        if systemctl is-enabled --quiet "$svc" 2>/dev/null; then
            echo "  $svc ya está habilitado"
        else
            sudo systemctl enable "$svc"
        fi
    done
}

set_default_shell() {
    local zsh_path current
    zsh_path="$(command -v zsh)" || { warn "zsh no está instalado"; return; }
    current="$(getent passwd "$USER" | cut -d: -f7)"
    if [ "$current" = "$zsh_path" ]; then
        echo "  zsh ya es tu shell"
    else
        chsh -s "$zsh_path"
    fi
}

if ! $link_only; then
    if $system; then
        log "Instalando paquetes del sistema..."
        install_pacman_packages packages/system/pacman.txt
    fi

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

    log "Configurando zsh como shell por defecto..."
    set_default_shell

    log "Habilitando servicios..."
    enable_services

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

THEMES="$HOME/.config/hypr/themes"

log "Revisando wallpapers de los themes..."
for theme in "$THEMES"/*/; do
    if [ ! -e "$theme/wallpaper" ]; then
        warn "$(basename "$theme"): falta $(readlink "$theme/wallpaper" 2>/dev/null || echo "$theme/wallpaper") (copiá tus fondos a ~/Pictures/Wallpapers)"
    fi
done

# Reaplica el theme activo (o el de por defecto si no hay ninguno) para que
# existan kitty/theme.conf, waybar/colors.css, yazi/theme.toml, etc.
# (themes/<Nombre>/kitty/theme.conf -> <Nombre>)
current="$(readlink "$HOME/.config/kitty/theme.conf" 2>/dev/null || true)"
[ -n "$current" ] && current="$(basename "$(dirname "$(dirname "$current")")")"
[ -n "$current" ] && [ -d "$THEMES/$current" ] || current="$DEFAULT_THEME"
log "Aplicando theme $current..."
"$HOME/.local/bin/scripts/theme-switch" "$current"

log "Instalación finalizada."
log "Es necesario reiniciar la sesión."
