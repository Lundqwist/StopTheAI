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

The models in `assets/models/` are built by `tools/blender/build_assets.py` (platform, runner with walk cycle, cannon, ball). To rebuild them after changing the script:

```
powershell tools\build_assets.ps1      # finds Blender, or set the BLENDER environment variable
godot --headless --path . --import
```

## Layout

`scenes/` scenes, `scripts/` game code, `scripts/logic/` pure logic (testable without scenes), `tests/` headless tests, `assets/models/` exported models, `tools/blender/` Blender build scripts.

## License

Copyright (c) 2026 Bjarne Lundqwist. All rights reserved.
