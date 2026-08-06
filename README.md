
## Dotfiles

Este repositorio contiene mis archivos de configuración (dotfiles) para una variedad de herramientas, aplicaciones y entorno de usuario.

## Estructura del Repositorio

- **hypr/**: Configuraciones para el compositor Hyprland.
  - **hyprland.lua**: Configuración principal de Hyprland.
  - **hyprlock.conf**: Configuración para hyprlock.
  - **hyprpaper.conf**: Configuración para hyprpaper.
  - **modules/**: Módulos personalizados.
  - **scripts/**: Scripts personalizados.
  - **wallpaper.jpg**: Imagen de fondo predeterminada.
  
- **install.sh**: Script que instala los paquetes necesarios y configura el entorno.
- **kitty/**: Configuraciones para el terminal Kitty.
  - **colors.conf -> /home/answet/.cache/wal/colors-kitty.conf**: Configuración de colores.
  - **current-theme.conf**: Configuración del tema actual.
  - **kitty.conf**: Configuración principal de Kitty.
  - **skwd-theme.conf**: Configuración del tema SKWD.
  
- **link.sh**: Script que crea symlinks de los archivos de configuración en su ubicación correcta.
- **nsxiv/**: Configuraciones para nsvix.
  - **exec/**: Scripts ejecutables.
  
- **nvim/**: Configuraciones para Neovim.
  - **init.lua**: Archivo de configuración principal.
  - **nvim-pack-lock.json**: Archivo de bloqueo de paquetes Neovim.
  
- **packages/**: Carpeta que contiene listas de paquetes para `pacman` y `yay`.
  - **base/**: Paquetes base.
  - **optional/**: Paquetes opcionales.
  
- **README.md**: Documentación del repositorio.
- **scripts/**: Scripts adicionales.
  - **dotDesktop**: Script para crear `.desktop` files.
  - **palette-preview**: Script para visualizar paletas de colores.
  - **wallpaper-menu**: Script para seleccionar fondos de pantalla.
  
- **waybar/**: Configuraciones para Waybar.
  - **colors.css -> /home/answet/.cache/wal/colors-waybar.css**: Configuración de colores.
  - **config.jsonc**: Configuración principal.
  - **style.css**: Estilo de Waybar.
  
- **wofi/**: Configuraciones para Wofi.
  - **colors -> /home/answet/.cache/wal/colors**: Configuración de colores.
  - **config**: Configuración principal.
  - **style.css**: Estilo de Wofi.
  
- **yazi/**: Configuraciones para Yazi.
  - **theme.toml**: Configuración del tema.
  - **yazi.toml**: Configuración principal.
  
- **zsh**: Configuraciones para Zsh.

## Instalación

Para instalar los dotfiles y configurar el entorno, sigue estos pasos:

1. Clona el repositorio en tu máquina:

   ```bash
   git clone https://github.com/username/your-repo.git ~/.dotfiles
   ```

2. Ejecuta el script de instalación:

   ```bash
   cd ~/.dotfiles
   ./install.sh
   ```

3. Revisa las configuraciones y ajusta si es necesario.

## Configuración de Paquetes

### Paquetes para `pacman`

- **packages/base/pacman.txt**: Lista de paquetes para `pacman` base.
- **packages/optional/pacman.txt**: Lista de paquetes opcionales para `pacman`.

### Paquetes para `yay`

- **packages/base/aur.txt**: Lista de paquetes para `yay` base.
- **packages/optional/aur.txt**: Lista de paquetes opcionales para `yay`.

## Creación de Symlinks

El script `install.sh` crea symlinks de los archivos de configuración en su ubicación correcta. Esto permite que tus configuraciones estén actualizadas cada vez que clonas el repositorio.

## Instalación de Paquetes Opcionales

El script pregunta si deseas instalar los paquetes opcionales. Si eliges instalarlos, se instalarán los paquetes listados en `packages/optional/pacman.txt` y `packages/optional/aur.txt`.

