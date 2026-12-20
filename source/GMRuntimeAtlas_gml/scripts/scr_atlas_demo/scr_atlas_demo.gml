/// GMRuntimeAtlas: the demo. Three pages: a crowd that switches between separate pictures and the atlas, avatars that can be
/// changed while playing, and a look at the texture pages. All pictures are made in code.
/// GMRUNTIMEATLAS_SHOTS=1 (or index.html?atlas_shots=1) walks through the pages and saves a picture of each.
/// GMRUNTIMEATLAS_MEASURE=1 (or index.html?atlas_measure=1) compares separate sprites with the atlas, and writes frame times to the log.

#macro AD_BACK   make_colour_rgb(32, 36, 46)
#macro AD_ACCENT make_colour_rgb(0, 190, 180)

function ad_begin()
{
    random_set_seed(current_time + current_second * 1000 + current_minute * 60000);
    demo = { page: 0, atlas: atlas_create({ page_size: 2048 }), shared: true, crowd: [], avatars: [], count: 500, shown: 0, boxes: true, frame_ms: 16, own_ms: 0, note: "", time: 0,
        shots: environment_get_variable("GMRUNTIMEATLAS_SHOTS") == "1", shot_at: 0, tell_at: 0,
        measure: environment_get_variable("GMRUNTIMEATLAS_MEASURE") == "1", windows: 0, window_at: 0, frames: 0, times: [[], []] };
    for (var _i = 0; _i <= parameter_count(); _i++) if (string_pos("atlas_shots", parameter_string(_i)) > 0) demo.shots = true;
    for (var _i = 0; _i <= parameter_count(); _i++) if (string_pos("atlas_measure", parameter_string(_i)) > 0) demo.measure = true;
    game_set_speed(60, gamespeed_fps);
    if (demo.measure)
    {
        demo.count = 100;
        if (file_exists("gmruntimeatlas_measure_log.txt")) file_delete("gmruntimeatlas_measure_log.txt");
        game_set_speed(os_browser != browser_not_a_browser ? 1000 : 9999, gamespeed_fps);
        if (os_browser == browser_not_a_browser) display_reset(0, false);
    }
    for (var _i = 0; _i < 8; _i++)
    {
        var _s = ad_face(96, irandom(100000));
        array_push(demo.avatars, atlas_sprite_create_from_surface(demo.atlas, _s, 0, 0, 96, 96, false, false, 48, 48));
        surface_free(_s);
    }
}

/// A round face, different for every seed
function ad_face(_size, _seed)
{
    // not random(): giving it a seed and the old one back would start the game's own numbers again
    var _next = method({ seed: (_seed * 48271 + 11) mod 2147483647 }, function(_n) { seed = (seed * 16807 + 1) mod 2147483647; return seed / 2147483647 * _n; });
    var _s = surface_create(_size, _size), _r = _size / 2;
    repeat (3) _next(1);
    var _skin = make_colour_hsv(_next(255), 110 + _next(90), 255);
    var _hair = make_colour_hsv(_next(255), 200, 90 + _next(120));
    var _eye = _size * (0.05 + _next(0.05)), _mouth = _r * (0.2 + _next(0.25)), _lips = 1.5 + _next(0.12);
    surface_set_target(_s);
    draw_clear_alpha(c_black, 0);
    draw_set_circle_precision(48);
    draw_circle_colour(_r, _r, _r - 2, _hair, _hair, false);
    draw_circle_colour(_r, _r * 1.12, _r * 0.8, _skin, merge_colour(_skin, c_black, 0.2), false);
    draw_circle_colour(_r * 0.68, _r, _eye * 1.7, c_white, c_white, false);
    draw_circle_colour(_r * 1.32, _r, _eye * 1.7, c_white, c_white, false);
    draw_circle_colour(_r * 0.7, _r, _eye, c_black, c_black, false);
    draw_circle_colour(_r * 1.34, _r, _eye, c_black, c_black, false);
    draw_rectangle_colour(_r - _mouth, _r * 1.42, _r + _mouth, _r * _lips, c_maroon, c_maroon, c_maroon, c_maroon, false);
    surface_reset_target();
    return _s;
}

/// One more for the crowd: the same picture once on its own and once in the atlas
function ad_add()
{
    var _size = 24 + irandom(40), _s = ad_face(_size, array_length(demo.crowd) * 7919 + 13);
    array_push(demo.crowd, {
        alone: sprite_create_from_surface(_s, 0, 0, _size, _size, false, false, _size / 2, _size / 2),
        together: atlas_sprite_create_from_surface(demo.atlas, _s, 0, 0, _size, _size, false, false, _size / 2, _size / 2),
        px: random(1), py: random(1), vx: random_range(-0.1, 0.1), vy: random_range(-0.1, 0.1) });
    surface_free(_s);
}

function ad_remove()
{
    var _one = array_pop(demo.crowd);
    sprite_delete(_one.alone);
    atlas_sprite_delete(demo.atlas, _one.together);
}

function ad_step()
{
    var _dt = min(delta_time / 1000000, 0.1), _web = os_browser != browser_not_a_browser;
    var _w = _web ? browser_width : window_get_width(), _h = _web ? browser_height : window_get_height();
    demo.time += _dt;
    demo.frame_ms = lerp(demo.frame_ms, delta_time / 1000, 0.05);
    demo.own_ms = lerp(demo.own_ms, 1000 / max(1, fps_real), 0.05);
    if (_w > 0 && _h > 0 && (_w != surface_get_width(application_surface) || _h != surface_get_height(application_surface)))
    {
        if (_web) window_set_size(_w, _h);
        surface_resize(application_surface, _w, _h);
    }
    repeat (12) if (array_length(demo.crowd) < demo.count) ad_add();
    repeat (40) if (array_length(demo.crowd) > demo.count) ad_remove();
    if (demo.measure) { ad_measure(); return; }
    if (demo.page == 0)
    {
        for (var _i = 0; _i < array_length(demo.crowd); _i++)
        {
            var _c = demo.crowd[_i];
            _c.px += _c.vx * _dt;
            _c.py += _c.vy * _dt;
            if (_c.px < 0 || _c.px > 1) _c.vx = abs(_c.vx) * (_c.px < 0 ? 1 : -1);
            if (_c.py < 0 || _c.py > 1) _c.vy = abs(_c.vy) * (_c.py < 0 ? 1 : -1);
        }
    }
    if (demo.shots) ad_shots();
}

/// To the console, and on computers to gmruntimeatlas_measure_log.txt in the save folder: finished games have no console
function ad_measure_log(_text)
{
    show_debug_message("MEASURE: " + _text);
    if (os_browser != browser_not_a_browser) return;
    var _file = file_text_open_append("gmruntimeatlas_measure_log.txt");
    file_text_write_string(_file, "MEASURE: " + _text);
    file_text_writeln(_file);
    file_text_close(_file);
}

/// Separate sprites and the atlas take turns in windows of 0.4 seconds, six each, with 100, 500 and 2000 pictures that stand still
function ad_measure()
{
    if (!atlas_is_ready(demo.atlas) || array_length(demo.crowd) < demo.count) { demo.window_at = get_timer() + 500000; demo.frames = 0; return; }
    demo.frames++;
    if (demo.frames > 4) array_push(demo.times[demo.shared ? 1 : 0], delta_time);      // the first frames still hold the other way
    if (get_timer() < demo.window_at || demo.frames < 12) return;
    show_debug_message("MEASURE: window " + (demo.shared ? "atlas" : "separate") + " n " + string(demo.count));
    demo.shared = !demo.shared;
    demo.windows++;
    demo.frames = 0;
    demo.window_at = get_timer() + 400000;
    if (demo.windows < 12) return;
    for (var _i = 0; _i < 2; _i++)
    {
        var _list = demo.times[_i], _n = array_length(_list);
        array_sort(_list, true);
        ad_measure_log("RESULT n " + string(demo.count) + (_i == 1 ? " atlas" : " separate") + ": median frame " + string_format(_list[_n div 2] / 1000, 1, 3) + " ms, 95% under " + string_format(_list[_n * 95 div 100] / 1000, 1, 3) + " ms, frames " + string(_n));
        demo.times[_i] = [];
    }
    demo.windows = 0;
    if (demo.count < 2000) { demo.count = demo.count == 100 ? 500 : 2000; return; }
    ad_measure_log("DONE, pages " + string(atlas_get_stats(demo.atlas).pages));
    demo.measure = false;
    if (os_browser == browser_not_a_browser) game_end();
}

function ad_shots()
{
    if (!atlas_is_ready(demo.atlas) || array_length(demo.crowd) < demo.count) { demo.shot_at = demo.time + 1; return; }
    var _web = os_browser != browser_not_a_browser;
    if (_web && demo.tell_at > 0 && demo.time >= demo.tell_at) { show_debug_message("SHOT demo_" + string(demo.shown)); demo.tell_at = 0; }
    if (demo.time < demo.shot_at) return;
    demo.shot_at = demo.time + (_web ? 10 : 1.5);       // in a browser the program outside takes the picture, after the message
    if (demo.shown > 0 && !_web)
    {
        screen_save("gmruntimeatlas_demo_" + string(demo.shown) + ".png");
        show_debug_message("SHOT demo_" + string(demo.shown));
    }
    demo.shown++;
    if (demo.shown == 2) demo.shared = false;
    if (demo.shown == 3) demo.page = 1;
    if (demo.shown == 4) demo.page = 2;
    demo.tell_at = demo.time + 2;
    if (demo.shown < 5) return;
    show_debug_message("DONE");
    demo.shots = false;
    if (!_web) game_end();
}

/// The scale of the panels: large enough to read and touch on a phone
function ad_scale() { return clamp(min(display_get_gui_width(), display_get_gui_height()) / 420, 1, 3); }

function ad_draw()
{
    if (demo.page != 0) return;
    var _w = display_get_gui_width(), _h = display_get_gui_height(), _top = 170 * ad_scale(), _n = array_length(demo.crowd), _shared = demo.shared;
    for (var _i = 0; _i < _n; _i++)
    {
        var _c = demo.crowd[_i];
        draw_sprite(_shared ? _c.together : _c.alone, 0, _c.px * _w, _top + _c.py * (_h - _top));
    }
}

/// A line of text that gets smaller when it does not fit
function ad_text(_x, _y, _text, _colour = c_white)
{
    var _size = min(ad_scale() * 0.8, (display_get_gui_width() - _x * 2) / max(1, string_width(_text)));
    draw_set_colour(_colour);
    draw_text_transformed(_x, _y, _text, _size, _size, 0);
    draw_set_colour(c_white);
}

function ad_button(_x, _y, _w, _h, _label, _on = false)
{
    var _hot = point_in_rectangle(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0), _x, _y, _x + _w, _y + _h);
    var _colour = _on ? AD_ACCENT : (_hot ? make_colour_rgb(80, 90, 112) : make_colour_rgb(56, 62, 78));
    draw_rectangle_colour(_x, _y, _x + _w, _y + _h, _colour, _colour, _colour, _colour, false);
    var _size = min(ad_scale() * 0.8, (_w - 8) / max(1, string_width(_label)));
    draw_set_colour(_on ? c_black : c_white);
    draw_text_transformed(_x + (_w - string_width(_label) * _size) / 2, _y + (_h - string_height(_label) * _size) / 2, _label, _size, _size, 0);
    draw_set_colour(c_white);
    return _hot && mouse_check_button_pressed(mb_left);
}

function ad_gui()
{
    display_set_gui_size(surface_get_width(application_surface), surface_get_height(application_surface));
    ad_draw();      // here and not in the Draw event: the room's view does not follow the size of the window
    if (demo.measure) return;
    var _s = ad_scale(), _w = display_get_gui_width(), _h = display_get_gui_height(), _m = 8 * _s, _bw = min(150 * _s, (_w - _m * 4) / 3), _bh = 36 * _s;
    draw_rectangle_colour(0, 0, _w, 146 * _s, AD_BACK, AD_BACK, AD_BACK, AD_BACK, false);
    var _tabs = ["Crowd", "Avatars", "Texture pages"];
    for (var _i = 0; _i < 3; _i++) if (ad_button(_m + _i * (_bw + _m), _m, _bw, _bh, _tabs[_i], demo.page == _i)) demo.page = _i;
    var _y = _m * 2 + _bh, _t = atlas_get_stats(demo.atlas), _y1 = _y + _bh + _m, _y2 = _y1 + 20 * _s;
    if (demo.page == 0)
    {
        if (ad_button(_m, _y, _bw, _bh, "In the atlas", demo.shared)) demo.shared = true;
        if (ad_button(_m * 2 + _bw, _y, _bw, _bh, "Separate", !demo.shared)) demo.shared = false;
        if (ad_button(_m * 3 + _bw * 2, _y, _bw, _bh, string(demo.count) + " pictures")) demo.count = demo.count == 500 ? 2000 : (demo.count == 2000 ? 100 : 500);
        ad_text(_m, _y1, string(round(1000 / max(1, demo.frame_ms))) + " fps, " + string_format(demo.own_ms, 0, 1) + " ms of work per frame");
        ad_text(_m, _y2, "Texture changes per frame: " + string(ad_changes()), c_yellow);
    }
    else if (demo.page == 1) ad_avatars(_m, _y, _y1, _bw, _bh);
    else
    {
        if (ad_button(_m, _y, _bw, _bh, "Show frames", demo.boxes)) demo.boxes = !demo.boxes;
        if (ad_button(_m * 2 + _bw, _y, _bw, _bh, "Pack again")) atlas_repack(demo.atlas);
        ad_text(_m, _y1, string(_t.sprites) + " sprites in " + string(_t.pages) + (_t.pages == 1 ? " page, " : " pages, ") + string(round(_t.filled * 100)) + "% filled, " + string(_t.working) + " waiting");
        ad_text(_m, _y2, "Textures " + string(round(_t.texture_bytes / 1048576)) + " MB, copies in memory " + string(round(_t.memory_bytes / 1048576)) + " MB, surfaces " + string(round(_t.surface_bytes / 1048576)) + " MB");
        var _side = min(_w / max(1, _t.pages) - _m * 2, _h - 162 * _s);
        for (var _i = 0; _i < _t.pages; _i++) atlas_draw_page(demo.atlas, _i, _m + _i * (_side + _m), 154 * _s, _side, _side, demo.boxes);
    }
}

/// How often the texture changes from one picture of the crowd to the next: each change ends a draw batch
function ad_changes()
{
    var _last = -1, _changes = 0;
    for (var _i = 0; _i < array_length(demo.crowd); _i++)
    {
        var _page = demo.shared ? atlas_sprite_get_page(demo.atlas, demo.crowd[_i].together) : -1;
        if (_page == -1 || _page != _last) _changes++;
        _last = _page;
    }
    return _changes;
}

/// Every avatar keeps its sprite id. A new face replaces the picture behind it; on computers it can come from a file.
function ad_avatars(_m, _y, _y1, _bw, _bh)
{
    var _w = display_get_gui_width(), _h = display_get_gui_height(), _computer = os_browser == browser_not_a_browser && (os_type == os_windows || os_type == os_macosx || os_type == os_linux);
    if (ad_button(_m, _y, _bw, _bh, "New faces")) for (var _i = 0; _i < 8; _i++) ad_new_face(_i);
    if (_computer && ad_button(_m * 2 + _bw, _y, _bw, _bh, "Open a picture"))
    {
        var _name = get_open_filename("Pictures|*.png;*.jpg;*.jpeg", "");
        if (_name != "")
        {
            var _picture = sprite_add(_name, 1, false, false, 0, 0);
            if (sprite_exists(_picture))
            {
                sprite_set_offset(_picture, sprite_get_width(_picture) / 2, sprite_get_height(_picture) / 2);
                atlas_sprite_replace(demo.atlas, demo.avatars[0], _picture);
                demo.note = "The first avatar has your picture now.";
            }
            else demo.note = "That file is not a picture GameMaker can read.";
        }
    }
    ad_text(_m, _y1, demo.note == "" ? "Tap a face to change it. The sprite stays the same one." : demo.note);
    var _columns = _w > _h ? 4 : 2, _rows = 8 / _columns, _cw = _w / _columns, _top = 150 * ad_scale(), _ch = (_h - _top) / _rows, _size = min(_cw, _ch) * 0.8;
    gpu_set_tex_filter(true);
    for (var _i = 0; _i < 8; _i++)
    {
        var _x = (_i mod _columns + 0.5) * _cw, _cy = _top + (_i div _columns + 0.5) * _ch, _a = demo.avatars[_i], _scale = _size / max(sprite_get_width(_a), sprite_get_height(_a));
        draw_sprite_ext(_a, 0, _x, _cy, _scale, _scale, 0, c_white, 1);
        if (mouse_check_button_pressed(mb_left) && point_in_rectangle(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0), _x - _size / 2, _cy - _size / 2, _x + _size / 2, _cy + _size / 2)) ad_new_face(_i);
    }
    gpu_set_tex_filter(false);
}

function ad_new_face(_index)
{
    var _size = choose(64, 96, 128), _surface = ad_face(_size, irandom(100000));
    atlas_sprite_replace(demo.atlas, demo.avatars[_index], sprite_create_from_surface(_surface, 0, 0, _size, _size, false, false, _size / 2, _size / 2));
    surface_free(_surface);
}
