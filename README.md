# GMRuntimeAtlas

Pictures loaded while the game runs (mods, avatars, skins, user levels) share texture pages, in GameMaker. You get a normal sprite back, and it stays the
same sprite the whole time.

```gml
// Create
atlas = atlas_create();
avatar = atlas_sprite_add(atlas, "avatar.png", 1, false, false, 32, 32);

// Draw: nothing new to learn
draw_sprite(avatar, 0, x, y);
```

## When to use it

**A good choice for:**

- Games that load hundreds of pictures while running, such as mods, avatars, skins and player levels.
- Web games on slow phones: 500 loaded pictures went from 35 to 17 ms a frame in a slowed browser.
- Keeping your drawing code: you get a normal sprite and use draw_sprite as always.

**Better with something else:**

- A few dozen loaded pictures: sprite_add is enough, and the gain would be small.
- Pictures you already have when you build the game: put them in the project, and GameMaker packs them by itself.
- A picture that changes every frame: draw it on a surface, because each change here makes a whole texture page again.

## Do you need it?

`sprite_add` gives every picture its own texture, and every change of texture ends a draw batch. Drawing them takes this many milliseconds per frame:

| Pictures on screen | Separate | With this library |
|---|---|---|
| 100 | 1.11 | 0.92 |
| 500 | 2.67 | 1.72 |
| 2000 | 8.34 | 4.08 |

(Windows, GeForce GTX 1050, VM. In a browser the gain is larger: with the CPU slowed 4 times, like a cheap phone, 500 pictures went from 35 to 17 ms and 2000 from
89 to 25 ms. Everything measured is in [docs/MEASUREMENTS.md](docs/MEASUREMENTS.md).)

**With a few dozen loaded pictures you don't.** From some hundreds on it is worth it. If all pictures are known beforehand, put them in the project: GameMaker packs them itself.

## Quick start

1. Copy from `source/GMRuntimeAtlas_gml` into your project: the folder `GMRuntimeAtlas` with its scripts, its three shaders, `obj_atlas_worker` and the
   extension `GMRuntimeAtlasWeb` (a small JavaScript file, only used on HTML5).
2. `atlas_create()` once, then `atlas_sprite_add` instead of `sprite_add`.
3. Delete with `atlas_sprite_delete`, and set precise masks with `atlas_sprite_collision_mask`.

[docs/GUIDE.md](docs/GUIDE.md) explains every function.

## What it does

| | Functions |
|---|---|
| Files, web addresses, animated strips | `atlas_sprite_add`, `atlas_sprite_add_ext` |
| png, jpg and gif in a buffer; surfaces; lists of frames; other sprites | `atlas_sprite_add_buffer`, `_create_from_surface`, `_create_from_frames`, `_duplicate`, `atlas_add` |
| Change a picture behind a sprite, delete one and use its room again | `atlas_sprite_replace`, `atlas_sprite_delete` |
| Precise collision masks that survive | `atlas_sprite_collision_mask` |
| Pack again without holes, also by itself | `atlas_repack` |
| Save the finished pages as png and json, load them without packing | `atlas_save`, `atlas_load` |
| Work in slices, or all at once behind a loading screen | `atlas_update`, `atlas_flush`, `atlas_is_ready` |
| Numbers and a view of the pages | `atlas_get_stats`, `atlas_draw_page` |

Empty borders are left out, edges are repeated around each picture, colours and transparency are copied bit by bit. Surfaces may vanish at any time.

**Limits**

- Pictures are not turned to save room, pages have no mip maps, and a picture larger than a page stays alone.
- A change makes the texture of its page again. That is fine for a new avatar, wrong for something that changes every frame.
- GameMaker needs about 20 microseconds for each sprite of a page that is made again, when the game has some thousand sprites. That piece can't be
  split: a page with 800 pictures costs one step of up to 20 ms after a change on the Mac mini M1 and the Windows test computer, and 60 to 70 ms when that computer is busy.
- On HTML5 a page is copied in one piece, which took up to 110 ms for a large page in the test. Add many pictures there behind a loading screen.
- The atlas keeps a copy of its pages in memory, plus a surface while it works: 16 MB each for a full page of 2048 x 2048.

## Other ways

[Collage](https://github.com/tabularelf/Collage) by TabularElf (MIT) packs at run time too, into pages that you draw with its own functions. It can't delete single
pictures yet, and its coming version 1.0 leaves HTML5. GameMaker's own `texturegroup_add` makes sprites from a picture that is packed already; this library uses it.

## Demo

`source/GMRuntimeAtlas_gml/GMRuntimeAtlas.yyp`, for GameMaker LTS 2026 / 2024.14:

- **Crowd**: 100, 500 or 2000 pictures made in code. Switch between the atlas and separate sprites, with the frame time and the number of texture changes.
- **Avatars**: tap one for a new face, or open a picture of your own on a computer. The sprite stays the same.
- **Texture pages**: what is where, and how full.

## Tests

The demo tests itself with `GMRUNTIMEATLAS_AUTOTEST=1` (in a browser `?atlas_autotest=1`, on phones the macro `ATLAS_AUTOTEST`) and writes
`gmruntimeatlas_autotest_log.txt` in the save folder. It draws every picture twice, from the atlas and from a separate sprite, and compares all pixels: also
while pages are being made, with surfaces thrown away at every third step, and through 700 steps of random adding and deleting.

### Results, 2026-12-20 (real phones 2026-12-22)

| Platform | Result | 1000 pictures packed, 2 ms per step | Longest step |
|---|---|---|---|
| Windows 10, GTX 1050 | pass, 7925 checks | 6.8 s | 17 ms |
| macOS, Mac mini M1 | pass, 8694 checks | 2.0 s | 15 ms |
| Linux, Ubuntu 24.04 in a virtual machine | pass, 6761 checks | 12.1 s | 31 ms |
| iOS simulator | pass, 7968 checks | 16.3 s | 178 ms |
| HTML5, Edge on a laptop | pass, 7473 checks | 4.9 s | 110 ms |
| Android emulator, Android 15 on a Mac mini M1 | pass, 8311 checks | 2.7 s | 7 ms |
| iPhone 13 (real phone) | pass, 7672 checks | 11.7 s | 66 ms |
| Pixel 9, Android 17 (real phone) | pass, 8590 checks | 3.3 s | 9 ms |

Linux and the simulator ran on computers that were busy with other builds, so their times are upper limits. The game was never stopped for longer than
the step in the last column, but those steps are visible as a hitch: load large amounts behind a loading screen.

The number of checks differs because some are made in every step until the work is done.

With filtering, scaling and turning, the largest difference to the separate sprite was 2 of 255 (rounding). Without filtering there was none.

| Command | Where |
|---|---|
| `tools/windows/run_windows.ps1` (`-Shots` for pictures of the demo) | Windows, logged in. `run_task.ps1` runs it from SSH |
| `bash tools/mac/run_mac.sh` | macOS |
| `bash tools/mac/ios_build.sh`, then `bash tools/mac/ios_sim.sh` (`AUTOTEST=1`) | iOS simulator, on a Mac with Xcode |
| `bash tools/linux/run_linux.sh <folder of the Linux build>` | Linux |
| `tools/windows/apk.ps1 -Autotest` | Android APK |
| `tools/build_web.ps1`, then `node tools/web_run.mjs <site> <out> --query atlas_autotest=1 --until RESULT=` | HTML5, in headless Edge |
| `tests/measure/run_windows.ps1` (`-Library` for the library's own sprites), `tests/measure/run_library_web.sh` | The measurements |

**Not tried yet:** other real phones (older or slower ones), the compiled (YYC) output, consoles, Opera GX, Firefox and Safari, web addresses of a real server, and `atlas_load` on HTML5.

## Building

Nothing to build. `python tools/make_demo_yy.py` writes the project files again after a script was added.

## Support

GMRuntimeAtlas is free, also in games that you sell (see the licence). If it helps your game, you can support Kaguva Games
on Ko-fi: https://ko-fi.com/kaguva. Tips pay for new extensions and test devices. They are never required.

## Licence

GMRuntimeAtlas: free to use, also in games you sell. Your game's credits must say "Uses GMRuntimeAtlas by Kaguva Games". See [LICENSE](LICENSE).
