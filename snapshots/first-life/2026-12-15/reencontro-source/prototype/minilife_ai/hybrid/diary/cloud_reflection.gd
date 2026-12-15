extends RefCounted
const Contract := preload("res://prototype/minilife_ai/hybrid/diary/cloud_memory_contract.gd")
const SETTING := "MINILIFE_REFLECTION_GATEWAY"
const BRIDGE_URL := "MINILIFE_BRIDGE_URL"
const BRIDGE_TICKET := "MINILIFE_BRIDGE_TICKET"
var _http: HTTPRequest
var _callback := Callable()
var _offered: Array = []

static func endpoint() -> String:
	var value := OS.get_environment(SETTING).strip_edges()
	# No redirects, userinfo, ports, queries, fragments, or IP literals.
	var https := RegEx.create_from_string("^https://[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?(?:\\.[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?)+/api/minilife/reflection$")
	if value.length() > 220 or https.search(value) == null:
		return ""
	var host := value.trim_prefix("https://").get_slice("/", 0)
	return "" if host.is_valid_ip_address() else value

static func parse_response(raw: String, offered: Array) -> Dictionary:
	if raw.to_utf8_buffer().size() > 300:
		return {}
	var data: Variant = JSON.parse_string(raw)
	if not data is Dictionary or data.size() != 4 or data.get("source") != "cloud" \
			or not data.get("provider") is String or not data.get("model") is String or not data.has("memory_id"):
		return {}
	var safe_name := RegEx.create_from_string("^[A-Za-z0-9_.-]{1,48}(/[A-Za-z0-9_.-]{1,48})?$")
	if safe_name.search(data.provider) == null or safe_name.search(data.model) == null:
		return {}
	var choice := Contract.parse(JSON.stringify({"memory_id": data.memory_id}), offered)
	if choice.is_empty():
		return {}
	return {"provider":data.provider,"model":data.model,"memory_id":choice.memory_id}

func begin(panel: Node, facts: Dictionary, history: Array, callback: Callable) -> bool:
	if is_instance_valid(_http) or not panel.life.isolated_profile():
		return false
	var url := endpoint()
	var options := TLSOptions.client()
	var headers: PackedStringArray = ["Content-Type: application/json"]
	var local_bridge := OS.get_environment(BRIDGE_URL)
	if not local_bridge.is_empty():
		var loopback := RegEx.create_from_string("^https://127[.]0[.]0[.]1:[0-9]{4,5}/api/minilife/reflection$")
		var ticket := OS.get_environment(BRIDGE_TICKET)
		var ticket_re := RegEx.create_from_string("^[a-f0-9]{64}$")
		if loopback.search(local_bridge) == null or ticket_re.search(ticket) == null:
			return false
		var fixture := OS.get_environment("MINIMUNDOS_FIRST_LIFE_TEST_ROOT")
		var cert := X509Certificate.new()
		if cert.load(fixture.path_join("bridge/localhost.crt")) != OK:
			return false
		url = local_bridge
		options = TLSOptions.client(cert)
		headers.append("X-MiniLife-Trial: " + ticket)
	if url.is_empty():
		return false
	var offer := Contract.build(facts,history)
	if offer.is_empty() or offer.memorias.is_empty():
		return false
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.max_redirects = 0
	_http.timeout = 8.0
	_http.body_size_limit = 2048
	_http.set_tls_options(options)
	_callback = callback
	_offered = offer.memorias.duplicate(true)
	panel.add_child(_http)
	_http.request_completed.connect(_completed, CONNECT_ONE_SHOT)
	if _http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(offer)) != OK:
		cancel()
		return false
	return true

func _completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var choice := parse_response(body.get_string_from_utf8(), _offered) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else {}
	var done := _callback
	cancel()
	if done.is_valid():
		done.call(choice)

func cancel() -> void:
	_callback = Callable()
	_offered = []
	var node := _http
	_http = null
	if is_instance_valid(node):
		node.cancel_request()
		node.queue_free()

