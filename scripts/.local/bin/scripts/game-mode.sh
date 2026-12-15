#!/usr/bin/env bash
# ============================================================
#  Game Mode para Hyprland (config en Lua)
#
#  Uso: game-mode.sh [toggle|on|off|status]   (por defecto: toggle)
#
#  Al activar:
#    - Hyprland: sin animaciones, blur, sombras, gaps ni bordes
#      redondeados; permite tearing (menos input lag)
#    - Perfil de energía -> performance (power-profiles-daemon)
#    - Feral GameMode activo (governor de CPU, prioridad, etc.)
#    - Detiene hypridle (no se bloquea la pantalla jugando con joystick)
#
#  Al desactivar todo vuelve exactamente al estado guardado.
# ============================================================

set -u

STATE_DIR="${XDG_RUNTIME_DIR:-/tmp}/game-mode"
STATE_FILE="$STATE_DIR/active"

mkdir -p "$STATE_DIR"

# Evita que dos pulsaciones rápidas corran el script en paralelo
exec 9>"$STATE_DIR/lock"
flock -n 9 || exit 0

notify() {
  command -v notify-send >/dev/null &&
    notify-send -a "Game Mode" -t 2500 -h string:x-canonical-private-synchronous:game-mode "🎮 Game Mode" "$1"
}

is_active() { [[ -f "$STATE_FILE" ]]; }

# ------------------------------------------------------------
# ACTIVAR
# ------------------------------------------------------------
enable() {
  is_active && return 0

  # --- Guardar estado actual ---
  if command -v powerprofilesctl >/dev/null; then
    powerprofilesctl get >"$STATE_DIR/power_profile" 2>/dev/null
  fi
  pgrep -x hypridle >/dev/null && touch "$STATE_DIR/hypridle_was_running"

  # --- Hyprland: quitar efectos ---
  hyprctl eval '
    hl.config({
      animations = { enabled = false },
      decoration = {
        rounding = 0,
        blur   = { enabled = false },
        shadow = { enabled = false },
      },
      general = {
        gaps_in = 0,
        gaps_out = 0,
        allow_tearing = true,
      },
    })' >/dev/null

  # --- Perfil de energía ---
  if [[ -s "$STATE_DIR/power_profile" ]]; then
    powerprofilesctl set performance 2>/dev/null
  fi

  # --- Feral GameMode (queda activo mientras viva este proceso) ---
  if command -v gamemoded >/dev/null; then
    setsid gamemoded -r >/dev/null 2>&1 9>&- &
    echo $! >"$STATE_DIR/gamemoded.pid"
  fi

  # --- Sin bloqueo/suspensión por inactividad ---
  pkill -x hypridle 2>/dev/null

  touch "$STATE_FILE"
  notify "Activado"
}

# ------------------------------------------------------------
# DESACTIVAR
# ------------------------------------------------------------
disable() {
  is_active || return 0

  # --- Hyprland: recargar la config original ---
  hyprctl reload config-only >/dev/null

  # --- Perfil de energía anterior ---
  if [[ -s "$STATE_DIR/power_profile" ]]; then
    powerprofilesctl set "$(<"$STATE_DIR/power_profile")" 2>/dev/null
  fi

  # --- Terminar la petición de GameMode ---
  if [[ -s "$STATE_DIR/gamemoded.pid" ]]; then
    pid=$(<"$STATE_DIR/gamemoded.pid")
    # solo matarlo si de verdad sigue siendo gamemoded
    if [[ "$(ps -p "$pid" -o comm= 2>/dev/null)" == gamemoded ]]; then
      kill -INT "$pid" 2>/dev/null
    fi
  fi

  # --- Volver a lanzar hypridle si estaba corriendo ---
  if [[ -f "$STATE_DIR/hypridle_was_running" ]] && ! pgrep -x hypridle >/dev/null; then
    setsid hypridle >/dev/null 2>&1 9>&- &
  fi

  rm -f "$STATE_FILE" "$STATE_DIR/power_profile" \
    "$STATE_DIR/gamemoded.pid" "$STATE_DIR/hypridle_was_running"
  notify "Desactivado"
}

case "${1:-toggle}" in
toggle) if is_active; then disable; else enable; fi ;;
on | enable) enable ;;
off | disable) disable ;;
status) if is_active; then echo on; else echo off; fi ;;
*)
  echo "Uso: $0 {toggle|on|off|status}" >&2
  exit 1
  ;;
esac
