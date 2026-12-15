-- Cada atajo lleva una descripción "Categoría: texto". La usa keybinds-help
-- (SUPER + H), que arma la ayuda en vivo a partir de `hyprctl binds`.
local function d(description, opts)
	opts = opts or {}
	opts.description = description
	return opts
end

local mainMod = "SUPER"
local terminal = "kitty"
local fileManager = "dolphin"
--local menu = "wofi --show drun"

hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal), d("Apps: Terminal (kitty)"))
hl.bind(mainMod .. " + Q", hl.dsp.window.close(), d("Ventanas: Cerrar"))
hl.bind(mainMod .. " + SHIFT + Q", hl.dsp.window.kill(), d("Ventanas: Matar (forzar cierre)"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager), d("Apps: Gestor de archivos"))
hl.bind(mainMod .. " + V", hl.dsp.window.float(), d("Ventanas: Alternar flotante"))
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen(), d("Ventanas: Pantalla completa"))
--hl.bind(mainMod .. " + Space", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + Space", hl.dsp.global("quickshell:launcher"), d("Apps: Lanzador (quickshell)"))

hl.bind(mainMod .. " + left", hl.dsp.focus({ direction = "left" }), d("Ventanas: Foco a la izquierda"))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }), d("Ventanas: Foco a la derecha"))
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }), d("Ventanas: Foco arriba"))
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }), d("Ventanas: Foco abajo"))

for i = 1, 10 do
	local key = i % 10 -- 10 maps to key 0
	hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }), d("Workspaces: Ir al workspace 1-10"))
	hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }), d("Workspaces: Mover ventana al workspace 1-10"))
end

hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }), d("Workspaces: Siguiente (rueda)"))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }), d("Workspaces: Anterior (rueda)"))

hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), d("Ventanas: Mover con el mouse (clic izq.)", { mouse = true }))
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), d("Ventanas: Redimensionar con el mouse (clic der.)", { mouse = true }))

hl.bind(
	"XF86AudioRaiseVolume",
	hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"),
	d("Audio: Subir volumen", { locked = true, repeating = true })
)
hl.bind(
	"XF86AudioLowerVolume",
	hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),
	d("Audio: Bajar volumen", { locked = true, repeating = true })
)
hl.bind(
	"XF86AudioMute",
	hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),
	d("Audio: Silenciar", { locked = true, repeating = true })
)
hl.bind(
	"XF86AudioMicMute",
	hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
	d("Audio: Silenciar micrófono", { locked = true, repeating = true })
)

hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), d("Audio: Siguiente canción", { locked = true }))
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), d("Audio: Play/pausa", { locked = true }))
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), d("Audio: Play/pausa", { locked = true }))
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), d("Audio: Canción anterior", { locked = true }))

hl.bind("Print", hl.dsp.exec_cmd("hyprshot -m output -o ~/Pictures/Screenshots/"), d("Capturas: Pantalla completa"))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("hyprshot -m region -o ~/Pictures/Screenshots/"), d("Capturas: Región"))

hl.bind("SUPER + W", hl.dsp.exec_cmd("qs -p .config/quickshell/super/ ipc call wallpaperPicker toggle"), d("Sistema: Elegir wallpaper"))
hl.bind("SUPER + SHIFT + T", hl.dsp.exec_cmd("qs -p .config/quickshell/super/ ipc call themes toggle"), d("Sistema: Elegir theme"))
hl.bind("SUPER + G", hl.dsp.exec_cmd("~/.local/bin/scripts/game-mode toggle"), d("Sistema: Modo juego"))
hl.bind("SUPER + L", hl.dsp.exec_cmd("~/.local/share/quickshell-lockscreen/lock.sh"), d("Sistema: Bloquear pantalla"))

hl.bind(
	"SUPER + H",
	hl.dsp.exec_cmd("kitty --title 'Keybinds Help' --hold ~/.local/bin/scripts/keybinds-help"),
	d("Sistema: Esta ayuda")
)
