extends RefCounted

const Offer := '{"schema":1,"target":"sombra","reason":"descanso","boost":0.03,"ttl":20}'
const Model := "qwen3:1.7b"

var server := TCPServer.new()
var peer: StreamPeerTCP
var input := ""
var paths: Array[String] = []
var payload: Dictionary = {}
var fault := ""


func url(path: String) -> String:
	return "http://127.0.0.1:%d%s" % [server.get_local_port(), path]


func poll() -> void:
	if server.is_connection_available():
		peer = server.take_connection()
		input = ""
	if peer == null:
		return
	peer.poll()
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		peer = null
		return
	input += peer.get_utf8_string(peer.get_available_bytes())
	var boundary := input.find("\r\n\r\n")
	if boundary == -1:
		return
	var headers := input.left(boundary).split("\r\n")
	var length := 0
	for line: String in headers:
		if line.to_lower().begins_with("content-length:"):
			length = line.get_slice(":", 1).strip_edges().to_int()
	if input.length() < boundary + 4 + length:
		return
	var path := headers[0].get_slice(" ", 1)
	paths.append(path)
	match path:
		"/api/status":
			_reply(200, JSON.stringify({"cloud": {"disabled": fault != "cloud"}}))
		"/api/tags":
			var models: Array = [{"name": Model, "model": Model, "size": 1359293444,
				"digest": "a".repeat(64)}]
			if fault == "missing":
				models.clear()
			if fault == "remote":
				models[0]["remote_host"] = "remote"
			_reply(200, JSON.stringify({"models": models}))
		"/api/generate":
			payload = JSON.parse_string(input.substr(boundary + 4))
			if fault == "hold":
				input = ""
			else:
				reply_generate()
		_:
			_reply(404, "{}")


func reply_generate() -> void:
	var data := {"model": Model, "done": true, "done_reason": "stop", "eval_count": 30,
		"response": Offer}
	match fault:
		"redirect":
			_reply(302, "{}", "Location: %s\r\n" % url("/redirected"))
			return
		"status":
			_reply(429, "{}")
			return
		"body":
			_reply(200, " ".repeat(32769))
			return
		"truncated": data.done_reason = "length"
		"unfinished": data.done = false
		"tokens": data.eval_count = 129
		"extra": data.response += " {}"
		"oversized": data.response += " ".repeat(512)
		"wrong_model": data.model = "qwen3:0.6b"
		"unsupported": data.response = Offer.replace("descanso", "preferencia")
		"inconsistent": data.response = Offer.replace("sombra", "bola")
	_reply(200, JSON.stringify(data))


func _reply(code: int, body: String, headers: String = "") -> void:
	if peer == null:
		return
	var packet := "HTTP/1.1 %d Test\r\nConnection: close\r\n%sContent-Length: %d\r\n\r\n%s" % [
		code, headers, body.to_utf8_buffer().size(), body]
	peer.put_data(packet.to_utf8_buffer())
	peer.disconnect_from_host()
	peer = null
