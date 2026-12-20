/// GMRuntimeAtlas: saving a finished atlas and loading it again. Nothing here is for games to call.

/// @ignore
function __atlas_set_name(_atlas, _entry, _name)
{
    if (_entry.name != "") ds_map_delete(_atlas.names, _entry.name);
    var _other = _atlas.names[? _name];
    if (_other != undefined) _other.name = "";
    _entry.name = _name;
    if (_name != "") _atlas.names[? _name] = _entry;
}

/// @ignore
function __atlas_box(_x, _y, _scale, _left, _top, _w, _h, _colour)
{
    var _x0 = _x + _left * _scale, _y0 = _y + _top * _scale, _x1 = _x + (_left + _w) * _scale, _y1 = _y + (_top + _h) * _scale;
    draw_primitive_begin(pr_linelist);
    draw_vertex_colour(_x0, _y0, _colour, 1); draw_vertex_colour(_x1, _y0, _colour, 1);
    draw_vertex_colour(_x1, _y0, _colour, 1); draw_vertex_colour(_x1, _y1, _colour, 1);
    draw_vertex_colour(_x1, _y1, _colour, 1); draw_vertex_colour(_x0, _y1, _colour, 1);
    draw_vertex_colour(_x0, _y1, _colour, 1); draw_vertex_colour(_x0, _y0, _colour, 1);
    draw_primitive_end();
}

/// @ignore
function __atlas_save(_atlas, _path)
{
    if (!atlas_is_ready(_atlas) || __atlas_is_web()) return -1;
    var _pages = _atlas.pages, _index = ds_map_create(), _out = { atlas: 1, padding: _atlas.padding, pages: [], sprites: [] };
    for (var _i = 0; _i < array_length(_pages); _i++)
    {
        var _p = _pages[_i], _k = _p.packer;
        _index[? _p.number] = _i;
        _p.need_surface();
        // need_surface marks the page when it had to draw it again; what the game sees is still right
        _p.dirty_top = infinity;
        _p.dirty_bottom = 0;
        surface_save(_p.surface, _path + "_" + string(_i) + ".png");
        array_push(_out.pages, { size: [_k.width, _k.height, _k.used, _k.count], sky: [_k.sky_x, _k.sky_y, _k.sky_w], holes: _k.holes });
    }
    for (var _i = 0; _i < array_length(_atlas.entries); _i++)
    {
        var _e = _atlas.entries[_i];
        if (_e.now == undefined || !sprite_exists(_e.sprite)) continue;
        var _frames = [], _s = _e.sprite, _n = sprite_get_nineslice(_s);
        for (var _f = 0; _f < array_length(_e.now.frames); _f++)
        {
            var _r = _e.now.frames[_f];
            array_push(_frames, [_r.x, _r.y, _r.w, _r.h, _r.cut_x, _r.cut_y]);
        }
        var _one = { id: _e.name, page: _index[? _e.now.page.number], size: [_e.now.width, _e.now.height, sprite_get_xoffset(_s), sprite_get_yoffset(_s)], rate: [sprite_get_speed(_s), sprite_get_speed_type(_s)],
            box: [sprite_get_bbox_mode(_s), sprite_get_bbox_left(_s), sprite_get_bbox_top(_s), sprite_get_bbox_right(_s), sprite_get_bbox_bottom(_s)], frames: _frames };
        if (is_struct(_n) && _n.enabled) _one.nine = [_n.left, _n.top, _n.right, _n.bottom, _n.tilemode[0], _n.tilemode[1], _n.tilemode[2], _n.tilemode[3], _n.tilemode[4]];
        if (_e.mask != undefined) _one.mask = _e.mask;
        array_push(_out.sprites, _one);
    }
    ds_map_destroy(_index);
    var _text = json_stringify(_out), _b = buffer_create(string_byte_length(_text), buffer_fixed, 1);
    buffer_write(_b, buffer_text, _text);
    buffer_save(_b, _path + ".json");
    buffer_delete(_b);
    return array_length(_out.sprites);
}

/// @ignore is _list an array of at least _n numbers?
function __atlas_numbers(_list, _n)
{
    if (!is_array(_list) || array_length(_list) < _n) return false;
    for (var _i = 0; _i < array_length(_list); _i++) if (!is_numeric(_list[_i])) return false;
    return true;
}

/// @ignore everything is checked before anything is made: the files may come from a player
function __atlas_check_saved(_atlas, _in)
{
    if (!is_struct(_in) || _in[$ "atlas"] != 1 || _in[$ "padding"] != _atlas.padding || !is_array(_in[$ "pages"]) || !is_array(_in[$ "sprites"])) return false;
    var _pages = _in.pages, _sprites = _in.sprites, _pad = _atlas.padding;
    for (var _i = 0; _i < array_length(_pages); _i++)
    {
        var _p = _pages[_i];
        if (!is_struct(_p) || !__atlas_numbers(_p[$ "size"], 4) || !is_array(_p[$ "sky"]) || array_length(_p.sky) != 3 || !is_array(_p[$ "holes"])) return false;
        for (var _k = 0; _k < 3; _k++) if (!__atlas_numbers(_p.sky[_k], 1)) return false;
        var _w = _p.size[0], _h = _p.size[1], _n = array_length(_p.sky[0]), _sum = 0;
        if (_w < 1 || _h < 1 || _w > _atlas.page_size || _h > _atlas.page_size || array_length(_p.sky[1]) != _n || array_length(_p.sky[2]) != _n) return false;
        for (var _k = 0; _k < _n; _k++)
        {
            if (_p.sky[0][_k] != _sum || _p.sky[2][_k] < 1 || _p.sky[1][_k] < 0 || _p.sky[1][_k] > _h) return false;
            _sum += _p.sky[2][_k];
        }
        if (_sum != _w) return false;
        for (var _k = 0; _k < array_length(_p.holes); _k++)
        {
            var _o = _p.holes[_k];
            if (!__atlas_numbers(_o, 4) || _o[0] < 0 || _o[1] < 0 || _o[2] < 1 || _o[3] < 1 || _o[0] + _o[2] > _w || _o[1] + _o[3] > _h) return false;
        }
    }
    for (var _i = 0; _i < array_length(_sprites); _i++)
    {
        var _s = _sprites[_i];
        if (!is_struct(_s) || !is_numeric(_s[$ "page"]) || _s.page < 0 || _s.page >= array_length(_pages) || frac(_s.page) != 0) return false;
        if (!is_string(_s[$ "id"]) || !__atlas_numbers(_s[$ "size"], 4) || !__atlas_numbers(_s[$ "rate"], 2) || !__atlas_numbers(_s[$ "box"], 5) || !is_array(_s[$ "frames"]) || array_length(_s.frames) < 1) return false;
        if (_s.size[0] < 1 || _s.size[1] < 1 || _s.size[0] > _atlas.page_size || _s.size[1] > _atlas.page_size) return false;
        if (variable_struct_exists(_s, "nine") && !__atlas_numbers(_s.nine, 9)) return false;
        if (variable_struct_exists(_s, "mask") && !__atlas_numbers(_s.mask, 8)) return false;
        var _size = _pages[_s.page].size;
        for (var _k = 0; _k < array_length(_s.frames); _k++)
        {
            var _f = _s.frames[_k];
            if (!__atlas_numbers(_f, 6) || _f[2] < 1 || _f[3] < 1 || _f[0] < _pad || _f[1] < _pad || _f[0] + _f[2] + _pad > _size[0] || _f[1] + _f[3] + _pad > _size[1]) return false;
            if (_f[4] < 0 || _f[5] < 0 || _f[4] + _f[2] > _s.size[0] || _f[5] + _f[3] > _s.size[1]) return false;
        }
    }
    return true;
}

/// @ignore
function __atlas_load(_atlas, _path, _callback)
{
    if (!atlas_exists(_atlas) || !__atlas_can_share() || !file_exists(_path + ".json")) return [];
    var _b = buffer_load(_path + ".json"), _in = undefined;
    if (_b == -1) return [];
    try { _in = json_parse(buffer_get_size(_b) > 0 ? buffer_read(_b, buffer_text) : ""); }
    catch (_error) { _in = undefined; }
    buffer_delete(_b);
    if (!__atlas_check_saved(_atlas, _in)) return [];

    // the pictures of the pages first: without one of them nothing is loaded
    var _n = array_length(_in.pages), _pictures = [], _good = true;
    for (var _i = 0; _i < _n; _i++)
    {
        var _picture = sprite_add(_path + "_" + string(_i) + ".png", 1, false, false, 0, 0);
        array_push(_pictures, _picture);
        if (!sprite_exists(_picture)) _good = false;
        else if (!__atlas_is_web() && (sprite_get_width(_picture) != _in.pages[_i].size[0] || sprite_get_height(_picture) != _in.pages[_i].size[1])) _good = false;
    }
    if (!_good)
    {
        for (var _i = 0; _i < _n; _i++) if (sprite_exists(_pictures[_i])) sprite_delete(_pictures[_i]);
        return [];
    }
    __atlas_worker();
    var _pages = [], _sprites = [], _scratch = -1;
    for (var _i = 0; _i < _n; _i++)
    {
        var _saved = _in.pages[_i], _p = new __atlas_page(_atlas), _k = _p.packer;
        _k.width = _saved.size[0]; _k.height = _saved.size[1]; _k.used = _saved.size[2]; _k.count = _saved.size[3];
        _k.sky_x = _saved.sky[0]; _k.sky_y = _saved.sky[1]; _k.sky_w = _saved.sky[2];
        _k.holes = _saved.holes;
        _p.picture = _pictures[_i];
        _p.mark(0, _k.height);
        if (__atlas_is_web()) _p.stage = "picture";
        array_push(_pages, _p);
        array_push(_atlas.pages, _p);
    }
    for (var _i = 0; _i < array_length(_in.sprites); _i++)
    {
        // an empty sprite of the right size, until its page is ready
        var _s = _in.sprites[_i], _w = _s.size[0], _h = _s.size[1], _frames = [];
        if (_scratch == -1 || surface_get_width(_scratch) < _w || surface_get_height(_scratch) < _h)
        {
            var _sw = _w, _sh = _h;
            if (_scratch != -1) { _sw = max(_w, surface_get_width(_scratch)); _sh = max(_h, surface_get_height(_scratch)); surface_free(_scratch); }
            _scratch = __atlas_surface(_sw, _sh);
        }
        var _sprite = sprite_create_from_surface(_scratch, 0, 0, _w, _h, false, false, _s.size[2], _s.size[3]);
        for (var _f = 0; _f < array_length(_s.frames); _f++)
        {
            if (_f > 0) sprite_add_from_surface(_sprite, _scratch, 0, 0, _w, _h, false, false);
            var _r = _s.frames[_f], _frame = new __atlas_frame(_r[4], _r[5], _r[2], _r[3]);
            _frame.x = _r[0];
            _frame.y = _r[1];
            array_push(_frames, _frame);
        }
        sprite_set_speed(_sprite, _s.rate[0], _s.rate[1]);
        sprite_set_bbox_mode(_sprite, _s.box[0]);
        sprite_set_bbox(_sprite, _s.box[1], _s.box[2], _s.box[3], _s.box[4]);
        if (variable_struct_exists(_s, "nine"))
        {
            var _nine = sprite_nineslice_create();
            _nine.enabled = true;
            _nine.left = _s.nine[0]; _nine.top = _s.nine[1]; _nine.right = _s.nine[2]; _nine.bottom = _s.nine[3];
            for (var _t = 0; _t < 5; _t++) _nine.tilemode[_t] = _s.nine[4 + _t];
            sprite_set_nineslice(_sprite, _nine);
        }
        var _entry = new __atlas_entry(_sprite, _callback), _page = _pages[_s.page];
        _entry.state = AtlasState.Placed;
        if (variable_struct_exists(_s, "mask")) _entry.mask = _s.mask;
        _entry.next = new __atlas_place(_entry, _page, _frames, undefined, _w, _h);
        array_push(_page.places, _entry.next);
        array_push(_atlas.entries, _entry);
        _atlas.lookup[? real(_sprite)] = _entry;
        if (_s.id != "") __atlas_set_name(_atlas, _entry, _s.id);
        array_push(_sprites, _sprite);
    }
    if (_scratch != -1) surface_free(_scratch);
    return _sprites;
}
