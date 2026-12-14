extends RefCounted
## Test-only, one-use transport. No cloud, proxy, redirect, or fallbacks.
const ENDPOINT := "http://127.0.0.1:11435/api/generate"
const MODEL := "qwen3:0.6b"
const PERMIT := "MINIMUNDOS_P324_ONE_SYNTHETIC_REQUEST"
const ALLOWED := ["explore", "flowers", "puddle", "ball"]
var issued := 0
var http_status := 0
var transport_reason := ""
var elapsed_ms := -1
var evaluated_tokens := 0
var loaded_ms := -1
var evaluated_ms := -1
var stop_reason := ""
var _http: HTTPRequest
var _started := 0
var _done: Callable
var _ticket: Dictionary

func begin(panel: Node, ticket: Dictionary, eligible: Array, done: Callable) -> bool:
	if issued != 0 or OS.get_environment(PERMIT) != "approved-test-only" or not panel.life.isolated_profile():
		return false
	var targets: Array[String] = []
	for label: String in ALLOWED:
		if label in eligible:
			targets.append(label)
	if targets.size() < 2:
		return false
	_http = HTTPRequest.new()
	_http.max_redirects = 0
	_http.body_size_limit = 8192
	_http.use_threads = false
	panel.add_child(_http)
	_ticket = ticket.duplicate(true)
	_done = done
	_http.request_completed.connect(_complete, CONNECT_ONE_SHOT)
	var schema := {"type":"object", "additionalProperties":false, "required":["schema","target","reason","boost","ttl"],
		"properties":{"schema":{"type":"integer","enum":[1]}, "target":{"type":"string","enum":targets},
		"reason":{"type":"string","enum":["variedade"]}, "boost":{"type":"number","enum":[0.01]},
		"ttl":{"type":"integer","enum":[4]}}}
	var prompt := "Synthetic offline game QA. Suggest one activity to a fictional character. Allowed targets: " + ", ".join(targets) + ". Output only the JSON object required by the schema. Use reason variedade."
	var payload := {"model":MODEL, "prompt":prompt, "format":schema, "stream":false, "think":false,
		"keep_alive":"60s", "options":{"temperature":0, "num_predict":100, "num_ctx":1024, "num_gpu":0}}
	issued += 1
	_started = Time.get_ticks_msec()
	var rc := _http.request(ENDPOINT, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(payload))
	if rc != OK:
		stop_reason = "local_request_error"
		transport_reason = "local_request_error"
		cancel()
		return false
	return true

func _complete(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	http_status = code
	elapsed_ms = Time.get_ticks_msec() - _started
	var token := _ticket
	var deliver := _done
	_detach(false)
	var raw := ""
	transport_reason = "http_transport_error" if result != HTTPRequest.RESULT_SUCCESS else "http_status_error"
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		transport_reason = "invalid_http_envelope"
		var envelope: Variant = JSON.parse_string(body.get_string_from_utf8())
		if envelope is Dictionary and envelope.get("model") == MODEL and envelope.get("done") == true:
			evaluated_tokens = int(envelope.get("eval_count", 0))
			loaded_ms = int(envelope.get("load_duration", 0)) / 1000000
			evaluated_ms = int(envelope.get("eval_duration", 0)) / 1000000
			stop_reason = str(envelope.get("done_reason", ""))
			transport_reason = "missing_or_empty_response"
			if envelope.get("response") is String:
				raw = envelope.response
				if not raw.is_empty():
					transport_reason = "response_received"
	if deliver.is_valid():
		# Invalid/missing envelopes must be rejected, not confused with abstention.
		deliver.call(token, raw if not raw.is_empty() else "!invalid")

func _detach(abort: bool) -> void:
	_done = Callable()
	_ticket = {}
	var node := _http
	_http = null
	if is_instance_valid(node):
		if abort:
			node.cancel_request()
		node.queue_free()

func cancel() -> void:
	if _started > 0 and elapsed_ms < 0:
		elapsed_ms = Time.get_ticks_msec() - _started
		if stop_reason.is_empty():
			stop_reason = "cancelled"
	_detach(true)
