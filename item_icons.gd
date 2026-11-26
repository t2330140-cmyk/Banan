class_name ItemIcons
extends RefCounted
# Картинки предметів: назва предмета -> файл у res://ui/items/
const DIR := "res://ui/items/"
const MAP := {
	"АК-47": "ak47",
	"Дробовик": "shotgun",
	"Ракетниця": "rpg",
	"Набої 12 калібру": "ammo_12g",
	"Ракета ПГ-7В": "rocket",
	"Снайперка": "sniper",
	"Патрони 7.62×39 мм": "ammo_762x39",
	"Патрони 7.62×54R": "ammo_762x54",
	"Іржавий цвях": "nail",
	"Ампула вакцини": "vaccine",
	"Аптечка IFAK": "ifak",
	"Аптечка армійська": "army_medkit",
	"Армійський бронежилет": "army_vest",
	"Бинт": "bandage",
	"Бронежилет I": "armor1",
	"Бронежилет II": "armor2",
	"Бронежилет III": "armor3",
	"Бронежилет «Титан»": "armor_titan",
	"Бінокль": "binoculars",
	"Військовий шолом": "helmet",
	"Годинник": "watch",
	"Діамант": "diamond",
	"Дірявий носок": "sock",
	"Енергетик": "energy",
	"Запальничка": "lighter",
	"Зламана ложка": "spoon",
	"Злиток золота": "gold_bar",
	"Золотий ланцюжок": "gold_chain",
	"Золотий череп": "gold_skull",
	"Каністра пального": "fuel",
	"Кишеньковий ніж": "knife",
	"Ключ від кейса": "case_key",
	"Компас": "compass",
	"Консерва": "canned",
	"Коштовне яйце": "egg",
	"Легендарний артефакт": "artifact",
	"Ліхтарик": "flashlight",
	"Мінеральна вода": "water_mineral",
	"Мотоцикл": "moto",
	"Мультитул": "multitool",
	"Ноутбук": "laptop",
	"Нічний ліхтар": "lantern",
	"Перепустка в жовту зону": "pass_yellow",
	"Перепустка в червону зону": "pass_red",
	"Перепустка в чорну зону": "pass_black",
	"Перстень з камінцем": "ring",
	"Пляшка води": "water",
	"Позашляховик": "suv",
	"Порожня бляшанка": "tin",
	"Пробка від пляшки": "cap",
	"Протигаз": "gasmask",
	"Прототип зброї": "prototype",
	"Рація": "radio",
	"Розбита лампочка": "bulb",
	"Сейфовий ключ": "safe_key",
	"Секретні документи": "docs",
	"Скін АК «Іржа»": "ak_rust",
	"Скін АК «Біохазард»": "ak_bio",
	"Скін АК «Золотий череп»": "ak_gold",
	"Скін АК «Кривавий місяць»": "ak_blood",
	"Скін персонажа «Ліквідатор»": "liquidator",
	"Скін АК «Неон»": "ak_neon",
	"Скін АК «Лісовий камуфляж»": "ak_camo",
	"Скін АК «Арктика»": "ak_arctic",
	"Скін АК «Лава»": "ak_lava",
	"Скін АК «Токсин»": "ak_toxin",
	"Скін АК «Дракон»": "ak_dragon",
	"Скін персонажа «Сталкер»": "char_stalker",
	"Скін персонажа «Арктичний спецназ»": "char_arctic",
	"Скін персонажа «Мисливець на зомбі»": "char_hunter",
	"Скін персонажа «Привид»": "char_ghost",
	"Скін персонажа «Токсичний мутант»": "char_toxic",
	"Скін персонажа «Золотий генерал»": "char_general",
	"Стара батарейка": "battery",
	"Стара газета": "newspaper",
	"Стара корона": "crown",
	"Сухпайок": "ration",
	"Тепловізор": "thermal",
	"Тушонка": "stew",
	"Фляга": "flask",
	"Шматок мотузки": "rope",
	"Ґудзик": "button",
}

static func path_for(item_name: String) -> String:
	var id := str(MAP.get(item_name, ""))
	if id == "":
		return ""
	return DIR + id + ".png"

# Квадратна іконка предмета з рамкою кольору рідкості. Якщо картинки немає — кольоровий квадрат.
static func make(item_name: String, size: float, frame := Color("4ce58a")) -> Control:
	var holder := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("0b0f12")
	box.set_corner_radius_all(12)
	box.border_color = frame
	box.set_border_width_all(2)
	box.shadow_color = Color(frame, 0.35)
	box.shadow_size = 6
	box.set_content_margin_all(4)
	holder.add_theme_stylebox_override("panel", box)
	holder.custom_minimum_size = Vector2(size, size)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := path_for(item_name)
	if p != "" and ResourceLoader.exists(p):
		var rect := TextureRect.new()
		rect.texture = load(p)
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(rect)
	return holder