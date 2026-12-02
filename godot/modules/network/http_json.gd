extends Node
## Pembungkus HTTPRequest yang mengembalikan {ok, status, data}.
## Dipakai server (REST Supabase) dan klien (Supabase Auth). Node ini harus berada di dalam tree.

const TIMEOUT_SEC: float = 15.0


func request_json(method: HTTPClient.Method, url: String, headers: PackedStringArray, body: Variant = null) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT_SEC
	add_child(http)
	var payload: String = "" if body == null else JSON.stringify(body)
	var err: Error = http.request(url, headers, method, payload)
	if err != OK:
		http.queue_free()
		return {"ok": false, "status": 0, "data": null}
	var result: Array = await http.request_completed
	http.queue_free()
	if int(result[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "status": 0, "data": null}
	var status: int = int(result[1])
	var text: String = (result[3] as PackedByteArray).get_string_from_utf8()
	var data: Variant = null
	if text != "":
		data = JSON.parse_string(text)
	return {"ok": status >= 200 and status < 300, "status": status, "data": data}
