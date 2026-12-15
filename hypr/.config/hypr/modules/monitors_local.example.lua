-- Ejemplo: dos monitores 1080p, HDMI a la izquierda y DP a la derecha.
-- Copialo a monitors_local.lua y ajustalo con lo que muestra `hyprctl monitors`.

hl.monitor({
	output = "DP-1",
	mode = "1920x1080@60",
	position = "1920x0",
	scale = 1,
})

hl.monitor({
	output = "HDMI-A-1",
	mode = "1920x1080@60",
	position = "0x0",
	scale = 1,
})
