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
	t.check(loaded.best == 200, "the best score is saved and loaded")
	t.check(loaded.score == 0 and loaded.round == 0, "a run score is not loaded: every run starts at 0")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))

	var missing := ScoreKeeper.new("user://does_not_exist.cfg")
	t.check(missing.load_saved() != OK and missing.score == 0, "missing file keeps defaults")

	s.reset()
	t.check(s.score == 0 and s.round == 0 and s.best == 0, "reset clears everything")

	var b := ScoreKeeper.new("")
	t.check(not b.batch_done(), "no batch done at round 0")
	for n in 9:
		b.add_knockoff()
	t.check(not b.batch_done() and b.batch_end() == 10, "9 rounds: not done, batch ends at 10")
	b.add_knockoff()
	t.check(b.batch_done() and b.round == 10, "10 rounds fill a batch")
	b.add_knockoff()
	t.check(not b.batch_done() and b.batch_end() == 20, "11 rounds: next batch ends at 20")
	for n in 9:
		b.add_knockoff()
	t.check(b.batch_done() and b.round == 20, "20 rounds fill the second batch")
