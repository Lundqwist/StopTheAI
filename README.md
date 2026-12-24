# StopTheAI

A 3D game made in Godot 4.7. An AI runner tries to cross a platform. You see the platform from above and place cannons beside it. The cannons shoot balls at the AI to knock it off (left click places a cannon, right click removes one). The AI learns from the balls and gets better at avoiding them. Knock it off to gain points; if it crosses, you lose points.

Graphics are built with Blender 5.3 from scripts in `tools/blender/`.

## Tools

- Godot 4.7.1 (mono build), run as `godot` (launcher in `~\.local\bin`)
- Blender 5.3, installed in `C:\Program Files\Blender Foundation\Blender 5.3`

## Commands

```
godot --path .                                              # run the game
godot --headless --path . --import                          # import assets
godot --headless --path . --check-only --script res://scripts/main.gd   # parse check
godot --headless --path . --script res://tests/run_tests.gd # run tests
godot --headless --path . --quit-after 300                  # smoke run
```

## Models

The models in `assets/models/` are built by `tools/blender/build_assets.py` (platform, runner with walk cycle, cannon, ball, mortar shell, shield wall, plus the scenery: boulders, grass, flowers, pipes, boilers, chimneys, towers, lamps, cogs and airships; the detailed steampunk parts come from `steam_parts.py`, with 45,000 to 320,000 triangles per model. Importing them in Godot takes a few minutes the first time). To rebuild them after changing the script:

```
powershell tools\build_assets.ps1      # finds Blender, or set the BLENDER environment variable
godot --headless --path . --import
```

## Look and layout

All text sits in brass-bordered panels from `assets/ui/steampunk_theme.tres`, placed by containers so nothing overlaps (the HUD panels wrap onto a second row in a narrow window). `tests/test_layout.gd` checks at 1280x720 and 1024x600, with the longest texts, that no two texts overlap and everything stays on screen, for the HUD, the run-end dialog, the pause menu and the main menu.

## Barriers (wall sections)

A level can have wall sections, listed under `"barriers"` in its definition in `scripts/logic/levels.gd`: `{"s": distance along the track, "length": along it, "from": offset, "to": offset, "height": metres}`, offsets measured sideways from the centre line (positive to the left of the walking direction). One inside the half width is a wall on the path, one outside it is a wall beside the path. Walls follow bends, stop balls, cannons cannot be placed within 0.5 m of one, and a cannon with a wall between it and the AI holds fire (the mortar's shells fly over). `TrackDef.free_band` gives the widest gap the AI can walk through at a place.

## Camera

In the build phase the camera looks straight down at the track so cannons are placed with the mouse. When the run starts it follows the AI: the mouse swings the view round it (the mouse is captured), W and S zoom, A and D turn and Q and E tilt. F switches to a free camera and back: the mouse looks around, W A S D fly along the view, Q and E go down and up and Shift is three times faster. Tab frees the mouse (and captures it again), Esc pauses (the mouse is free in the pause menu and the run-end dialog). The free camera stays within 15 m of the level and between 1.5 and 30 m high. The code is `scripts/game_camera.gd`.

## Highscores

The game is stand-alone: no login, no network and no helper program. The main menu shows the top 10 runs on this computer (date, score, rounds and difficulty), kept in `highscores.cfg` in the game's user folder. When a run ends with Done the score is added if it makes the list; a score of 0 or less never does. The list logic is in `scripts/logic/highscores.gd`.

## Cannons

Cannons do not fire in a steady rhythm: after each shot the wait is the cannon's cooldown times a random factor from 1.0 to 1.6.

The normal cannon knocks the AI off. The machine gun (from level 2) never pushes: each hit only slows the AI's walking, each hit takes 24% of its speed, hits add up to at most 70% and fade in about a second and a half, so a steady stream of fire slows it a lot. The AI does not try to dodge the gun's bullets. The mortar (from level 3) throws slow shells with an area knock-off.

## The AI's skills

The AI can roll. When even its best dodge would not save it from a hit that is under 0.3 s away, it rolls sideways toward the middle of the track for 0.4 s; nothing can hit it while it rolls (balls and mortar blasts pass harmlessly). A roll needs a cooldown: 4.5 s at difficulty 1, down to 2.5 s at difficulty 10, and it starts every round ready.

The AI can also put up a wall. When three or more balls are about to arrive together (0.3 to 1.0 s away), or its best dodge cannot keep its safe margin, it puts a 2.4 m wall 1.1 m from itself toward the balls. The wall stops balls (and gun bullets) for 3.5 s; the AI itself walks through it and mortar shells fly over it. A wall needs a cooldown: 8 s at difficulty 1, down to 5 s at difficulty 10. The wall comes first, the roll is the last resort when a hit is under 0.3 s away.

## Difficulty

The main menu has a difficulty slider from 1 to 10 (kept for next time). The points for knocking the AI off (100) and the penalty for letting it across (-50) are multiplied by x1.0 at difficulty 1 up to x5.0 at difficulty 10 in equal steps, and the AI starts the run more careful (up to 90% of the way to its caps) and learns up to three times as much from every hit. It also has more ways to dodge (eleven sideways steps, a sprint speed). The highscore list shows ", difficulty N" after the rounds for scores above 1. The scale is in `scripts/logic/difficulty.gd`; the AI's part is `AIBrain.set_difficulty`.

## Levels

The game has ten levels: 1 Straight, 2 S-bend, 3 Zig-zag, 4 Bridge, 5 Gatehouse (a slalom of walls on the path), 6 Pipeworks (an S-bend with pillars), 7 Boiler Yard (wide, with blocks to weave between), 8 Hairpin (a U-turn with a wall between the legs), 9 Narrows (very narrow, with long walls beside it) and 10 Foundry Gauntlet (the zig-zag with walls on the path and at the corners). Walls on the path always leave a gap of at least 0.8 m, and the AI looks 3 m ahead and steers through it. When the AI gets across (the player failed) the game moves to the next level and the player gets one more cannon for the rest of the run (a run starts with 4). When the AI is knocked off the same level is played again. After the last level it starts again at level 1. On a new level the cannons are cleared.

Before every run there is a build phase: the AI waits on the blue pad while you place cannons (left click), move them (drag a cannon) or remove them (right click), and you press Start (or Space) to begin. While the AI walks the cannons are locked. The build phase comes at the start of a game, on every new level, and after "10 more rounds" (then the cannons stay and can be moved). A knock-off in the middle of ten rounds just goes on to the next round.

Kinds of cannon (choose with the buttons or the keys 1, 2, ... in the build phase): the normal cannon, and from level 2 on a machine gun (one per run): it fires five shots a second, with a little aim error, short range, and each shot pushes and teaches the AI much less than a normal ball, so sustained fire wears it down. From level 3 on there is also a mortar (one per run): every 3.5 seconds it lobs a shell at where the AI will be, which explodes where it lands and throws the AI away from the blast (1.5 m radius), off the platform if it is near an edge. The AI sees the shell coming and tries to get out of the blast, which is why the mortar is best used to cut off its way. Nothing can hurt the AI on the blue pad. The settings of every kind are in `Cannon.KINDS` in `scripts/cannon.gd`; which level unlocks a kind is in `PlacementRules.SPECIAL_UNLOCK_LEVEL`.

A level is a centre line with a width, defined in `scripts/logic/levels.gd`. To add one, add a dictionary to `_definitions()`:

```
{"name": "My level", "points": [Vector2(-10, 0), Vector2(0, 4), Vector2(10, 0)], "half_widths": [2.0, 2.0, 2.0]}
```

Corners are smoothed, the runner starts at the first point and finishes at the last, and the platform, cannon strips, AI and camera follow from it (`scripts/logic/track_def.gd` turns the definition into a track, `scripts/track_view.gd` builds the platform). Keep two parts of the track at least `2 x half width + 1` metres apart; `tests/test_track.gd` checks that for every level.

## Sounds

All sound effects are generated by `tools/make_sounds.py` (plain synthesised tones and noise, written to `assets/sounds/`). No third-party audio is used. Rebuild with `python tools/make_sounds.py`.

## Windows export

Needs the Godot 4.7.1 export templates (Editor > Manage Export Templates, or unzip the `.tpz` into `%APPDATA%\Godot\export_templates\4.7.1.stable.mono`).

```
godot --headless --path . --export-release "Windows Desktop" build/StopTheAI.exe
```

`build/` is not committed.

## Install package

```
powershell -ExecutionPolicy Bypass -File packaging\build-windows.ps1 -Version 1.0.0.0
```

Runs the tests, exports the game and makes a signed MSIX in `build/windows/`, with the public certificate and `INSTALL.txt`, plus a zip of the game that runs without installing. It needs the Windows SDK and the `CN=Lundqwist` signing certificate. The logos are rendered by `tools/blender/render_logo.py`.

## Layout

`scenes/` scenes, `scripts/` game code, `scripts/logic/` pure logic (testable without scenes), `tests/` headless tests, `assets/models/` exported models, `tools/blender/` Blender build scripts.

## License

Copyright (c) 2026 Bjarne Lundqwist. All rights reserved.
