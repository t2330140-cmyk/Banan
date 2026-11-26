extends Node
# Акаунт гравця: вхід/реєстрація на сервері та автозбереження прогресу.

signal changed
signal kicked(message: String)

# Адреса сервера гри. Після публікації сайту заміни на опубліковану адресу.
const SERVER_URL := "https://player-pulse-recovery-hub.lovable.app/api/public/game/"
const LOCAL_FILE := "user://account.cfg"
const AUTOSAVE_SEC := 20.0

var token := ""
var player_id := ""
var short_id := 0
var nickname := "Гравець"
var silver := 0
var gold := 0
var wallet_version := 0
var progress := { "total_kills": 0, "best_wave": 0, "games_played": 0 }
var _dirty := false
var _saving := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	_load_local()
	var t := Timer.new()
	t.wait_time = AUTOSAVE_SEC
	t.autostart = true
	t.timeout.connect(func(): if _dirty: save_now())
	add_child(t)

func is_logged_in() -> bool:
	return token != ""

# ---------- мережа ----------
func _call(action: String, body: Dictionary) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 15.0
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json"])
	if token != "":
		headers.append("Authorization: Bearer " + token)
	var err := http.request(SERVER_URL + action, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		http.queue_free()
		return { "ok": false, "error": "network", "message": "Немає з'єднання з сервером" }
	var res: Array = await http.request_completed
	http.queue_free()
	var parsed = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		return { "ok": false, "error": "network", "message": "Сервер недоступний" }
	if parsed.get("error", "") in ["banned", "unauthorized"]:
		_logout_local()
		kicked.emit(str(parsed.get("message", "")))
	return parsed

func _apply_profile(r: Dictionary) -> void:
	if r.has("token"):
		token = str(r["token"])
	var p: Dictionary = r.get("profile", {})
	if p.is_empty():
		return
	player_id = str(p.get("player_id", ""))
	short_id = int(p.get("short_id", 0))
	nickname = str(p.get("nickname", nickname))
	silver = int(p.get("silver", 0))
	gold = int(p.get("gold", 0))
	wallet_version = int(p.get("wallet_version", 0))
	var pr = p.get("progress", {})
	if typeof(pr) == TYPE_DICTIONARY:
		for k in pr.keys():
			progress[k] = pr[k]
	_save_local()
	changed.emit()

func register(nick: String, password: String) -> Dictionary:
	var r := await _call("register", { "nickname": nick, "password": password })
	if r.get("ok", false):
		_apply_profile(r)
	return r

func login(nick: String, password: String) -> Dictionary:
	var r := await _call("login", { "nickname": nick, "password": password })
	if r.get("ok", false):
		_apply_profile(r)
	return r

func recover(code: String, new_password: String) -> Dictionary:
	var r := await _call("recover", { "code": code, "new_password": new_password })
	if r.get("ok", false):
		_apply_profile(r)
	return r

func refresh() -> Dictionary:
	if token == "":
		return { "ok": false }
	var r := await _call("load", {})
	if r.get("ok", false):
		_apply_profile(r)
	return r

func save_now() -> void:
	if token == "" or _saving:
		return
	_saving = true
	_dirty = false
	var r := await _call("save", { "silver": silver, "gold": gold, "wallet_version": wallet_version, "progress": progress })
	_saving = false
	if r.get("ok", false):
		_apply_profile(r)
	elif r.get("error", "") == "network":
		_dirty = true

func logout() -> void:
	if token != "":
		await save_now()
		await _call("logout", {})
	_logout_local()

func _logout_local() -> void:
	token = ""
	_save_local()
	changed.emit()

# ---------- зміни прогресу (зберігаються автоматично) ----------
func add_silver(v: int) -> void:
	silver = max(0, silver + v); _mark()

func add_gold(v: int) -> void:
	gold = max(0, gold + v); _mark()

func add_kills(v: int) -> void:
	progress["total_kills"] = int(progress.get("total_kills", 0)) + v; _mark()

func reach_wave(w: int) -> void:
	if w > int(progress.get("best_wave", 0)):
		progress["best_wave"] = w; _mark()

func game_started() -> void:
	progress["games_played"] = int(progress.get("games_played", 0)) + 1; _mark()

# ---------- інвентар (лежить у progress, тож зберігається разом з акаунтом) ----------
func inventory() -> Array:
	var inv = progress.get("inventory", [])
	if typeof(inv) != TYPE_ARRAY:
		inv = []
	progress["inventory"] = inv
	return inv

func add_item(item: Dictionary) -> void:
	inventory().append({ "name": str(item.get("name", "?")), "price": int(item.get("price", 0)), "cur": str(item.get("cur", "silver")) })
	_mark()

func _pay(item: Dictionary) -> void:
	if str(item.get("cur", "silver")) == "gold":
		gold += int(item.get("price", 0))
	else:
		silver += int(item.get("price", 0))

func sell_item(index: int) -> void:
	var inv := inventory()
	if index < 0 or index >= inv.size():
		return
	_pay(inv[index])
	inv.remove_at(index)
	_mark()

func sell_all() -> Dictionary:
	var inv := inventory()
	var got := { "silver": 0, "gold": 0 }
	for it in inv:
		got[str(it.get("cur", "silver"))] = int(got.get(str(it.get("cur", "silver")), 0)) + int(it.get("price", 0))
		_pay(it)
	inv.clear()
	_mark()
	return got

func _mark() -> void:
	_dirty = true
	_save_local()
	changed.emit()

# ---------- локальна копія ----------
func _save_local() -> void:
	var c := ConfigFile.new()
	c.set_value("a", "token", token)
	c.set_value("a", "nickname", nickname)
	c.set_value("a", "silver", silver)
	c.set_value("a", "gold", gold)
	c.set_value("a", "wallet_version", wallet_version)
	c.set_value("a", "progress", progress)
	c.save(LOCAL_FILE)

func _load_local() -> void:
	var c := ConfigFile.new()
	if c.load(LOCAL_FILE) != OK:
		return
	token = c.get_value("a", "token", "")
	nickname = c.get_value("a", "nickname", nickname)
	silver = c.get_value("a", "silver", 0)
	gold = c.get_value("a", "gold", 0)
	wallet_version = c.get_value("a", "wallet_version", 0)
	progress = c.get_value("a", "progress", progress)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _dirty:
			await save_now()
		get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _dirty:
			save_now()
