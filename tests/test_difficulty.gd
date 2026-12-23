extends RefCounted
## The difficulty slider: points, the AI's start, the menu and the list.


func run(t) -> void:
	# The scale: x1 at level 1, x5 at level 10, equal steps, never outside.
	t.check(is_equal_approx(Difficulty.multiplier(1), 1.0) and is_equal_approx(Difficulty.multiplier(10), 5.0), "x1.0 to x5.0")
	var rising := true
	for d in range(2, 11):
		if Difficulty.multiplier(d) <= Difficulty.multiplier(d - 1):
			rising = false
	t.check(rising, "every step pays more")
	t.check(is_equal_approx(Difficulty.multiplier(0), 1.0) and is_equal_approx(Difficulty.multiplier(99), 5.0), "out of range is clamped")
	t.check(Difficulty.points(100, 1) == 100 and Difficulty.points(-50, 1) == -50, "level 1 is the old points")
	t.check(Difficulty.points(100, 10) == 500 and Difficulty.points(-50, 10) == -250, "level 10 pays five times, and costs five times")
	t.check(Difficulty.points(100, 4) == 233 and Difficulty.points(-50, 4) == -117, "in between the points are rounded")
	t.check(Difficulty.label(4) == "Difficulty 4 - points x2.3", "the label says level and multiplier")

	# The score keeper scales both sides.
	var keeper := ScoreKeeper.new("")
	t.check(keeper.knockoff_points() == 100 and keeper.crossed_points() == -50, "a keeper starts at the old points")
	keeper.difficulty = 10
	keeper.add_knockoff()
	keeper.add_ai_crossed()
	t.check(keeper.score == 500 - 250 and keeper.round == 2, "difficulty 10 scores 500 and -250")

	# The AI starts smarter and learns faster.
	var easy := AIBrain.new(1)
	var hard := AIBrain.new(1)
	hard.set_difficulty(10)
	easy.set_difficulty(1)
	t.check(easy.dodge_margin == AIBrain.MARGIN_START and easy.reaction_time == AIBrain.REACTION_START and easy.skill() == 0.0, "difficulty 1 is the plain start")
	t.check(hard.dodge_margin > easy.dodge_margin and hard.reaction_time > easy.reaction_time and hard.skill() > 0.4, "difficulty 10 starts careful (skill %.2f)" % hard.skill())
	t.check(hard.dodge_margin <= AIBrain.MARGIN_CAP and hard.reaction_time <= AIBrain.REACTION_CAP, "but not above the caps")
	var e0 := easy.dodge_margin
	var h0 := hard.dodge_margin
	easy.record_hit(Vector3(0, 0.85, 0))
	hard.record_hit(Vector3(0, 0.85, 0))
	t.check(hard.dodge_margin - h0 > easy.dodge_margin - e0, "a hit teaches the hard AI more")
	for i in 300:
		hard.record_dodge()
	t.check(is_equal_approx(hard.dodge_margin, hard.margin_floor) and hard.margin_floor > AIBrain.MARGIN_START, "dodging never relaxes it below its difficulty's start")

	# The menu: a slider that is remembered, with a label.
	var menu: Control = load("res://scenes/menu.tscn").instantiate()
	menu.save_path = ""
	Difficulty.level = 1
	t.root.add_child(menu)
	await t.process_frame
	var slider: HSlider = menu.get_node("%Difficulty")
	var label: Label = menu.get_node("%DifficultyLabel")
	t.check(slider.min_value == 1 and slider.max_value == 10 and slider.step == 1 and slider.value == 1, "the menu has a slider from 1 to 10")
	t.check(label.text == "Difficulty 1 - points x1.0", "starting at difficulty 1")
	slider.value = 7
	t.check(Difficulty.level == 7 and label.text == "Difficulty 7 - points x3.7", "moving the slider changes the level and the label")
	menu.queue_free()
	await t.process_frame

	# The choice is saved and read back.
	var file := "user://test_settings_%d.cfg" % Time.get_ticks_usec()
	Difficulty.path = file
	Difficulty.level = 9
	t.check(Difficulty.save() == OK, "the choice can be saved")
	Difficulty.level = 1
	t.check(Difficulty.load_saved() == OK and Difficulty.level == 9, "and is read back")
	DirAccess.remove_absolute(file)
	Difficulty.path = ""
	Difficulty.level = 1

	# The game uses the chosen level: points, banner, AI start and what is sent to LunaLounge.
	Difficulty.level = 10
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.skip_build_phase = true
	main.round_pause = 0.1
	t.root.add_child(main)
	await t.physics_frame
	var runner: AIRunner = main.get_node("AIRunner")
	t.check(main.difficulty == 10 and main.score.difficulty == 10 and runner.brain.learn_rate > 1.9, "the game starts at the chosen difficulty")
	runner.place_at_progress(runner.track.length() - AIRunner.FINISH_GAP - 0.05)
	for i in 5:
		await t.physics_frame
	t.check(main.score.score == -250, "being crossed costs 250 at difficulty 10")
	t.check("-250" in main.get_node("Hud").get_node("%Banner").text, "and the banner says so")
	main.queue_free()
	await t.physics_frame
	Difficulty.level = 1

	# What goes to LunaLounge and what comes back.
	FakeLounge.install('{"name":"Luna","token":"abc"}')
	await Lounge.refresh_login()
	t.check(await Lounge.submit_score(900, 10, 6) == "", "a score with a difficulty is sent")
	var sent = JSON.parse_string(Lounge.transport.calls_to("POST")[0][3])
	t.check(sent["difficulty"] == 6.0 and sent["score"] == 900.0, "the request body has the difficulty")
	var list = LoungeApi.parse_scores('{"entries":[{"name":"Luna","score":2500,"rounds":10,"pirate":false,"difficulty":5},'
		+ '{"name":"Max","score":300,"rounds":10,"pirate":false}]}')
	t.check(list[0]["difficulty"] == 5 and list[1]["difficulty"] == 1, "the list keeps the difficulty, 1 when the server sends none")
	t.check(LoungeApi.rounds_text(list[0]) == "10 rounds, difficulty 5" and LoungeApi.rounds_text(list[1]) == "10 rounds", "the row says the difficulty only above 1")
