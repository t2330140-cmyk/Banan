class_name Cases
extends RefCounted
# КЕЙСИ. Чесна математика поверх economy.gd.
#
# Що додає:
#   • гарант (pity): після PITY відкриттів без легендарки наступне — гарантовано легендарка;
#   • шанси й «скільки треба відкриттів до 50/50» — можна показати гравцю в меню;
#   • відкриття по 5 однією кнопкою;
#   • дублікат скіна не зникає — economy.gd уже компенсує його сріблом.
#
# Реєструється сам через class_name — автозавантаження не потрібне.
# Замінити виклик ECO.roll_case() у меню на Cases.open() — і все.

const ECO := preload("res://scripts/economy.gd")

const PITY := 40          # стільки відкриттів без легендарки → наступне гарантоване
const LEGEND := "legend"
const PITY_KEY := "case_pity"

static func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return rng

static func has_case(case_name: String) -> bool:
	return ECO.CASES.has(case_name)

static func total_weight(case_name: String) -> int:
	if not has_case(case_name):
		return 0
	var total := 0
	for d in ECO.CASES[case_name]["drops"]:
		total += int(d["weight"])
	return total

static func chance(case_name: String, drop: Dictionary) -> float:
	var total := total_weight(case_name)
	if total <= 0:
		return 0.0
	return float(drop["weight"]) / float(total)

static func chance_text(case_name: String, drop: Dictionary) -> String:
	return "%.1f%%" % (chance(case_name, drop) * 100.0)

# Сумарний шанс усіх предметів потрібної рідкості за одне відкриття.
static func rarity_chance(case_name: String, rarity: String) -> float:
	var p := 0.0
	for d in ECO.CASES[case_name]["drops"]:
		if str(d["rarity"]) == rarity:
			p += chance(case_name, d)
	return p

# Скільки відкриттів треба, щоб хоч раз випала ця рідкість з імовірністю 50%.
static func opens_for_half(case_name: String, rarity: String) -> int:
	var p := rarity_chance(case_name, rarity)
	if p <= 0.0:
		return 0
	return int(ceil(log(0.5) / log(1.0 - minf(p, 0.99))))

# Список для екрана кейса: від найрідкіснішого до найчастішого.
static func odds_lines(case_name: String) -> Array:
	var lines := []
	if not has_case(case_name):
		return lines
	for d in ECO.CASES[case_name]["drops"]:
		lines.append({
			"name": str(d["name"]),
			"rarity": str(d["rarity"]),
			"chance": chance(case_name, d),
		})
	lines.sort_custom(func(a, b): return float(a["chance"]) > float(b["chance"]))
	return lines

static func pity(case_name: String) -> int:
	var all = Account.progress.get(PITY_KEY, {})
	if typeof(all) != TYPE_DICTIONARY:
		return 0
	return int(all.get(case_name, 0))

static func pity_left(case_name: String) -> int:
	return maxi(0, PITY - pity(case_name))

static func _set_pity(case_name: String, value: int) -> void:
	var all = Account.progress.get(PITY_KEY, {})
	if typeof(all) != TYPE_DICTIONARY:
		all = {}
	all[case_name] = maxi(0, value)
	Account.progress[PITY_KEY] = all
	Account._mark()

static func _legend_drops(case_name: String) -> Array:
	var pool := []
	for d in ECO.CASES[case_name]["drops"]:
		if str(d["rarity"]) == LEGEND:
			pool.append(d)
	return pool

# Повертає { ok, error?, drop?, duplicate?, guaranteed? }
static func open(case_name: String) -> Dictionary:
	if not has_case(case_name):
		return { "ok": false, "error": "Невідомий кейс" }
	var err: String = ECO.pay_for_case(case_name)
	if err != "":
		return { "ok": false, "error": err }

	var rng := _rng()
	var guaranteed := pity(case_name) >= PITY
	var drop: Dictionary
	if guaranteed:
		var pool := _legend_drops(case_name)
		drop = pool[rng.randi_range(0, pool.size() - 1)] if not pool.is_empty() else ECO.roll_case(case_name, rng)
	else:
		drop = ECO.roll_case(case_name, rng)

	var duplicate := str(drop["type"]) == "skin" and ECO.skins().has(str(drop["name"]))
	ECO.grant(drop)

	var next_pity := 0 if str(drop["rarity"]) == LEGEND else pity(case_name) + 1
	_set_pity(case_name, next_pity)

	return { "ok": true, "drop": drop, "duplicate": duplicate, "guaranteed": guaranteed }

# Відкрити n підряд. Зупиняється, коли скінчилися гроші чи ключі.
static func open_batch(case_name: String, n: int) -> Array:
	var out := []
	for i in n:
		var r := open(case_name)
		out.append(r)
		if not bool(r.get("ok", false)):
			break
	return out