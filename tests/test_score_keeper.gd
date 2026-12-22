extends RefCounted
## Points, rounds, best score and saving.

const TMP := "user://test_score.cfg"


func run(t) -> void:
	var s := ScoreKeeper.new("")
	s.add_knockoff()
	t.check(s.score == 100 and s.round == 1 and s.best == 100, "knock-off gives +100")
	s.add_ai_crossed()
	t.check(s.score == 50 and s.round == 2, "crossing gives -50")
	t.check(s.best == 100, "best keeps the highest score")
	s.add_ai_crossed()
	s.add_ai_crossed()
	t.check(s.score == -50, "score can go negative")

	var saved := ScoreKeeper.new(TMP)
	saved.add_knockoff()
	saved.add_knockoff()
	saved.add_ai_crossed()
	t.check(saved.save() == OK, "save succeeds")
	var loaded := ScoreKeeper.new(TMP)
	t.check(loaded.load_saved() == OK, "load succeeds")
	t.check(loaded.score == 150 and loaded.round == 3 and loaded.best == 200, "save and load round trip")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))

	var missing := ScoreKeeper.new("user://does_not_exist.cfg")
	t.check(missing.load_saved() != OK and missing.score == 0, "missing file keeps defaults")

	s.reset()
	t.check(s.score == 0 and s.round == 0 and s.best == 0, "reset clears everything")
