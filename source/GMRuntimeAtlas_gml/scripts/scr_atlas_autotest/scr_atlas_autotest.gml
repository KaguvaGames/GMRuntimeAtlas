/// GMRuntimeAtlas: the self-test. Started with the environment variable GMRUNTIMEATLAS_AUTOTEST=1, the argument -atlas_autotest,
/// index.html?atlas_autotest=1, or ATLAS_AUTOTEST true (phones). The log ends with RESULT=PASS or RESULT=FAIL.

#macro ATLAS_AUTOTEST false
#macro AT_PREFIX "gmruntimeatlas_autotest"

function at_wanted()
{
    if (ATLAS_AUTOTEST || environment_get_variable("GMRUNTIMEATLAS_AUTOTEST") == "1") return true;
    for (var _i = 0; _i <= parameter_count(); _i++) if (string_pos("atlas_autotest", parameter_string(_i)) > 0) return true;
    return false;
}

function at_log(_text)
{
    show_debug_message("[autotest] " + _text);
    array_push(global.at.lines, _text);
    if (__atlas_is_web()) return;
    var _f = file_text_open_append(AT_PREFIX + "_log.txt");
    file_text_write_string(_f, _text);
    file_text_writeln(_f);
    file_text_close(_f);
}

function at_check(_name, _ok, _detail = "")
{
    if (_ok) { global.at.pass++; return true; }
    global.at.fail++;
    if (global.at.fail < 80) at_log("FAIL " + global.at.suite + ": " + _name + "  (" + string(_detail) + ")");
    return false;
}

function at_equal(_name, _got, _want) { return at_check(_name, string(_got) == string(_want), "got " + string(_got) + ", wanted " + string(_want)); }

/// Each suite: a name and a function that is called every step with its own struct until it returns true
function at_begin()
{
    global.at = { pass: 0, fail: 0, suite: "", lines: [], at: 0, step: 0, data: {}, started: get_timer(), suite_pass: 0, suite_fail: 0 };
    if (!__atlas_is_web()) file_delete(AT_PREFIX + "_log.txt");
    exception_unhandled_handler(function(_e) { global.at.fail++; at_log("FAIL unhandled: " + string(_e.longMessage)); at_end(); return 1; });
    at_log("GMRuntimeAtlas " + ATLAS_VERSION + ", runtime " + GM_runtime_version + ", os " + string(os_type) + ", browser " + string(os_browser) + ", yyc " + string(code_is_compiled()) + ", sharing possible " + string(atlas_is_supported()));
    global.at.suites = [
        ["packer", at_packer], ["pixels", at_pixels], ["scaled", at_scaled], ["files", at_files], ["broken input", at_broken], ["sprite keeps its own", at_properties],
        ["masks", at_masks], ["replace", at_replace], ["delete and reuse", at_delete], ["surface loss", at_surfaces], ["repack", at_repack], ["names, saving, loading", at_saving], ["numbers", at_numbers], ["long random run", at_churn], ["time", at_time], ["cleaning up", at_cleanup] ];
}

function at_step()
{
    var _at = global.at;
    if (_at.at >= array_length(_at.suites)) return;
    var _suite = _at.suites[_at.at];
    if (_at.step == 0) { _at.suite = _suite[0]; _at.data = {}; _at.suite_pass = _at.pass; _at.suite_fail = _at.fail; _at.suite_time = get_timer(); }
    var _run = _suite[1], _done = false;
    try { _done = _run(_at.data, _at.step); }
    catch (_e) { at_check("no exception", false, string(_e.longMessage)); _done = true; }
    _at.step++;
    if (!_done && _at.step > (_suite[0] == "time" ? 15000 : 3000)) { at_check("ends in time", false, at_state(_at.data)); _done = true; }
    if (!_done) return;
    at_log(_suite[0] + ": " + string(_at.pass - _at.suite_pass) + " passed, " + string(_at.fail - _at.suite_fail) + " failed, " + string(_at.step) + " steps, " + string((get_timer() - _at.suite_time) div 1000) + " ms");
    _at.at++;
    _at.step = 0;
    if (_at.at >= array_length(_at.suites)) at_end();
}

/// What an atlas is doing, when a suite does not end
function at_state(_d)
{
    if (!variable_struct_exists(_d, "atlas") || !atlas_exists(_d.atlas)) return "no atlas";
    var _a = _d.atlas, _text = "waiting " + string(array_length(_a.waiting)) + ", loading " + string(array_length(_a.loading)) + ", measuring " + string(_a.measuring != undefined) + ", packing again " + string(_a.repack_left != undefined);
    for (var _i = 0; _i < array_length(_a.pages); _i++)
    {
        var _p = _a.pages[_i];
        _text += "; page " + string(_p.number) + " " + _p.stage + ", dirty " + string(_p.dirty()) + ", fresh " + string(array_length(_p.fresh)) + ", lost " + string(_p.lost) + ", places " + string(array_length(_p.places)) + ", size " + string(_p.packer.width) + "x" + string(_p.packer.height) + ", surface " + string(surface_exists(_p.surface)) + ", closed " + string(_p.closed) + ", generation " + string(_p.generation);
    }
    return _text;
}

function at_end()
{
    var _at = global.at;
    _at.at = 99999;
    at_log("pass=" + string(_at.pass) + " fail=" + string(_at.fail) + " in " + string((get_timer() - _at.started) div 1000000) + " s");
    at_log("RESULT=" + (_at.fail == 0 && _at.pass > 0 ? "PASS" : "FAIL"));
    if (__atlas_is_web())
    {
        var _headers = ds_map_create();
        http_request("/save?name=" + AT_PREFIX + "_log.txt", "POST", _headers, string_join_ext("\n", _at.lines));
        ds_map_destroy(_headers);
    }
    else if (os_type != os_ios) game_end(_at.fail == 0 ? 0 : 1);
}

// --- pictures --------------------------------------------------------------------------------------------------------

/// A picture that shows mistakes: a solid frame up to the edge, half transparent parts, colours in fully transparent pixels
function at_picture(_w, _h, _seed, _border = 0)
{
    var _s = surface_create(_w, _h), _c = make_colour_hsv((_seed * 37) & 255, 255, 255), _d = make_colour_hsv((_seed * 37 + 128) & 255, 255, 255);
    surface_set_target(_s);
    draw_clear_alpha(c_black, 0);
    gpu_push_state();
    gpu_set_blendenable(false);
    draw_primitive_begin(pr_trianglelist);
    at_rect(_border, _border, _w - _border * 2, _h - _border * 2, _c, 1);
    at_rect(_border + 2, _border + 2, _w - _border * 2 - 4, _h - _border * 2 - 4, _d, 0.5);
    at_rect(_border + 5, _border + 4, (_w - _border * 2) div 3, (_h - _border * 2) div 3, c_white, 1);
    draw_primitive_end();
    gpu_pop_state();
    surface_reset_target();
    return _s;
}

function at_rect(_x, _y, _w, _h, _c, _a)
{
    if (_w <= 0 || _h <= 0) return;
    draw_vertex_colour(_x, _y, _c, _a); draw_vertex_colour(_x + _w, _y, _c, _a); draw_vertex_colour(_x, _y + _h, _c, _a);
    draw_vertex_colour(_x + _w, _y, _c, _a); draw_vertex_colour(_x + _w, _y + _h, _c, _a); draw_vertex_colour(_x, _y + _h, _c, _a);
}

/// [the sprite in the atlas, a separate copy of the same picture]
function at_pair(_atlas, _w, _h, _seed, _border = 0, _callback = undefined)
{
    var _s = at_picture(_w, _h, _seed, _border), _ox = _seed mod 7, _oy = _seed mod 5;
    var _pair = [atlas_sprite_create_from_surface(_atlas, _s, 0, 0, _w, _h, false, false, _ox, _oy, _callback), sprite_create_from_surface(_s, 0, 0, _w, _h, false, false, _ox, _oy)];
    surface_free(_s);
    return _pair;
}

/// Draws both the same way and gives the largest difference of a colour channel [largest, pixels that differ by more than _limit]
function at_difference(_a, _b, _draw, _limit = 0, _w = 160, _h = 160)
{
    var _bytes = [];
    for (var _k = 0; _k < 2; _k++)
    {
        var _s = surface_create(_w, _h);
        surface_set_target(_s);
        draw_clear_alpha(make_colour_rgb(40, 80, 120), 1);
        _draw(_k == 0 ? _a : _b);
        surface_reset_target();
        draw_flush();
        _bytes[_k] = buffer_create(_w * _h * 4, buffer_fixed, 1);
        buffer_get_surface(_bytes[_k], _s, 0);
        surface_free(_s);
    }
    var _most = 0, _count = 0;
    if (buffer_md5(_bytes[0], 0, _w * _h * 4) != buffer_md5(_bytes[1], 0, _w * _h * 4))
    {
        for (var _i = 0; _i < _w * _h * 4; _i += 4)
        {
            if (buffer_peek(_bytes[0], _i, buffer_u32) == buffer_peek(_bytes[1], _i, buffer_u32)) continue;
            var _here = 0;
            for (var _c = 0; _c < 4; _c++) _here = max(_here, abs(buffer_peek(_bytes[0], _i + _c, buffer_u8) - buffer_peek(_bytes[1], _i + _c, buffer_u8)));
            _most = max(_most, _here);
            if (_here > _limit) _count++;
        }
    }
    buffer_delete(_bytes[0]); buffer_delete(_bytes[1]);
    return [_most, _count];
}

function at_same(_name, _pair, _frame = 0)
{
    global.at.frame = _frame;
    var _d = at_difference(_pair[0], _pair[1], function(_s) { draw_sprite(_s, global.at.frame, 20, 20); });
    return at_check(_name + ": same pixels", _d[0] == 0, _d);
}

function at_free(_pairs) { for (var _i = 0; _i < array_length(_pairs); _i++) if (sprite_exists(_pairs[_i][1])) sprite_delete(_pairs[_i][1]); }

/// No two pictures of a page overlap, all are inside, and the packer's sum is right
function at_pages_sound(_atlas)
{
    for (var _i = 0; _i < array_length(_atlas.pages); _i++)
    {
        var _p = _atlas.pages[_i], _grid = ds_grid_create(_p.packer.width, _p.packer.height), _sum = 0, _pad = _atlas.padding;
        ds_grid_clear(_grid, 0);
        for (var _k = 0; _k < array_length(_p.places); _k++)
        {
            var _frames = _p.places[_k].frames;
            for (var _f = 0; _f < array_length(_frames); _f++)
            {
                var _r = _frames[_f], _x0 = _r.x - _pad, _y0 = _r.y - _pad, _x1 = _r.x + _r.w + _pad - 1, _y1 = _r.y + _r.h + _pad - 1;
                if (!at_check("inside the page", _x0 >= 0 && _y0 >= 0 && _x1 < _p.packer.width && _y1 < _p.packer.height, [_x0, _y0, _x1, _y1])) continue;
                at_check("no overlap", ds_grid_get_max(_grid, _x0, _y0, _x1, _y1) == 0, [_x0, _y0, _x1, _y1]);
                ds_grid_set_region(_grid, _x0, _y0, _x1, _y1, 1);
                _sum += (_x1 - _x0 + 1) * (_y1 - _y0 + 1);
            }
        }
        at_equal("used pixels", _p.packer.used, _sum);
        ds_grid_destroy(_grid);
    }
}

// --- suites ----------------------------------------------------------------------------------------------------------

function at_packer(_d, _step)
{
    random_set_seed(11 + _step);
    var _p = new __atlas_packer(64, 64, 256, 256), _grid = ds_grid_create(256, 256), _list = [];
    ds_grid_clear(_grid, 0);
    for (var _i = 0; _i < 400; _i++)
    {
        if (array_length(_list) > 0 && irandom(99) < (_i < 200 ? 30 : 65))
        {
            var _at = irandom(array_length(_list) - 1), _r = _list[_at];
            array_delete(_list, _at, 1);
            ds_grid_set_region(_grid, _r[0], _r[1], _r[0] + _r[2] - 1, _r[1] + _r[3] - 1, 0);
            _p.remove(_r[0], _r[1], _r[2], _r[3]);
            continue;
        }
        var _w = 2 + irandom(40);
        var _h = 2 + irandom(40);
        var _place = _p.insert(_w, _h);
        while (_place == undefined && _p.grow()) _place = _p.insert(_w, _h);
        if (_place == undefined) continue;
        at_check("inside", _place[0] >= 0 && _place[1] >= 0 && _place[0] + _w <= _p.width && _place[1] + _h <= _p.height, _place);
        at_check("free room", ds_grid_get_max(_grid, _place[0], _place[1], _place[0] + _w - 1, _place[1] + _h - 1) == 0, _place);
        ds_grid_set_region(_grid, _place[0], _place[1], _place[0] + _w - 1, _place[1] + _h - 1, 1);
        array_push(_list, [_place[0], _place[1], _w, _h]);
    }
    at_equal("used", _p.used, ds_grid_get_sum(_grid, 0, 0, 255, 255));
    ds_grid_destroy(_grid);
    at_check("too large", _p.insert(300, 3) == undefined);
    at_check("nothing", _p.insert(0, 3) == undefined);
    return _step >= 3;
}

function at_pixels(_d, _step)
{
    if (_step == 0)
    {
        _d.calls = 0; _d.shared = 0;
        _d.atlas = atlas_create({ page_size: 512 });
        _d.pairs = [];
        global.at.count = _d;
        for (var _i = 0; _i < 60; _i++)
        {
            var _w = 3 + (_i * 13) mod 70, _h = 3 + (_i * 29) mod 60;
            _d.pairs[_i] = at_pair(_d.atlas, _w, _h, _i, _i mod 4 == 3 ? min(_w, _h) div 4 : 0, function(_sprite, _shared) { global.at.count.calls++; global.at.count.shared += _shared; });
        }
        at_same("before sharing", _d.pairs[5]);
        at_equal("no page yet", atlas_sprite_get_page(_d.atlas, _d.pairs[5][0]), -1);
        return false;
    }
    // some are looked at while the work is going on: no frame may be wrong
    at_same("during the work", _d.pairs[_step mod 60]);
    if (!atlas_is_ready(_d.atlas)) return false;
    var _can = atlas_is_supported();
    for (var _i = 0; _i < 60; _i++)
    {
        at_same("picture " + string(_i), _d.pairs[_i]);
        at_equal("state", atlas_sprite_get_state(_d.atlas, _d.pairs[_i][0]), _can ? AtlasState.Shared : AtlasState.Alone);
        at_equal("width", sprite_get_width(_d.pairs[_i][0]), sprite_get_width(_d.pairs[_i][1]));
        at_equal("origin", sprite_get_yoffset(_d.pairs[_i][0]), sprite_get_yoffset(_d.pairs[_i][1]));
    }
    at_equal("one callback each", _d.calls, 60);
    at_equal("callbacks say shared", _d.shared, _can ? 60 : 0);
    if (_can) at_check("few pages", array_length(_d.atlas.pages) <= 2, array_length(_d.atlas.pages));
    at_pages_sound(_d.atlas);
    at_free(_d.pairs);
    atlas_destroy(_d.atlas);
    return true;
}

/// Filtering, scaling, turning, part, stretched and tiled drawing beside brightly coloured neighbours
function at_scaled(_d, _step)
{
    if (_step == 0)
    {
        _d.atlas = atlas_create({ page_size: 512 });
        _d.pairs = [];
        // HTML5 fills a separate texture up to 16, 32, 64 ... pixels with nothing, so the right and bottom edge of any other size fade when they are
        // filtered. The sprite to compare with must not have that fault; in the atlas these edges are clean.
        var _web = __atlas_is_web();
        for (var _i = 0; _i < 40; _i++) _d.pairs[_i] = at_pair(_d.atlas, _web ? 16 << (_i & 1) : 16 + _i mod 5, _web ? 16 << ((_i >> 1) & 1) : 20 + _i mod 3, _i, _i mod 3 == 2 ? 4 : 0);
        return false;
    }
    if (!atlas_is_ready(_d.atlas)) return false;
    var _worst = 0;
    gpu_set_tex_filter(true);
    for (var _i = 0; _i < 40; _i++)
    {
        global.at.scale = 0.21 + _i * 0.17; global.at.turn = _i * 13;
        var _limit = 24;        // the edge pixels of a cut-out picture may round differently
        var _a = at_difference(_d.pairs[_i][0], _d.pairs[_i][1], function(_s) { draw_sprite_ext(_s, 0, 30.3, 30.7, global.at.scale, global.at.scale, 0, c_white, 1); }, _limit);
        at_check("scale " + string(global.at.scale), _a[1] == 0, _a);
        var _b = at_difference(_d.pairs[_i][0], _d.pairs[_i][1], function(_s) { draw_sprite_ext(_s, 0, 70, 70, global.at.scale, -global.at.scale, global.at.turn, c_yellow, 0.7); }, _limit);
        at_check("turned " + string(global.at.turn), _b[1] == 0, _b);
        var _c = at_difference(_d.pairs[_i][0], _d.pairs[_i][1], function(_s) { draw_sprite_part_ext(_s, 0, 3, 2, 9, 11, 10, 10, 4, 4, c_white, 1); }, _limit);
        at_check("part", _c[1] == 0, _c);
        var _e = at_difference(_d.pairs[_i][0], _d.pairs[_i][1], function(_s) { draw_sprite_stretched(_s, 0, 5, 5, 140, 100); }, _limit);
        at_check("stretched", _e[1] == 0, _e);
        _worst = max(_worst, _a[0], _b[0], _c[0], _e[0]);
    }
    gpu_set_tex_filter(false);
    for (var _i = 0; _i < 40; _i += 5)
    {
        var _t = at_difference(_d.pairs[_i][0], _d.pairs[_i][1], function(_s) { draw_sprite_tiled(_s, 0, 3, 4); });
        at_check("tiled", _t[0] == 0, _t);
    }
    at_log("largest difference with filtering: " + string(_worst) + " of 255");
    at_free(_d.pairs);
    atlas_destroy(_d.atlas);
    return true;
}

function at_files(_d, _step)
{
    if (_step == 0)
    {
        _d.atlas = atlas_create({ page_size: 512 });
        _d.calls = []; global.at.count = _d;
        _d.call = function(_sprite, _shared) { array_push(global.at.count.calls, _shared); };
        _d.list = [];
        if (!__atlas_is_web())
        {
            var _s = at_picture(40, 30, 3), _strip = surface_create(96, 20);
            surface_save(_s, AT_PREFIX + "_one.png");
            surface_set_target(_strip); draw_clear_alpha(c_black, 0);
            gpu_set_blendenable(false);
            draw_primitive_begin(pr_trianglelist);
            for (var _i = 0; _i < 4; _i++) at_rect(_i * 24 + _i * 2, 2, 20 - _i * 3, 15, make_colour_hsv(_i * 60, 255, 255), 1);
            draw_primitive_end();
            gpu_set_blendenable(true);
            surface_reset_target();
            surface_save(_strip, AT_PREFIX + "_strip.png");
            surface_free(_s); surface_free(_strip);
            var _b = buffer_load(AT_PREFIX + "_one.png");
            array_push(_d.list, [atlas_sprite_add(_d.atlas, AT_PREFIX + "_one.png", 1, false, false, 4, 5, _d.call), sprite_add(AT_PREFIX + "_one.png", 1, false, false, 4, 5), 1]);
            array_push(_d.list, [atlas_sprite_add(_d.atlas, AT_PREFIX + "_strip.png", 4, false, false, 0, 0, _d.call), sprite_add(AT_PREFIX + "_strip.png", 4, false, false, 0, 0), 4]);
            array_push(_d.list, [atlas_sprite_add_ext(_d.atlas, AT_PREFIX + "_strip.png", 4, 0, 0, _d.call), sprite_add(AT_PREFIX + "_strip.png", 4, false, false, 0, 0), 4]);
            array_push(_d.list, [atlas_sprite_add_buffer(_d.atlas, _b, 1, 4, 5, _d.call), sprite_add(AT_PREFIX + "_one.png", 1, false, false, 4, 5), 1]);
            buffer_delete(_b);
        }
        // a picture inside the code: the way a game would get one from a server
        _d.png = buffer_base64_decode("iVBORw0KGgoAAAANSUhEUgAAAAQAAAAECAYAAACp8Z5+AAAAFklEQVR42mP8z8BQz0AEYBxVSF+FAP5FDvcfRYWgAAAAAElFTkSuQmCC");
        _d.small = atlas_sprite_add_buffer(_d.atlas, _d.png, 1, 0, 0, _d.call);
        at_check("picture from a buffer", _d.small != -1);
        // frames and copies
        var _f = [at_pair(_d.atlas, 20, 20, 1), at_pair(_d.atlas, 20, 20, 2), at_pair(_d.atlas, 20, 20, 3)];
        _d.frames = atlas_sprite_create_from_frames(_d.atlas, [_f[0][1], _f[1][1], _f[2][1]], 2, 3, _d.call);
        _d.f = _f;
        _d.copy = atlas_sprite_duplicate(_d.atlas, _f[1][1], _d.call);
        if (__atlas_is_web())
        {
            // there sprite_duplicate gives an empty picture when the sprite came from a surface
            var _s3 = at_picture(20, 20, 3);
            _d.own = sprite_create_from_surface(_s3, 0, 0, 20, 20, false, false, sprite_get_xoffset(_f[2][1]), sprite_get_yoffset(_f[2][1]));
            surface_free(_s3);
        }
        else _d.own = sprite_duplicate(_f[2][1]);
        at_equal("taking over keeps the id", atlas_add(_d.atlas, _d.own, _d.call), _d.own);
        at_equal("taking over twice", atlas_add(_d.atlas, _d.own), _d.own);
        return false;
    }
    if (!atlas_is_ready(_d.atlas)) return false;
    var _wanted = array_length(_d.list) + 4;
    at_equal("callbacks", array_length(_d.calls), _wanted);
    for (var _i = 0; _i < array_length(_d.list); _i++)
    {
        at_equal("frames", sprite_get_number(_d.list[_i][0]), _d.list[_i][2]);
        for (var _k = 0; _k < _d.list[_i][2]; _k++) at_same("file " + string(_i) + " frame " + string(_k), _d.list[_i], _k);
        sprite_delete(_d.list[_i][1]);
    }
    at_equal("buffer picture size", sprite_get_width(_d.small), 4);
    at_equal("frames in order", sprite_get_number(_d.frames), 3);
    for (var _k = 0; _k < 3; _k++)
    {
        global.at.frame = _k;
        var _one = at_difference(_d.frames, _d.f[_k][1], function(_s) { draw_sprite(_s, sprite_get_number(_s) > 1 ? global.at.frame : 0, 20 + sprite_get_xoffset(_s), 20 + sprite_get_yoffset(_s)); });
        at_check("frame " + string(_k), _one[0] == 0, _one);
    }
    at_same("copy", [_d.copy, _d.f[1][1]]);
    at_same("taken over", [_d.own, _d.f[2][1]]);
    at_pages_sound(_d.atlas);
    buffer_delete(_d.png);
    at_free(_d.f);
    atlas_destroy(_d.atlas);
    return true;
}

function at_broken(_d, _step)
{
    if (_step == 0)
    {
        _d.atlas = atlas_create({ page_size: 256, padding: "much", nonsense: 4 });
        _d.calls = []; global.at.count = _d;
        _d.call = function(_sprite, _shared) { array_push(global.at.count.calls, _shared); };
        var _b = buffer_create(400, buffer_fixed, 1);
        buffer_fill(_b, 0, buffer_u8, 77, 400);
        at_equal("buffer without a picture", atlas_sprite_add_buffer(_d.atlas, _b, 1, 0, 0), -1);
        at_equal("buffer range", atlas_sprite_add_buffer(_d.atlas, _b, 1, 0, 0, undefined, 390, 100), -1);
        if (!__atlas_is_web())
        {
            buffer_save(_b, AT_PREFIX + "_broken.png");
            at_equal("missing file", atlas_sprite_add(_d.atlas, "not_there.png", 1, false, false, 0, 0, _d.call), -1);
            at_equal("broken file", atlas_sprite_add(_d.atlas, AT_PREFIX + "_broken.png", 1, false, false, 0, 0, _d.call), -1);
            _d.late = atlas_sprite_add_ext(_d.atlas, AT_PREFIX + "_broken.png", 1, 0, 0, _d.call);
        }
        buffer_delete(_b);
        _d.huge = at_pair(_d.atlas, 300, 40, 8, 0, _d.call);
        _d.exact = at_pair(_d.atlas, 252, 252, 9, 0, _d.call);
        _d.one = at_pair(_d.atlas, 1, 1, 10, 0, _d.call);
        _d.clear = at_pair(_d.atlas, 30, 30, 11, 15, _d.call);
        at_equal("no atlas", atlas_sprite_add(undefined, "x.png", 1, false, false, 0, 0), -1);
        at_equal("no sprite", atlas_add(_d.atlas, -1), -1);
        at_equal("no surface", atlas_sprite_create_from_surface(_d.atlas, -1, 0, 0, 5, 5, false, false, 0, 0), -1);
        at_equal("no frames", atlas_sprite_create_from_frames(_d.atlas, [], 0, 0), -1);
        at_equal("delete a stranger", atlas_sprite_delete(_d.atlas, _d.huge[1]), false);
        at_equal("replace a stranger", atlas_sprite_replace(_d.atlas, _d.huge[1], _d.huge[0]), false);
        at_equal("state of a stranger", atlas_sprite_get_state(_d.atlas, _d.huge[1]), undefined);
        return false;
    }
    if (!atlas_is_ready(_d.atlas)) return false;
    var _web = __atlas_is_web();
    at_equal("callbacks", array_length(_d.calls), _web ? 4 : 7);
    at_equal("too large stays alone", atlas_sprite_get_state(_d.atlas, _d.huge[0]), AtlasState.Alone);
    if (!_web) at_equal("broken in the background", atlas_sprite_get_state(_d.atlas, _d.late), AtlasState.Failed);
    if (atlas_is_supported()) at_equal("exactly one page", atlas_sprite_get_state(_d.atlas, _d.exact[0]), AtlasState.Shared);
    global.at.frame = 0;
    var _h = at_difference(_d.huge[0], _d.huge[1], function(_s) { draw_sprite(_s, 0, 10, 10); }, 0, 320, 64);
    at_check("too large: same pixels", _h[0] == 0, _h);
    var _x = at_difference(_d.exact[0], _d.exact[1], function(_s) { draw_sprite(_s, 0, 10, 10); }, 0, 270, 270);
    at_check("whole page: same pixels", _x[0] == 0, _x);
    at_same("one pixel", _d.one);
    at_same("nothing in it", _d.clear);
    at_free([_d.huge, _d.exact, _d.one, _d.clear]);
    atlas_destroy(_d.atlas);
    atlas_destroy(_d.atlas);
    at_equal("after destroying", atlas_exists(_d.atlas), false);
    atlas_update(_d.atlas);
    return true;
}

/// Origin, speed and nine-slice that the game changes itself must live through sharing
function at_properties(_d, _step)
{
    if (_step == 0)
    {
        _d.atlas = atlas_create({ page_size: 256 });
        _d.pair = at_pair(_d.atlas, 30, 34, 4);
        sprite_set_offset(_d.pair[0], 11, 12); sprite_set_offset(_d.pair[1], 11, 12);
        sprite_set_speed(_d.pair[0], 7, spritespeed_framespersecond);
        sprite_set_bbox_mode(_d.pair[0], bboxmode_manual);
        sprite_set_bbox(_d.pair[0], 3, 4, 20, 21);
        for (var _k = 0; _k < 2; _k++)
        {
            var _n = sprite_nineslice_create();
            _n.enabled = true; _n.left = 6; _n.right = 5; _n.top = 7; _n.bottom = 4;
            sprite_set_nineslice(_d.pair[_k], _n);
        }
        return false;
    }
    if (!atlas_is_ready(_d.atlas)) return false;
    var _s = _d.pair[0];
    at_equal("origin", [sprite_get_xoffset(_s), sprite_get_yoffset(_s)], [11, 12]);
    at_equal("speed", [sprite_get_speed(_s), sprite_get_speed_type(_s)], [7, spritespeed_framespersecond]);
    at_equal("box", [sprite_get_bbox_left(_s), sprite_get_bbox_top(_s), sprite_get_bbox_right(_s), sprite_get_bbox_bottom(_s)], [3, 4, 20, 21]);
    at_equal("nine-slice", sprite_get_nineslice(_s).left, 6);
    var _n = at_difference(_d.pair[0], _d.pair[1], function(_x) { draw_sprite_stretched(_x, 0, 8, 8, 140, 120); });
    at_check("nine-slice drawn the same", _n[1] == 0, _n);
    at_free([_d.pair]);
    atlas_destroy(_d.atlas);
    return true;
}

function at_masks(_d, _step)
{
    var _hits = function(_sprite)
    {
        sprite_index = _sprite; x = 200; y = 200; image_xscale = 1; image_yscale = 1; image_angle = 0; image_index = 0;
        var _l = x - sprite_get_xoffset(_sprite), _t = y - sprite_get_yoffset(_sprite), _me = id;
        var _r = [collision_point(_l + 10, _t + 10, _me, true, false) == _me, collision_point(_l + 55, _t + 55, _me, true, false) == _me, collision_point(_l + 70, _t + 10, _me, true, false) == _me];
        sprite_index = -1;
        return _r;
    };
    if (_step == 0)
    {
        _d.atlas = atlas_create({ page_size: 256 });
        var _s = surface_create(64, 64);
        surface_set_target(_s); draw_clear_alpha(c_black, 0); draw_triangle_colour(0, 0, 64, 0, 0, 64, c_red, c_red, c_red, false); surface_reset_target();
        _d.sprite = atlas_sprite_create_from_surface(_d.atlas, _s, 0, 0, 64, 64, false, false, 5, 5);
        surface_free(_s);
        at_equal("setting a mask", atlas_sprite_collision_mask(_d.atlas, _d.sprite, false, bboxmode_automatic, 0, 0, 0, 0, bboxkind_precise, 0), true);
        at_equal("precise mask before", _hits(_d.sprite), [true, false, false]);
        return false;
    }
    if (_step < 5 || !atlas_is_ready(_d.atlas)) return false;
    if (!variable_struct_exists(_d, "second"))
    {
        at_equal("precise mask when shared", _hits(_d.sprite), [true, false, false]);
        _d.second = at_pair(_d.atlas, 20, 20, 3);       // the page is made again
        return false;
    }
    at_equal("precise mask when the page was made again", _hits(_d.sprite), [true, false, false]);
    at_free([_d.second]);
    atlas_destroy(_d.atlas);
    return true;
}

function at_replace(_d, _step)
{
    if (_step == 0)
    {
        _d.atlas = atlas_create({ page_size: 256 });
        _d.pairs = [at_pair(_d.atlas, 40, 40, 1), at_pair(_d.atlas, 40, 40, 2), at_pair(_d.atlas, 20, 20, 3)];
        _d.round = 0; _d.calls = 0;
        return false;
    }
    if (!atlas_is_ready(_d.atlas)) { for (var _i = 0; _i < 3; _i++) if (_d.round == 0) at_same("while working", _d.pairs[_i]); return false; }
    if (_d.round < 4)
    {
        for (var _i = 0; _i < 3; _i++) at_same("round " + string(_d.round) + " picture " + string(_i), _d.pairs[_i]);
        at_pages_sound(_d.atlas);
        // another size each time, the last one too large for a page
        var _w = [60, 12, 300][min(_d.round, 2)], _h = 30 + _d.round, _s = at_picture(_w, _h, 20 + _d.round), _id = _d.pairs[1][0];
        sprite_delete(_d.pairs[1][1]);
        _d.pairs[1][1] = sprite_create_from_surface(_s, 0, 0, _w, _h, false, false, 2, 1);
        global.at.count = _d;
        at_equal("replace", atlas_sprite_replace(_d.atlas, _id, sprite_create_from_surface(_s, 0, 0, _w, _h, false, false, 2, 1), function(_sprite, _shared) { global.at.count.calls++; }), true);
        if (_d.round == 3)
        {
            // replaced again before the first replacement was done
            atlas_sprite_replace(_d.atlas, _id, sprite_create_from_surface(_s, 0, 0, _w, _h, false, false, 2, 1), function(_sprite, _shared) { global.at.count.calls++; });
        }
        surface_free(_s);
        _d.round++;
        return false;
    }
    for (var _i = 0; _i < 3; _i++) at_same("last round, picture " + string(_i), _d.pairs[_i]);
    at_equal("new width", sprite_get_width(_d.pairs[1][0]), 300);
    at_equal("callbacks", _d.calls, 4);
    at_equal("state", atlas_sprite_get_state(_d.atlas, _d.pairs[1][0]), AtlasState.Alone);
    at_free(_d.pairs);
    atlas_destroy(_d.atlas);
    return true;
}

function at_delete(_d, _step)
{
    if (_step == 0)
    {
        _d.atlas = atlas_create({ page_size: 256, start_size: 256 });
        _d.pairs = []; _d.round = 0;
        for (var _i = 0; _i < 36; _i++) _d.pairs[_i] = at_pair(_d.atlas, 36, 36, _i);
        return false;
    }
    if (!atlas_is_ready(_d.atlas)) return false;
    for (var _i = 0; _i < 36; _i++) at_same("round " + string(_d.round), _d.pairs[_i]);
    at_pages_sound(_d.atlas);
    if (atlas_is_supported()) at_equal("room is used again: still one page", array_length(_d.atlas.pages), 1);
    if (_d.round == 5)
    {
        // all gone, then the page starts from nothing
        for (var _i = 0; _i < 36; _i++) at_equal("delete", atlas_sprite_delete(_d.atlas, _d.pairs[_i][0]), true);
        at_equal("nothing left", array_length(atlas_get_sprites(_d.atlas)), 0);
        at_free(_d.pairs);
        atlas_destroy(_d.atlas);
        return true;
    }
    for (var _i = _d.round; _i < 36; _i += 3)
    {
        atlas_sprite_delete(_d.atlas, _d.pairs[_i][0]);
        at_equal("gone", sprite_exists(_d.pairs[_i][0]), false);
        sprite_delete(_d.pairs[_i][1]);
        _d.pairs[_i] = at_pair(_d.atlas, 36, 36, 100 + _i + _d.round * 40);
    }
    _d.round++;
    return false;
}

/// The surfaces are thrown away at every possible moment
function at_surfaces(_d, _step)
{
    if (_step == 0)
    {
        _d.atlas = atlas_create({ page_size: 512, budget: 0.2 });
        _d.atlas.budget = 0;        // one piece of work per step, as on a slow device
        _d.pairs = []; _d.lost = 0; _d.strangers = [];
        return false;
    }
    if (_step <= 60 && _step mod 2 == 0) array_push(_d.pairs, at_pair(_d.atlas, 20 + _step mod 23, 20 + _step mod 31, _step));
    // surfaces of the game: they may get the number of a lost one, and must stay as they are
    for (var _i = 0; _i < array_length(_d.strangers); _i++)
    {
        var _stranger = _d.strangers[_i], _there = surface_exists(_stranger);
        at_check("the game's own surface stays", _there && surface_get_width(_stranger) == 40 && surface_getpixel(_stranger, 5, 5) == c_red && surface_getpixel(_stranger, 35, 35) == c_red, _step);
        if (_there) surface_free(_stranger);
    }
    _d.strangers = [];
    if (_step mod 3 == 0)
    {
        for (var _i = 0; _i < array_length(_d.atlas.pages); _i++)
        {
            if (!_d.atlas.pages[_i].has_surface()) continue;
            surface_free(_d.atlas.pages[_i].surface);
            _d.lost++;
            var _new = surface_create(40, 40);
            surface_set_target(_new); draw_clear(c_red); surface_reset_target();
            array_push(_d.strangers, _new);
        }
    }
    if (array_length(_d.pairs) > 0) at_same("in between", _d.pairs[_step mod array_length(_d.pairs)]);
    if (_step < 80 || !atlas_is_ready(_d.atlas) || array_length(_d.strangers) > 0) return false;
    for (var _i = 0; _i < array_length(_d.pairs); _i++) at_same("after losing surfaces", _d.pairs[_i]);
    at_check("surfaces were lost", _d.lost > 3 || !atlas_is_supported(), _d.lost);
    // GameMaker itself throws the textures out and loads them again
    if (!__atlas_is_web()) draw_texture_flush();
    at_free(_d.pairs);
    atlas_destroy(_d.atlas);
    return true;
}

function at_repack(_d, _step)
{
    if (_step == 0)
    {
        _d.atlas = atlas_create({ page_size: 256, auto_repack: false });
        _d.pairs = []; _d.stage = 0; _d.called = 0;
        for (var _i = 0; _i < 120; _i++) _d.pairs[_i] = at_pair(_d.atlas, 14 + (_i * 7) mod 30, 14 + (_i * 11) mod 34, _i, _i mod 5 == 0 ? 3 : 0);
        return false;
    }
    if (_d.stage == 1) at_same("while packing again", _d.pairs[_step mod array_length(_d.pairs)]);
    if (!atlas_is_ready(_d.atlas)) return false;
    if (_d.stage == 0)
    {
        _d.before = array_length(_d.atlas.pages);
        for (var _i = 119; _i >= 0; _i--)
        {
            if (_i mod 3 == 0) continue;
            atlas_sprite_delete(_d.atlas, _d.pairs[_i][0]);
            sprite_delete(_d.pairs[_i][1]);
            array_delete(_d.pairs, _i, 1);
        }
        global.at.count = _d;
        atlas_repack(_d.atlas, function(_atlas) { global.at.count.called++; });
        _d.stage = 1;
        return false;
    }
    at_equal("callback", _d.called, 1);
    at_check("fewer pages", array_length(_d.atlas.pages) < _d.before || !atlas_is_supported(), [_d.before, array_length(_d.atlas.pages)]);
    for (var _i = 0; _i < array_length(_d.pairs); _i++) at_same("after packing again", _d.pairs[_i]);
    at_pages_sound(_d.atlas);
    at_free(_d.pairs);
    atlas_destroy(_d.atlas);
    return true;
}

function at_churn(_d, _step)
{
    if (_step == 0)
    {
        random_set_seed(5);
        _d.atlas = atlas_create({ page_size: 512, budget: 1 });
        _d.pairs = []; _d.made = 0; _d.deleted = 0; _d.most = 0;
        return false;
    }
    if (_step < 700)
    {
        var _grow = (_step div 100) mod 2 == 0;
        repeat (3)
        {
            var _n = array_length(_d.pairs);
            if (_n > 0 && irandom(99) < (_grow ? 25 : 70))
            {
                var _at = irandom(_n - 1);
                atlas_sprite_delete(_d.atlas, _d.pairs[_at][0]);
                sprite_delete(_d.pairs[_at][1]);
                array_delete(_d.pairs, _at, 1);
                _d.deleted++;
            }
            else
            {
                var _w = 4 + irandom(70);
                var _h = 4 + irandom(70);
                array_push(_d.pairs, at_pair(_d.atlas, _w, _h, _d.made, irandom(3)));
                _d.made++;
            }
        }
        _d.most = max(_d.most, array_length(_d.pairs));
        if (array_length(_d.pairs) > 0) at_same("in between", _d.pairs[irandom(array_length(_d.pairs) - 1)]);
        if (_step mod 70 == 0) at_pages_sound(_d.atlas);
        return false;
    }
    if (!atlas_is_ready(_d.atlas)) return false;
    for (var _i = 0; _i < array_length(_d.pairs); _i++) at_same("at the end", _d.pairs[_i]);
    at_pages_sound(_d.atlas);
    at_equal("sprites", array_length(atlas_get_sprites(_d.atlas)), array_length(_d.pairs));
    at_log("made " + string(_d.made) + ", deleted " + string(_d.deleted) + ", most at once " + string(_d.most) + ", pages at the end " + string(array_length(_d.atlas.pages)));
    at_free(_d.pairs);
    atlas_destroy(_d.atlas);
    return true;
}

/// No checks of the time, only numbers for the log: 1000 pictures, made, packed, packed again and loaded from a file
function at_time(_d, _step)
{
    if (_step == 0) { _d.atlas = atlas_create(); _d.made = 0; _d.stage = 0; _d.sprites = []; }
    if (_d.stage == 0)
    {
        repeat (50)
        {
            var _s = at_picture(24 + (_d.made * 13) mod 70, 24 + (_d.made * 29) mod 60, _d.made);
            array_push(_d.sprites, atlas_sprite_create_from_surface(_d.atlas, _s, 0, 0, surface_get_width(_s), surface_get_height(_s), false, false, 0, 0));
            surface_free(_s);
            _d.made++;
        }
        if (_d.made >= 1000) { _d.stage = 1; _d.from = get_timer(); }
        return false;
    }
    if (_d.stage < 3 && !atlas_is_ready(_d.atlas)) return false;
    var _ms = string((get_timer() - _d.from) div 1000);
    if (_d.stage == 1)
    {
        var _s = atlas_get_stats(_d.atlas);
        at_log("time: 1000 pictures ready " + _ms + " ms after the last one was added, longest step " + string_format(_s.longest_ms, 0, 1) + " ms, pages " + string(_s.pages) + ", filled " + string(round(_s.filled * 100)) + "%");
        at_log("time: longest pieces in microseconds " + json_stringify(_d.atlas.slow));
        _d.atlas.longest = 0; _d.atlas.slow = {};
        _d.from = get_timer(); _d.stage = 2;
        atlas_repack(_d.atlas);
        return false;
    }
    if (_d.stage == 2)
    {
        at_log("time: packed again in " + _ms + " ms, longest step " + string_format(atlas_get_stats(_d.atlas).longest_ms, 0, 1) + " ms, filled " + string(round(atlas_get_stats(_d.atlas).filled * 100)) + "%");
        at_log("time: longest pieces in microseconds " + json_stringify(_d.atlas.slow));
        if (__atlas_is_web()) { atlas_destroy(_d.atlas); return true; }
        _d.from = get_timer();
        atlas_save(_d.atlas, AT_PREFIX + "_many");
        at_log("time: saved in " + string((get_timer() - _d.from) div 1000) + " ms");
        _d.other = atlas_create();
        _d.from = get_timer();
        at_equal("loaded", array_length(atlas_load(_d.other, AT_PREFIX + "_many")), 1000);
        at_log("time: atlas_load took " + string((get_timer() - _d.from) div 1000) + " ms");
        _d.stage = 3;
        return false;
    }
    if (!atlas_is_ready(_d.other)) return false;
    at_log("time: loaded pages ready after " + _ms + " ms, longest step " + string_format(atlas_get_stats(_d.other).longest_ms, 0, 1) + " ms");
    atlas_destroy(_d.atlas);
    atlas_destroy(_d.other);
    return true;
}

/// Making and destroying many atlases leaves nothing behind
function at_cleanup(_d, _step)
{
    var _count = function() { gc_collect(); var _c = debug_event("ResourceCounts", true); return is_struct(_c) ? json_stringify(_c) : ""; };
    if (_step == 0) { _d.round = 0; _d.before = __atlas_is_web() ? undefined : _count(); _d.atlas = -1; return false; }
    if (_d.atlas != -1 && !atlas_is_ready(_d.atlas) && _d.round mod 3 != 0) return false;
    if (_d.atlas != -1) { at_free(_d.pairs); atlas_destroy(_d.atlas); }     // every third one in the middle of its work
    if (_d.round == 30)
    {
        at_equal("no atlas left", array_length(__atlas_system().atlases), 0);
        if (_d.before != undefined)
        {
            var _after = _count();
            at_log("counts before " + _d.before + ", after " + _after);
            var _a = json_parse(_d.before), _b = json_parse(_after), _names = ["spriteCount", "surfaceCount", "bufferCount"];
            for (var _i = 0; _i < 3; _i++) at_check(_names[_i], is_numeric(_a[$ _names[_i]]) && _a[$ _names[_i]] == _b[$ _names[_i]], [_a[$ _names[_i]], _b[$ _names[_i]]]);
        }
        return true;
    }
    _d.atlas = atlas_create({ page_size: 512 });
    _d.pairs = [];
    for (var _i = 0; _i < 20; _i++) _d.pairs[_i] = at_pair(_d.atlas, 30, 30, _i);
    _d.round++;
    return false;
}

function at_write(_name, _text)
{
    var _f = file_text_open_write(_name);
    file_text_write_string(_f, _text);
    file_text_close(_f);
}

function at_saving(_d, _step)
{
    if (_step == 0)
    {
        _d.atlas = atlas_create({ page_size: 256 }); _d.other = -1; _d.again = -1;
        _d.pairs = [];
        for (var _i = 0; _i < 60; _i++)
        {
            _d.pairs[_i] = at_pair(_d.atlas, 14 + (_i * 7) mod 40, 14 + (_i * 11) mod 34, _i, _i mod 5 == 0 ? 3 : 0);
            atlas_sprite_set_name(_d.atlas, _d.pairs[_i][0], "picture " + string(_i));
        }
        at_equal("find a name", atlas_find(_d.atlas, "picture 7"), _d.pairs[7][0]);
        at_equal("get a name", atlas_sprite_get_name(_d.atlas, _d.pairs[7][0]), "picture 7");
        at_equal("no such name", atlas_find(_d.atlas, "width"), -1);
        atlas_sprite_set_name(_d.atlas, _d.pairs[8][0], "picture 7");
        at_equal("the last one has it", atlas_find(_d.atlas, "picture 7"), _d.pairs[8][0]);
        atlas_sprite_set_name(_d.atlas, _d.pairs[7][0], "picture 7");
        atlas_sprite_set_name(_d.atlas, _d.pairs[8][0], "picture 8");
        at_equal("not while working", atlas_save(_d.atlas, AT_PREFIX + "_saved"), -1);
        return false;
    }
    if (!atlas_is_ready(_d.atlas)) return false;
    if (__atlas_is_web())
    {
        at_equal("no saving here", atlas_save(_d.atlas, AT_PREFIX + "_saved"), -1);
        at_free(_d.pairs);
        atlas_destroy(_d.atlas);
        return true;
    }
    if (_d.other == -1)
    {
        at_equal("saved", atlas_save(_d.atlas, AT_PREFIX + "_saved"), 60);
        _d.other = atlas_create({ page_size: 512 });
        at_equal("missing files", array_length(atlas_load(_d.other, "not_there")), 0);
        at_write(AT_PREFIX + "_bad.json", "{ \"atlas\": 1, \"pages\": [ 3");
        at_equal("broken json", array_length(atlas_load(_d.other, AT_PREFIX + "_bad")), 0);
        at_write(AT_PREFIX + "_bad.json", "{ \"atlas\": 1, \"padding\": 2, \"pages\": [ {} ], \"sprites\": [ {} ] }");
        at_equal("json without its parts", array_length(atlas_load(_d.other, AT_PREFIX + "_bad")), 0);
        var _small = atlas_create({ page_size: 256, padding: 4 });
        at_equal("another padding", array_length(atlas_load(_small, AT_PREFIX + "_saved")), 0);
        atlas_destroy(_small);
        _d.list = atlas_load(_d.other, AT_PREFIX + "_saved");
        if (!at_equal("loaded", array_length(_d.list), 60)) return true;
        at_equal("width at once", sprite_get_width(_d.list[9]), sprite_get_width(_d.pairs[9][1]));
        // new pictures go on working beside it, and a loaded one may be deleted before it is ready
        _d.extra = at_pair(_d.other, 40, 40, 90);
        atlas_sprite_delete(_d.other, _d.list[3]);
        return false;
    }
    if (!atlas_is_ready(_d.other)) return false;
    if (_d.again == -1)
    {
        for (var _i = 0; _i < 60; _i++)
        {
            if (_i == 3) continue;
            var _s = atlas_find(_d.other, "picture " + string(_i));
            at_equal("same order", _s, _d.list[_i]);
            at_same("loaded picture " + string(_i), [_s, _d.pairs[_i][1]]);
            at_equal("origin", sprite_get_xoffset(_s), sprite_get_xoffset(_d.pairs[_i][1]));
        }
        at_same("new beside loaded", _d.extra);
        at_pages_sound(_d.other);
        at_equal("saved again", atlas_save(_d.other, AT_PREFIX + "_saved"), 60);
        atlas_repack(_d.other);
        _d.again = 1;
        return false;
    }
    for (var _i = 0; _i < 60; _i++) if (_i != 3) at_same("loaded and packed again " + string(_i), [_d.list[_i], _d.pairs[_i][1]]);
    at_free(_d.pairs);
    at_free([_d.extra]);
    atlas_destroy(_d.other);
    atlas_destroy(_d.atlas);
    return true;
}

function at_numbers(_d, _step)
{
    if (_step == 0)
    {
        _d.atlas = atlas_create({ page_size: 256, start_size: 256 });
        _d.pairs = [at_pair(_d.atlas, 60, 60, 1), at_pair(_d.atlas, 300, 60, 2)];
        at_equal("working", atlas_get_stats(_d.atlas).working, 2);
        return false;
    }
    if (!atlas_is_ready(_d.atlas)) return false;
    if (!variable_struct_exists(_d, "later"))
    {
        var _s = atlas_get_stats(_d.atlas), _can = atlas_is_supported();
        at_equal("sprites", _s.sprites, 2);
        at_equal("shared", _s.shared, _can ? 1 : 0);
        at_equal("alone", _s.alone, _can ? 1 : 2);
        if (_can)
        {
            at_equal("texture bytes", _s.texture_bytes, 262144);
            at_check("filled", abs(_s.filled - 4096 / 65536) < 0.001, _s.filled);
        }
        atlas_free_surfaces(_d.atlas);
        at_equal("surfaces freed", atlas_get_stats(_d.atlas).surface_bytes, 0);
        _d.later = at_pair(_d.atlas, 30, 30, 3);
        atlas_flush(_d.atlas);
        at_same("at once after a flush", _d.later);
        return false;
    }
    at_same("after freeing the surfaces", _d.pairs[0]);
    at_same("the one added later", _d.later);
    at_free(_d.pairs);
    at_free([_d.later]);
    atlas_destroy(_d.atlas);
    at_equal("no atlas", atlas_get_stats(_d.atlas).sprites, 0);
    return true;
}

/// What phones show
function at_screen()
{
    var _n = array_length(global.at.lines), _text = "GMRuntimeAtlas self-test\n";
    for (var _i = max(0, _n - 22); _i < _n; _i++) _text += global.at.lines[_i] + "\n";
    return _text;
}
