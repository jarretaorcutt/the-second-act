class_name SoundBank
extends Node
## Plays the code-made sounds of data/sounds.json. Cues render on worker threads
## at start (a cue asked for before it is ready renders on the spot). Positioned
## sounds pan with the camera; ambience loops crossfade. Buses: SFX (with the
## playhouse's reverb), Ambience and UI, all under Master.

const VOICES := 16
const BUSES := {"SFX": -2.0, "Ambience": -9.0, "UI": -6.0}

var recipes: Dictionary = {}
var streams: Dictionary = {}
var muted := false
var _tasks: Dictionary = {}
var _mutex := Mutex.new()
var _pending: Dictionary = {}
var _queue: Array = []
var _voices: Array[AudioStreamPlayer3D] = []
var _flat: Array[AudioStreamPlayer] = []
var _next := 0
var _next_flat := 0
var _last_variant: Dictionary = {}
var _amb: Array[AudioStreamPlayer] = []
var _amb_now := ""
var _amb_index := 0


static func load_recipes() -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sounds.json"))
	return (data as Dictionary).get("sounds", {}) if data is Dictionary else {}


func _ready() -> void:
	recipes = load_recipes()
	_make_buses()
	for i in VOICES:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		p.panning_strength = 0.6
		p.max_polyphony = 1
		add_child(p)
		_voices.append(p)
	for i in 6:
		var f := AudioStreamPlayer.new()
		f.bus = "SFX"
		add_child(f)
		_flat.append(f)
	for i in 2:
		var a := AudioStreamPlayer.new()
		a.bus = "Ambience"
		a.volume_db = -60.0
		add_child(a)
		_amb.append(a)
	if OS.has_feature("web"):
		# The browser build is single-threaded and too slow to synthesize the
		# sounds while playing, so tools/build_web.sh renders them ahead of time
		# into res://audio/baked/. Any cue missing there renders a cue a frame.
		for cue in recipes:
			var baked := _baked(String(cue))
			if baked.is_empty():
				_queue.append(cue)
			else:
				_pending[cue] = baked
		set_process(not _queue.is_empty())
		return
	set_process(false)
	for cue in recipes:
		var id := WorkerThreadPool.add_task(_render_cue.bind(String(cue)), false, "sound " + String(cue))
		_tasks[cue] = id


func _process(_delta: float) -> void:
	while not _queue.is_empty():
		var cue := String(_queue.pop_front())
		if streams.has(cue) or _pending.has(cue):
			continue
		_render_cue(cue)
		return
	set_process(false)


func _exit_tree() -> void:
	for cue in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[cue])
	_tasks.clear()


func _make_buses() -> void:
	for bus in BUSES:
		if AudioServer.get_bus_index(bus) >= 0:
			continue
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus)
		AudioServer.set_bus_send(i, "Master")
		AudioServer.set_bus_volume_db(i, float(BUSES[bus]))
		if bus == "SFX":
			var verb := AudioEffectReverb.new()
			verb.room_size = 0.62
			verb.damping = 0.55
			verb.spread = 0.8
			verb.wet = 0.16
			verb.dry = 1.0
			verb.predelay_msec = 40.0
			AudioServer.add_bus_effect(i, verb)
		if bus == "Ambience":
			var lp := AudioEffectLowPassFilter.new()
			lp.cutoff_hz = 2400.0
			AudioServer.add_bus_effect(i, lp)


## The takes of one cue rendered at build time (web build only), or [] if any
## is missing.
func _baked(cue: String) -> Array:
	var r: Dictionary = recipes[cue]
	var n := maxi(1, int(r.get("variants", 1)))
	var out: Array = []
	for v in n:
		var path := "res://audio/baked/%s.ogg" % (cue if n == 1 else "%s_%d" % [cue, v + 1])
		if not ResourceLoader.exists(path):
			return []
		var s := load(path) as AudioStreamOggVorbis
		if s == null:
			return []
		s.loop = bool(r.get("loop", false))
		out.append(s)
	return out


## Renders every take of one cue (runs on a worker thread).
func _render_cue(cue: String) -> void:
	var r: Dictionary = recipes[cue]
	var takes: Array = []
	for v in maxi(1, int(r.get("variants", 1))):
		takes.append(Synth.to_stream(Synth.render(r, v), bool(r.get("loop", false))))
	_mutex.lock()
	_pending[cue] = takes
	_mutex.unlock()


func _takes(cue: String) -> Array:
	if streams.has(cue):
		return streams[cue]
	_mutex.lock()
	var ready: Variant = _pending.get(cue)
	_mutex.unlock()
	if ready == null:
		if _tasks.has(cue):
			WorkerThreadPool.wait_for_task_completion(_tasks[cue])
			_tasks.erase(cue)
			_mutex.lock()
			ready = _pending.get(cue)
			_mutex.unlock()
		elif recipes.has(cue):
			_render_cue(cue)
			ready = _pending.get(cue)
	if ready == null:
		return []
	streams[cue] = ready
	return ready


func is_ready() -> bool:
	_mutex.lock()
	var n := _pending.size()
	_mutex.unlock()
	return n >= recipes.size()


func _pick(cue: String) -> AudioStream:
	var takes := _takes(cue)
	if takes.is_empty():
		return null
	var i := randi() % takes.size()
	if takes.size() > 1 and i == int(_last_variant.get(cue, -1)):
		i = (i + 1) % takes.size()
	_last_variant[cue] = i
	return takes[i]


## Plays a cue at a point in the world (panned from the camera), or unplaced.
func play(cue: String, at: Variant = null, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if muted or cue.is_empty():
		return
	var s := _pick(cue)
	if s == null:
		push_warning("No sound '%s'." % cue)
		return
	if at is Vector3:
		var p := _voices[_next]
		_next = (_next + 1) % _voices.size()
		p.stop()
		p.stream = s
		p.global_position = at
		p.volume_db = volume_db
		p.pitch_scale = pitch
		p.play()
	else:
		var f := _flat[_next_flat]
		_next_flat = (_next_flat + 1) % _flat.size()
		f.stop()
		f.bus = String(recipes.get(cue, {}).get("bus", "SFX"))
		f.stream = s
		f.volume_db = volume_db
		f.pitch_scale = pitch
		f.play()


func ui(cue: String) -> void:
	if muted or cue.is_empty():
		return
	var f := _flat[_next_flat]
	_next_flat = (_next_flat + 1) % _flat.size()
	f.stop()
	f.bus = "UI"
	f.stream = _pick(cue)
	f.volume_db = 0.0
	f.pitch_scale = 1.0
	f.play()


## Crossfades to an ambience loop ("" for silence).
func ambience(cue: String, seconds: float = 2.5) -> void:
	if cue == _amb_now:
		return
	_amb_now = cue
	var old := _amb[_amb_index]
	_amb_index = (_amb_index + 1) % 2
	var now := _amb[_amb_index]
	var tw := create_tween().set_parallel(true)
	tw.tween_property(old, "volume_db", -60.0, seconds)
	if not cue.is_empty() and not muted:
		now.stream = _pick(cue)
		now.volume_db = -60.0
		now.play()
		tw.tween_property(now, "volume_db", 0.0, seconds)


func set_muted(on: bool) -> void:
	muted = on
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), on)


## Writes every take of every cue as a .wav file (for listening outside the game).
func export_all(dir: String) -> int:
	DirAccess.make_dir_recursive_absolute(dir)
	var n := 0
	for cue in recipes:
		var takes := _takes(String(cue))
		for i in takes.size():
			var name := String(cue) + ("" if takes.size() == 1 else "_%d" % (i + 1))
			(takes[i] as AudioStreamWAV).save_to_wav(dir.path_join(name + ".wav"))
			n += 1
	return n
