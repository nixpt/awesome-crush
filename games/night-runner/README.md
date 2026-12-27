# Night Runner

Run the rooftops of a sleeping town at night. Space (or the up arrow) jumps, and holding it jumps
higher; lanterns are 50 points each; Escape quits. While the title is up, a pilot plays behind it.

```bash
crush-gui run games/night-runner/night_runner.crush --ui --time --backend noonoo -- --seed 2027
```

## How it is built

Three files, and only one of them touches the outside world:

| File | What it is | Needs |
|------|------------|-------|
| `night.crush` | The world: roofs, the runner, lanterns, the rules, a digest, and a pilot. One input a tick (is jump held?). Integers only, one seeded LCG. | nothing |
| `night_view.crush` | The picture: `page(game, mode, best)` returns the whole page as HTML. It reads the game and changes nothing; the stars and the far skyline come from the seed through their own generator. | nothing |
| `night_runner.crush` | The window: keys in, one tick every 33 ms, `ui.render(page(...))` out. The clock only paces the ticks. | `--ui`, `--time` |

So the same seed and the same keys give the same run, tick for tick, whatever the window does, and
everything except the window can be tested with plain `crush-run`.

The rules that keep it fair:

- A press is remembered for 5 ticks, and a runner who has just run off an edge can still jump for
  5 ticks: a slightly early or late key still counts.
- Holding jump while rising halves gravity: a tap is about 72 px high, a long press about 140 px.
- The speed climbs from 6 to 12 px a tick. Gaps grow with it but stay well inside one held jump,
  and roofs grow too, because even the shortest hop is about 24 ticks in the air.
- Clipping a roof's edge, or running into a taller one, ends the run; so does falling between roofs.

The pilot (`pilot` in `night.crush`) jumps near each edge and holds only while letting go would land
short of the next roof. It sees only what is on screen and plays through the same `step` as you. In
the tests it runs 6000 ticks (over three minutes) on eight seeds without falling.

## Checks

```bash
CRUSH_RUN=/path/to/crush-run games/night-runner/test.sh
```

- `night.crush` and `night_view.crush` need no grants; the window asks for the clock and `ui.*` only.
- `test_night.crush`: 20 checks: determinism, the pilot on eight seeds, tap and held jump heights,
  the early-press and late-press windows (and that a late press doesn't work forever), the edge and
  the fall, a lantern taken once, and the view (it changes nothing, draws the runner where the
  world has it, the same game gives the same page, the right banner for each mode).
- Golden runs of `sim.crush` (the game with no window): the pilot on two seeds and a fixed key
  pattern, digest every 100 ticks.

`sim.crush` is also how to look at a run: `--seed N --pilot`, or `--keys "xxxx......"` (jump held on
each `x`, repeating), `--ticks N`, `--every N`, `--debug`.

Runs on crush-run 0.13 and later. The window needs a `crush-gui` with the noonoo backend (key-up
events, `ui.next_event(timeout_ms)`) and with imports in `crush-gui run`.
