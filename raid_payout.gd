class_name RaidPayout
extends RefCounted
# КІНЕЦЬ РЕЙДУ. Петля «зайшов → набрав → вийшов живим».
#
# Що додає:
#   • страховка рейду: 300 срібних, повертає 2 найдорожчі предмети навіть після смерті;
#   • звіт про рейд у профілі (Account.progress["last_raid"]) — що виніс, що втратив;
#   • одне місце, де вирішується доля сумки, замість тихого зникнення луту.
#
# Підключення — один рядок у game.gd, у _on_exit() перед queue_free():
#     RaidPayout.finish(bag, _evacuating)
#
# Увага: після евакуації _evacuate() уже сам складає сумку в інвентар і очищає її,
# тому finish() нічого не додає вдруге — він лише пише звіт.

const ECO := preload("res://scripts/economy.gd")

const INSURANCE_PRICE := 300
const INSURANCE_SLOTS := 2
const REPORT_KEY := "last_raid"
const INSURED_KEY := "insured"

static func insured() -> bool:
	return bool(Account.progress.get(INSURED_KEY, false))

static func insure() -> String:
	if insured():
		return "Рейд уже застрахований"
	if not ECO.pay(INSURANCE_PRICE, "silver"):
		return "Треба %d срібних" % INSURANCE_PRICE
	Account.progress[INSURED_KEY] = true
	Account._mark()
	return "Рейд застраховано: до %d предметів повернуться, навіть якщо загинеш" % INSURANCE_SLOTS

static func cancel_insurance() -> void:
	Account.progress[INSURED_KEY] = false
	Account._mark()

# Повертає { evacuated, saved: Array, lost: Array, silver, gold }
static func finish(bag: Array, evacuated: bool) -> Dictionary:
	var saved := []
	var lost := []
	if evacuated:
		saved = bag.duplicate()
	else:
		var slots := INSURANCE_SLOTS if insured() else 0
		var keep := _pick_indexes(bag, slots)
		for i in bag.size():
			if keep.has(i):
				saved.append(bag[i])
				Account.add_item(bag[i])
			else:
				lost.append(bag[i])

	var report := {
		"evacuated": evacuated,
		"saved": saved,
		"lost": lost,
		"silver": _value(saved, "silver"),
		"gold": _value(saved, "gold"),
	}

	Account.progress[INSURED_KEY] = false
	Account.progress[REPORT_KEY] = {
		"evacuated": evacuated,
		"saved": saved.size(),
		"lost": lost.size(),
		"silver": report["silver"],
		"gold": report["gold"],
	}
	Account.save_now()
	return report

# Індекси найдорожчих предметів сумки.
static func _pick_indexes(bag: Array, n: int) -> Array:
	if n <= 0 or bag.is_empty():
		return []
	var idx := []
	for i in bag.size():
		idx.append(i)
	idx.sort_custom(func(a, b): return int(bag[a].get("price", 0)) > int(bag[b].get("price", 0)))
	return idx.slice(0, mini(n, idx.size()))

static func _value(items: Array, cur: String) -> int:
	var total := 0
	for it in items:
		if str(it.get("cur", "silver")) == cur:
			total += int(it.get("price", 0))
	return total