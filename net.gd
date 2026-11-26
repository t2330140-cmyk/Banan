extends Node

signal players_changed
signal game_started(seed_value: int, wave: int)
signal notice(text: String)
signal server_left
signal lobbies_changed
signal gear_required(text: String)

const ECO := preload("res://scripts/economy.gd")
# Хост натиснув «Почати», але хтось без зброї/патронів — стартуємо, щойно всі докуплять.
var pending_start := false

const PORT := 7777
const MAX_PLAYERS := 5
const DISCOVERY_PORT := 7778
const DISCOVERY_TAG := "mertva-zona-1"
const ANNOUNCE_INTERVAL := 1.0
const LOBBY_TIMEOUT_MSEC := 3500
const SEAT_COLORS := [
	Color("4ce58a"),
	Color("5a9bff"),
	Color("ffb433"),
	Color("e06ad6"),
	Color("8ff0e6"),
]

var players := {}
var is_host := false
var my_name := "Гравець"
var last_address := "127.0.0.1"
# Знайдені в мережі лобі: адреса -> { name, count, max, seen }
var lobbies := {}

var _announcer: PacketPeerUDP = null
var _listener: PacketPeerUDP = null
var _announce_timer := 0.0

func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_lost)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

func host_game(player_name: String) -> bool:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT, MAX_PLAYERS) != OK:
		notice.emit("Порт 7777 зайнятий — закрий іншу копію гри")
		return false
	multiplayer.multiplayer_peer = peer
	is_host = true
	my_name = player_name
	players = { 1: { "name": player_name, "seat": 1, "color": SEAT_COLORS[0], "ready": ECO.ready_for_raid() } }
	pending_start = false
	players_changed.emit()
	stop_search()
	_start_announce()
	return true

func join_game(address: String, player_name: String) -> void:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, PORT) != OK:
		notice.emit("Не вдалося підключитися до " + address)
		return
	multiplayer.multiplayer_peer = peer
	is_host = false
	my_name = player_name
	last_address = address

func leave() -> void:
	_stop_announce()
	multiplayer.multiplayer_peer = null
	players.clear()
	is_host = false
	pending_start = false

func start_game(seed_value: int, wave: int) -> void:
	if not multiplayer.is_server():
		return
	pending_start = false
	_stop_announce()
	_start_game.rpc(seed_value, wave)
	game_started.emit(seed_value, wave)

@rpc("authority", "call_remote", "reliable")
func _start_game(seed_value: int, wave: int) -> void:
	game_started.emit(seed_value, wave)

func _on_connected() -> void:
	_hello.rpc_id(1, my_name)
	_report_ready.rpc_id(1, ECO.ready_for_raid())

# ---------- Перевірка спорядження всіх гравців перед стартом ----------
func report_ready(value: bool) -> void:
	if multiplayer.multiplayer_peer == null or players.is_empty():
		return
	if multiplayer.is_server():
		_set_ready(1, value)
	else:
		_report_ready.rpc_id(1, value)

@rpc("any_peer", "call_remote", "reliable")
func _report_ready(value: bool) -> void:
	if multiplayer.is_server():
		_set_ready(multiplayer.get_remote_sender_id(), value)

func _set_ready(id: int, value: bool) -> void:
	if not players.has(id):
		return
	players[id]["ready"] = value
	_broadcast_players()
	# Автостарт вимкнено: хост сам натискає «ПОЧАТИ ГРУ», коли захоче.
	if pending_start and _not_ready_ids().is_empty():
		pending_start = false
		var msg := "Усі готові! Хост може натиснути «ПОЧАТИ ГРУ»"
		_notice_all.rpc(msg)
		notice.emit(msg)

func _not_ready_ids() -> Array:
	var out := []
	for id in players.keys():
		if not bool(players[id].get("ready", false)):
			out.append(id)
	return out

# Хост натискає «Почати гру»: якщо в когось немає зброї чи патронів — нікого не пускаємо,
# а тих, кому бракує, кидаємо в «Зброя та спорядження».
func try_start(seed_value: int, wave: int) -> void:
	if not multiplayer.is_server():
		return
	players[1]["ready"] = ECO.ready_for_raid()
	var missing := _not_ready_ids()
	if missing.is_empty():
		start_game(seed_value, wave)
		return
	pending_start = true
	var names := []
	for id in missing:
		names.append(str(players[id]["name"]))
	var text := "%d з напарників не має спорядження: %s. Чекаємо, поки докуплять зброю і патрони" % [missing.size(), ", ".join(names)]
	_broadcast_players()
	_notice_all.rpc(text)
	notice.emit(text)
	for id in missing:
		if int(id) == 1:
			gear_required.emit(text)
		else:
			_gear_required.rpc_id(int(id), text)

@rpc("authority", "call_remote", "reliable")
func _notice_all(text: String) -> void:
	notice.emit(text)

@rpc("authority", "call_remote", "reliable")
func _gear_required(text: String) -> void:
	gear_required.emit(text)

@rpc("any_peer", "call_remote", "reliable")
func _hello(player_name: String) -> void:
	if not multiplayer.is_server():
		return
	if players.size() >= MAX_PLAYERS:
		return
	var id := multiplayer.get_remote_sender_id()
	var seat := 1
	for info in players.values():
		seat = max(seat, int(info["seat"]) + 1)
	players[id] = {
		"name": player_name.substr(0, 14),
		"seat": seat,
		"color": SEAT_COLORS[(seat - 1) % SEAT_COLORS.size()],
		"ready": false,
	}
	_broadcast_players()

@rpc("authority", "call_remote", "reliable")
func _sync_players(data: Dictionary) -> void:
	_apply_players(data)

func _broadcast_players() -> void:
	_sync_players.rpc(players)
	_apply_players(players)

func _apply_players(data: Dictionary) -> void:
	players = data.duplicate(true)
	players_changed.emit()

func _on_peer_disconnected(id: int) -> void:
	if not multiplayer.is_server():
		return
	players.erase(id)
	_broadcast_players()

func _on_connection_failed() -> void:
	notice.emit("Не вдалося підключитися. Перевір, що ви в одній Wi-Fi мережі")

func _on_server_lost() -> void:
	players.clear()
	is_host = false
	notice.emit("Хост вийшов з гри")
	server_left.emit()

# ---------------------------------------------------------------------------
# Пошук лобі в локальній мережі (без введення IP-адреси).
# Хост раз на секунду розсилає по Wi-Fi коротке повідомлення про своє лобі,
# а гравці на екрані «Доступні лобі» слухають ці повідомлення.
# ---------------------------------------------------------------------------

func start_search() -> bool:
	stop_search()
	var socket := PacketPeerUDP.new()
	if socket.bind(DISCOVERY_PORT, "0.0.0.0") != OK:
		return false
	_listener = socket
	return true

func stop_search() -> void:
	if _listener != null:
		_listener.close()
		_listener = null
	if not lobbies.is_empty():
		lobbies.clear()
		lobbies_changed.emit()

func _start_announce() -> void:
	_stop_announce()
	_announcer = PacketPeerUDP.new()
	_announcer.set_broadcast_enabled(true)
	_announce_timer = 0.0

func _stop_announce() -> void:
	if _announcer != null:
		_announcer.close()
		_announcer = null

func _process(delta: float) -> void:
	if _announcer != null:
		_announce_timer -= delta
		if _announce_timer <= 0.0:
			_announce_timer = ANNOUNCE_INTERVAL
			_send_announce()
	if _listener != null:
		_read_announces()

func _broadcast_addresses() -> PackedStringArray:
	var targets := PackedStringArray(["255.255.255.255"])
	for addr in IP.get_local_addresses():
		if not addr.contains(".") or addr.contains(":") or addr.begins_with("127."):
			continue
		var parts: PackedStringArray = addr.split(".")
		if parts.size() != 4:
			continue
		var target := parts[0] + "." + parts[1] + "." + parts[2] + ".255"
		if not targets.has(target):
			targets.append(target)
	return targets

func _send_announce() -> void:
	var message := JSON.stringify({
		"g": DISCOVERY_TAG,
		"n": my_name,
		"c": players.size(),
		"m": MAX_PLAYERS,
	})
	var bytes: PackedByteArray = message.to_utf8_buffer()
	for target in _broadcast_addresses():
		if _announcer.set_dest_address(target, DISCOVERY_PORT) == OK:
			_announcer.put_packet(bytes)

func _read_announces() -> void:
	var now: int = Time.get_ticks_msec()
	var changed := false

	while _listener.get_available_packet_count() > 0:
		var bytes: PackedByteArray = _listener.get_packet()
		var address: String = _listener.get_packet_ip()
		var text: String = bytes.get_string_from_utf8()
		if address == "" or not text.begins_with("{"):
			continue
		var json := JSON.new()
		if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
			continue
		var data: Dictionary = json.data
		if str(data.get("g", "")) != DISCOVERY_TAG:
			continue
		var lobby_name: String = str(data.get("n", "?")).substr(0, 14)
		var count: int = int(data.get("c", 1))
		var limit: int = int(data.get("m", MAX_PLAYERS))
		var old: Dictionary = lobbies.get(address, {})
		if old.is_empty() or str(old["name"]) != lobby_name or int(old["count"]) != count:
			changed = true
		lobbies[address] = { "name": lobby_name, "count": count, "max": limit, "seen": now }

	for address in lobbies.keys():
		var info: Dictionary = lobbies[address]
		if now - int(info["seen"]) > LOBBY_TIMEOUT_MSEC:
			lobbies.erase(address)
			changed = true

	if changed:
		lobbies_changed.emit()
