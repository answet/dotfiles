-- Monitores.
-- Cada máquina puede tener su propia config en modules/monitors_local.lua
-- (ignorado por git; copiá monitors_local.example.lua como punto de partida).
-- Si no existe, se usa la resolución preferida de cada monitor, ubicados en automático.

local ok, err = pcall(require, "modules.monitors_local")

if not ok then
	if not tostring(err):find("monitors_local", 1, true) or not tostring(err):find("not found", 1, true) then
		-- el archivo existe pero tiene un error: que se vea
		error(err)
	end

	hl.monitor({
		output = "",
		mode = "preferred",
		position = "auto",
		scale = 1,
	})
end
