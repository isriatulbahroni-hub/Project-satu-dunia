extends Node
## Titik tunggal RPC jaringan (G1-A5). Klien dan server memakai skrip yang sama dan HARUS
## memasangnya di jalur yang sama: /root/NetSession. Server dimulai dari server_main.gd,
## klien dari network_module.gd.
##
## Alur klien: connect_to_server -> send_auth(token) -> request_characters / request_create_character
## -> request_select_character -> send_move (berulang).

const Protocol = preload("res://modules/network/protocol.gd")
const WorldServer = preload("res://modules/network/world_server.gd")

signal connected_to_server
signal connection_failed
signal disconnected_from_server
signal auth_result(ok: bool, message: String)
signal characters_received(characters: Array)
signal character_created(ok: bool, message: String, character: Dictionary)
signal character_selected(ok: bool, message: String, state: Dictionary)
signal position_corrected(state: Dictionary)
signal remote_player_updated(peer_id: int, state: Dictionary)
signal remote_player_left(peer_id: int)

var _server: Node = null  # WorldServer; hanya ada di server


# ---------------------------------------------------------------- mulai

func start_server(port: int = Protocol.DEFAULT_PORT) -> Error:
	var peer := WebSocketMultiplayerPeer.new()
	var err: Error = peer.create_server(port)
	if err != OK:
		push_error("NetSession: gagal membuka port %d (kode %d)" % [port, err])
		return err
	multiplayer.multiplayer_peer = peer
	_server = WorldServer.new()
	_server.name = "WorldServer"
	add_child(_server)
	_server.setup(self)
	multiplayer.peer_connected.connect(_server.on_peer_connected)
	multiplayer.peer_disconnected.connect(_server.on_peer_disconnected)
	return OK


## url: ws://host:port (lokal) atau wss://domain (produksi, lewat reverse proxy TLS).
func connect_to_server(url: String) -> Error:
	var peer := WebSocketMultiplayerPeer.new()
	var err: Error = peer.create_client(url)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	if not multiplayer.connected_to_server.is_connected(_on_connected):
		multiplayer.connected_to_server.connect(_on_connected)
		multiplayer.connection_failed.connect(_on_connection_failed)
		multiplayer.server_disconnected.connect(_on_server_disconnected)
	return OK


func _on_connected() -> void:
	connected_to_server.emit()


func _on_connection_failed() -> void:
	connection_failed.emit()


func _on_server_disconnected() -> void:
	disconnected_from_server.emit()


# ---------------------------------------------------------------- API klien

func send_auth(token: String) -> void:
	rpc_id(1, "rpc_auth", Protocol.PROTOCOL_VERSION, token)


func request_characters() -> void:
	rpc_id(1, "rpc_list_characters")


func request_create_character(character_name: String) -> void:
	rpc_id(1, "rpc_create_character", character_name)


func request_select_character(character_id: String) -> void:
	rpc_id(1, "rpc_select_character", character_id)


func send_move(chunk: Vector2i, local: Vector2, height: float, yaw: float) -> void:
	rpc_id(1, "rpc_move", chunk.x, chunk.y, local.x, local.y, height, yaw)


# ---------------------------------------------------------------- klien -> server

@rpc("any_peer", "call_remote", "reliable")
func rpc_auth(version: int, token: String) -> void:
	if not multiplayer.is_server():
		return
	_server.handle_auth(multiplayer.get_remote_sender_id(), version, token)


@rpc("any_peer", "call_remote", "reliable")
func rpc_list_characters() -> void:
	if not multiplayer.is_server():
		return
	_server.handle_list_characters(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func rpc_create_character(character_name: String) -> void:
	if not multiplayer.is_server():
		return
	_server.handle_create_character(multiplayer.get_remote_sender_id(), character_name)


@rpc("any_peer", "call_remote", "reliable")
func rpc_select_character(character_id: String) -> void:
	if not multiplayer.is_server():
		return
	_server.handle_select_character(multiplayer.get_remote_sender_id(), character_id)


@rpc("any_peer", "call_remote", "reliable")
func rpc_move(chunk_x: int, chunk_z: int, local_x: float, local_z: float, height: float, yaw: float) -> void:
	if not multiplayer.is_server():
		return
	_server.handle_move(multiplayer.get_remote_sender_id(), chunk_x, chunk_z, local_x, local_z, height, yaw)


# ---------------------------------------------------------------- server -> klien

@rpc("authority", "call_remote", "reliable")
func rpc_auth_result(ok: bool, message: String) -> void:
	auth_result.emit(ok, message)


@rpc("authority", "call_remote", "reliable")
func rpc_characters(characters: Array) -> void:
	characters_received.emit(characters)


@rpc("authority", "call_remote", "reliable")
func rpc_character_created(ok: bool, message: String, character: Dictionary) -> void:
	character_created.emit(ok, message, character)


@rpc("authority", "call_remote", "reliable")
func rpc_character_selected(ok: bool, message: String, state: Dictionary) -> void:
	character_selected.emit(ok, message, state)


@rpc("authority", "call_remote", "reliable")
func rpc_correct_position(state: Dictionary) -> void:
	position_corrected.emit(state)


@rpc("authority", "call_remote", "reliable")
func rpc_peer_state(peer_id: int, state: Dictionary) -> void:
	remote_player_updated.emit(peer_id, state)


@rpc("authority", "call_remote", "reliable")
func rpc_peer_left(peer_id: int) -> void:
	remote_player_left.emit(peer_id)
