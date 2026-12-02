extends RefCounted
## Token bucket untuk membatasi laju pesan per koneksi (G1-A5).
## Waktu diberikan dari luar (milidetik) agar mudah diuji.

var capacity: float
var refill_per_sec: float
var _tokens: float
var _last_ms: int


func _init(p_capacity: float = 40.0, p_refill_per_sec: float = 30.0, now_ms: int = 0) -> void:
	capacity = p_capacity
	refill_per_sec = p_refill_per_sec
	_tokens = p_capacity
	_last_ms = now_ms


## True bila pesan boleh diproses; false bila melewati batas.
func allow(now_ms: int, cost: float = 1.0) -> bool:
	var elapsed: float = maxf(0.0, float(now_ms - _last_ms) / 1000.0)
	_last_ms = now_ms
	_tokens = minf(capacity, _tokens + elapsed * refill_per_sec)
	if _tokens >= cost:
		_tokens -= cost
		return true
	return false
