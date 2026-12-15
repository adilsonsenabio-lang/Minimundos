extends RefCounted

const Traits := preload("res://prototype/minilife_ai/hybrid/diary/reflection_context.gd")
const ENDPOINT := "http://127.0.0.1:11435/api/generate"
const MODEL := "qwen3:0.6b"
var _http: HTTPRequest
var _callback: Callable
var _allowed: Array[String] = []
var last_ms := 0
var _start := 0

static func parse(envelope: Variant, allowed: Array) -> Dictionary:
	if not envelope is Dictionary or envelope.get("model") != MODEL or envelope.get("done") != true \
			or envelope.get("done_reason") != "stop" or not envelope.get("eval_count") is float or envelope.eval_count < 1:
		return {}
	var raw: Variant = envelope.get("response")
	if not raw is String or raw.to_utf8_buffer().size() > 128:
		return {}
	var strict := RegEx.create_from_string('^\\s*\\{\\s*"[a-z]+"\\s*:\\s*"[a-z]+"\\s*,\\s*"[a-z]+"\\s*:\\s*"[a-z]+"\\s*\\}\\s*$')
	if strict.search(raw) == null:
		return {}
	var pair: Variant = JSON.parse_string(raw)
	if not pair is Dictionary or pair.size() != 2 or not pair.get("olhar") in Traits.LENSES or not pair.get("foco") in allowed:
		return {}
	return pair

func begin(panel: Node, facts: Dictionary, allowed: Array[String], callback: Callable) -> bool:
	if is_instance_valid(_http) or OS.get_environment("MM_V11_OLLAMA") != "verified-loopback" or not panel.life.isolated_profile():
		return false
	_http = HTTPRequest.new()
	_http.use_threads = false
	_http.max_redirects = 0
	_http.body_size_limit = 8192
	_http.timeout = 15.0
	_callback = callback
	_allowed = allowed.duplicate()
	panel.add_child(_http)
	_http.request_completed.connect(_completed, CONNECT_ONE_SHOT)
	var schema := {"type": "object", "additionalProperties": false, "required": ["olhar", "foco"],
		"properties": {"olhar": {"type": "string", "enum": Traits.LENSES}, "foco": {"type": "string", "enum": allowed}}}
	var safe := facts.duplicate(true)
	safe.erase("serial")
	safe.erase("origem")
	var prompt := "Escolha um olhar e um foco para uma reflexão curta sobre um acontecimento confirmado. Considere o traço, a preferência e o estado nativos. Episódio significa olhar para o fato, preferência corresponde a um gosto existente, estado significa como está agora, lembrança só pode ser usada se houver episódio anterior confirmado. Nunca invente fatos, nem proponha ações. JSON somente. " + JSON.stringify(safe)
	var payload := {"model": MODEL, "prompt": prompt, "format": schema, "stream": false, "think": false,
			"keep_alive": "30s", "options": {"temperature": 0.15, "num_predict": 60, "num_ctx": 1024, "num_gpu": 0}}
	_start = Time.get_ticks_msec()
	if _http.request(ENDPOINT, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(payload)) != OK:
		cancel()
		return false
	return true

func _completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	last_ms = Time.get_ticks_msec() - _start
	var done := _callback
	var node := _http
	var allowed := _allowed
	_callback = Callable()
	_http = null
	_allowed = []
	if is_instance_valid(node):
		node.queue_free()
	var pair := parse(JSON.parse_string(body.get_string_from_utf8()), allowed) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else {}
	if done.is_valid():
		done.call(pair)

func cancel() -> void:
	_callback = Callable()
	_allowed = []
	var node := _http
	_http = null
	if is_instance_valid(node):
		node.cancel_request()
		node.queue_free()

