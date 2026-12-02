extends RefCounted
## Indeks chunk -> peer untuk interest management (G1-A5):
## server hanya mengirim pembaruan ke pemain di chunk sekitar. Logika murni, bisa diuji.

## 1 = kotak 3x3 chunk di sekitar pemain.
var interest_radius: int = 1

var _peers_by_chunk: Dictionary = {}  # Vector2i -> Dictionary (peer_id -> true)
var _chunk_of_peer: Dictionary = {}  # int -> Vector2i


func set_peer_chunk(peer_id: int, chunk: Vector2i) -> void:
	if _chunk_of_peer.has(peer_id):
		var old: Vector2i = _chunk_of_peer[peer_id]
		if old == chunk:
			return
		_erase_from_chunk(old, peer_id)
	_chunk_of_peer[peer_id] = chunk
	if not _peers_by_chunk.has(chunk):
		_peers_by_chunk[chunk] = {}
	_peers_by_chunk[chunk][peer_id] = true


func remove_peer(peer_id: int) -> void:
	if not _chunk_of_peer.has(peer_id):
		return
	_erase_from_chunk(_chunk_of_peer[peer_id], peer_id)
	_chunk_of_peer.erase(peer_id)


func has_peer(peer_id: int) -> bool:
	return _chunk_of_peer.has(peer_id)


func get_chunk(peer_id: int) -> Vector2i:
	return _chunk_of_peer.get(peer_id, Vector2i.ZERO)


func peer_count() -> int:
	return _chunk_of_peer.size()


## Semua peer (termasuk yang ada di chunk itu sendiri) dalam radius minat dari chunk.
func peers_near(chunk: Vector2i) -> Array[int]:
	var result: Array[int] = []
	for dx in range(-interest_radius, interest_radius + 1):
		for dz in range(-interest_radius, interest_radius + 1):
			var key := Vector2i(chunk.x + dx, chunk.y + dz)
			if _peers_by_chunk.has(key):
				for id in _peers_by_chunk[key]:
					result.append(int(id))
	return result


func _erase_from_chunk(chunk: Vector2i, peer_id: int) -> void:
	if not _peers_by_chunk.has(chunk):
		return
	_peers_by_chunk[chunk].erase(peer_id)
	if _peers_by_chunk[chunk].is_empty():
		_peers_by_chunk.erase(chunk)
