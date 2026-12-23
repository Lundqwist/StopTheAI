class_name Hud
extends CanvasLayer
## Score, round, AI skill and cannon count, plus the round result banner.


func show_state(score: ScoreKeeper, skill: float, cannons: int, max_cannons: int) -> void:
	%Score.text = "Score %d" % score.score
	%Best.text = "Best %d" % score.best
	%Round.text = "Round %d / %d" % [score.round + 1, score.batch_end()]
	%Skill.value = skill * 100.0
	%Cannons.text = "Cannons %d / %d" % [cannons, max_cannons]


## "Level 2: S-bend".
func show_level(index: int, level_name: String) -> void:
	%Level.text = "Level %d: %s" % [index + 1, level_name]


func show_banner(text: String) -> void:
	%Banner.text = text
	%Banner.visible = true


func hide_banner() -> void:
	%Banner.visible = false
