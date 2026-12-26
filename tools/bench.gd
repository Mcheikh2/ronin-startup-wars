## Benchmarks, run from the project folder. Nothing is estimated: every number is measured here.
##
## The simulation's weekly tick, headless (bot decisions timed apart from the tick itself):
##   godot --headless --path . -s res://tools/bench.gd -- --sim [--games=30]
##
## Frame time of the live game screen in a real window. A company of the tour seed is played to
## week 170 (the tour's late company), then the clock runs at the fastest speed: every frame animates
## the office, and four times a second a week passes and the screen is updated. Vsync is off so the
## numbers show the cost of a frame, not the monitor's refresh rate. The team tab is open unless
## --tab=<1 to 7> names another:
##   godot --path . --resolution 1600x900 -s res://tools/bench.gd -- --frames [--seconds=12] [--tab=3]
##
## What each tab costs for that same late company, headless: a full build (the controls, then the
## frame that lays them out), and the weekly update after one more week has been played (the team
## and news tabs update their rows in place; the other tabs are built again):
##   godot --headless --path . -s res://tools/bench.gd -- --tabs
extends SceneTree

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const AutoPlayer := preload("res://src/sim/autoplayer.gd")
const SaveCodec := preload("res://src/sim/save_codec.gd")
const Main := preload("res://src/game/main.gd")
const Tour := preload("res://src/game/tour.gd")
const Scratch := preload("res://tests/scratch.gd")

## The benchmark's own settings, records and saves: a new folder in the project's .scratch/, deleted
## at the end, so a benchmark never writes in the game's user folder.
var bench_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--frames"):
		_frames.call_deferred(_arg(args, "--seconds=", 12), clampi(_arg(args, "--tab=", 3), 1, 7) - 1)
	elif args.has("--tabs"):
		_tabs.call_deferred()
	else:
		_sim(_arg(args, "--games=", 30))
		quit(0)


func _arg(args: PackedStringArray, prefix: String, fallback: int) -> int:
	for a in args:
		if a.begins_with(prefix):
			return int(a.get_slice("=", 1))
	return fallback


static func _stats(values: PackedFloat64Array) -> Dictionary:
	var sorted := values.duplicate()
	sorted.sort()
	var total := 0.0
	for v in sorted:
		total += v
	var n := sorted.size()
	return {
		"n": n, "mean": total / maxf(1.0, n),
		"p50": sorted[int(n * 0.50)], "p95": sorted[mini(n - 1, int(n * 0.95))],
		"p99": sorted[mini(n - 1, int(n * 0.99))], "max": sorted[n - 1],
	}


func _sim(games: int) -> void:
	var tick_us := PackedFloat64Array()
	var bot_us := PackedFloat64Array()
	var started := Time.get_ticks_usec()
	for g in games:
		var sim := CompanySim.new()
		sim.new_game(5000 + g, g % 3, "Bench Co", g % T.TRAIT_COUNT)
		var bot := AutoPlayer.new(AutoPlayer.Policy.BALANCED, 5000 + g)
		var safety := 0
		while sim.outcome == CompanySim.Outcome.NONE and sim.week < T.MAX_WEEKS and safety < T.MAX_WEEKS * 3:
			safety += 1
			var t0 := Time.get_ticks_usec()
			var guard := 0
			while sim.has_pending_card() and guard < 8:
				sim.resolve_card(bot.choose(sim))
				guard += 1
			if sim.outcome != CompanySim.Outcome.NONE or sim.has_pending_card():
				continue
			bot.act(sim)
			var t1 := Time.get_ticks_usec()
			sim.tick()
			var t2 := Time.get_ticks_usec()
			bot_us.append(float(t1 - t0))
			tick_us.append(float(t2 - t1))
	var wall := float(Time.get_ticks_usec() - started) / 1.0e6
	var tick := _stats(tick_us)
	var dec := _stats(bot_us)
	print("[bench] Godot %s, %s, %d games, %d simulated weeks in %.2f s" % [Engine.get_version_info()["string"], OS.get_processor_name(), games, int(tick["n"]), wall])
	print("[bench] sim tick (one week)  mean %.1f us  p50 %.1f  p95 %.1f  p99 %.1f  max %.1f" % [tick["mean"], tick["p50"], tick["p95"], tick["p99"], tick["max"]])
	print("[bench] bot decisions        mean %.1f us  p50 %.1f  p95 %.1f  p99 %.1f  max %.1f" % [dec["mean"], dec["p50"], dec["p95"], dec["p99"], dec["max"]])


## A game controller with its own files, showing the tour's company at week 170.
func _late_game() -> Array:
	bench_dir = Scratch.make("bench")
	DirAccess.make_dir_recursive_absolute(bench_dir + "/saves")
	SaveCodec.save_dir = bench_dir + "/saves"
	var main := Main.new()
	main.settings.path = bench_dir + "/settings.cfg"
	main.records.path = bench_dir + "/records.json"
	main.settings.autosave = false
	root.add_child(main)
	var sim := CompanySim.new()
	sim.new_game(Tour.SEED, Tour.MARKET, Tour.COMPANY, Tour.FOUNDER)
	var bot := AutoPlayer.new(AutoPlayer.Policy.BALANCED, Tour.SEED)
	while sim.week < Tour.LATE_WEEK and sim.outcome == CompanySim.Outcome.NONE:
		bot.step(sim)
	while sim.has_pending_card():
		sim.resolve_card(bot.choose(sim))
	main._begin(sim, false)
	return [main, sim, bot]


func _tabs() -> void:
	var made := _late_game()
	var main: Main = made[0]
	var sim: CompanySim = made[1]
	for i in 5:
		await process_frame
	var g = main.game()
	print("[bench] Godot %s, %s, week %d, %d people, %d headlines" % [Engine.get_version_info()["string"], OS.get_processor_name(), sim.week, sim.staff.count(), sim.news.size()])
	for tab in 7:
		g.open_tab(tab)
		await process_frame
		await process_frame
		var build := PackedFloat64Array()
		var layout := PackedFloat64Array()
		for k in 5:
			var t0 := Time.get_ticks_usec()
			g._rebuild_tab(true)
			var t1 := Time.get_ticks_usec()
			await process_frame
			var t2 := Time.get_ticks_usec()
			build.append(float(t1 - t0) / 1000.0)
			layout.append(float(t2 - t1) / 1000.0)
			await process_frame
		var b := _stats(build)
		var l := _stats(layout)
		print("[bench] tab %d %-8s build median %.1f ms (max %.1f), next frame median %.1f ms (max %.1f)" % [tab + 1, g.TAB_NAMES[tab], b["p50"], b["max"], l["p50"], l["max"]])
	# The weekly update: one more week is played (by the bot, on the company itself), then the tab
	# is brought up to date the way the running clock does it.
	var bot: AutoPlayer = made[2]
	print("[bench] weekly update, from week %d" % sim.week)
	for tab in 7:
		g.open_tab(tab)
		await process_frame
		await process_frame
		var update := PackedFloat64Array()
		var after := PackedFloat64Array()
		for k in 5:
			bot.step(sim)
			var t0 := Time.get_ticks_usec()
			g._rebuild_tab()
			var t1 := Time.get_ticks_usec()
			await process_frame
			var t2 := Time.get_ticks_usec()
			update.append(float(t1 - t0) / 1000.0)
			after.append(float(t2 - t1) / 1000.0)
			await process_frame
		var u := _stats(update)
		var a := _stats(after)
		print("[bench] tab %d %-8s update median %.1f ms (max %.1f), next frame median %.1f ms (max %.1f)" % [tab + 1, g.TAB_NAMES[tab], u["p50"], u["max"], a["p50"], a["max"]])
	print("[bench] at the end: week %d, %d people, %d headlines" % [sim.week, sim.staff.count(), sim.news.size()])
	await _finish(main)


func _frames(seconds: int, tab: int) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var made := _late_game()
	var main: Main = made[0]
	var sim: CompanySim = made[1]
	var bot: AutoPlayer = made[2]
	main.game().open_tab(tab)
	print("[bench] tab %d open" % (tab + 1))
	for i in 30:
		await process_frame
	main.set_speed(3)
	var deltas := PackedFloat64Array()
	var weeks_before := sim.week
	var last := Time.get_ticks_usec()
	var started := last
	var held := ""
	while Time.get_ticks_usec() - started < seconds * 1000000:
		await process_frame
		var now := Time.get_ticks_usec()
		deltas.append(float(now - last) / 1000.0)
		last = now
		# Cards stop the clock; answer them with the number keys, as the bot would, so it keeps running.
		if not held.is_empty():
			Input.action_release(held)
			held = ""
		elif main.sim != null and main.sim.has_pending_card():
			held = "rsw_tab_%d" % (bot.choose(main.sim) + 1)
			Input.action_press(held)
		if main.sim == null or main.sim.outcome != CompanySim.Outcome.NONE:
			break
	var s := _stats(deltas)
	var played := (main.sim.week if main.sim != null else weeks_before) - weeks_before
	print("[bench] Godot %s, %s, renderer %s, window %s, vsync off" % [Engine.get_version_info()["string"], OS.get_processor_name(), RenderingServer.get_video_adapter_name(), str(DisplayServer.window_get_size())])
	print("[bench] %d frames in %.1f s while %d weeks were played at the fastest speed (%d people in the office)" % [int(s["n"]), float(Time.get_ticks_usec() - started) / 1.0e6, played, main.sim.staff.count() if main.sim != null else 0])
	print("[bench] frame time  mean %.2f ms  p50 %.2f  p95 %.2f  p99 %.2f  max %.2f  (mean %.0f fps)" % [s["mean"], s["p50"], s["p95"], s["p99"], s["max"], 1000.0 / maxf(0.001, float(s["mean"]))])
	var over_60 := 0
	var over_30 := 0
	for d in deltas:
		if d > 1000.0 / 60.0:
			over_60 += 1
		if d > 1000.0 / 30.0:
			over_30 += 1
	print("[bench] frames slower than 16.7 ms: %d; slower than 33.3 ms: %d" % [over_60, over_30])
	await _finish(main)


## Closes the game, deletes the benchmark's scratch folder and quits.
func _finish(main: Main) -> void:
	main.audio.stop_all()
	main.queue_free()
	for i in 3:
		await process_frame
	await create_timer(0.25).timeout
	SaveCodec.save_dir = SaveCodec.DEFAULT_SAVE_DIR
	if not bench_dir.is_empty():
		Scratch.remove_tree(bench_dir)
	quit(0)
