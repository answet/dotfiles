## Dotfiles

Mis dotfiles para Arch Linux + Hyprland (config en Lua), quickshell, kitty, yazi, nvim (LazyVim), zathura y zsh.

| Minima | Gotico | Sangre |
| :---: | :---: | :---: |
| ![Minima](docs/screenshots/Minima.jpg) | ![Gotico](docs/screenshots/Gotico.jpg) | ![Sangre](docs/screenshots/Sangre.jpg) |
| **Niebla** | **Nordia** | |
| ![Niebla](docs/screenshots/Niebla.jpg) | ![Nordia](docs/screenshots/Nordia.jpg) | |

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

Para revisar que todo quedó bien (symlinks, paquetes, theme, servicios, errores de Hyprland):

```bash
dotfiles-doctor        # paquetes base
dotfiles-doctor --all  # también los opcionales
```

No cambia nada: solo dice qué falta y con qué comando arreglarlo.

## Atajos

`SUPER + H` abre la ayuda con todos los atajos, agrupados por categoría. Se arma en vivo con `keybinds-help` a partir de `hyprctl binds`, así que siempre está al día.

Cada atajo de `hypr/.config/hypr/modules/keybinds.lua` lleva una descripción `"Categoría: texto"`:

```lua
hl.bind(mainMod .. " + Q", hl.dsp.window.close(), d("Ventanas: Cerrar"))
```

Los principales:

| Atajo | Acción |
| --- | --- |
| `SUPER + Enter` | Terminal (kitty) |
| `SUPER + Space` | Lanzador (quickshell) |
| `SUPER + Q` / `SUPER + SHIFT + Q` | Cerrar / matar ventana |
| `SUPER + 1…0` / `SUPER + SHIFT + 1…0` | Ir a / mover ventana al workspace |
| `SUPER + SHIFT + T` | Elegir theme |
| `SUPER + W` | Elegir wallpaper |
| `SUPER + G` | Modo juego |
| `SUPER + L` | Bloquear pantalla |
| `SUPER + H` | Ayuda de atajos |

## Estructura (GNU Stow)

Cada carpeta de primer nivel es un paquete de Stow y replica la estructura de `$HOME`:

```
themes/.config/themes/      -> ~/.config/themes      (un theme por carpeta)
hypr/.config/hypr/          -> ~/.config/hypr        (Hyprland, hyprlock, hypridle)
kitty/.config/kitty/        -> ~/.config/kitty
waybar/.config/waybar/      -> ~/.config/waybar
wofi/.config/wofi/          -> ~/.config/wofi
nsxiv/.config/nsxiv/        -> ~/.config/nsxiv
yazi/.config/yazi/          -> ~/.config/yazi
nvim/.config/nvim/          -> ~/.config/nvim
zathura/.config/zathura/    -> ~/.config/zathura
quickshell/.config/quickshell/{super,themes}  -> ~/.config/quickshell/...
zsh/.zshrc                  -> ~/.zshrc
zsh/.config/zsh/            -> ~/.config/zsh         (env.zsh, aliases.zsh)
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

## Configuración por máquina

Estos archivos no están en el repo (`.gitignore`), así cada máquina tiene los suyos:

- `~/.config/hypr/modules/monitors_local.lua`: monitores. Sin él se usa la resolución preferida y ubicación automática. Partí de `monitors_local.example.lua`.
- `~/.config/zsh/local.zsh`: aliases o variables solo de esa máquina.

## Themes

Cada theme es una carpeta `themes/.config/themes/<Nombre>/` que replica `~/.config`:

```
<Nombre>/kitty/theme.conf    -> ~/.config/kitty/theme.conf
<Nombre>/waybar/colors.css   -> ~/.config/waybar/colors.css
<Nombre>/yazi/theme.toml     -> ~/.config/yazi/theme.toml
<Nombre>/zathura/zathurarc   -> ~/.config/zathura/theme   (zathurarc hace "include theme")
<Nombre>/wallpaper           -> ~/.config/hypr/wallpaper  (symlink a ~/Pictures/Wallpapers)
```

`theme-switch` además genera, a partir de los colores de `kitty/theme.conf`, `~/.config/hypr/colors.lua` (bordes de Hyprland) y `~/.config/wofi/colors`.
Todos esos archivos son del theme activo: están en `.gitignore` y `install.sh` los vuelve a crear.

Para sumar una app a los themes, agregala a `COMPONENTS` en `theme-switch` y creá su archivo en cada theme.

```bash
theme-switch           # lista los themes y muestra el activo
theme-switch Sangre    # activa un theme
theme-switch --menu    # elige con wofi
theme-new              # crea un theme nuevo de forma interactiva
theme-screenshots      # regenera las capturas de docs/screenshots/
```

También se pueden cambiar desde quickshell.

## Scripts

Están en `scripts/.local/bin/scripts/` (en el PATH) y van **sin extensión** (`game-mode`, no `game-mode.sh`).
Solo `install.sh` y `link.sh`, que se corren desde la raíz del repo, llevan `.sh`.

| Script | Qué hace |
| --- | --- |
| `theme-switch`, `theme-new`, `theme-screenshots` | Themes (ver arriba) |
| `dotfiles-doctor` | Diagnóstico de la instalación |
| `keybinds-help` | Ayuda de atajos (`SUPER + H`) |
| `game-mode` | Modo juego: sin animaciones/blur, perfil performance, GameMode (`SUPER + G`) |
| `dotDesktop` | Crea archivos `.desktop` |
| `palette-preview` | Muestra una paleta de colores en la terminal |

## Paquetes

- `packages/base/{pacman,aur,pipx}.txt`: lo necesario para este setup.
- `packages/optional/{pacman,aur,pipx}.txt`: apps extra.
- `packages/system/pacman.txt`: kernel, firmware y bootloader (solo con `--system`).

Una línea por paquete; se ignoran las líneas vacías y las que empiezan con `#`.
