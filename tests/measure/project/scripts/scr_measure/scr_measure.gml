/// Measurements for GMRuntimeAtlas: what separate textures cost, what one shared page gives. Log: measure_log.txt + console.

#macro MEASURE_WINDOW 400000   // microseconds of one window (the first frames of it are not counted)
#macro MEASURE_ROUNDS 5

function measure_log(_text)
{
    show_debug_message("MEASURE: " + _text);
    if (os_browser != browser_not_a_browser) return;
    var _f = file_text_open_append("gmruntimeatlas_measure_log.txt");
    file_text_write_string(_f, _text);
    file_text_writeln(_f);
    file_text_close(_f);
}

function measure_picture(_size, _i)
{
    var _s = surface_create(_size, _size);
    surface_set_target(_s);
    draw_clear_alpha(c_black, 0);
    draw_set_colour(make_colour_hsv((_i * 47) & 255, 200, 255));
    draw_circle(_size / 2, _size / 2, _size / 2 - 2, false);
    draw_set_colour(c_white);
    surface_reset_target();
    return _s;
}

function measure_begin()
{
    m = { steps: [], at: 0, n: 0, separate: [], shared: [], moved: [], entries: [], page: -1, page_sprite: -1, vb: -1, buffer: -1, strip: -1, mode: 0, modes: [], round: 0, started: 0, last: 0, frames: 0,
        times: [], inner: [], drawn: false, ready: false, wait: 20, px: [], py: [], inner_now: 0 };
    web = os_browser != browser_not_a_browser;
    if (!web) file_delete("gmruntimeatlas_measure_log.txt");
    game_set_speed(web ? 1000 : 9999, gamespeed_fps);
    if (!web) display_reset(0, false);
    measure_log("runtime " + GM_runtime_version + " os " + string(os_type) + " browser " + string(os_browser) + " yyc " + string(code_is_compiled()));
    m.strip = sprite_add("strip64.png", 64, false, false, 0, 0);
    random_set_seed(7);
    for (var _i = 0; _i < 2000; _i++) { m.px[_i] = irandom(1240); m.py[_i] = irandom(680); }
    m.steps = [measure_probe, measure_probe_group, measure_probe_group2, measure_probe_group3, probe_one, probe_two, probe_three, probe_four, probe_costs, probe_costs2, 100, 500, 2000, measure_end];
}

function measure_texture_name(_sprite, _sub)
{
    var _t = sprite_get_texture(_sprite, _sub), _uv = sprite_get_uvs(_sprite, _sub);
    return string(_t) + " uvs " + string(_uv) + " size " + string(1 / texture_get_texel_width(_t)) + " x " + string(1 / texture_get_texel_height(_t));
}

/// Which functions give every picture a texture of its own?
function measure_probe()
{
    var _a = sprite_add("one.png", 1, false, false, 0, 0);
    var _b = sprite_add("one.png", 1, false, false, 0, 0);
    if (!web) measure_log("sprite_add A " + measure_texture_name(_a, 0));
    if (!web) measure_log("sprite_add B " + measure_texture_name(_b, 0));
    measure_log("sprite_add strip frame 0 " + measure_texture_name(m.strip, 0));
    measure_log("sprite_add strip frame 1 " + measure_texture_name(m.strip, 1));
    var _s = measure_picture(48, 3), _t = measure_picture(48, 9);
    var _c = sprite_create_from_surface(_s, 0, 0, 48, 48, false, false, 0, 0);
    measure_log("sprite_create_from_surface " + measure_texture_name(_c, 0));
    sprite_add_from_surface(_c, _t, 0, 0, 48, 48, false, false);
    measure_log("sprite_add_from_surface frame 1 " + measure_texture_name(_c, 1));
    var _part = sprite_create_from_surface(_s, 8, 8, 16, 16, false, false, 0, 0);
    measure_log("part of a surface " + measure_texture_name(_part, 0));
    var _d = sprite_duplicate(_c);
    measure_log("sprite_duplicate " + measure_texture_name(_d, 0));
    sprite_assign(_part, _c);
    measure_log("sprite_assign " + measure_texture_name(_part, 0));
    sprite_set_speed(_c, 5, spritespeed_framespersecond);
    measure_log("after sprite_set_speed " + measure_texture_name(_c, 0));
    measure_log("sprite_add_ext id " + string(sprite_add_ext("one.png", 1, 0, 0, true)));
    surface_free(_s); surface_free(_t);
}

function measure_raw_page(_surface)
{
    var _w = surface_get_width(_surface), _h = surface_get_height(_surface);
    var _b = buffer_create(16 + _w * _h * 4, buffer_fixed, 1);
    buffer_write(_b, buffer_u32, $20574152);
    buffer_write(_b, buffer_s32, _w);
    buffer_write(_b, buffer_s32, _h);
    buffer_write(_b, buffer_s32, 0);
    buffer_get_surface(_b, _surface, 16);
    return _b;
}

function measure_pixel(_sprite, _x, _y)
{
    var _s = surface_create(32, 32);
    surface_set_target(_s);
    draw_clear_alpha(c_black, 0);
    gpu_set_blendenable(false);
    draw_sprite(_sprite, 0, 0, 0);
    gpu_set_blendenable(true);
    surface_reset_target();
    var _c = surface_getpixel_ext(_s, _x, _y);
    surface_free(_s);
    return _c;
}

/// texturegroup_add with a RAW buffer: are the sprites real, do they share the page, does a changed buffer reach them?
function measure_probe_group()
{
    if (web) { measure_log("texturegroup_add: not on HTML5"); return; }
    var _s = surface_create(256, 256);
    surface_set_target(_s);
    draw_clear_alpha(c_black, 0);
    gpu_set_blendenable(false);
    draw_sprite_stretched_ext(m.strip, 0, 0, 0, 256, 256, c_white, 1);
    draw_set_colour(c_red); draw_rectangle(-1, -1, 33, 33, false);
    draw_set_colour(c_lime); draw_rectangle(64, 0, 97, 33, false);
    draw_set_colour(c_white);
    gpu_set_blendenable(true);
    surface_reset_target();
    raw = measure_raw_page(_s);
    surface_free(_s);
    var _t0 = get_timer();
    texturegroup_add("measure_group", raw, { sprites: { measure_red: { width: 32, height: 32, frames: [{ x: 0, y: 0, w: 32, h: 32 }] }, measure_green: { width: 32, height: 32, xoffset: 4, yoffset: 5, frames: [{ x: 64, y: 0, w: 32, h: 32 }] } } });
    measure_log("texturegroup_add took " + string(get_timer() - _t0) + " us, status " + string(texturegroup_get_status("measure_group")));
    red = asset_get_index("measure_red"); green = asset_get_index("measure_green");
    _t0 = get_timer();
    texturegroup_load("measure_group", true);
    measure_log("texturegroup_load took " + string(get_timer() - _t0) + " us, status " + string(texturegroup_get_status("measure_group")));
    measure_log("red pixel " + string(measure_pixel(red, 10, 10)) + " (wanted 4278190335), green pixel " + string(measure_pixel(green, 10, 10)) + " status " + string(texturegroup_get_status("measure_group")));
}

function measure_probe_group2()
{
    if (web) return;
    measure_log("a frame later: status " + string(texturegroup_get_status("measure_group")) + " red pixel " + string(measure_pixel(red, 10, 10)));
    measure_log("red " + measure_texture_name(red, 0));
    measure_log("green " + measure_texture_name(green, 0) + " id " + string(green));
    // the buffer changes, then the texture is loaded again
    for (var _y = 0; _y < 32; _y++) for (var _x = 0; _x < 32; _x++) buffer_poke(raw, 16 + (_y * 256 + _x) * 4, buffer_u32, $FFFF0000);
    texturegroup_unload("measure_group");
    measure_log("after unload: status " + string(texturegroup_get_status("measure_group")));
    texturegroup_load("measure_group", true);
    measure_log("changed buffer, same frame: " + string(measure_pixel(red, 10, 10)) + " (wanted 4294901760) status " + string(texturegroup_get_status("measure_group")));
    // a sprite made by hand that takes over a group sprite's frame
    var _s = measure_picture(48, 3);
    hand = sprite_create_from_surface(_s, 0, 0, 48, 48, false, false, 0, 0);
    surface_free(_s);
    measure_log("hand before assign " + string(hand) + " " + measure_texture_name(hand, 0));
    sprite_assign(hand, green);
    measure_log("hand after assign " + measure_texture_name(hand, 0) + " size " + string(sprite_get_width(hand)) + " origin " + string(sprite_get_xoffset(hand)));
    copy = sprite_duplicate(green);
    measure_log("duplicate of group sprite " + measure_texture_name(copy, 0));
}

function measure_probe_group3()
{
    if (web) return;
    measure_log("a frame later: " + string(measure_pixel(red, 10, 10)));
    measure_log("hand pixel " + string(measure_pixel(hand, 10, 10)));
    var _old = red;
    texturegroup_delete("measure_group");
    measure_log("after delete: red exists " + string(sprite_exists(red)) + ", hand exists " + string(sprite_exists(hand)) + " " + measure_texture_name(hand, 0));
    measure_log("hand pixel after delete " + string(measure_pixel(hand, 10, 10)) + " (green wanted 4278255360)");
    texturegroup_add("measure_group", raw, { sprites: { measure_red: { width: 32, height: 32, frames: [{ x: 64, y: 0, w: 32, h: 32 }] } } });
    var _new = asset_get_index("measure_red");
    measure_log("added again: id " + string(_new) + " before " + string(_old) + ", old reference exists " + string(sprite_exists(_old)) + " pixel " + string(sprite_exists(_old) ? measure_pixel(_old, 10, 10) : -1));
}

/// N pictures: each in its own texture, and all in shared pages
function measure_setup(_n)
{
    m.n = _n;
    var _per = 60, _page = surface_create(2048, 2048), _t0 = get_timer();
    surface_set_target(_page); draw_clear_alpha(c_black, 0); surface_reset_target();
    m.separate = []; m.entries = []; m.shared = [];
    var _info = {};
    for (var _i = 0; _i < _n; _i++)
    {
        var _s = measure_picture(32, _i);
        m.separate[_i] = sprite_create_from_surface(_s, 0, 0, 32, 32, false, false, 0, 0);
        var _x = (_i mod _per) * 34, _y = (_i div _per) * 34;
        surface_copy(_page, _x, _y, _s);
        surface_free(_s);
        m.entries[_i] = { page: _page, x: _x, y: _y, w: 32, h: 32, ox: 0, oy: 0 };
        _info[$ "measure_" + string(_n) + "_" + string(_i)] = { width: 32, height: 32, frames: [{ x: _x, y: _y, w: 32, h: 32 }] };
    }
    m.page = _page;
    m.page_sprite = sprite_create_from_surface(_page, 0, 0, 2048, 2048, false, false, 0, 0);
    if (!web)
    {
        m.buffer = measure_raw_page(_page);
        texturegroup_add("measure_" + string(_n), m.buffer, { sprites: _info });
        texturegroup_load("measure_" + string(_n), true);
        for (var _i = 0; _i < _n; _i++) { m.shared[_i] = asset_get_index("measure_" + string(_n) + "_" + string(_i)); m.moved[_i] = sprite_duplicate(m.separate[_i]); sprite_assign(m.moved[_i], m.shared[_i]); }
    }
    vertex_format_begin(); vertex_format_add_position_3d(); vertex_format_add_colour(); vertex_format_add_texcoord();
    m.format = vertex_format_end();
    m.vb = vertex_create_buffer();
    vertex_begin(m.vb, m.format);
    for (var _i = 0; _i < _n; _i++) measure_quad(m.vb, m.px[_i], m.py[_i], m.entries[_i]);
    vertex_end(m.vb); vertex_freeze(m.vb);
    m.live = vertex_create_buffer();
    m.modes = web ? ["separate", "strip", "general", "surface", "live", "frozen"] : ["separate", "group", "moved", "strip", "general", "surface", "live", "frozen"];
    m.times = []; m.inner = [];
    for (var _i = 0; _i < array_length(m.modes); _i++) { m.times[_i] = []; m.inner[_i] = []; }
    m.mode = 0; m.round = 0; m.started = get_timer(); m.frames = 0;
    measure_log("made " + string(_n) + " pictures in " + string((get_timer() - _t0) / 1000) + " ms");
}

function measure_quad(_vb, _x, _y, _e)
{
    var _u0 = _e.x / 2048, _v0 = _e.y / 2048, _u1 = (_e.x + _e.w) / 2048, _v1 = (_e.y + _e.h) / 2048, _x1 = _x + _e.w, _y1 = _y + _e.h;
    vertex_position_3d(_vb, _x, _y, 0); vertex_colour(_vb, c_white, 1); vertex_texcoord(_vb, _u0, _v0);
    vertex_position_3d(_vb, _x1, _y, 0); vertex_colour(_vb, c_white, 1); vertex_texcoord(_vb, _u1, _v0);
    vertex_position_3d(_vb, _x, _y1, 0); vertex_colour(_vb, c_white, 1); vertex_texcoord(_vb, _u0, _v1);
    vertex_position_3d(_vb, _x1, _y, 0); vertex_colour(_vb, c_white, 1); vertex_texcoord(_vb, _u1, _v0);
    vertex_position_3d(_vb, _x1, _y1, 0); vertex_colour(_vb, c_white, 1); vertex_texcoord(_vb, _u1, _v1);
    vertex_position_3d(_vb, _x, _y1, 0); vertex_colour(_vb, c_white, 1); vertex_texcoord(_vb, _u0, _v1);
}

function measure_step()
{
    if (m.wait > 0) { m.wait--; return; }
    if (m.n == 0)
    {
        if (m.at >= array_length(m.steps)) return;
        var _step = m.steps[m.at];
        m.at++;
        if (is_numeric(_step) && !is_method(_step) && _step >= 100 && _step <= 2000) measure_setup(_step); else { _step(); m.wait = 5; }
        return;
    }
    var _now = get_timer();
    if (m.frames > 2) { array_push(m.times[m.mode], _now - m.last); array_push(m.inner[m.mode], m.inner_now); }
    m.last = _now; m.frames++;
    if (_now - m.started < MEASURE_WINDOW) return;
    m.started = _now; m.frames = 0; m.mode++;
    if (m.mode >= array_length(m.modes)) { m.mode = 0; m.round++; }
    if (web) measure_log("window " + m.modes[m.mode] + " n " + string(m.n));
    if (m.round < MEASURE_ROUNDS) return;
    for (var _i = 0; _i < array_length(m.modes); _i++)
    {
        measure_log("RESULT n " + string(m.n) + " " + m.modes[_i] + ": frame " + string_format(measure_median(m.times[_i]) / 1000, 1, 3) + " ms, inside Draw " + string_format(measure_median(m.inner[_i]) / 1000, 1, 3) + " ms, frames " + string(array_length(m.times[_i])));
    }
    for (var _i = 0; _i < m.n; _i++) sprite_delete(m.separate[_i]);
    sprite_delete(m.page_sprite); surface_free(m.page); vertex_delete_buffer(m.vb); vertex_delete_buffer(m.live);
    if (!web) { for (var _i = 0; _i < m.n; _i++) sprite_delete(m.moved[_i]); texturegroup_delete("measure_" + string(m.n)); buffer_delete(m.buffer); }
    m.n = 0; m.wait = 10;
}

function measure_median(_list)
{
    if (array_length(_list) == 0) return -1;
    array_sort(_list, true);
    return _list[array_length(_list) div 2];
}

/// What an atlas function in GML would do for one picture
function measure_draw_general(_sprite, _e, _x, _y, _xs, _ys, _rot, _col, _alpha)
{
    draw_sprite_general(_sprite, 0, _e.x, _e.y, _e.w, _e.h, _x - _e.ox * _xs, _y - _e.oy * _ys, _xs, _ys, _rot, _col, _col, _col, _col, _alpha);
}

function measure_draw_surface(_e, _x, _y, _xs, _ys, _rot, _col, _alpha)
{
    draw_surface_general(_e.page, _e.x, _e.y, _e.w, _e.h, _x - _e.ox * _xs, _y - _e.oy * _ys, _xs, _ys, _rot, _col, _col, _col, _col, _alpha);
}

function measure_draw()
{
    if (m.n == 0) return;
    var _n = m.n, _px = m.px, _py = m.py, _t0 = get_timer(), _list;
    switch (m.modes[m.mode])
    {
        case "separate": _list = m.separate; for (var _i = 0; _i < _n; _i++) draw_sprite_ext(_list[_i], 0, _px[_i], _py[_i], 1, 1, 0, c_white, 1); break;
        case "group": _list = m.shared; for (var _i = 0; _i < _n; _i++) draw_sprite_ext(_list[_i], 0, _px[_i], _py[_i], 1, 1, 0, c_white, 1); break;
        case "moved": _list = m.moved; for (var _i = 0; _i < _n; _i++) draw_sprite_ext(_list[_i], 0, _px[_i], _py[_i], 1, 1, 0, c_white, 1); break;
        case "strip": _list = m.strip; for (var _i = 0; _i < _n; _i++) draw_sprite_ext(_list, _i & 63, _px[_i], _py[_i], 1, 1, 0, c_white, 1); break;
        case "general": _list = m.entries; var _p = m.page_sprite; for (var _i = 0; _i < _n; _i++) measure_draw_general(_p, _list[_i], _px[_i], _py[_i], 1, 1, 0, c_white, 1); break;
        case "surface": _list = m.entries; for (var _i = 0; _i < _n; _i++) measure_draw_surface(_list[_i], _px[_i], _py[_i], 1, 1, 0, c_white, 1); break;
        case "live": _list = m.entries; vertex_begin(m.live, m.format); for (var _i = 0; _i < _n; _i++) measure_quad(m.live, _px[_i], _py[_i], _list[_i]); vertex_end(m.live); vertex_submit(m.live, pr_trianglelist, surface_get_texture(m.page)); break;
        case "frozen": vertex_submit(m.vb, pr_trianglelist, surface_get_texture(m.page)); break;
    }
    draw_flush();
    m.inner_now = get_timer() - _t0;
}

function measure_end()
{
    measure_log("DONE");
    if (!web) game_end();
}
