extends Node
## Klien Supabase Auth ringan untuk game: masuk, daftar, reset kata sandi, perpanjang token (G1-A5).
## Hanya memakai URL proyek dan kunci PUBLIK (anon/publishable). JANGAN pernah memberi kunci service_role di sini.
## Token disimpan hanya di memori; penyimpanan di perangkat belum dibuat.

const HttpJson = preload("res://modules/network/http_json.gd")

var base_url: String = ""
var public_key: String = ""
var access_token: String = ""
var refresh_token: String = ""

var _http: Node


func _ready() -> void:
	_http = HttpJson.new()
	add_child(_http)


func configure(url: String, key: String) -> void:
	base_url = url.rstrip("/")
	public_key = key


## Hasil: {"ok": bool, "access_token": String, "message": String}
func sign_in(email: String, password: String) -> Dictionary:
	var r: Dictionary = await _post("/auth/v1/token?grant_type=password", {"email": email, "password": password})
	return _handle_session(r, "Email atau kata sandi salah, atau email belum dikonfirmasi.")


## Bila konfirmasi email aktif di Supabase, pendaftaran berhasil tanpa access_token.
func sign_up(email: String, password: String) -> Dictionary:
	var r: Dictionary = await _post("/auth/v1/signup", {"email": email, "password": password})
	var result: Dictionary = _handle_session(r, "Pendaftaran gagal. Email mungkin sudah terdaftar atau kata sandi terlalu pendek.")
	if bool(r["ok"]) and String(result["access_token"]) == "":
		result["message"] = "Pendaftaran berhasil. Cek email untuk konfirmasi, lalu masuk."
	return result


func request_password_reset(email: String) -> Dictionary:
	var r: Dictionary = await _post("/auth/v1/recover", {"email": email})
	if bool(r["ok"]):
		return {"ok": true, "message": "Jika email terdaftar, tautan pemulihan sudah dikirim."}
	return {"ok": false, "message": "Permintaan pemulihan gagal. Coba lagi nanti."}


func refresh() -> Dictionary:
	if refresh_token == "":
		return {"ok": false, "access_token": "", "message": "Belum masuk."}
	var r: Dictionary = await _post("/auth/v1/token?grant_type=refresh_token", {"refresh_token": refresh_token})
	return _handle_session(r, "Sesi berakhir. Silakan masuk lagi.")


func _handle_session(r: Dictionary, failure_message: String) -> Dictionary:
	if bool(r["ok"]) and typeof(r["data"]) == TYPE_DICTIONARY:
		var data: Dictionary = r["data"]
		access_token = String(data.get("access_token", ""))
		refresh_token = String(data.get("refresh_token", ""))
		return {"ok": true, "access_token": access_token, "message": "Berhasil."}
	return {"ok": false, "access_token": "", "message": failure_message}


func _post(path: String, body: Dictionary) -> Dictionary:
	if base_url == "" or public_key == "":
		return {"ok": false, "status": 0, "data": null}
	var headers := PackedStringArray(["apikey: " + public_key, "Content-Type: application/json"])
	return await _http.request_json(HTTPClient.METHOD_POST, base_url + path, headers, body)
