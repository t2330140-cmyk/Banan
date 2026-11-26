extends Node
# ДОНАТ. Єдине місце, де живуть ціни на золото і вся логіка покупки.
#
# Встановлення:
#   1. Покласти файл у scripts/store.gd
#   2. Проєкт → Налаштування проєкту → Автозавантаження → додати
#      Store = *res://scripts/store.gd
#
# Підключити Google Play Billing пізніше = заповнити _buy_google_play().
# Решта гри не змінюється: меню викликає Store.buy("gold_550").
#
# provider = "test" дозволено лише в редакторі — покупка проходить безкоштовно,
# щоб можна було перевірити весь ланцюжок (кнопка → золото → збереження).

signal purchase_started(pack_id: String)
signal purchase_finished(pack_id: String, ok: bool, message: String)

const OFF := "off"
const GOOGLE := "google_play"
const TEST := "test"

# Ціни живуть тільки тут. Меню більше нічого не знає про гроші.
const PACKS := [
	{ "id": "gold_100", "gold": 100, "bonus": 0, "price": "39 ₴", "tag": "" },
	{ "id": "gold_550", "gold": 550, "bonus": 50, "price": "179 ₴", "tag": "+10%" },
	{ "id": "gold_1200", "gold": 1200, "bonus": 200, "price": "349 ₴", "tag": "+20%" },
	{ "id": "gold_2500", "gold": 2500, "bonus": 500, "price": "699 ₴", "tag": "+25%" },
]

const HISTORY_MAX := 20

var provider := OFF
var _pending := ""

func _ready() -> void:
	if OS.has_feature("editor"):
		provider = TEST

func get_pack(pack_id: String) -> Dictionary:
	for p in PACKS:
		if str(p["id"]) == pack_id:
			return p
	return {}

func can_buy() -> bool:
	return provider != OFF and _pending == ""

func buy(pack_id: String) -> void:
	if _pending != "":
		return
	var pack := get_pack(pack_id)
	if pack.is_empty():
		purchase_finished.emit(pack_id, false, "Невідомий набір")
		return
	if provider == OFF:
		purchase_finished.emit(pack_id, false, "Покупки ще не підключені")
		return
	_pending = pack_id
	purchase_started.emit(pack_id)
	if provider == GOOGLE:
		_buy_google_play(pack_id)
	else:
		_complete(pack_id, TEST)

# --- ТУТ ПІДКЛЮЧАЄТЬСЯ GOOGLE PLAY BILLING ---
func _buy_google_play(pack_id: String) -> void:
	# 1) Запустити оплату через плагін Billing з ідентифікатором товару = pack_id.
	# 2) Оплата пройшла  → _complete(pack_id, GOOGLE)
	# 3) Гравець скасував → _fail(pack_id, "Скасовано")
	_fail(pack_id, "Google Play Billing не підключено")

func _complete(pack_id: String, source: String) -> void:
	var pack := get_pack(pack_id)
	var gold := int(pack["gold"])
	Account.add_gold(gold)
	_log(pack_id, gold, source)
	_pending = ""
	purchase_finished.emit(pack_id, true, "+" + str(gold) + " золотих")

func _fail(pack_id: String, message: String) -> void:
	_pending = ""
	purchase_finished.emit(pack_id, false, message)

# Історія покупок у профілі — щоб було чим відповісти на «я заплатив, а золота немає».
func _log(pack_id: String, gold: int, source: String) -> void:
	var log_list = Account.progress.get("purchases", [])
	if typeof(log_list) != TYPE_ARRAY:
		log_list = []
	log_list.append({
		"id": pack_id,
		"gold": gold,
		"source": source,
		"date": Time.get_datetime_string_from_system(),
	})
	while log_list.size() > HISTORY_MAX:
		log_list.pop_front()
	Account.progress["purchases"] = log_list
	Account._mark()

func history() -> Array:
	var log_list = Account.progress.get("purchases", [])
	return log_list if typeof(log_list) == TYPE_ARRAY else []