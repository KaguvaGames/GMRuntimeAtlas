# Hand-over

## Where things are

| | |
|---|---|
| `scripts/GMRuntimeAtlas` | Every public function |
| `scripts/GMRuntimeAtlas_atlas` | One atlas: queues, trimming, choosing a page, moving sprites, packing again |
| `scripts/GMRuntimeAtlas_pages` | One page and how a new generation of it is made (idle, read, describe, make, load, move) |
| `scripts/GMRuntimeAtlas_packer` | The rectangle packer: a skyline and a list of holes. Numbers only |
| `scripts/GMRuntimeAtlas_file` | Saving and loading |
| `scripts/GMRuntimeAtlas_core` | Drawing state, `sprite_assign` and what it loses, the HTML5 calls |
| `extensions/GMRuntimeAtlasWeb` | JavaScript: changes the texture entries of sprites |
| `tools/make_project.py`, `tools/make_demo_yy.py` | Write all .yy files. The code files are written by hand |

## What the runtime does, found by trying (2024.14.4.268)

- `texturegroup_add` takes a raw buffer: u32 `0x20574152`, s32 width, s32 height, s32 0, then RGBA rows. The buffer must live as long as the group. The group
  is ready a frame later at the earliest (`texturegroup_status_fetched`); drawing before that shows garbage.
- `sprite_assign(mine, group_sprite)` makes my sprite share the group's texture and keeps its id. It also overwrites origin, speed, bounding box and nine-slice,
  and turns a precise mask into a rectangle. `__atlas_assign` puts all of that back.
- Deleting a group that a sprite still points to shows garbage. So the new group is made beside the old one.
- `texturegroup_add` searches the whole sprite table for every sprite: 800 sprites take about 1 ms in a new game and 20 ms when the game has 2000 or more.
- `draw_sprite_part` refuses sprites with nine-slice. `__atlas_nine_off` and `__atlas_nine_on` go around it.
- HTML5 has no `texturegroup_add`. `sprite_get_texture` there returns an object that holds the sprite's live texture entry. Its field names are shortened in a
  finished game but keep their order; `runtime_atlas_web_test` checks that on a 24 x 40 sprite before anything is changed. `sprite_delete` deletes the
  texture on the graphics card, so shared sprites are detached first.
- `array_concat` with one argument is an error.

## Surfaces that vanish while a page is made

A page is drawn in slices, so a surface that vanishes at every third step never got finished on a slow machine. `lost` counts this; from the third loss on,
`step` draws and reads the page in one go. `atlas_update` always does at least one piece of work and starts with the pages every second time: a short budget
may be slow, but nothing starves. The suite "surface loss" runs with a budget of 0 to keep that true.

## After a new GameMaker version

Run the self-test on HTML5 first: `sharing possible 1` in its first line means the JavaScript still fits. 0 means every picture stays separate: nothing breaks, but
nothing gets faster. Then look at the field order in `Storage.js` of the HTML5 runner.

Three things about the web runner that cost time:

- The runner may put a sprite on the graphics card only when it is drawn for the first time, so `__atlas_can_share` draws its test sprite once before it asks.
- The graphics card's texture sits in an object whose fields are made with `Object.defineProperties`. `for in` does not list them; use
  `Object.getOwnPropertyNames`.
- A freed surface's number goes to the next new surface at once, also to one of the game. A page only accepts a surface of the size it made itself
  (`has_surface`) and forgets a lost one in every update. Never use a kept surface after `surface_exists` alone.
- Without sharing, a replaced picture still uses the texture of the sprite it came from. `_entry.held` keeps that sprite until the next replace or delete.

## Ideas not done

- Pages that are only added to could keep a small "new pictures" page and merge it later. That would make the 20 ms step rarer on very full pages.
- Drop-in names (`sprite_add` replaced by a macro) were left out: they would also catch sprites that should stay alone.
