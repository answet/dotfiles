#!/usr/bin/env bash
set -euo pipefail

theme_name=${1:-}
if [[ ! "$theme_name" =~ ^[[:alnum:]_.-]+$ ]]; then
  printf 'ERROR:Nombre de tema no válido\n'
  exit 2
fi

dotfiles="${XDG_CONFIG_HOME:-$HOME/.config}"  # vía symlinks de stow
theme_dir="$dotfiles/hypr/themes/$theme_name"

if [[ ! -d "$theme_dir" ]]; then
  printf 'ERROR:No existe el tema global %s\n' "$theme_name"
  exit 2
fi

declare -A targets=(
  ["$dotfiles/kitty/theme.conf"]="$theme_dir/kitty/theme.conf"
  ["$dotfiles/yazi/theme.toml"]="$theme_dir/yazi/theme.toml"
  ["$dotfiles/zathura/zathurarc"]="$theme_dir/zathura/zathurarc"
)

# Validate the complete theme before changing any active links.
for target in "${!targets[@]}"; do
  source=${targets[$target]}
  if [[ ! -f "$source" ]]; then
    printf 'ERROR:Falta un archivo del tema: %s\n' "${source#"$dotfiles/"}"
    exit 2
  fi
done

for target in "${!targets[@]}"; do
  ln -sfn "${targets[$target]}" "$target"
done

# The wallpapers live outside the repo (~/Pictures/Wallpapers): if this
# theme's one is missing, keep the current wallpaper instead of failing.
if [[ -e "$theme_dir/wallpaper" ]]; then
  ln -sfn "$theme_dir/wallpaper" "$dotfiles/hypr/wallpaper"
  mkdir -p "$HOME/.cache"
  readlink -f "$dotfiles/hypr/wallpaper" > "$HOME/.cache/current-wallpaper"
fi

# Hyprland rereads its configuration.
hyprctl reload >/dev/null 2>&1 || true

# Kitty remote control may be disabled. In that case its new sessions
# still load the newly selected theme.conf.
kitty @ load-config >/dev/null 2>&1 || true

printf 'OK:\n'
