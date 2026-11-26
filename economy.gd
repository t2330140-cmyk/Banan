extends RefCounted
# Економіка поза рейдом: ринок, кейси та крафт.
# Усе куплене зберігається в Account.progress, тож синхронізується з акаунтом.
#   progress["gear"]  — спорядження { назва: кількість }
#   progress["skins"] — список відкритих скінів
# Ціни та шанси змінюй тут.

const RARITY_COLORS := {
	"common": Color("98a5a0"),
	"rare": Color("4b8bff"),
	"epic": Color("b45cff"),
	"legend": Color("ffb433"),
}
const RARITY_NAMES := { "common": "Звичайне", "rare": "Рідкісне", "epic": "Епічне", "legend": "Легендарне" }

# ---------- РИНОК ----------
const MARKET := [
	{ "name": "Бронежилет I", "price": 120, "cur": "silver", "desc": "-15% шкоди в наступному рейді" },
	{ "name": "Бронежилет II", "price": 280, "cur": "silver", "desc": "-25% шкоди. Золота середина між I і III" },
	{ "name": "Бронежилет III", "price": 450, "cur": "silver", "desc": "-35% шкоди. Потрібен для червоної зони" },
	{ "name": "Бронежилет «Титан»", "price": 950, "cur": "silver", "desc": "-45% шкоди. Єдиний, що тримає чорний маєток" },
	{ "name": "Аптечка IFAK", "price": 80, "cur": "silver", "desc": "Відновлює 60 HP" },
	{ "name": "Військовий шолом", "price": 220, "cur": "silver", "desc": "Ще -10% шкоди. Вдягається разом із бронежилетом" },
	{ "name": "Консерва", "price": 30, "cur": "silver", "desc": "+45 ситості. Голодний — втрачаєш HP" },
	{ "name": "Тушонка", "price": 55, "cur": "silver", "desc": "+75 ситості. Найситніше з дешевих" },
	{ "name": "Сухпайок", "price": 110, "cur": "silver", "desc": "+100 ситості. Один на весь рейд" },
	{ "name": "Пляшка води", "price": 25, "cur": "silver", "desc": "+50 води. Спрага вбиває швидше за голод" },
	{ "name": "Мінеральна вода", "price": 45, "cur": "silver", "desc": "+70 води. Береш у червоний бункер" },
	{ "name": "Енергетик", "price": 70, "cur": "silver", "desc": "Адреналін на 15 с (швидкий біг) + трохи води" },
	{ "name": "Перепустка в жовту зону", "price": 150, "cur": "silver", "desc": "Відчиняє ворота СКЛАДУ в жовтій зоні (1 раз)" },
	{ "name": "Перепустка в червону зону", "price": 350, "cur": "silver", "desc": "Відчиняє ворота БУНКЕРА в червоній зоні (1 раз)" },
	{ "name": "Перепустка в чорну зону", "price": 600, "cur": "silver", "desc": "Відчиняє ворота ЧОРНОГО МАЄТКУ (1 раз)" },
	{ "name": "Ключ від кейса", "price": 15, "cur": "gold", "desc": "Відкриває будь-який кейс" },
	{ "name": "Позашляховик", "price": 1500, "cur": "silver", "desc": "Своє авто на старті рейду. Загинув — втратив" },
	{ "name": "Мотоцикл", "price": 40, "cur": "gold", "desc": "Швидкий, але без захисту" },
	{ "name": "Каністра пального", "price": 60, "cur": "silver", "desc": "Без пального авто не поїде" },
]

# ---------- ЗБРОЯ ТА ПАТРОНИ ----------
# kind — тип зброї в player.gd. ammo — назва патронів, які вона використовує.
# Купив зброю — вона одразу вдягнена і йде з тобою в рейд. Загинув — втратив зброю і патрони, які взяв.
const WEAPON_SHOP := [
	{ "name": "АК-47", "kind": "rifle", "price": 600, "cur": "silver", "ammo": "Патрони 7.62×39 мм", "desc": "Автомат. Магазин 30, автоматичний вогонь" },
	{ "name": "Дробовик", "kind": "shotgun", "price": 450, "cur": "silver", "ammo": "Набої 12 калібру", "desc": "Потужний зблизька. Магазин 6" },
	{ "name": "Снайперка", "kind": "sniper", "price": 1200, "cur": "silver", "ammo": "Патрони 7.62×54R", "desc": "Оптика, пробиває 3 цілі. Магазин 5" },
	{ "name": "Ракетниця", "kind": "rpg", "price": 35, "cur": "gold", "ammo": "Ракета ПГ-7В", "desc": "Вибух по площі. 1 ракета в трубі" },
]
# pack — скільки штук дає одна покупка
const AMMO_SHOP := [
	{ "name": "Патрони 7.62×39 мм", "for": "АК-47", "pack": 30, "price": 40, "cur": "silver" },
	{ "name": "Набої 12 калібру", "for": "Дробовик", "pack": 12, "price": 45, "cur": "silver" },
	{ "name": "Патрони 7.62×54R", "for": "Снайперка", "pack": 10, "price": 70, "cur": "silver" },
	{ "name": "Ракета ПГ-7В", "for": "Ракетниця", "pack": 1, "price": 90, "cur": "silver" },
]

static func weapon_by_kind(kind: String) -> Dictionary:
	for w in WEAPON_SHOP:
		if str(w["kind"]) == kind:
			return w
	return {}

static func owns_weapon(kind: String) -> bool:
	var w := weapon_by_kind(kind)
	return not w.is_empty() and gear_count(str(w["name"])) > 0

# Чи можна йти в рейд: потрібна хоч одна куплена зброя І патрони до неї.
static func ready_for_raid() -> bool:
	for w in WEAPON_SHOP:
		if gear_count(str(w["name"])) > 0 and gear_count(str(w["ammo"])) > 0:
			return true
	return false

static func raid_need_text() -> String:
	for w in WEAPON_SHOP:
		if gear_count(str(w["name"])) > 0:
			return "Без патронів у рейд не пустять! Купи: " + str(w["ammo"])
	return "Без зброї у рейд не пустять! Купи зброю і патрони до неї"

static func ammo_for(kind: String) -> String:
	return str(weapon_by_kind(kind).get("ammo", ""))

static func buy_weapon(index: int) -> String:
	var w: Dictionary = WEAPON_SHOP[index]
	if gear_count(str(w["name"])) > 0:
		return "У тебе вже є " + str(w["name"])
	if not pay(int(w["price"]), str(w["cur"])):
		return "Не вистачає монет"
	add_gear(str(w["name"]))
	return "Куплено і вдягнено: %s. Не забудь патрони: %s" % [w["name"], w["ammo"]]

static func buy_ammo(index: int) -> String:
	var a: Dictionary = AMMO_SHOP[index]
	if not pay(int(a["price"]), str(a["cur"])):
		return "Не вистачає монет"
	add_gear(str(a["name"]), int(a["pack"]))
	return "Куплено: %s ×%d (у тебе: %d)" % [a["name"], int(a["pack"]), gear_count(str(a["name"]))]

# ---------- КЕЙСИ ----------
# weight — відносна вага випадіння. type: "skin" | "gear" | "silver" | "gold"
const CASES := {
	"Кейс виживальника": {
		"price": 250, "cur": "silver", "key": false,
		"drops": [
			{ "name": "50 срібних", "type": "silver", "amount": 50, "rarity": "common", "weight": 40 },
			{ "name": "Аптечка IFAK", "type": "gear", "rarity": "common", "weight": 25 },
			{ "name": "Перепустка в жовту зону", "type": "gear", "rarity": "common", "weight": 12 },
			{ "name": "Перепустка в червону зону", "type": "gear", "rarity": "rare", "weight": 6 },
			{ "name": "Каністра пального", "type": "gear", "rarity": "common", "weight": 15 },
			{ "name": "Енергетик", "type": "gear", "rarity": "common", "weight": 12 },
			{ "name": "Військовий шолом", "type": "gear", "rarity": "rare", "weight": 7 },
			{ "name": "Скін АК «Іржа»", "type": "skin", "rarity": "rare", "weight": 10 },
			{ "name": "Бронежилет III", "type": "gear", "rarity": "rare", "weight": 6 },
			{ "name": "Скін АК «Біохазард»", "type": "skin", "rarity": "epic", "weight": 3 },
			{ "name": "Позашляховик", "type": "gear", "rarity": "legend", "weight": 1 },
			{ "name": "Скін АК «Лісовий камуфляж»", "type": "skin", "rarity": "common", "weight": 14 },
			{ "name": "Скін АК «Арктика»", "type": "skin", "rarity": "rare", "weight": 7 },
			{ "name": "Скін персонажа «Сталкер»", "type": "skin", "rarity": "rare", "weight": 6 },
			{ "name": "Скін персонажа «Арктичний спецназ»", "type": "skin", "rarity": "epic", "weight": 3 },
			{ "name": "Тушонка", "type": "gear", "rarity": "common", "weight": 10 },
			{ "name": "Мінеральна вода", "type": "gear", "rarity": "common", "weight": 10 },
			{ "name": "Сухпайок", "type": "gear", "rarity": "rare", "weight": 4 },
			{ "name": "Бронежилет II", "type": "gear", "rarity": "rare", "weight": 5 },
		],
	},
	"Кривавий кейс": {
		"price": 0, "cur": "silver", "key": true,
		"drops": [
			{ "name": "300 срібних", "type": "silver", "amount": 300, "rarity": "common", "weight": 35 },
			{ "name": "Перепустка в чорну зону", "type": "gear", "rarity": "rare", "weight": 25 },
			{ "name": "Скін АК «Кривавий місяць»", "type": "skin", "rarity": "rare", "weight": 18 },
			{ "name": "Мотоцикл", "type": "gear", "rarity": "epic", "weight": 10 },
			{ "name": "Скін персонажа «Ліквідатор»", "type": "skin", "rarity": "epic", "weight": 8 },
			{ "name": "50 золотих", "type": "gold", "amount": 50, "rarity": "legend", "weight": 3 },
			{ "name": "Скін АК «Золотий череп»", "type": "skin", "rarity": "legend", "weight": 1 },
			{ "name": "Скін АК «Лава»", "type": "skin", "rarity": "epic", "weight": 6 },
			{ "name": "Скін персонажа «Мисливець на зомбі»", "type": "skin", "rarity": "epic", "weight": 6 },
			{ "name": "Бронежилет «Титан»", "type": "gear", "rarity": "epic", "weight": 5 },
		],
	},
	"Кейс «Апокаліпсис»": {
		"price": 30, "cur": "gold", "key": false,
		"drops": [
			{ "name": "200 срібних", "type": "silver", "amount": 200, "rarity": "common", "weight": 30 },
			{ "name": "Скін АК «Неон»", "type": "skin", "rarity": "rare", "weight": 16 },
			{ "name": "Скін АК «Токсин»", "type": "skin", "rarity": "rare", "weight": 16 },
			{ "name": "Скін персонажа «Токсичний мутант»", "type": "skin", "rarity": "epic", "weight": 9 },
			{ "name": "Скін персонажа «Привид»", "type": "skin", "rarity": "epic", "weight": 7 },
			{ "name": "Скін АК «Дракон»", "type": "skin", "rarity": "legend", "weight": 2 },
			{ "name": "Скін персонажа «Золотий генерал»", "type": "skin", "rarity": "legend", "weight": 1 },
			{ "name": "100 золотих", "type": "gold", "amount": 100, "rarity": "legend", "weight": 1 },
		],
	},
}

# ---------- КРАФТ ----------
# Інгредієнти — предмети з ящиків (див. loot.gd), які ти виніс через евакуацію.
const RECIPES := [
	{ "name": "Аптечка IFAK", "needs": { "Бинт": 2, "Фляга": 1 }, "silver": 0 },
	{ "name": "Бронежилет III", "needs": { "Армійський бронежилет": 1, "Мультитул": 1 }, "silver": 100 },
	{ "name": "Каністра пального", "needs": { "Порожня бляшанка": 3, "Шматок мотузки": 1 }, "silver": 0 },
	{ "name": "Пляшка води", "needs": { "Фляга": 1 }, "silver": 5 },
	{ "name": "Військовий шолом", "needs": { "Мультитул": 1, "Шматок мотузки": 2 }, "silver": 80 },
	{ "name": "Перепустка в чорну зону", "needs": { "Сейфовий ключ": 1, "Рація": 1 }, "silver": 0 },
	{ "name": "Перепустка в жовту зону", "needs": { "Стара газета": 2, "Ґудзик": 1 }, "silver": 20 },
	{ "name": "Перепустка в червону зону", "needs": { "Рація": 1, "Компас": 1 }, "silver": 60 },
	{ "name": "Позашляховик", "needs": { "Мультитул": 2, "Ноутбук": 1, "Стара батарейка": 3 }, "silver": 400 },
	{ "name": "Тушонка", "needs": { "Порожня бляшанка": 1, "Консерва": 1 }, "silver": 10 },
	{ "name": "Сухпайок", "needs": { "Консерва": 2, "Фляга": 1, "Шматок мотузки": 1 }, "silver": 40 },
	{ "name": "Бронежилет II", "needs": { "Армійський бронежилет": 1, "Шматок мотузки": 2 }, "silver": 70 },
]

# ---------- доступ до даних акаунта ----------
static func gear() -> Dictionary:
	var g = Account.progress.get("gear", {})
	if typeof(g) != TYPE_DICTIONARY:
		g = {}
	Account.progress["gear"] = g
	return g

static func skins() -> Array:
	var s = Account.progress.get("skins", [])
	if typeof(s) != TYPE_ARRAY:
		s = []
	Account.progress["skins"] = s
	return s

# Скін, вдягнутий на автомат (АК-47). "" — стандартний.
static func equipped_ak_skin() -> String:
	var e := str(Account.progress.get("ak_skin", ""))
	return e if skins().has(e) else ""

static func equip_ak_skin(skin_name: String) -> void:
	if skin_name != "" and not skins().has(skin_name):
		return
	Account.progress["ak_skin"] = skin_name
	Account._mark()

# Скін персонажа. "" — стандартний боєць.
static func equipped_char_skin() -> String:
	var e := str(Account.progress.get("char_skin", ""))
	return e if skins().has(e) else ""

static func equip_char_skin(skin_name: String) -> void:
	if skin_name != "" and not skins().has(skin_name):
		return
	Account.progress["char_skin"] = skin_name
	Account._mark()

static func gear_count(item_name: String) -> int:
	return int(gear().get(item_name, 0))

static func add_gear(item_name: String, n := 1) -> void:
	var g := gear()
	g[item_name] = max(0, int(g.get(item_name, 0)) + n)
	if int(g[item_name]) == 0:
		g.erase(item_name)
	Account._mark()

static func can_pay(price: int, cur: String) -> bool:
	return (Account.gold if cur == "gold" else Account.silver) >= price

static func pay(price: int, cur: String) -> bool:
	if not can_pay(price, cur):
		return false
	if cur == "gold":
		Account.add_gold(-price)
	else:
		Account.add_silver(-price)
	return true

static func price_text(price: int, cur: String) -> String:
	return str(price) + (" зол." if cur == "gold" else " ср.")

# ---------- ринок ----------
static func buy(index: int) -> String:
	var it: Dictionary = MARKET[index]
	if not pay(int(it["price"]), str(it["cur"])):
		return "Не вистачає монет"
	add_gear(str(it["name"]))
	return "Куплено: " + str(it["name"])

# ---------- кейси ----------
static func roll_case(case_name: String, rng: RandomNumberGenerator) -> Dictionary:
	var drops: Array = CASES[case_name]["drops"]
	var total := 0
	for d in drops:
		total += int(d["weight"])
	var r := rng.randi_range(1, total)
	for d in drops:
		r -= int(d["weight"])
		if r <= 0:
			return d
	return drops[0]

static func chance_text(case_name: String, drop: Dictionary) -> String:
	var total := 0
	for d in CASES[case_name]["drops"]:
		total += int(d["weight"])
	return "%.1f%%" % (100.0 * float(drop["weight"]) / float(total))

# Списує ціну/ключ. Повертає "" якщо можна відкривати, інакше текст помилки.
static func pay_for_case(case_name: String) -> String:
	var c: Dictionary = CASES[case_name]
	if bool(c["key"]):
		if gear_count("Ключ від кейса") <= 0:
			return "Потрібен ключ від кейса (є на ринку)"
		add_gear("Ключ від кейса", -1)
		return ""
	if not pay(int(c["price"]), str(c["cur"])):
		return "Не вистачає монет"
	return ""

static func grant(drop: Dictionary) -> void:
	match str(drop["type"]):
		"silver":
			Account.add_silver(int(drop["amount"]))
		"gold":
			Account.add_gold(int(drop["amount"]))
		"skin":
			if not skins().has(drop["name"]):
				skins().append(drop["name"])
				Account._mark()
			else:
				Account.add_silver(100) # дублікат скіна → компенсація
		_:
			add_gear(str(drop["name"]))

# ---------- крафт ----------
static func _inv_count(item_name: String) -> int:
	var n := 0
	for it in Account.inventory():
		if str(it.get("name", "")) == item_name:
			n += 1
	return n

static func missing_text(recipe: Dictionary) -> String:
	var parts := []
	for k in recipe["needs"].keys():
		parts.append("%s %d/%d" % [k, _inv_count(k), int(recipe["needs"][k])])
	if int(recipe["silver"]) > 0:
		parts.append("%d ср." % int(recipe["silver"]))
	return ", ".join(parts)

static func can_craft(recipe: Dictionary) -> bool:
	for k in recipe["needs"].keys():
		if _inv_count(k) < int(recipe["needs"][k]):
			return false
	return Account.silver >= int(recipe["silver"])

static func craft(recipe: Dictionary) -> String:
	if not can_craft(recipe):
		return "Не вистачає матеріалів"
	var inv := Account.inventory()
	for k in recipe["needs"].keys():
		var left := int(recipe["needs"][k])
		for i in range(inv.size() - 1, -1, -1):
			if left > 0 and str(inv[i].get("name", "")) == k:
				inv.remove_at(i)
				left -= 1
	Account.add_silver(-int(recipe["silver"]))
	add_gear(str(recipe["name"]))
	return "Скрафтовано: " + str(recipe["name"])


# ---------- СПОРЯДЖЕННЯ (що береш у рейд) ----------
#   progress["equip"] = { "armor": "Бронежилет I" або "", "medkits": скільки аптечок взяв }
const ARMOR := { "Бронежилет I": 0.15, "Бронежилет II": 0.25, "Бронежилет III": 0.35, "Бронежилет «Титан»": 0.45 }
const MEDKIT := "Аптечка IFAK"
const MEDKIT_HEAL := 60.0
const MAX_MEDKITS := 3

static func equip() -> Dictionary:
	var e = Account.progress.get("equip", {})
	if typeof(e) != TYPE_DICTIONARY:
		e = {}
	Account.progress["equip"] = e
	# якщо предмет продали/витратили — знімаємо
	var a := str(e.get("armor", ""))
	if a != "" and gear_count(a) <= 0:
		e["armor"] = ""
	e["medkits"] = clampi(int(e.get("medkits", 0)), 0, mini(MAX_MEDKITS, gear_count(MEDKIT)))
	return e

static func equipped_armor() -> String:
	return str(equip().get("armor", ""))

static func armor_reduction() -> float:
	return float(ARMOR.get(equipped_armor(), 0.0)) + (HELMET_CUT if helmet_on() else 0.0)

# ---------- шолом ----------
const HELMET := "Військовий шолом"
const HELMET_CUT := 0.10

static func helmet_on() -> bool:
	var e = Account.progress.get("equip", {})
	return typeof(e) == TYPE_DICTIONARY and bool(e.get("helmet", false)) and gear_count(HELMET) > 0

static func set_helmet(on: bool) -> void:
	equip()["helmet"] = on and gear_count(HELMET) > 0
	Account._mark()

# ---------- припаси (їжа/вода/енергетик), до 3 кожного ----------
const SUPPLIES := {
	"Консерва": { "food": 45.0, "water": 0.0, "speed": false },
	"Тушонка": { "food": 75.0, "water": 0.0, "speed": false },
	"Сухпайок": { "food": 100.0, "water": 0.0, "speed": false },
	"Пляшка води": { "food": 0.0, "water": 50.0, "speed": false },
	"Мінеральна вода": { "food": 0.0, "water": 70.0, "speed": false },
	"Енергетик": { "food": 0.0, "water": 20.0, "speed": true },
}
const MAX_SUPPLY := 3

static func supplies() -> Dictionary:
	var e := equip()
	var s = e.get("supplies", {})
	if typeof(s) != TYPE_DICTIONARY:
		s = {}
	for k in s.keys():
		s[k] = clampi(int(s[k]), 0, mini(MAX_SUPPLY, gear_count(k)))
	e["supplies"] = s
	return s

static func supply_count(item_name: String) -> int:
	return int(supplies().get(item_name, 0))

static func change_supply(item_name: String, delta: int) -> void:
	var s := supplies()
	s[item_name] = clampi(int(s.get(item_name, 0)) + delta, 0, mini(MAX_SUPPLY, gear_count(item_name)))
	Account._mark()

static func use_supply(item_name: String) -> bool:
	var s := supplies()
	if int(s.get(item_name, 0)) <= 0:
		return false
	s[item_name] = int(s[item_name]) - 1
	add_gear(item_name, -1)
	return true

# Скільки припасів узято в рейд. only_speed = true — ті, що дають ривок швидкості.
static func supply_total(only_speed := false) -> int:
	var n := 0
	for k in SUPPLIES.keys():
		if bool(SUPPLIES[k]["speed"]) == only_speed:
			n += supply_count(str(k))
	return n

# Найкращий припас, який у тебе є: prefer_water — спершу вода, інакше їжа.
static func best_supply(prefer_water: bool) -> String:
	var best := ""
	var best_value := 0.0
	for k in SUPPLIES.keys():
		var d: Dictionary = SUPPLIES[k]
		if bool(d["speed"]) or supply_count(str(k)) <= 0:
			continue
		var value := float(d["water"]) if prefer_water else float(d["food"])
		if value > best_value:
			best_value = value
			best = str(k)
	return best

static func equipped_medkits() -> int:
	return int(equip().get("medkits", 0))

static func set_armor(item_name: String) -> void:
	var e := equip()
	e["armor"] = item_name if (item_name == "" or gear_count(item_name) > 0) else ""
	Account._mark()

static func change_medkits(delta: int) -> void:
	var e := equip()
	e["medkits"] = clampi(int(e["medkits"]) + delta, 0, mini(MAX_MEDKITS, gear_count(MEDKIT)))
	Account._mark()

# Використати аптечку в рейді. true — якщо була.
static func use_medkit() -> bool:
	var e := equip()
	if int(e["medkits"]) <= 0:
		return false
	e["medkits"] = int(e["medkits"]) - 1
	add_gear(MEDKIT, -1)
	return true

# Загинув — втратив вдягнене спорядження.
static func lose_equipped() -> void:
	var e := equip()
	var a := str(e.get("armor", ""))
	if a != "":
		add_gear(a, -1)
	if int(e["medkits"]) > 0:
		add_gear(MEDKIT, -int(e["medkits"]))
	if helmet_on():
		add_gear(HELMET, -1)
	var sup := supplies()
	for k in sup.keys():
		if int(sup[k]) > 0:
			add_gear(k, -int(sup[k]))
	for w in WEAPON_SHOP:
		if gear_count(str(w["name"])) > 0:
			add_gear(str(w["name"]), -1)
	e["armor"] = ""
	e["medkits"] = 0
	e["helmet"] = false
	e["supplies"] = {}
	Account._mark()