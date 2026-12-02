extends Node
## Logika server dunia (G1-A5): otentikasi, karakter, posisi, minat per chunk, batas laju.
## Hanya dipakai di server (dibuat oleh NetSession.start_server). Server tidak memercayai klien:
## token diverifikasi ke Supabase Auth, kepemilikan karakter diperiksa di database, dan
## setiap posisi divalidasi sebelum diterima.

const Protocol = preload("res://modules/network/protocol.gd")
const RateLimiter = preload("res://modules/network/rate_limiter.gd")
const WorldCells = preload("res://modules/network/world_cells.gd")
const HttpJson = preload("res://modules/network/http_json.gd")

const AUTH_TIMEOUT_MS: int = 10000
const SAVE_INTERVAL_MS: int = 30000
const MAX_VIOLATIONS: int = 50
const CHARACTER_COLUMNS: String = "id,name,last_chunk_x,last_chunk_z,last_local_x,last_local_z"

var _session: Node
var _http: Node
var _cells: RefCounted = WorldCells.new()
var _sessions: Dictionary = {}  # peer_id -> Dictionary
var _base_url: String = ""
var _service_key: String = ""


func setup(session: Node) -> void:
	_session = session
	_http = HttpJson.new()
	add_child(_http)
	_base_url = OS.get_environment("SUPABASE_URL").rstrip("/")
	_service_key = OS.get_environment("SUPABASE_SERVICE_ROLE_KEY")
	if _base_url == "" or _service_key == "":
		push_error("WorldServer: SUPABASE_URL dan SUPABASE_SERVICE_ROLE_KEY belum diatur; semua login akan gagal.")


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_msec()
	for peer_id in _sessions.keys():
		var s: Dictionary = _sessions[peer_id]
		if String(s["user_id"]) == "" and now - int(s["connected_ms"]) > AUTH_TIMEOUT_MS:
			_kick(int(peer_id), "waktu masuk habis")
		elif String(s["character_id"]) != "" and now - int(s["last_save_ms"]) > SAVE_INTERVAL_MS:
			s["last_save_ms"] = now
			_save_position(String(s["character_id"]), s["state"])


# ---------------------------------------------------------------- koneksi

func on_peer_connected(peer_id: int) -> void:
	var now: int = Time.get_ticks_msec()
	_sessions[peer_id] = {
		"user_id": "",
		"character_id": "",
		"name": "",
		"state": {},
		"connected_ms": now,
		"last_move_ms": now,
		"last_save_ms": now,
		"limiter": RateLimiter.new(40.0, 30.0, now),
		"violations": 0,
		"busy": false,
	}


func on_peer_disconnected(peer_id: int) -> void:
	if not _sessions.has(peer_id):
		return
	var s: Dictionary = _sessions[peer_id]
	var character_id: String = String(s["character_id"])
	if character_id != "":
		var state: Dictionary = s["state"]
		var near: Array[int] = _cells.peers_near(Protocol.state_chunk(state))
		_cells.remove_peer(peer_id)
		_sessions.erase(peer_id)
		_save_position(character_id, state)
		for other in near:
			if other != peer_id and _is_ingame(other):
				_session.rpc_id(other, "rpc_peer_left", peer_id)
	else:
		_sessions.erase(peer_id)


func _kick(peer_id: int, reason: String) -> void:
	push_warning("WorldServer: mengeluarkan peer %d (%s)" % [peer_id, reason])
	var mp: MultiplayerPeer = _session.multiplayer.multiplayer_peer
	if mp != null:
		mp.disconnect_peer(peer_id)


func _allow(peer_id: int, cost: float = 1.0) -> bool:
	if not _sessions.has(peer_id):
		return false
	var s: Dictionary = _sessions[peer_id]
	var limiter: RefCounted = s["limiter"]
	if limiter.allow(Time.get_ticks_msec(), cost):
		return true
	s["violations"] = int(s["violations"]) + 1
	if int(s["violations"]) > MAX_VIOLATIONS:
		_kick(peer_id, "terlalu banyak permintaan")
	return false


func _is_authed(peer_id: int) -> bool:
	return _sessions.has(peer_id) and String(_sessions[peer_id]["user_id"]) != ""


func _is_ingame(peer_id: int) -> bool:
	return _sessions.has(peer_id) and String(_sessions[peer_id]["character_id"]) != ""


# ---------------------------------------------------------------- akun

func handle_auth(peer_id: int, version: int, token: String) -> void:
	if not _allow(peer_id, 5.0):
		return
	var s: Dictionary = _sessions[peer_id]
	if String(s["user_id"]) != "" or bool(s["busy"]):
		return
	if version != Protocol.PROTOCOL_VERSION:
		_session.rpc_id(peer_id, "rpc_auth_result", false, "Versi game tidak cocok. Perbarui game.")
		return
	if not Protocol.is_valid_token(token):
		_session.rpc_id(peer_id, "rpc_auth_result", false, "Token tidak valid.")
		return
	s["busy"] = true
	var user_id: String = await _verify_token(token)
	s["busy"] = false
	if not _sessions.has(peer_id):
		return
	if user_id == "":
		_session.rpc_id(peer_id, "rpc_auth_result", false, "Masuk gagal. Silakan login ulang.")
		return
	s["user_id"] = user_id
	await _ensure_profile(user_id)
	if not _sessions.has(peer_id):
		return
	_session.rpc_id(peer_id, "rpc_auth_result", true, "Berhasil masuk.")


## Memverifikasi token ke Supabase Auth. Mengembalikan id pengguna, atau "" bila gagal.
func _verify_token(token: String) -> String:
	var r: Dictionary = await _rest(HTTPClient.METHOD_GET, "/auth/v1/user", null, PackedStringArray(), token)
	if not bool(r["ok"]) or typeof(r["data"]) != TYPE_DICTIONARY:
		return ""
	var user_id: String = str((r["data"] as Dictionary).get("id", ""))
	return user_id if Protocol.is_uuid(user_id) else ""


## Membuat profil bila belum ada. Nama tampilan sementara diturunkan dari id (bukan data pribadi).
func _ensure_profile(user_id: String) -> void:
	await _rest(
		HTTPClient.METHOD_POST,
		"/rest/v1/profiles?on_conflict=id",
		{"id": user_id, "display_name": "pemain_" + user_id.substr(0, 8)},
		PackedStringArray(["Prefer: resolution=ignore-duplicates,return=minimal"]))


# ---------------------------------------------------------------- karakter

func handle_list_characters(peer_id: int) -> void:
	if not _allow(peer_id, 2.0) or not _is_authed(peer_id):
		return
	var s: Dictionary = _sessions[peer_id]
	if bool(s["busy"]):
		return
	s["busy"] = true
	var r: Dictionary = await _rest(
		HTTPClient.METHOD_GET,
		"/rest/v1/characters?owner_id=eq.%s&select=%s&order=created_at" % [s["user_id"], CHARACTER_COLUMNS])
	s["busy"] = false
	if not _sessions.has(peer_id):
		return
	var list: Array = []
	if bool(r["ok"]) and typeof(r["data"]) == TYPE_ARRAY:
		for row in r["data"]:
			if typeof(row) == TYPE_DICTIONARY:
				list.append({"id": str(row.get("id", "")), "name": str(row.get("name", ""))})
	_session.rpc_id(peer_id, "rpc_characters", list)


func handle_create_character(peer_id: int, character_name: String) -> void:
	if not _allow(peer_id, 10.0) or not _is_authed(peer_id):
		return
	var s: Dictionary = _sessions[peer_id]
	if bool(s["busy"]):
		return
	if not Protocol.is_valid_character_name(character_name):
		_session.rpc_id(peer_id, "rpc_character_created", false, "Nama karakter 3-24 karakter: huruf, angka, spasi, _ atau -.", {})
		return
	s["busy"] = true
	var r: Dictionary = await _rest(
		HTTPClient.METHOD_POST,
		"/rest/v1/characters",
		{"owner_id": s["user_id"], "name": character_name},
		PackedStringArray(["Prefer: return=representation"]))
	s["busy"] = false
	if not _sessions.has(peer_id):
		return
	if bool(r["ok"]) and typeof(r["data"]) == TYPE_ARRAY and not (r["data"] as Array).is_empty():
		var row: Dictionary = (r["data"] as Array)[0]
		_session.rpc_id(peer_id, "rpc_character_created", true, "Karakter dibuat.", {"id": str(row.get("id", "")), "name": str(row.get("name", ""))})
		return
	var code: String = ""
	if typeof(r["data"]) == TYPE_DICTIONARY:
		code = str((r["data"] as Dictionary).get("code", ""))
	var message: String = "Gagal membuat karakter."
	if code == "23505":
		message = "Nama karakter sudah dipakai."
	elif code == "23514":
		message = "Batas 3 karakter per akun."
	_session.rpc_id(peer_id, "rpc_character_created", false, message, {})


func handle_select_character(peer_id: int, character_id: String) -> void:
	if not _allow(peer_id, 5.0) or not _is_authed(peer_id):
		return
	var s: Dictionary = _sessions[peer_id]
	if bool(s["busy"]) or String(s["character_id"]) != "":
		return
	if not Protocol.is_uuid(character_id):
		_session.rpc_id(peer_id, "rpc_character_selected", false, "Karakter tidak valid.", {})
		return
	s["busy"] = true
	var r: Dictionary = await _rest(
		HTTPClient.METHOD_GET,
		"/rest/v1/characters?id=eq.%s&owner_id=eq.%s&select=%s&limit=1" % [character_id, s["user_id"], CHARACTER_COLUMNS])
	s["busy"] = false
	if not _sessions.has(peer_id):
		return
	if not bool(r["ok"]) or typeof(r["data"]) != TYPE_ARRAY or (r["data"] as Array).is_empty():
		_session.rpc_id(peer_id, "rpc_character_selected", false, "Karakter tidak ditemukan.", {})
		return
	var row: Dictionary = (r["data"] as Array)[0]
	var state: Dictionary = _state_from_row(row)
	# Satu karakter hanya boleh aktif di satu koneksi.
	for other_id in _sessions.keys():
		if int(other_id) != peer_id and String(_sessions[other_id]["character_id"]) == character_id:
			_kick(int(other_id), "karakter masuk dari perangkat lain")
	var now: int = Time.get_ticks_msec()
	s["character_id"] = character_id
	s["name"] = str(row.get("name", ""))
	s["state"] = state
	s["last_move_ms"] = now
	s["last_save_ms"] = now
	var chunk: Vector2i = Protocol.state_chunk(state)
	_cells.set_peer_chunk(peer_id, chunk)
	_session.rpc_id(peer_id, "rpc_character_selected", true, "Masuk ke dunia.", _public_state(peer_id))
	for other in _cells.peers_near(chunk):
		if other != peer_id and _is_ingame(other):
			_session.rpc_id(other, "rpc_peer_state", peer_id, _public_state(peer_id))
			_session.rpc_id(peer_id, "rpc_peer_state", other, _public_state(other))


func _state_from_row(row: Dictionary) -> Dictionary:
	var chunk: Vector2i = Protocol.DEFAULT_SPAWN_CHUNK
	var local: Vector2 = Protocol.DEFAULT_SPAWN_LOCAL
	if row.get("last_chunk_x") != null and row.get("last_chunk_z") != null and row.get("last_local_x") != null and row.get("last_local_z") != null:
		var saved_chunk := Vector2i(int(row["last_chunk_x"]), int(row["last_chunk_z"]))
		var saved_local := Vector2(float(row["last_local_x"]), float(row["last_local_z"]))
		if Protocol.is_valid_state(saved_chunk, saved_local, 0.0, 0.0):
			chunk = saved_chunk
			local = saved_local
	return Protocol.make_state(chunk, local, 0.0, 0.0)


# ---------------------------------------------------------------- gerak

func handle_move(peer_id: int, chunk_x: int, chunk_z: int, local_x: float, local_z: float, height: float, yaw: float) -> void:
	if not _allow(peer_id, 1.0) or not _is_ingame(peer_id):
		return
	var s: Dictionary = _sessions[peer_id]
	var chunk := Vector2i(chunk_x, chunk_z)
	var local := Vector2(local_x, local_z)
	if not Protocol.is_valid_state(chunk, local, height, yaw):
		return
	var old_state: Dictionary = s["state"]
	var old_chunk: Vector2i = Protocol.state_chunk(old_state)
	var old_world: Vector2 = Protocol.to_world(old_chunk, Protocol.state_local(old_state))
	var new_world: Vector2 = Protocol.to_world(chunk, local)
	var now: int = Time.get_ticks_msec()
	var dt: float = float(now - int(s["last_move_ms"])) / 1000.0
	if not Protocol.is_plausible_move(old_world, new_world, dt):
		# Terlalu jauh untuk waktu yang berlalu: tolak dan kembalikan klien ke posisi server.
		_session.rpc_id(peer_id, "rpc_correct_position", old_state)
		return
	s["last_move_ms"] = now
	s["state"] = Protocol.make_state(chunk, local, height, yaw)
	if chunk != old_chunk:
		_on_chunk_changed(peer_id, old_chunk, chunk)
	else:
		_broadcast_state(peer_id)


func _on_chunk_changed(peer_id: int, old_chunk: Vector2i, new_chunk: Vector2i) -> void:
	var old_near: Array[int] = _cells.peers_near(old_chunk)
	_cells.set_peer_chunk(peer_id, new_chunk)
	var new_near: Array[int] = _cells.peers_near(new_chunk)
	# Keluar dari jangkauan: saling hilang.
	for other in old_near:
		if other != peer_id and not new_near.has(other) and _is_ingame(other):
			_session.rpc_id(other, "rpc_peer_left", peer_id)
			_session.rpc_id(peer_id, "rpc_peer_left", other)
	# Dalam jangkauan: saling kirim keadaan terbaru.
	for other in new_near:
		if other != peer_id and _is_ingame(other):
			_session.rpc_id(other, "rpc_peer_state", peer_id, _public_state(peer_id))
			_session.rpc_id(peer_id, "rpc_peer_state", other, _public_state(other))


func _broadcast_state(peer_id: int) -> void:
	var public_state: Dictionary = _public_state(peer_id)
	var chunk: Vector2i = Protocol.state_chunk(_sessions[peer_id]["state"])
	for other in _cells.peers_near(chunk):
		if other != peer_id and _is_ingame(other):
			_session.rpc_id(other, "rpc_peer_state", peer_id, public_state)


func _public_state(peer_id: int) -> Dictionary:
	var s: Dictionary = _sessions[peer_id]
	var result: Dictionary = (s["state"] as Dictionary).duplicate()
	result["name"] = s["name"]
	return result


# ---------------------------------------------------------------- database

## Hanya menyimpan satu baris posisi terakhir (ditimpa), tanpa riwayat lokasi.
func _save_position(character_id: String, state: Dictionary) -> void:
	if not Protocol.is_uuid(character_id) or state.is_empty():
		return
	var body: Dictionary = {
		"last_chunk_x": int(state["chunk_x"]),
		"last_chunk_z": int(state["chunk_z"]),
		"last_local_x": float(state["local_x"]),
		"last_local_z": float(state["local_z"]),
		"updated_at": Time.get_datetime_string_from_system(true) + "Z",
	}
	await _rest(
		HTTPClient.METHOD_PATCH,
		"/rest/v1/characters?id=eq." + character_id,
		body,
		PackedStringArray(["Prefer: return=minimal"]))


func _rest(method: HTTPClient.Method, path: String, body: Variant = null, extra: PackedStringArray = PackedStringArray(), bearer: String = "") -> Dictionary:
	var headers := PackedStringArray([
		"apikey: " + _service_key,
		"Authorization: Bearer " + (bearer if bearer != "" else _service_key),
		"Content-Type: application/json",
	])
	headers.append_array(extra)
	return await _http.request_json(method, _base_url + path, headers, body)
