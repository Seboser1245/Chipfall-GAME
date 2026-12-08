extends SceneTree

## FPS-over-time probe: prints one sample per second so shader warm-up,
## thermal ramps and real steady-state cost are visible separately.

var _main: Node
var _t0: int = 0
var _next: int = 1
var _gs: Node
var _unlocked: bool = false


func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_main = ps.instantiate()
	root.add_child(_main)
	_gs = root.get_node_or_null("GameState")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	print("ADAPTER gpu=", RenderingServer.get_video_adapter_name(),
		" vsync=", DisplayServer.window_get_vsync_mode())
	_t0 = Time.get_ticks_msec()


func _process(_delta: float) -> bool:
	var elapsed := Time.get_ticks_msec() - _t0
	if elapsed >= _next * 1000:
		print("PERF_T t=%ds fps=%.1f" % [_next, Engine.get_frames_per_second()])
		_next += 1
		if _next == 11 and not _unlocked:
			_unlocked = true
			if _gs != null:
				_gs.call("set_magnet_unlocked", true)
			print("PERF_TOOL unlocked")
		if _next > 15:
			quit()
	return false
