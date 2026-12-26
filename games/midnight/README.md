# Midnight

A New Year countdown over a sleeping town: ten, nine, ... one, then rockets, and the new year written in sparks.
It runs in a terminal, in 24-bit colour, two pixels to a character cell, written in pure Crush.

```sh
crush-run run --time --max-steps unlimited --max-wall-ms unlimited --max-output 1000000000 \
    games/midnight/midnight.crush
```

It runs for 26 seconds at 20 frames a second, then gives the shell back. You need a terminal with 24-bit colour
(most do: kitty, WezTerm, iTerm2, GNOME Terminal, Windows Terminal) and at least 96 columns by 28 rows for the
default size.

| option | default | |
|---|---|---|
| `--seed N` | 2027 | the town, the stars and every rocket |
| `--year N` | 2027 | the year the sparks write |
| `--fps N` | 20 | frames a second; `0` draws as fast as it can |
| `--size WxH` | 96x56 | the picture in pixels; it takes W columns and H/2 rows |
| `--headless` | | no picture: a digest line each second, then the summary |
| `--until N` | | stop after tick N (20 ticks a second; the show is 520) |

Why the flags: `--time` because the frames are paced with `time.sleep` (the grant covers the whole program);
`--max-steps` and `--max-wall-ms` because a show is longer than the default quotas; `--max-output` because a show
writes about 11 MB of escapes, and crush-run stops a program at 1 MB by default.

## Same seed, same show

The show keeps its own time in ticks, 20 a second, whatever `--fps` is, and draws with integers only: positions and
speeds in 1/256 pixel, colours as `0xRRGGBB`, randomness from one LCG seeded by `--seed`, no trigonometry
(a burst picks its speeds inside a disc by rejection). So the same seed gives the same frames on every machine, at
any frame rate. The clock is read only to pace the frames.

## canvas.crush

The picture is a small library you can use in your own programs. It needs **no capabilities**: every function
returns a value and the caller writes it.

```crush
import canvas { canvas, set, add, lighten, fade, rgb, render, render_diff, copy }

let cv = canvas(80, 48)                // 80 x 48 pixels: 80 columns, 24 rows
set(cv, 10, 10, rgb(255, 200, 40))
add(cv, 11, 10, rgb(60, 20, 0))        // light adds; each channel stops at 255
lighten(cv, 12, 10, rgb(0, 0, 255))    // the brighter of the two, channel by channel
fade(cv, 7, 8)                         // every pixel to 7/8 of itself: trails
io.write(render(cv))                   // the whole picture
io.write(render_diff(prev, cv))        // only the cells that changed
```

Each cell shows the upper half block `▀`, coloured with the top pixel as foreground and the bottom one as
background. `render_diff` sends a cursor move only where a run of changed cells breaks and a colour only when it
changes. Also: `get`, `clear`, `fill`, `copy`, `mix_add`, `scale`, `lerp`, `luma`, `render_plain` (one character a
cell, for pipes) and `digest` (a number for the picture, for tests).

## Tests

```sh
games/midnight/test.sh          # CRUSH_RUN=/path/to/crush-run to choose the binary
```

- `canvas.crush` needs no grants (`crush-run caps`).
- `test_canvas.crush`: the colour helpers and drawing calls, and the renderers proven on a small virtual terminal
  written in the test: after `render`, a blank terminal shows the canvas; after `render_diff(prev, next)`, a terminal
  showing `prev` shows `next`, on random pictures and on every single-pixel change of a 4x4.
- The show, headless, against golden digests for three seeds and sizes; the same seed twice gives the same show and
  another seed does not.

Runs on crush-run 0.13.0 and 0.15.5 (both checked with `test.sh`). `crush-run run` writes each `io.write` at once, so no flush is needed.
