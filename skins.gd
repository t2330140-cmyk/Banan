extends RefCounted
# Скіни персонажа. Ключ — точна назва скіна з economy.gd ("" — стандартний боєць).
# shirt / pants / vest / helmet / boots / pack — кольори одягу; gloves — колір рук;
# visor — колір окулярів (glow > 0 — світяться); mask — протигаз на обличчі; glow_suit — одяг світиться.

const CHAR_SKINS := {
	"": { "shirt": Color(0.22, 0.26, 0.2), "pants": Color(0.24, 0.27, 0.21), "vest": Color(0.19, 0.21, 0.17), "helmet": Color(0.3, 0.34, 0.25), "boots": Color(0.12, 0.1, 0.08), "pack": Color(0.16, 0.18, 0.14), "gloves": Color(0.86, 0.68, 0.54), "visor": Color(0.05, 0.05, 0.05), "glow": 0.0, "mask": false, "glow_suit": 0.0 },
	"Скін персонажа «Ліквідатор»": { "shirt": Color(0.9, 0.72, 0.1), "pants": Color(0.85, 0.66, 0.08), "vest": Color(0.25, 0.25, 0.22), "helmet": Color(0.92, 0.75, 0.12), "boots": Color(0.08, 0.08, 0.08), "pack": Color(0.3, 0.3, 0.26), "gloves": Color(0.1, 0.1, 0.1), "visor": Color(0.3, 0.9, 1.0), "glow": 0.8, "mask": true, "glow_suit": 0.0 },
	"Скін персонажа «Сталкер»": { "shirt": Color(0.2, 0.28, 0.16), "pants": Color(0.18, 0.2, 0.14), "vest": Color(0.32, 0.26, 0.16), "helmet": Color(0.16, 0.22, 0.12), "boots": Color(0.1, 0.08, 0.06), "pack": Color(0.36, 0.3, 0.2), "gloves": Color(0.15, 0.12, 0.09), "visor": Color(0.9, 0.55, 0.1), "glow": 0.6, "mask": true, "glow_suit": 0.0 },
	"Скін персонажа «Арктичний спецназ»": { "shirt": Color(0.88, 0.9, 0.92), "pants": Color(0.8, 0.83, 0.86), "vest": Color(0.62, 0.66, 0.7), "helmet": Color(0.93, 0.95, 0.97), "boots": Color(0.3, 0.32, 0.35), "pack": Color(0.7, 0.73, 0.76), "gloves": Color(0.35, 0.37, 0.4), "visor": Color(0.4, 0.75, 1.0), "glow": 0.5, "mask": false, "glow_suit": 0.0 },
	"Скін персонажа «Мисливець на зомбі»": { "shirt": Color(0.08, 0.08, 0.08), "pants": Color(0.12, 0.1, 0.1), "vest": Color(0.55, 0.06, 0.05), "helmet": Color(0.1, 0.1, 0.1), "boots": Color(0.05, 0.05, 0.05), "pack": Color(0.4, 0.05, 0.04), "gloves": Color(0.06, 0.06, 0.06), "visor": Color(1.0, 0.15, 0.1), "glow": 1.4, "mask": false, "glow_suit": 0.0 },
	"Скін персонажа «Привид»": { "shirt": Color(0.03, 0.03, 0.04), "pants": Color(0.03, 0.03, 0.04), "vest": Color(0.06, 0.06, 0.08), "helmet": Color(0.02, 0.02, 0.03), "boots": Color(0.02, 0.02, 0.02), "pack": Color(0.05, 0.05, 0.07), "gloves": Color(0.04, 0.04, 0.05), "visor": Color(0.2, 1.0, 0.85), "glow": 2.5, "mask": true, "glow_suit": 0.0 },
	"Скін персонажа «Токсичний мутант»": { "shirt": Color(0.25, 0.75, 0.15), "pants": Color(0.12, 0.3, 0.08), "vest": Color(0.08, 0.15, 0.05), "helmet": Color(0.2, 0.6, 0.1), "boots": Color(0.05, 0.1, 0.03), "pack": Color(0.3, 0.9, 0.2), "gloves": Color(0.3, 0.85, 0.2), "visor": Color(0.7, 1.0, 0.1), "glow": 2.0, "mask": true, "glow_suit": 0.5 },
	"Скін персонажа «Золотий генерал»": { "shirt": Color(0.12, 0.12, 0.14), "pants": Color(0.1, 0.1, 0.12), "vest": Color(0.95, 0.72, 0.22), "helmet": Color(1.0, 0.8, 0.3), "boots": Color(0.95, 0.7, 0.2), "pack": Color(0.9, 0.68, 0.2), "gloves": Color(0.95, 0.75, 0.25), "visor": Color(1.0, 0.85, 0.3), "glow": 1.2, "mask": false, "glow_suit": 0.15 },
}

static func is_char_skin(skin_name: String) -> bool:
	return skin_name != "" and CHAR_SKINS.has(skin_name)

static func get_look(skin_name: String) -> Dictionary:
	return CHAR_SKINS.get(skin_name, CHAR_SKINS[""])

static func mat(c: Color, rough := 0.85, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m
