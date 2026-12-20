/// Second round: can a sprite made by hand (stable id) be moved onto a shared page with sprite_assign, and what comes with it?

function probe_shape(_w, _h)
{
    var _s = surface_create(_w, _h);
    surface_set_target(_s);
    draw_clear_alpha(c_black, 0);
    draw_set_colour(c_yellow);
    draw_triangle(0, 0, _w, 0, 0, _h, false);
    draw_set_colour(c_white);
    surface_reset_target();
    return _s;
}

function probe_mask_text(_sprite)
{
    var _i = sprite_get_info(_sprite);
    return "bbox " + string([_i.bbox_left, _i.bbox_top, _i.bbox_right, _i.bbox_bottom]) + " type " + string(_i.type) + " mask frames " + string(_i.num_subimages) + " rot " + string(_i.rotated_bounds);
}

/// Which of 64 x 64 points does the precise mask hit? (16 wanted 1: upper left triangle, 48 wanted 0)
function probe_hits(_sprite)
{
    sprite_index = _sprite; x = 100; y = 100; image_xscale = 1; image_yscale = 1; image_angle = 0;
    return [collision_point(110, 110, obj_measure, true, false) != noone, collision_point(155, 155, obj_measure, true, false) != noone, collision_point(155, 155, obj_measure, false, false) != noone];
}

function probe_one()
{
    var _s = probe_shape(64, 64);
    p = {};
    p.hand = sprite_create_from_surface(_s, 0, 0, 64, 64, false, false, 5, 6);
    sprite_collision_mask(p.hand, false, 0, 0, 0, 0, 0, bboxkind_precise, 0);
    measure_log("P precise before: " + probe_mask_text(p.hand) + " hits " + string(probe_hits(p.hand)));
    var _page = surface_create(256, 256);
    surface_set_target(_page); draw_clear_alpha(c_black, 0); surface_reset_target();
    surface_copy(_page, 64, 64, _s);
    p.raw = web ? -1 : measure_raw_page(_page);
    surface_free(_page); surface_free(_s);
    if (web) return;
    var _bits = [];
    for (var _y = 0; _y < 64; _y++) for (var _x = 0; _x < 64; _x++) array_push(_bits, _x + _y < 64 ? 1 : 0);
    texturegroup_add("probe_1", p.raw, { sprites: {
        probe_plain: { width: 64, height: 64, xoffset: 5, yoffset: 6, frames: [{ x: 64, y: 64, w: 64, h: 64 }] },
        probe_mask: { width: 64, height: 64, xoffset: 5, yoffset: 6, bbox_kind: bboxkind_precise, bbox_left: 0, bbox_top: 0, bbox_right: 63, bbox_bottom: 63, mask: _bits, frames: [{ x: 64, y: 64, w: 64, h: 64 }] },
        probe_crop: { width: 64, height: 64, xoffset: 5, yoffset: 6, frames: [{ x: 70, y: 72, w: 20, h: 24, x_offset: 6, y_offset: 8, crop_width: 20, crop_height: 24 }] },
        probe_anim: { width: 64, height: 64, frame_speed: 3, frame_type: spritespeed_framespersecond, frames: [{ x: 64, y: 64, w: 64, h: 64 }, { x: 0, y: 0, w: 64, h: 64 }, { x: 64, y: 64, w: 64, h: 64 }] },
        probe_nine: { width: 64, height: 64, frames: [{ x: 64, y: 64, w: 64, h: 64 }], nineslice: { left: 10, right: 11, top: 12, bottom: 13 } } } });
    texturegroup_load("probe_1", true);
    p.raw2 = -1;
}

function probe_two()
{
    if (web) return;
    var _plain = asset_get_index("probe_plain"), _mask = asset_get_index("probe_mask");
    measure_log("P status " + string(texturegroup_get_status("probe_1")) + " (3 = fetched)");
    measure_log("P group sprite without mask info: " + probe_mask_text(_plain) + " hits " + string(probe_hits(_plain)));
    measure_log("P group sprite with mask bits: " + probe_mask_text(_mask) + " hits " + string(probe_hits(_mask)));
    sprite_collision_mask(_plain, false, 0, 0, 0, 0, 0, bboxkind_precise, 0);
    measure_log("P sprite_collision_mask on a group sprite: " + probe_mask_text(_plain) + " hits " + string(probe_hits(_plain)));
    sprite_assign(p.hand, _mask);
    measure_log("P hand after assign of mask sprite: " + probe_mask_text(p.hand) + " hits " + string(probe_hits(p.hand)));
    sprite_assign(p.hand, _plain);
    measure_log("P hand after assign of plain sprite: " + probe_mask_text(p.hand) + " hits " + string(probe_hits(p.hand)));
    sprite_collision_mask(p.hand, false, 0, 0, 0, 0, 0, bboxkind_precise, 0);
    measure_log("P then sprite_collision_mask on hand: " + probe_mask_text(p.hand) + " hits " + string(probe_hits(p.hand)));
    p.anim = sprite_duplicate(p.hand); sprite_assign(p.anim, asset_get_index("probe_anim"));
    measure_log("P anim frames " + string(sprite_get_number(p.anim)) + " speed " + string(sprite_get_speed(p.anim)) + " type " + string(sprite_get_speed_type(p.anim)));
    p.nine = sprite_duplicate(p.hand); sprite_assign(p.nine, asset_get_index("probe_nine"));
    measure_log("P nine slice after assign " + string(sprite_get_nineslice(p.nine)));
    p.crop = sprite_duplicate(p.hand); sprite_assign(p.crop, asset_get_index("probe_crop"));
    measure_log("P crop uvs " + string(sprite_get_uvs(p.crop, 0)) + " size " + string(sprite_get_width(p.crop)));
    measure_log("P name " + sprite_get_name(p.hand) + " exists " + string(sprite_exists(p.hand)));
    // only the group is unloaded, then only hand is drawn
    texturegroup_unload("probe_1");
    measure_log("P unloaded, hand drawn: " + string(measure_pixel(p.hand, 12, 12)) + " status " + string(texturegroup_get_status("probe_1")));
}

function probe_three()
{
    if (web) return;
    measure_log("P later, hand drawn: " + string(measure_pixel(p.hand, 12, 12)) + " (wanted 4278255615) status " + string(texturegroup_get_status("probe_1")));
    // the second generation: a new group on the same buffer, loaded before anything moves
    texturegroup_add("probe_2", p.raw, { sprites: { probe_plain_2: { width: 64, height: 64, xoffset: 5, yoffset: 6, frames: [{ x: 64, y: 64, w: 64, h: 64 }] } } });
    texturegroup_load("probe_2", true);
    p.t0 = get_timer(); p.frames = 0;
    // pictures from other places
    var _file = file_exists("one.png"), _b = buffer_load("one.png"), _data = "data:image/png;base64," + buffer_base64_encode(_b, 0, buffer_get_size(_b));
    buffer_delete(_b);
    var _d = sprite_add(_data, 1, false, false, 0, 0);
    measure_log("P data address " + string(_d) + (sprite_exists(_d) ? " size " + string(sprite_get_width(_d)) + " pixel " + string(measure_pixel(_d, 16, 16)) : ""));
    _b = buffer_create(400, buffer_fixed, 1); buffer_fill(_b, 0, buffer_u8, 77, 400); buffer_save(_b, "broken.png"); buffer_delete(_b);
    var _bad = -5;
    try { _bad = sprite_add("broken.png", 1, false, false, 0, 0); } catch (_e) { measure_log("P broken file throws " + string(_e.message)); }
    measure_log("P broken file " + string(_bad) + " exists " + string(sprite_exists(_bad)) + (sprite_exists(_bad) ? " size " + string(sprite_get_width(_bad)) : ""));
    try { _bad = sprite_add("missing.png", 1, false, false, 0, 0); } catch (_e) { measure_log("P missing file throws " + string(_e.message)); }
    measure_log("P missing file " + string(_bad) + " exists " + string(sprite_exists(_bad)));
    p.ext = sprite_add_ext("one.png", 1, 3, 4, true);
    measure_log("P sprite_add_ext right after: exists " + string(sprite_exists(p.ext)) + " size " + string(sprite_get_width(p.ext)));
    p.ext_bad = sprite_add_ext("broken.png", 1, 0, 0, true);
    measure_log("P sprite_add_ext broken: " + string(p.ext_bad) + " exists " + string(sprite_exists(p.ext_bad)));
}

function probe_four()
{
    if (web) return;
    measure_log("P generation 2 status " + string(texturegroup_get_status("probe_2")) + " hand " + string(measure_pixel(p.hand, 12, 12)));
    sprite_assign(p.hand, asset_get_index("probe_plain_2"));
    texturegroup_delete("probe_1");
    measure_log("P moved to generation 2, 1 deleted, same frame: hand " + string(measure_pixel(p.hand, 12, 12)) + " (wanted 4278255615)");
    measure_log("P sprite_add_ext later: size " + string(sprite_get_width(p.ext)) + " broken exists " + string(sprite_exists(p.ext_bad)));
}

/// What one generation costs: 2,000 sprites on a 2048 page
function probe_costs()
{
    if (web) return;
    measure_log("P next frame: hand " + string(measure_pixel(p.hand, 12, 12)));
    var _page = surface_create(2048, 2048);
    surface_set_target(_page); draw_clear_alpha(c_black, 0); surface_reset_target();
    var _t = get_timer(); p.big = measure_raw_page(_page); measure_log("P read a 2048 page: " + string((get_timer() - _t) / 1000) + " ms");
    _t = get_timer(); buffer_get_surface(p.big, _page, 16); measure_log("P read again: " + string((get_timer() - _t) / 1000) + " ms");
    var _band = surface_create(2048, 128);
    _t = get_timer(); surface_copy_part(_band, 0, 0, _page, 0, 256, 2048, 128); buffer_get_surface(p.big, _band, 16 + 256 * 2048 * 4); measure_log("P read a band of 128 rows: " + string((get_timer() - _t) / 1000) + " ms");
    _t = get_timer(); surface_copy_part(_band, 0, 0, _page, 0, 512, 2048, 128); buffer_get_surface(p.big, _band, 16 + 512 * 2048 * 4); measure_log("P and another: " + string((get_timer() - _t) / 1000) + " ms");
    _t = get_timer(); buffer_set_surface(p.big, _page, 16); measure_log("P write a 2048 page: " + string((get_timer() - _t) / 1000) + " ms");
    surface_free(_band); surface_free(_page);
    _t = get_timer();
    var _info = {};
    for (var _i = 0; _i < 2000; _i++) _info[$ "probe_c" + string(_i)] = { width: 32, height: 32, frames: [{ x: (_i mod 60) * 34, y: (_i div 60) * 34, w: 32, h: 32 }] };
    measure_log("P describe 2000 sprites: " + string((get_timer() - _t) / 1000) + " ms");
    _t = get_timer(); texturegroup_add("probe_cost", p.big, { sprites: _info }); measure_log("P texturegroup_add of 2000: " + string((get_timer() - _t) / 1000) + " ms");
    _t = get_timer(); p.list = []; for (var _i = 0; _i < 2000; _i++) p.list[_i] = asset_get_index("probe_c" + string(_i)); measure_log("P find 2000 by name: " + string((get_timer() - _t) / 1000) + " ms");
    _t = get_timer(); p.hands = []; for (var _i = 0; _i < 2000; _i++) p.hands[_i] = sprite_duplicate(p.hand); measure_log("P 2000 sprite_duplicate: " + string((get_timer() - _t) / 1000) + " ms");
    _t = get_timer(); for (var _i = 0; _i < 2000; _i++) sprite_assign(p.hands[_i], p.list[_i]); measure_log("P 2000 sprite_assign: " + string((get_timer() - _t) / 1000) + " ms");
    _t = get_timer(); texturegroup_load("probe_cost", true); measure_log("P load call: " + string((get_timer() - _t) / 1000) + " ms");
    p.t0 = get_timer();
}

/// Leaks: many sprites assigned over; memory read from the debug counters where the runner has them
function probe_memory(_label)
{
    try { var _d = debug_event("ResourceCounts", true), _m = debug_event("DumpMemory", true); measure_log("P " + _label + ": " + string(_m) + " " + string(_d)); } catch (_e) { measure_log("P memory: " + string(_e.message)); }
}

function probe_costs2()
{
    if (web) return;
    if (texturegroup_get_status("probe_cost") != texturegroup_status_fetched) { m.at--; return; }
    measure_log("P page of 2048 ready after " + string((get_timer() - p.t0) / 1000) + " ms");
    var _t = get_timer(); for (var _i = 0; _i < 2000; _i++) sprite_delete(p.hands[_i]); measure_log("P 2000 sprite_delete: " + string((get_timer() - _t) / 1000) + " ms");
    texturegroup_delete("probe_cost");
    probe_memory("before 3000 sprites assigned over");
    var _s = probe_shape(256, 256);
    for (var _i = 0; _i < 3000; _i++) { var _h = sprite_create_from_surface(_s, 0, 0, 256, 256, false, false, 0, 0); sprite_assign(_h, p.hand); sprite_delete(_h); }
    surface_free(_s);
    probe_memory("after (a leak would be 750 MB)");
    sprite_index = -1;
}
