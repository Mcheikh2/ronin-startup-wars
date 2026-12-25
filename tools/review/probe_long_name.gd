## Reviewer probe (verify agent, wave 1): does the longest company name the setup screen allows
## (28 characters, wide letters) still fit every screen? The same measurement as the UI fit test,
## at 100% and 80%. In a real window it also saves a picture of each screen into <out>.
##
##   godot --headless --path . -s res://tools/review/probe_long_name.gd -- --out=<abs folder>
##   godot --path . --resolution 1600x900 -s res://tools/review/probe_long_name.gd -- --out=<abs folder>
extends SceneTree

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const SaveCodec := preload("res://src/sim/save_codec.gd")
const AutoPlayer := preload("res://src/sim/autoplayer.gd")
const Main := preload("res://src/game/main.gd")

var base := ""
var main: Main
var problems := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			base = a.get_slice("=", 1)
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func fits(where: String) -> void:
	await frames(3)
	var canvas: Vector2 = root.get_visible_rect().size
	var found := [0.0, "", 0.0, ""]
	_reach(main, found)
	var ok := float(found[0]) <= canvas.x + 1.0 and float(found[2]) <= canvas.y + 1.0
	if not ok:
		problems += 1
	print("%-34s %s  right %d (%s)  bottom %d (%s)" % [where, "fits" if ok else "OVERFLOWS", int(found[0]), str(found[1]).left(70), int(found[2]), str(found[3]).left(70)])
	# In a real window, keep a picture of each screen to look at.
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_png(base.path_join(where.replace(" ", "-").replace("(", "").replace(")", "").replace("%", "pc") + ".png"))


func _reach(node: Node, found: Array) -> void:
	if node is Control:
		var c := node as Control
		if not c.is_visible_in_tree():
			return
		var r := c.get_global_rect()
		if r.size.x > 0.5 and r.size.y > 0.5:
			var what := c.get_class()
			if c is Label:
				what += " '%s'" % (c as Label).text.left(40)
			elif c is Button:
				what += " '%s'" % (c as Button).text.left(40)
			what += " %s" % str(r)
			if r.end.x > float(found[0]):
				found[0] = r.end.x
				found[1] = what
			if r.end.y > float(found[2]):
				found[2] = r.end.y
				found[3] = what
		if c is ScrollContainer:
			return
	for child in node.get_children():
		_reach(child, found)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(base.path_join("saves"))
	SaveCodec.save_dir = base.path_join("saves")
	main = Main.new()
	main.settings.path = base.path_join("settings.cfg")
	main.records.path = base.path_join("records.json")
	root.add_child(main)
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	await frames(3)
	var long_name := "W".repeat(28)
	for s: float in [1.0, 0.8]:
		main.settings.ui_scale = s
		main.settings.apply_display(root)
		var at := " at %d%%" % roundi(s * 100.0)
		main.start_game(4040, 1, long_name, T.Trait.MENTOR, false)
		await frames(3)
		await fits("game screen" + at)
		var bot := AutoPlayer.new(AutoPlayer.Policy.BALANCED, 4040)
		for w in 60:
			while main.sim.has_pending_card():
				main.game().choose_card(bot.choose(main.sim))
			bot.act(main.sim)
			main.advance_week()
			if main.game() == null:
				break
		if main.game() != null:
			for k in 7:
				main.game().open_tab(k)
				await fits("tab %d%s" % [k + 1, at])
			if not main.sim.has_pending_card():
				main.sim.queue_card("friday_push", {"subject": main.sim.staff.uids[0], "rival": -1})
				main.game().show_card()
			await fits("event card" + at)
			while main.sim.has_pending_card():
				main.game().choose_card(0)
			main.open_board()
			await fits("board deck" + at)
			main.close_all_overlays()
			main.sim.cash = -5.0e6
			main.step_week()
			await frames(2)
			await fits("final edition (bankrupt)" + at)
		main.show_menu()
		await frames(2)
	print("problems: %d" % problems)
	main.audio.stop_all()
	main.queue_free()
	await frames(5)
	quit(0)
