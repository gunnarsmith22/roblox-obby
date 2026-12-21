# Roblox Obby

A 10-stage Roblox obstacle course with checkpoints, a run timer and a leaderboard of best times. Written in Luau, with a small Python tool that builds the level.

## Stages

Warm Up, Balance Beams, Lava Hop, Zigzag Climb, Don't Stop (vanishing platforms), Sweepers (spinning bars), Moving Day (moving platforms), Tower Climb, Laser Hall, The Gauntlet.

## Play it

Open `Obby.rbxlx` in Roblox Studio and press **F5**.

Best times are only saved once the game is published to Roblox. Until then the leaderboard lasts for the current session. To test saving in Studio after publishing, turn on **Enable Studio Access to API Services** in the game's security settings.

## How it works

| Path | What it does |
| --- | --- |
| `src/server/Main.server.luau` | Spawning, checkpoints, timer, leaderboard |
| `src/server/Obstacles.luau` | Behaviour for tagged parts: lava, movers, vanishing platforms, lasers |
| `src/server/BestTimes.luau` | Saves best times |
| `src/client/HUD.client.luau` | On-screen timer and finish screen |
| `src/client/Spinners.client.luau` | Turns the spinning bars and detects hits |
| `src/shared/Config.luau` | Settings to tune |
| `tools/course.py` | The course layout |
| `tools/build.py` | Builds the place file |

- The server decides checkpoints and times, and only accepts the next checkpoint in order.
- Obstacles are ordinary parts with a tag and attributes, so they can be copied and adjusted in Studio.
- The build works out how far a Roblox character can jump and stops if any gap is too long.

## Change it

Edit files in `src/` or `tools/course.py`, then rebuild (Python 3.11, no packages needed):

```
python tools/build.py
```

A rebuild replaces `Obby.rbxlx`, including changes made by hand in Studio. The previous file is kept as `build/Obby.previous.rbxlx`.

## Test it

`python tools/build.py --test` makes `build/ObbyTest.rbxlx`. Open it, press **F5**, and the self-test moves your character through the course and prints PASS or FAIL lines in the Output window.

`python tools/build.py --bot` makes `build/ObbyBot.rbxlx`, where a bot plays the whole course with normal walking and jumping.
