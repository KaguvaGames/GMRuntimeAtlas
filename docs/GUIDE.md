# GMRuntimeAtlas: guide

## What you get

`sprite_add` gives every picture a texture of its own. Each change of texture ends a draw batch, so 500 loaded avatars are 500 batches.
GMRuntimeAtlas gives you the same kind of sprite, puts its picture into a shared texture page in the background, and then points **the same sprite**
at the page. The sprite's id never changes. `draw_sprite`, `sprite_index`, `draw_self`, nine-slice, tiling and collisions go on as before.

```gml
// Create
atlas = atlas_create();
avatar = atlas_sprite_add(atlas, "avatar.png", 1, false, false, 32, 32);

// anywhere, from the next line on
draw_sprite(avatar, 0, x, y);
sprite_index = avatar;

// when it is not needed any more
atlas_sprite_delete(atlas, avatar);
```

There are no `atlas_draw_...` functions, on purpose: drawing parts of a page from GML code was measured, and it gave little or no gain
([MEASUREMENTS.md](MEASUREMENTS.md)). Normal sprites on a shared page are what helps.

## Rules to remember

1. **Delete with `atlas_sprite_delete`**, not `sprite_delete`. On HTML5 `sprite_delete` would delete the whole page. Elsewhere the atlas notices a
   sprite deleted by itself after a while and takes its room back.
2. **Set precise collision masks with `atlas_sprite_collision_mask`.** GameMaker forgets a mask when a sprite gets another page; the atlas sets it again.
   On HTML5 call it right after adding, before the sprite is in a page. Boxes, origin, speed and nine-slice are kept by themselves.
3. **The work is done by `obj_atlas_worker`**, a persistent object that makes itself. After `instance_deactivate_all` activate it again
   (`instance_activate_object(obj_atlas_worker)`), or call `atlas_update` yourself.
4. Draw your sprites so that those from the same page follow each other. A font, a shape or a sprite of another texture in between ends the batch.

## Making an atlas

### `atlas_create([options])`
Returns the atlas. `options` is a struct; leave out what you don't need:

| Option | Default | Meaning |
|---|---|---|
| `page_size` | 2048 | Largest page, a power of two. 2048 is safe on every device; 4096 works on nearly all of today's |
| `start_size` | 256 | Size of a new page. It doubles when it is full, up to `page_size` |
| `padding` | 2 | Pixels around each picture that repeat its edge, so that neighbours never shine through |
| `trim` | `true` | Leave out empty borders. Size and origin of the sprite stay as they were |
| `budget` | 2 | Milliseconds of work per step. One piece of work can take longer than that |
| `auto_repack` | `true` | Pack again when deleted pictures left so many holes that a whole page can be saved |

### `atlas_destroy(atlas)`
Deletes the atlas, its pages **and all its sprites**.

### `atlas_exists(atlas)`
Is it an atlas that was not destroyed?

## Adding pictures

All of these return a sprite. The last argument is an optional `callback(sprite, shared)`. It runs once, when the sprite has its final place: `shared` is
`true` when it is in a page and `false` when it stays on its own or could not be loaded (`atlas_sprite_get_state` tells which).

| Function | Source |
|---|---|
| `atlas_sprite_add(atlas, fname, imgnumb, removeback, smooth, xorig, yorig, [callback])` | A file or web address, animated strips too. Arguments as in `sprite_add` |
| `atlas_sprite_add_ext(atlas, fname, imgnumb, xorig, yorig, [callback])` | The same, read and unpacked outside the game's thread, as `sprite_add_ext` does |
| `atlas_sprite_add_buffer(atlas, buffer, imgnumb, xorig, yorig, [callback], [offset], [size])` | A png, jpg or gif file in a buffer. The buffer can be deleted straight after |
| `atlas_sprite_create_from_surface(atlas, surface, x, y, w, h, removeback, smooth, xorig, yorig, [callback])` | A surface. Arguments as in `sprite_create_from_surface` |
| `atlas_sprite_create_from_frames(atlas, sprites, xorig, yorig, [callback])` | An array of sprites: all their frames become one animation. The first gives the size |
| `atlas_sprite_duplicate(atlas, sprite, [callback])` | A copy of any sprite, also one of the game's own |
| `atlas_add(atlas, sprite, [callback])` | Takes over a sprite that you made with `sprite_add` and so on. It keeps its id |

They return -1 when there is no picture: a missing or broken file, an empty list, a surface that is gone. Web addresses and `_ext` files can only fail
later: then the callback gets `shared = false` and the state is `AtlasState.Failed`.

Don't give `atlas_add` a sprite from the game's own resources; copy it with `atlas_sprite_duplicate`.

On HTML5, GameMaker's own `sprite_duplicate` gives an empty picture when the sprite was made from a surface. `atlas_sprite_duplicate` copies it correctly.

**From a web address with your own headers or a cache:** load it with `http_get_file` or `http_request` into a buffer, then
`atlas_sprite_add_buffer`.

## Changing

### `atlas_sprite_replace(atlas, sprite, picture, [callback])`
Gives the sprite another picture, with the size, origin and frames of the sprite `picture`. The game goes on showing the old one until the new one is
in its page. The atlas deletes `picture` afterwards. Returns `false` when `sprite` is not in the atlas or still loading.

```gml
var _new = sprite_add("skin2.png", 1, false, false, 16, 16);
if (sprite_exists(_new)) atlas_sprite_replace(atlas, player_skin, _new);
```

### `atlas_sprite_delete(atlas, sprite)`
Deletes the sprite. Its room is used again for later pictures.

### `atlas_sprite_collision_mask(atlas, sprite, sepmasks, bboxmode, left, top, right, bottom, kind, tolerance)`
`sprite_collision_mask`, remembered by the atlas.

### `atlas_repack(atlas, [callback])`
Packs everything again, the highest pictures first. `callback(atlas)` runs when it is done. Sprites keep their ids and can be drawn the whole time.
For some seconds old and new pages exist side by side, so it needs more memory.

## Asking

| Function | Returns |
|---|---|
| `atlas_is_ready(atlas)` | Is all work done? |
| `atlas_has_sprite(atlas, sprite)` | Is the sprite in this atlas? |
| `atlas_sprite_get_state(atlas, sprite)` | `AtlasState.Loading`, `Waiting`, `Placed`, `Shared`, `Alone` or `Failed`; `undefined` for a stranger |
| `atlas_sprite_get_page(atlas, sprite)` | Number of its page, -1 while it has its own texture |
| `atlas_get_sprites(atlas)` | All its sprites |
| `atlas_get_stats(atlas)` | `sprites`, `shared`, `alone`, `working`, `failed`, `pages`, `filled` (0 to 1), `texture_bytes`, `surface_bytes`, `memory_bytes`, `longest_ms` (the most time one update took) |
| `atlas_is_supported()` | Can sprites share pages here? `false` only in a browser build whose runner this version does not know. Everything works then too, just without the speed |

## Work and time

| Function | |
|---|---|
| `atlas_update(atlas, [ms])` | Works for some milliseconds. Behind a loading screen call it with a larger number |
| `atlas_flush(atlas)` | Does all waiting work now. The page textures are still loaded by GameMaker itself, so `atlas_is_ready` turns true a few steps later |
| `atlas_free_surfaces(atlas)` | Frees the working copies of the pages. They are made again when the atlas changes |

## Names, saving, loading

| Function | |
|---|---|
| `atlas_sprite_set_name(atlas, sprite, name)` | A name for finding the sprite again, also after loading |
| `atlas_sprite_get_name(atlas, sprite)` | `""` when it has none |
| `atlas_find(atlas, name)` | The sprite, or -1 |
| `atlas_save(atlas, path)` | `<path>.json`, `<path>_0.png`, ... Returns the number of sprites, or -1 when the atlas is not ready. Not on HTML5 |
| `atlas_load(atlas, path, [callback])` | Adds a saved atlas. Returns its sprites in the saved order, `[]` when the files are missing or damaged |

Loading skips packing and needs one picture per page instead of one per sprite. The atlas that loads needs the same `padding` and at least the same `page_size`.
The json is checked completely before anything is made, as it may come from a player. Until the page is ready, loaded sprites have the right size but are empty.

## Looking at the pages

`atlas_draw_page(atlas, index, x, y, w, h, [boxes])` draws a page, with `boxes` also the frame of each picture (orange) and the free holes (blue).

## What is not possible

- **Turned pictures.** Packers for finished atlases turn pictures by 90 degrees to save room. GameMaker's sprites can't be drawn back from that.
- **Mip maps.** Pages have none, so pictures drawn much smaller than they are flicker the same way as with `sprite_add`.
- **A picture larger than `page_size`** stays on its own. All frames of one sprite must fit on one page together.
- **A page is drawn and read as a whole.** A change makes a new texture for the page it is on. Several changes are collected, but changing pictures
  every frame is the wrong use: draw those from a surface.

## How it works

Pictures are composed on a surface. Surfaces can vanish and can't be the texture of a sprite, so the game sees a copy:

- **Everywhere but HTML5:** the pixels go to a buffer, in bands of 128 rows over several steps, and `texturegroup_add` makes a texture group from it.
  `sprite_assign` points your sprite at the group's. GameMaker loads the texture from the buffer again whenever it has to.
- **HTML5** has no `texturegroup_add`. There the page is a sprite, and a small piece of JavaScript points the texture entries of your sprites at it. It
  first proves on a sprite of known size that it understands the runner's data; when it does not, everything stays in separate textures.

A changed page is made beside the old one, and the sprites move when it is ready, so no frame shows something half done.
