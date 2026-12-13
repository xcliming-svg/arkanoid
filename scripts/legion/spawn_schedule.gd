extends RefCounted
## Immutable schedule expansion. The consumer owns admissions and reservations.
var _events: Array[Dictionary] = []
var _cursor: int = 0
var _duration: int = 0

func configure(stage: Dictionary) -> void:
	_events.clear()
	_cursor = 0
	_duration = int(stage.duration)
	var segment_index := 0
	for g: Dictionary in stage.segments:
		var k := 0
		var at := int(g.start)
		# Request cutoff may precede the HUD/combat segment end.
		var request_end := int(g.get("request_end", g.end))
		while at < request_end:
			var troops: Array[Dictionary] = []
			var item_index := 0
			for t: Dictionary in g.troops:
				if not t.once or k == 0:
					var item := t.duplicate(true)
					item["key"] = "%d:%d:%d:%d" % [int(stage.id), segment_index, k, item_index]
					troops.append(item)
				item_index += 1
			_events.append({"at": at, "segment": segment_index, "repeat_index": k, "formation": g.formation, "troops": troops})
			k += 1
			at += int(g.interval)
		segment_index += 1

func drain_until(elapsed: float) -> Array[Dictionary]:
	var due: Array[Dictionary] = []
	# Even if a tick crosses D, all requests strictly before D are accounted for.
	while _cursor < _events.size() and float(_events[_cursor].at) <= elapsed and int(_events[_cursor].at) < _duration:
		due.append(_events[_cursor].duplicate(true))
		_cursor += 1
	return due

func count() -> int:
	return _events.size()
