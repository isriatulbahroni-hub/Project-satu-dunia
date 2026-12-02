extends RefCounted
## Konstanta dan validasi pesan jaringan (G1-A5). Logika murni: bisa diuji tanpa tampilan.

const PROTOCOL_VERSION: int = 1
const DEFAULT_PORT: int = 8910

## Ukuran chunk dalam meter. Ditetapkan G1-A2 (usulan 500 m); sesuaikan bila kontraknya berbeda.
## Asumsi: koordinat lokal berada di [0, CHUNK_SIZE_M) dengan titik asal di pojok chunk.
const CHUNK_SIZE_M: float = 500.0
const MAX_CHUNK_COORD: int = 100000
const MIN_HEIGHT_M: float = -500.0
const MAX_HEIGHT_M: float = 10000.0

const MIN_NAME_LENGTH: int = 3
const MAX_NAME_LENGTH: int = 24
const MAX_TOKEN_LENGTH: int = 4096

## Batas kecepatan kasar untuk menolak teleportasi (144 km/jam) dan toleransi jarak.
const MAX_SPEED_MPS: float = 40.0
const MOVE_TOLERANCE_M: float = 2.0

## Posisi awal karakter baru. SEMENTARA: ganti dengan titik dari paket data G1-A2.
const DEFAULT_SPAWN_CHUNK: Vector2i = Vector2i(0, 0)
const DEFAULT_SPAWN_LOCAL: Vector2 = Vector2(250.0, 250.0)


static func is_valid_character_name(character_name: String) -> bool:
	if character_name.length() < MIN_NAME_LENGTH or character_name.length() > MAX_NAME_LENGTH:
		return false
	if character_name.begins_with(" ") or character_name.ends_with(" "):
		return false
	for i in character_name.length():
		var c: int = character_name.unicode_at(i)
		var ok: bool = (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 32 or c == 95 or c == 45
		if not ok:
			return false
	return true


static func is_valid_token(token: String) -> bool:
	return token.length() > 0 and token.length() <= MAX_TOKEN_LENGTH


static func is_uuid(value: String) -> bool:
	var re := RegEx.new()
	re.compile("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$")
	return re.search(value) != null


static func is_valid_state(chunk: Vector2i, local: Vector2, height: float, yaw: float) -> bool:
	if absi(chunk.x) > MAX_CHUNK_COORD or absi(chunk.y) > MAX_CHUNK_COORD:
		return false
	if not (is_finite(local.x) and is_finite(local.y) and is_finite(height) and is_finite(yaw)):
		return false
	if local.x < 0.0 or local.x >= CHUNK_SIZE_M or local.y < 0.0 or local.y >= CHUNK_SIZE_M:
		return false
	if height < MIN_HEIGHT_M or height > MAX_HEIGHT_M:
		return false
	return true


## Posisi dunia (meter, bidang x-z) dari chunk + koordinat lokal.
static func to_world(chunk: Vector2i, local: Vector2) -> Vector2:
	return Vector2(chunk) * CHUNK_SIZE_M + local


## True bila perpindahan masuk akal untuk selang waktu dt (detik).
static func is_plausible_move(from_world: Vector2, to_world_pos: Vector2, dt: float) -> bool:
	if dt <= 0.0:
		return false
	return from_world.distance_to(to_world_pos) <= MAX_SPEED_MPS * dt + MOVE_TOLERANCE_M


static func make_state(chunk: Vector2i, local: Vector2, height: float, yaw: float) -> Dictionary:
	return {
		"chunk_x": chunk.x,
		"chunk_z": chunk.y,
		"local_x": local.x,
		"local_z": local.y,
		"height": height,
		"yaw": yaw,
	}


static func state_chunk(state: Dictionary) -> Vector2i:
	return Vector2i(int(state["chunk_x"]), int(state["chunk_z"]))


static func state_local(state: Dictionary) -> Vector2:
	return Vector2(float(state["local_x"]), float(state["local_z"]))
