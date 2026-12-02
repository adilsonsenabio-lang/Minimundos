extends "res://hybrid/reflection_provider.gd"

const Routine := preload("res://hybrid/routine.gd")
const ENDPOINT := "http://127.0.0.1:11434"
const MODEL := "qwen3:1.7b"
const BODY_LIMIT := 32768
const REQUEST_LIMIT := 4096
const TOKEN_LIMIT := 128

var timeout_seconds: float
var failure: String = ""
var _host: Node
var _http: HTTPRequest
var _ticket: int
var _started_usec: int
var _facts: Dictionary


func _init(host: Node, timeout: float = 15.0) -> void:
	_host = host
	timeout_seconds = clampf(timeout, 1.0, 30.0)


func elapsed() -> float:
	return (Time.get_ticks_usec() - _started_usec) / 1000000.0


func request(ticket: int, facts: Dictionary) -> void:
	cancel()
	failure = ""
	_ticket = ticket
	_started_usec = Time.get_ticks_usec()
	_facts = facts
	_send("/api/status", _check_status)


func cancel() -> void:
	if is_instance_valid(_http):
		_http.cancel_request()
		_http.queue_free()
	_http = null
	_facts = {}


func _url(path: String) -> String:
	return ENDPOINT + path


func _send(path: String, receive: Callable, payload: String = "") -> void:
	var remaining := timeout_seconds - elapsed()
	if remaining <= 0.0:
		_fail(408, "tempo limite")
		return
	var http := HTTPRequest.new()
	_http = http
	http.max_redirects = 0
	http.accept_gzip = false
	http.body_size_limit = BODY_LIMIT
	http.timeout = remaining
	_host.add_child(http)
	http.request_completed.connect(
		func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
			if http != _http:
				return
			http.queue_free()
			_http = null
			if elapsed() >= timeout_seconds or result == HTTPRequest.RESULT_TIMEOUT:
				_fail(408, "tempo limite")
			elif result == HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED:
				_fail(413, "corpo HTTP acima do limite")
			elif result == HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED:
				_fail(502, "redirecionamento recusado")
			elif result != HTTPRequest.RESULT_SUCCESS:
				_fail(503, "Ollama local indisponível")
			elif code != 200:
				_fail(code, "HTTP %d em %s" % [code, path])
			else:
				var data: Variant = JSON.parse_string(body.get_string_from_utf8())
				if data is Dictionary:
					receive.call(data)
				else:
					_fail(502, "JSON HTTP inválido")
	)
	var method := HTTPClient.METHOD_GET if payload.is_empty() else HTTPClient.METHOD_POST
	var headers := PackedStringArray(["Content-Type: application/json"]) if not payload.is_empty() else PackedStringArray()
	if http.request(_url(path), headers, method, payload) != OK:
		_fail(503, "Ollama local indisponível")


func _check_status(data: Dictionary) -> void:
	# Ollama 0.40 reports effective configuration through the local status API.
	var cloud: Variant = data.get("cloud")
	if not cloud is Dictionary or not cloud.get("disabled") is bool or not cloud.disabled:
		_fail(503, "modo sem nuvem não confirmado no Ollama")
		return
	_send("/api/tags", _check_model)


func _check_model(data: Dictionary) -> void:
	var models: Variant = data.get("models")
	if models is Array:
		for model: Variant in models:
			if model is Dictionary and model.get("name") == MODEL and model.get("model") == MODEL \
					and model.get("remote_model", "") == "" and model.get("remote_host", "") == "" \
					and model.get("digest", "") is String and model.get("digest", "").length() == 64 \
					and model.get("size", 0) is float and model.size > 0:
				var payload := _generate_payload()
				if payload.to_utf8_buffer().size() > REQUEST_LIMIT:
					_fail(413, "fatos acima do limite")
					return
				_send("/api/generate", _complete, payload)
				return
	_fail(503, "modelo local %s indisponível" % MODEL)


func _generate_payload() -> String:
	return JSON.stringify({
		"model": MODEL, "stream": false, "think": false, "keep_alive": "2m",
		"options": {"num_ctx": 2048, "num_predict": TOKEN_LIMIT, "temperature": 0},
		"format": Routine.output_schema(_facts.eligible),
		"system": "Suggest one garden routine preview. Choose an eligible target. "
			+ "Use descanso only for descansar, preferencia only for a category with weight > 0.5, "
			+ "or variedade for a target with at least one other completion since its last visit "
			+ "or no recent record. Use boost 0.03 and ttl 20. Return only the JSON object.",
		"prompt": JSON.stringify(_facts),
	})


func _complete(data: Dictionary) -> void:
	var response: Variant = data.get("response")
	var tokens: Variant = data.get("eval_count")
	if not data.get("done") is bool or not data.done or data.get("done_reason") != "stop" \
			or data.has("error") or data.get("model") != MODEL or not response is String \
			or not tokens is float or tokens < 1 or tokens > TOKEN_LIMIT or tokens != floorf(tokens):
		_fail(502, "resposta Ollama incompleta ou inválida")
		return
	if response.to_utf8_buffer().size() > Routine.MAX_BYTES:
		_fail(413, "proposta acima do limite")
		return
	_facts = {}
	finished.emit(_ticket, 200, response)


func _fail(code: int, reason: String) -> void:
	cancel()
	failure = reason
	finished.emit(_ticket, code, "")
