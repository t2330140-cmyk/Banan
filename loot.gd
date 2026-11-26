extends RefCounted

# Таблиці луту для ящиків. Ціни — у срібних монетах, рідкісні предмети — у золотих.
# tier: "forest" (ящик із лісового зомбі), "house" (скриня в будинку),
#       "yellow", "red", "black" (небезпечні зони на карті).

const JUNK := ["Іржавий цвях", "Порожня бляшанка", "Стара газета", "Зламана ложка", "Шматок мотузки",
	"Пробка від пляшки", "Розбита лампочка", "Дірявий носок", "Стара батарейка", "Ґудзик"]
const COMMON := ["Ліхтарик", "Бинт", "Консерва", "Кишеньковий ніж", "Запальничка", "Компас", "Фляга"]
const GOOD := ["Рація", "Аптечка армійська", "Бінокль", "Мультитул", "Годинник", "Нічний ліхтар", "Протигаз"]
const VALUABLE := ["Золотий ланцюжок", "Тепловізор", "Сейфовий ключ", "Ноутбук", "Армійський бронежилет", "Перстень з камінцем"]
const EPIC := ["Злиток золота", "Діамант", "Секретні документи", "Прототип зброї", "Стара корона"]
const LEGEND := ["Золотий череп", "Ампула вакцини", "Легендарний артефакт", "Коштовне яйце"]

# Колір ящика / зони
const COLORS := {
	"forest": Color("7a5a32"),
	"house": Color("8c6b3f"),
	"yellow": Color("ffd23a"),
	"red": Color("e8402f"),
	"black": Color("1c1c22"),
	"drop": Color("5a6b4a"),
}

const TIER_NAMES := {
	"forest": "Ящик зі здобиччю",
	"house": "Скриня",
	"yellow": "Жовтий ящик",
	"red": "Червоний ящик",
	"black": "Чорний ящик",
	"drop": "Викинуті речі",
}

# Скільки предметів лежить у ящику (мін, макс)
const COUNT := { "forest": [1, 2], "house": [1, 2], "yellow": [1, 3], "red": [2, 3], "black": [2, 4] }

# Шанс рідкісного предмета за 100 золотих
const RARE_CHANCE := { "forest": 0.003, "house": 0.002, "yellow": 0.006, "red": 0.012, "black": 0.03 }

static func _pick(rng: RandomNumberGenerator, list: Array) -> String:
	return str(list[rng.randi() % list.size()])

static func roll(tier: String, rng: RandomNumberGenerator) -> Dictionary:
	if rng.randf() < float(RARE_CHANCE.get(tier, 0.0)):
		return { "name": _pick(rng, LEGEND), "price": 100, "cur": "gold" }
	match tier:
		"house":
			# Більшість — непотріб за 5 срібних
			if rng.randf() < 0.8:
				return { "name": _pick(rng, JUNK), "price": 5, "cur": "silver" }
			return { "name": _pick(rng, COMMON), "price": rng.randi_range(8, 15), "cur": "silver" }
		"forest":
			if rng.randf() < 0.5:
				return { "name": _pick(rng, JUNK), "price": 5, "cur": "silver" }
			return { "name": _pick(rng, COMMON), "price": rng.randi_range(6, 12), "cur": "silver" }
		"yellow":
			return { "name": _pick(rng, COMMON + GOOD), "price": rng.randi_range(10, 20), "cur": "silver" }
		"red":
			return { "name": _pick(rng, GOOD + VALUABLE), "price": rng.randi_range(50, 100), "cur": "silver" }
		"black":
			return { "name": _pick(rng, VALUABLE + EPIC), "price": rng.randi_range(100, 500), "cur": "silver" }
	return { "name": _pick(rng, JUNK), "price": 5, "cur": "silver" }

static func price_text(item: Dictionary) -> String:
	return str(int(item.get("price", 0))) + (" золотих" if str(item.get("cur", "silver")) == "gold" else " срібних")

static func roll_many(tier: String, rng: RandomNumberGenerator) -> Array:
	var r: Array = COUNT.get(tier, [1, 1])
	var out := []
	for _i in rng.randi_range(int(r[0]), int(r[1])):
		out.append(roll(tier, rng))
	return out
