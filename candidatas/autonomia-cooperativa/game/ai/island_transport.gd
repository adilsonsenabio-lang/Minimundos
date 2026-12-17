extends Node

const LOCAL := "http://127.0.0.1:11434/api/chat"
# Optional loopback gateway. No credentials in Godot.
const ONLINE := "http://127.0.0.1:11435/openai/v1/chat/completions"
const PROMPT := "Return only JSON with version 2, exact ticket and one or more fields from one eligible option. Prefer %s when available. Never add fields."
var next_at := {}

func send(packet: Dictionary, callback: Callable, source: String) -> void:
	if OS.get_environment("MINIMUNDOS_ILHA_VIVA_MODE") != "jogo" or Time.get_ticks_msec() < next_at.get(packet.actor, 0):
		return
	var local := source == "qwen"
	var headers := PackedStringArray(["Content-Type: application/json"])
	var payload := {"messages": [{"role": "system", "content": PROMPT % ("destination" if local else "style")},
			{"role": "user", "content": JSON.stringify(packet)}], "stream": false}
	if local:
		payload.merge({"model": "qwen2.5:3b", "format": "json", "options": {"num_predict": 64}})
	elif source == "groq":
		payload.merge({"model": "llama-3.1-8b-instant", "max_completion_tokens": 64,
				"response_format": {"type": "json_object"}})
	else:
		return
	next_at[packet.actor] = Time.get_ticks_msec() + 10000
	var http := HTTPRequest.new()
	http.max_redirects = 0
	http.timeout = 1.8
	http.body_size_limit = 16384
	http.accept_gzip = false
	add_child(http)
	http.request_completed.connect(func(result: int, status: int, _headers: PackedStringArray, body: PackedByteArray):
		http.queue_free()
		if result == HTTPRequest.RESULT_SUCCESS and status == 200 and callback.is_valid():
			callback.call(extract(body, local))
	, CONNECT_ONE_SHOT)
	if http.request(LOCAL if local else ONLINE, headers, HTTPClient.METHOD_POST, JSON.stringify(payload)) != OK:
		http.queue_free()

static func extract(body: PackedByteArray, local: bool) -> String:
	var json := JSON.new()
	if body.size() > 16384 or json.parse(body.get_string_from_utf8()) != OK or not json.data is Dictionary:
		return ""
	var envelope: Dictionary = json.data
	if not local:
		var choices: Variant = envelope.get("choices")
		if not choices is Array or choices.size() != 1 or not choices[0] is Dictionary:
			return ""
		envelope = choices[0]
	var msg: Variant = envelope.get("message")
	if not msg is Dictionary or not msg.get("content") is String:
		return ""
	return msg.content
