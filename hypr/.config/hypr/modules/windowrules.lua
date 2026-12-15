hl.window_rule({
	name = "float-terminal",
	match = { class = "kitty" },
	float = true,
	size = { 800, 600 },
	center = true,
})

hl.window_rule({ match = { class = "Nsxiv" }, float = true, center = true })

-- Glass de quickshell: desenfoca lo que hay detrás de sus capas.
-- ignore_alpha deja fuera las zonas transparentes de las ventanas
-- (el área vacía del panel de 520px), así el blur sigue la forma.
hl.layer_rule({
	name = "quickshell-glass",
	match = { namespace = "^quickshell$" },
	blur = true,
	ignore_alpha = 0.3,
})
