# Measurements: is a shared page worth it?

Runtime 2024.14.4.268, 2026-12-19. The project is in `tests/measure`. All ways of drawing take turns inside one run, in windows of 0.4 seconds, five
times each. The numbers are the median milliseconds of a frame with vsync off, so they hold GML, driver and graphics card together.

## What the runtime does by itself

| | |
|---|---|
| `sprite_add`, `sprite_create_from_surface`, `sprite_duplicate` | A texture for every sprite |
| `sprite_add` with a strip | Windows: a texture for every **frame**. HTML5: one for the strip |
| `sprite_add_ext` | Loads outside the game's thread. Still a texture for every sprite |
| `sprite_set_speed` | Only the speed of the animation, nothing about textures |
| `texturegroup_add` | Makes sprites that share a texture, from a picture that is already packed, all at once. Not on HTML5 |

## Windows (GeForce GTX 1050, i7-7700HQ, VM)

| Way of drawing | 100 | 500 | 2000 pictures |
|---|---|---|---|
| **Separate sprites**, `draw_sprite` | 2.06 | 8.89 | 13.25 |
| **Same sprites on a shared page**, `draw_sprite` (what the library does) | **1.85** | **3.32** | **5.74** |
| Shared page, GML function with `draw_sprite_general` | 2.04 | 11.23 | 11.40 |
| Shared page, `draw_surface_general` | 1.91 | 10.38 | 9.65 |
| Shared page, vertex buffer filled every frame in GML | 3.46 | 22.18 | 15.57 |
| Shared page, vertex buffer that never changes | 1.85 | 2.26 | 1.67 |

A first run gave 27.0 ms separate against 11.0 ms shared for 2000 pictures. The machine was also building for others, so compare the rows of a column, not the columns.

- **At 100 pictures there is hardly a gain** (10%). With a few dozen loaded pictures you don't need this library.
- **At 500 and 2000 a shared page is 2.3 to 2.7 times as fast**, if the pictures are normal sprites.
- **Draw functions written in GML give that gain away again.** They were up to 14% faster than separate sprites, or slower. That is why this library has none.
- A frozen vertex buffer is fastest of all, for things that never move. That is another tool, and it works with these sprites too.

### The library itself

The demo compares the two ways with the library's own sprites (`GMRUNTIMEATLAS_MEASURE=1`, `tests/measure/run_windows.ps1 -Library`): pictures of 24 to 64
pixels that stand still, six windows of 0.4 seconds each, taking turns. Same computer, with nothing else of ours running on it.

| Median frame, ms | 100 | 500 | 2000 pictures |
|---|---|---|---|
| Separate sprites | 1.11 | 2.67 | 8.34 |
| In the atlas | 0.92 | 1.72 | 4.08 |
| Saved | 0.19 | 0.94 | 4.26 |

2000 of these pictures need two pages.

## In the browser (headless Edge on a laptop, HTML5)

The same comparison in the demo (`index.html?atlas_measure=1`, `tests/measure/run_library_web.sh`), with nothing else of ours running. Edge slowed the CPU 4
times, about what a cheap phone has. The browser's clock only counts whole milliseconds.

| Median frame, ms, CPU slowed 4 times | 100 | 500 | 2000 pictures |
|---|---|---|---|
| Separate sprites | 15 | 35 | 89 |
| In the atlas | 12 | 17 | 25 |
| WebGL draw calls per frame, separate | 204 | 1004 | 4004 |
| WebGL draw calls per frame, in the atlas | 6 | 6 | 64 |

- The gain is larger than on Windows: every change of texture costs JavaScript time too. 500 pictures go from 29 to 59 frames a second, 2000 from 11 to 40.
- With 2000 pictures there are two pages, and the crowd mixes them, so some changes are left: 64 calls instead of 6.
- The runner counts two calls for every separate picture.

At full speed the browser keeps to its limit of 60 pictures a second, and it hands out frames unevenly (the medians jump between 3 and 14 ms, even for 100
pictures). So these numbers are rough. The frames drawn in the same time tell the most:

| CPU at full speed | 100 | 500 | 2000 pictures |
|---|---|---|---|
| Frames drawn, separate | 245 | 206 | 67 |
| Frames drawn, in the atlas | 268 | 259 | 212 |
| 95% of the frames took less than, separate | 17 ms | 17 ms | 59 ms |
| 95% of the frames took less than, in the atlas | 17 ms | 17 ms | 14 ms |

- **Up to 500 pictures a fast computer keeps 60 frames a second either way.** The atlas only matters there on slower devices.
- With 2000 pictures the separate sprites stutter and the atlas does not.

Without the limit of 60 the page was too busy at full speed to load the game, so there is no such number.

### What the work costs

| | ms |
|---|---|
| Read a 2048 x 2048 page back from the graphics card at once | 30 to 32 |
| A band of 128 rows of it | 2.4 to 3.6 |
| `texturegroup_add` with 2000 sprites | 8.4 |
| From there until the texture is ready | about 20, outside the game's steps |
| 2000 `sprite_assign` | 27 |
| 2000 `sprite_duplicate`, to compare | 1862 |

So a page is read in bands and sprites are moved in slices.
