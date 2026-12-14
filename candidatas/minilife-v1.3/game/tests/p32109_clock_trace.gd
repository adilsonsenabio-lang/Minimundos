extends RefCounted
const STREAMS := ["process","physics","draw"]
var zero_us: int
var data := {}
var gaps: Array[Dictionary] = []
func _init(origin_us: int) -> void:
	zero_us = origin_us
	for channel: String in STREAMS:
		data[channel] = PackedInt64Array()
func note(channel: String, absolute_us: int, state: Callable) -> void:
	var relative := absolute_us-zero_us
	var previous: PackedInt64Array = data[channel]
	if relative < 0 or (not previous.is_empty() and relative < previous[-1]):
		return
	if not previous.is_empty():
		var gap := relative - previous[-1]
		if gap > 50000:
			gaps.append({"stream":channel,"from_us":previous[-1],"to_us":relative,"gap_us":gap,
				"over_50_ms":true,"over_100_ms":gap > 100000,"window_at_interval_end":state.call()})
	data[channel].append(relative)
func report() -> Dictionary:
	var raw := {}
	for channel: String in STREAMS:
		raw[channel] = Array(data[channel])
	var entries := []
	for gap: Dictionary in gaps:
		var row := gap.duplicate(true)
		var overlaps := []
		for other: Dictionary in gaps:
			if other.stream != row.stream and mini(row.to_us,other.to_us) > maxi(row.from_us,other.from_us):
				overlaps.append({"stream":other.stream,"from_us":other.from_us,"to_us":other.to_us})
		row.overlapping_long_intervals = overlaps
		entries.append(row)
	return {"clock":"Time.get_ticks_usec","origin_us":zero_us,"unit":"microseconds",
		"timestamps":raw,"long_intervals":entries}
static func window_state(window: Window) -> Dictionary:
	return {"focused":window.has_focus(),"visible":window.visible,
		"minimized":DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_MINIMIZED,
		"can_draw":DisplayServer.window_can_draw(),"mode":DisplayServer.window_get_mode()}
