/// GMRuntimeAtlas 1.0.0: pictures loaded while the game runs share texture pages.
///
/// A picture added with sprite_add gets a texture of its own, and every change of texture ends a draw batch. This library
/// gives back a normal sprite at once, packs its picture into a shared page in the background, and then points the same
/// sprite at the page. The sprite's id never changes: objects, masks, draw_sprite and everything else go on working.
///
/// Public functions start with atlas_, everything with two underscores is internal.

#macro ATLAS_VERSION "1.0.0"

enum AtlasState
{
    Loading,    // the file or address is not here yet
    Waiting,    // here and usable with its own texture, not in a page yet
    Placed,     // has room in a page, the page is being made
    Shared,     // drawn from a shared page
    Alone,      // stays in its own texture (too large, or not possible here)
    Failed      // could not be loaded
}

// ---------------------------------------------------------------------------------------------------------------------
// Making and removing an atlas
// ---------------------------------------------------------------------------------------------------------------------

/// @desc Makes an atlas. Options (all may be left out):
///   page_size    largest page in pixels, a power of two (2048; 1024 to 4096 are sensible)
///   start_size   size of a new page, it doubles when needed (256)
///   padding      pixels around each picture that repeat its edge (2)
///   trim         leave out empty borders (true)
///   budget       milliseconds of work in one step (2)
///   auto_repack  pack a page again when deleted pictures left too many holes (true)
/// @param {Struct} [options]
/// @returns {Struct}
function atlas_create(_options = {})
{
    var _atlas = new __atlas(_options);
    array_push(__atlas_system().atlases, _atlas);
    __atlas_worker();
    return _atlas;
}

/// @desc Deletes the atlas, its pages and all its sprites.
function atlas_destroy(_atlas)
{
    if (!atlas_exists(_atlas)) return;
    _atlas.destroy();
    var _list = __atlas_system().atlases, _at = array_get_index(_list, _atlas);
    if (_at >= 0) array_delete(_list, _at, 1);
}

/// @desc Is this an atlas that was not destroyed?
function atlas_exists(_atlas)
{
    return is_struct(_atlas) && is_instanceof(_atlas, __atlas) && _atlas.alive;
}

// ---------------------------------------------------------------------------------------------------------------------
// Adding pictures. All of them return a sprite that can be used at once; callback(sprite, shared) runs when it has its
// final place: shared is true in a page, false when it stays alone or failed (atlas_sprite_get_state tells which).
// ---------------------------------------------------------------------------------------------------------------------

/// @desc sprite_add, into the atlas. The same arguments, files and web addresses. Returns -1 when the file can't be read.
function atlas_sprite_add(_atlas, _fname, _imgnumb, _removeback, _smooth, _xorig, _yorig, _callback = undefined)
{
    if (!atlas_exists(_atlas)) return -1;
    var _sprite = sprite_add(_fname, _imgnumb, _removeback, _smooth, _xorig, _yorig);
    return _atlas.take(_sprite, _callback, __atlas_is_web() || string_pos("http://", _fname) == 1 || string_pos("https://", _fname) == 1);
}

/// @desc sprite_add_ext, into the atlas: the file is read and unpacked outside the game's own thread.
function atlas_sprite_add_ext(_atlas, _fname, _imgnumb, _xorig, _yorig, _callback = undefined)
{
    if (!atlas_exists(_atlas)) return -1;
    return _atlas.take(sprite_add_ext(_fname, _imgnumb, _xorig, _yorig, true), _callback, true);
}

/// @desc A png, jpg or gif file that is in a buffer (from http_get_file, buffer_load, a mod's archive ...).
function atlas_sprite_add_buffer(_atlas, _buffer, _imgnumb, _xorig, _yorig, _callback = undefined, _offset = 0, _size = -1)
{
    if (!atlas_exists(_atlas) || !buffer_exists(_buffer)) return -1;
    if (_size < 0) _size = buffer_get_size(_buffer) - _offset;
    if (_offset < 0 || _size < 8 || _offset + _size > buffer_get_size(_buffer)) return -1;
    var _type = __atlas_picture_type(_buffer, _offset);
    if (_type == "") return -1;
    if (__atlas_is_web())
    {
        var _address = "data:image/" + _type + ";base64," + buffer_base64_encode(_buffer, _offset, _size);
        return _atlas.take(sprite_add(_address, _imgnumb, false, false, _xorig, _yorig), _callback, true);
    }
    var _file = "__runtime_atlas_" + string(__atlas_system().next_file++) + "." + _type;
    buffer_save_ext(_buffer, _file, _offset, _size);
    var _sprite = sprite_add(_file, _imgnumb, false, false, _xorig, _yorig);
    file_delete(_file);
    return _atlas.take(_sprite, _callback, false);
}

/// @desc sprite_create_from_surface, into the atlas.
function atlas_sprite_create_from_surface(_atlas, _surface, _x, _y, _w, _h, _removeback, _smooth, _xorig, _yorig, _callback = undefined)
{
    if (!atlas_exists(_atlas) || !surface_exists(_surface) || _w < 1 || _h < 1) return -1;
    return _atlas.take(sprite_create_from_surface(_surface, _x, _y, _w, _h, _removeback, _smooth, _xorig, _yorig), _callback, false);
}

/// @desc One animated sprite from a list of sprites (all their frames, one after the other). The first one gives the size.
function atlas_sprite_create_from_frames(_atlas, _sprites, _xorig, _yorig, _callback = undefined)
{
    if (!atlas_exists(_atlas) || array_length(_sprites) == 0) return -1;
    var _sprite = -1, _w = 0, _h = 0, _scratch = -1;
    for (var _i = 0; _i < array_length(_sprites); _i++)
    {
        if (!sprite_exists(_sprites[_i])) continue;
        var _nine = __atlas_nine_off(_sprites[_i]);
        for (var _frame = 0; _frame < sprite_get_number(_sprites[_i]); _frame++)
        {
            if (_scratch == -1)
            {
                _w = sprite_get_width(_sprites[_i]); _h = sprite_get_height(_sprites[_i]);
                _scratch = __atlas_surface(_w, _h);
            }
            __atlas_draw_begin(_scratch);
            draw_clear_alpha(c_black, 0);
            draw_sprite_part(_sprites[_i], _frame, 0, 0, _w, _h, 0, 0);
            __atlas_draw_end();
            if (_sprite == -1) _sprite = sprite_create_from_surface(_scratch, 0, 0, _w, _h, false, false, _xorig, _yorig);
            else sprite_add_from_surface(_sprite, _scratch, 0, 0, _w, _h, false, false);
        }
        __atlas_nine_on(_sprites[_i], _nine);
    }
    if (_scratch != -1) surface_free(_scratch);
    return _atlas.take(_sprite, _callback, false);
}

/// @desc A copy of any sprite, also one of the game's own, into the atlas.
function atlas_sprite_duplicate(_atlas, _sprite, _callback = undefined)
{
    if (!sprite_exists(_sprite)) return -1;
    return atlas_sprite_create_from_frames(_atlas, [_sprite], sprite_get_xoffset(_sprite), sprite_get_yoffset(_sprite), _callback);
}

/// @desc Takes over a sprite the game made itself with sprite_add, sprite_create_from_surface ... Same id as before.
function atlas_add(_atlas, _sprite, _callback = undefined)
{
    if (!atlas_exists(_atlas) || !sprite_exists(_sprite)) return -1;
    if (_atlas.find(_sprite) != undefined) return _sprite;
    return _atlas.take(_sprite, _callback, false);
}

// ---------------------------------------------------------------------------------------------------------------------
// Changing sprites that are in an atlas
// ---------------------------------------------------------------------------------------------------------------------

/// @desc Gives a sprite of the atlas another picture, with its size, origin and frames. The game goes on seeing the old one
/// until the new one is in a page. The atlas deletes _picture (a sprite made while the game runs, not one of the game's own).
function atlas_sprite_replace(_atlas, _sprite, _picture, _callback = undefined)
{
    var _entry = atlas_exists(_atlas) ? _atlas.find(_sprite) : undefined;
    if (_entry == undefined || _entry.state == AtlasState.Loading || !sprite_exists(_picture) || _atlas.find(_picture) != undefined) return false;
    _entry.callback = _callback;
    _atlas.want(_entry, _picture);
    return true;
}

/// @desc Deletes a sprite of the atlas. Its room can be used again. Use this and not sprite_delete: on HTML5 sprite_delete
/// would delete the whole page.
function atlas_sprite_delete(_atlas, _sprite)
{
    var _entry = atlas_exists(_atlas) ? _atlas.find(_sprite) : undefined;
    if (_entry == undefined) return false;
    if (_entry.now != undefined) __atlas_web_detach(_sprite);
    _atlas.forget(_entry);
    if (sprite_exists(_sprite)) sprite_delete(_sprite);
    return true;
}

/// @desc sprite_collision_mask for a sprite of the atlas. The atlas repeats it whenever the sprite's page is made again;
/// a mask set with sprite_collision_mask itself would then become a rectangle. On HTML5 call it before the sprite is shared.
function atlas_sprite_collision_mask(_atlas, _sprite, _sepmasks, _bboxmode, _left, _top, _right, _bottom, _kind, _tolerance)
{
    var _entry = atlas_exists(_atlas) ? _atlas.find(_sprite) : undefined;
    if (_entry == undefined || _entry.state == AtlasState.Loading) return false;
    if (__atlas_is_web() && _entry.now != undefined) return false;
    _entry.mask = [_sepmasks, _bboxmode, _left, _top, _right, _bottom, _kind, _tolerance];
    __atlas_mask(_entry);
    return true;
}

// ---------------------------------------------------------------------------------------------------------------------
// Asking
// ---------------------------------------------------------------------------------------------------------------------

/// @desc Is this sprite in the atlas?
function atlas_has_sprite(_atlas, _sprite)
{
    return atlas_exists(_atlas) && _atlas.find(_sprite) != undefined;
}

/// @desc An AtlasState, or undefined for a sprite that is not in the atlas
function atlas_sprite_get_state(_atlas, _sprite)
{
    var _entry = atlas_exists(_atlas) ? _atlas.find(_sprite) : undefined;
    return _entry == undefined ? undefined : _entry.state;
}

/// @desc The number of the page a sprite is drawn from, -1 while it has its own texture
function atlas_sprite_get_page(_atlas, _sprite)
{
    var _entry = atlas_exists(_atlas) ? _atlas.find(_sprite) : undefined;
    return (_entry == undefined || _entry.now == undefined) ? -1 : _entry.now.page.number;
}

/// @desc All sprites of the atlas
function atlas_get_sprites(_atlas)
{
    if (!atlas_exists(_atlas)) return [];
    return array_map(_atlas.entries, function(_entry) { return _entry.sprite; });
}

/// @desc Is all work done? Every sprite has its final place.
function atlas_is_ready(_atlas)
{
    return atlas_exists(_atlas) && _atlas.ready();
}

/// @desc Can sprites share pages on this device? (false only on HTML5, with a web runner this version does not know)
function atlas_is_supported()
{
    return __atlas_can_share();
}

// ---------------------------------------------------------------------------------------------------------------------
// Work
// ---------------------------------------------------------------------------------------------------------------------

/// @desc Works on the atlas for some milliseconds (its budget when left out). obj_atlas_worker calls this every step: call it
/// yourself only where instances are deactivated, or behind a loading screen with a larger number.
function atlas_update(_atlas, _ms = undefined)
{
    if (atlas_exists(_atlas)) _atlas.update(_ms == undefined ? _atlas.budget : _ms);
}

/// @desc Does all waiting work at once, whatever it takes. GameMaker still loads the page textures by itself: they are ready a
/// few steps later (atlas_is_ready).
function atlas_flush(_atlas)
{
    if (atlas_exists(_atlas)) _atlas.update(infinity);
}

/// @desc Packs all pages again, so that holes of deleted pictures disappear. Sprites keep their ids. callback(atlas) when done.
function atlas_repack(_atlas, _callback = undefined)
{
    if (!atlas_exists(_atlas)) return false;
    _atlas.repack(_callback);
    return true;
}

// ---------------------------------------------------------------------------------------------------------------------
// Names, saving and loading, numbers
// ---------------------------------------------------------------------------------------------------------------------

/// @desc Gives a sprite a name, to find it again after atlas_load. A name belongs to one sprite: the last one to get it.
function atlas_sprite_set_name(_atlas, _sprite, _name)
{
    var _entry = atlas_exists(_atlas) ? _atlas.find(_sprite) : undefined;
    if (_entry == undefined) return false;
    __atlas_set_name(_atlas, _entry, string(_name));
    return true;
}

/// @desc The name of a sprite of the atlas, "" when it has none
function atlas_sprite_get_name(_atlas, _sprite)
{
    var _entry = atlas_exists(_atlas) ? _atlas.find(_sprite) : undefined;
    return _entry == undefined ? "" : _entry.name;
}

/// @desc The sprite with this name, or -1
function atlas_find(_atlas, _name)
{
    var _entry = atlas_exists(_atlas) ? _atlas.names[? string(_name)] : undefined;
    return _entry == undefined ? -1 : _entry.sprite;
}

/// @desc Saves a finished atlas (atlas_is_ready): <path>.json and one <path>_0.png, <path>_1.png ... for each page. Sprites that
/// are not in a page are left out. Returns the number of sprites saved, -1 when that is not possible (also on HTML5).
function atlas_save(_atlas, _path)
{
    return __atlas_save(_atlas, _path);
}

/// @desc Adds a saved atlas to this one, without packing again. Returns the sprites in the order they were saved ([] when the
/// files are damaged or made with another padding or a larger page_size). They are empty until their page is ready, a few steps
/// later; callback(sprite, shared) runs for each. On HTML5 the files must be included files.
function atlas_load(_atlas, _path, _callback = undefined)
{
    return __atlas_load(_atlas, _path, _callback);
}

/// @desc Numbers about an atlas: sprites, shared, alone, working (not done yet), failed, pages, filled (0 to 1), texture_bytes
/// (the pages on the graphics card), surface_bytes (their working copies), memory_bytes (their copies in main memory) and
/// longest_ms (the most time one atlas_update took).
function atlas_get_stats(_atlas)
{
    var _s = { sprites: 0, shared: 0, alone: 0, working: 0, failed: 0, pages: 0, filled: 0, texture_bytes: 0, surface_bytes: 0, memory_bytes: 0, longest_ms: 0 };
    if (!atlas_exists(_atlas)) return _s;
    _s.sprites = array_length(_atlas.entries);
    _s.longest_ms = _atlas.longest / 1000;
    for (var _i = 0; _i < _s.sprites; _i++)
    {
        var _e = _atlas.entries[_i];
        if (_e.state == AtlasState.Shared) _s.shared++;
        else if (_e.state == AtlasState.Alone) _s.alone++;
        else if (_e.state == AtlasState.Failed) _s.failed++;
        else _s.working++;
    }
    var _used = 0, _room = 0;
    _s.pages = array_length(_atlas.pages);
    for (var _i = 0; _i < _s.pages; _i++)
    {
        var _p = _atlas.pages[_i], _bytes = _p.packer.width * _p.packer.height * 4;
        _used += _p.packer.used;
        _room += _bytes / 4;
        _s.texture_bytes += _p.buffer_w * _p.buffer_h * 4;
        if (_p.has_surface()) _s.surface_bytes += _bytes;
        if (_p.buffer != -1) _s.memory_bytes += buffer_get_size(_p.buffer);
    }
    _s.filled = _room == 0 ? 0 : _used / _room;
    return _s;
}

/// @desc Frees the working copies of the pages (surfaces). They are made again when the atlas changes: good once everything
/// is loaded.
function atlas_free_surfaces(_atlas)
{
    if (!atlas_exists(_atlas)) return;
    for (var _i = 0; _i < array_length(_atlas.pages); _i++)
    {
        var _p = _atlas.pages[_i];
        if (!_p.clean()) continue;
        if (_p.has_surface()) surface_free(_p.surface);
        _p.surface = -1;
    }
}

/// @desc Draws a page to look at, inside w x h. _boxes also draws the frame of every picture (orange) and the free holes (blue).
function atlas_draw_page(_atlas, _index, _x, _y, _w, _h, _boxes = false)
{
    if (!atlas_exists(_atlas) || _index < 0 || _index >= array_length(_atlas.pages)) return;
    var _p = _atlas.pages[_index], _scale = min(_w / _p.packer.width, _h / _p.packer.height);
    if (_p.sprite != -1) draw_sprite_ext(_p.sprite, 0, _x, _y, _scale, _scale, 0, c_white, 1);
    if (!_boxes) return;
    for (var _i = 0; _i < array_length(_p.places); _i++)
    {
        var _frames = _p.places[_i].frames;
        for (var _k = 0; _k < array_length(_frames); _k++) __atlas_box(_x, _y, _scale, _frames[_k].x, _frames[_k].y, _frames[_k].w, _frames[_k].h, c_orange);
    }
    for (var _i = 0; _i < array_length(_p.packer.holes); _i++)
    {
        var _o = _p.packer.holes[_i];
        __atlas_box(_x, _y, _scale, _o[0], _o[1], _o[2], _o[3], c_aqua);
    }
}
