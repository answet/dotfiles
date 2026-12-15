## Dotfiles

Mis dotfiles para Arch Linux + Hyprland (config en Lua), quickshell, kitty, yazi, nvim (LazyVim), zathura y zsh.

## Instalación

```bash
git clone <url-del-repo> ~/dotfiles
cd ~/dotfiles
./install.sh
```

`install.sh` se puede volver a correr sin problema. Hace, en orden:

1. Instala los paquetes de `packages/base/` (pacman, AUR con `yay` y pipx). Si falta `yay`, lo compila.
2. Instala Oh My Zsh y pone zsh como shell por defecto.
3. Habilita `NetworkManager`, `bluetooth` y `sddm` (si ya hay otro gestor de login, no toca sddm).
4. Pregunta si instalar los paquetes de `packages/optional/`.
5. Crea los symlinks con GNU Stow (`link.sh`).
6. Avisa qué wallpapers de los themes faltan y aplica el theme activo (o `Minima`).

Opciones:

| Opción          | Qué hace                                                      |
| --------------- | ------------------------------------------------------------- |
| `--optional`    | Instala los opcionales sin preguntar                          |
| `--no-optional` | No instala los opcionales ni pregunta                         |
| `--system`      | Instala también `packages/system/` (kernel, firmware, bootloader) |
| `--link-only`   | Solo crea los symlinks y aplica el theme                      |

Los wallpapers **no** están en el repo: cada theme tiene un symlink a `~/Pictures/Wallpapers/<archivo>`. Copiá tus fondos ahí antes (o después) de instalar.

## Estructura (GNU Stow)

Cada carpeta de primer nivel es un paquete de Stow y replica la estructura de `$HOME`:

```
hypr/.config/hypr/          -> ~/.config/hypr        (Hyprland, hyprlock, hypridle, themes/)
kitty/.config/kitty/        -> ~/.config/kitty
waybar/.config/waybar/      -> ~/.config/waybar
wofi/.config/wofi/          -> ~/.config/wofi
nsxiv/.config/nsxiv/        -> ~/.config/nsxiv
yazi/.config/yazi/          -> ~/.config/yazi
nvim/.config/nvim/          -> ~/.config/nvim
zathura/.config/zathura/    -> ~/.config/zathura
quickshell/.config/quickshell/{super,themes}  -> ~/.config/quickshell/...
zsh/.zshrc                  -> ~/.zshrc
scripts/.local/bin/scripts/ -> ~/.local/bin/scripts  (está en el PATH)
packages/                   listas de paquetes (no se stowea)
```

```bash
./link.sh            # (re)crea todos los symlinks
./link.sh hypr kitty # solo esos paquetes
./link.sh -D nvim    # quita los symlinks de un paquete
```

Para sumar una config nueva: creá `<app>/.config/<app>/`, agregá `<app>` a `PACKAGES` en `link.sh` y corré `./link.sh <app>`.
Si en el destino ya hay un archivo o carpeta real, `link.sh` lo mueve a `<nombre>.bak.<fecha>`.

Los scripts usan siempre rutas de `~/.config` y `~/.local/bin`, así que el repo puede estar clonado en cualquier lado.

## Themes

Los themes viven en `hypr/.config/hypr/themes/<Nombre>/` (kitty, waybar, yazi, zathura y el wallpaper).

```bash
theme-switch           # lista los themes y muestra el activo
theme-switch Sangre    # activa un theme
theme-switch --menu    # elige con wofi
theme-new              # crea un theme nuevo de forma interactiva
```

También se pueden cambiar desde quickshell.

## Paquetes

- `packages/base/{pacman,aur,pipx}.txt`: lo necesario para este setup.
- `packages/optional/{pacman,aur,pipx}.txt`: apps extra.
- `packages/system/pacman.txt`: kernel, firmware y bootloader (solo con `--system`).

Una línea por paquete; se ignoran las líneas vacías y las que empiezan con `#`.
