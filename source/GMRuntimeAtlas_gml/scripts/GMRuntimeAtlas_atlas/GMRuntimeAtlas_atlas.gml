/// GMRuntimeAtlas: one atlas. Nothing here is for games to call.

/// @ignore
function __atlas(_options) constructor
{
    static option = function(_options, _name, _default, _low, _high)
    {
        var _value = variable_struct_exists(_options, _name) ? _options[$ _name] : _default;
        return is_numeric(_value) ? clamp(_value, _low, _high) : _default;
    };
    static round_up = function(_value) { var _p = 128; while (_p < _value) _p *= 2; return _p; };

    number = __atlas_system().next_id++;
    page_size = round_up(option(_options, "page_size", 2048, 128, 8192));
    start_size = min(round_up(option(_options, "start_size", 256, 128, 8192)), page_size);
    padding = floor(option(_options, "padding", 2, 0, 16));
    trim = option(_options, "trim", true, 0, 1) > 0;
    budget = option(_options, "budget", 2, 0.1, 1000);
    auto_repack = option(_options, "auto_repack", true, 0, 1) > 0;

    alive = true;
    pages = [];
    next_page = 0;
    entries = [];
    lookup = ds_map_create();       // sprite number -> entry
    loading = [];                   // entries whose picture is not here yet
    waiting = [];                   // entries that want a place: { entry, source, frames }
    repack_left = undefined;        // places that still have to move to new pages
    repack_calls = [];
    repack_from = 0;
    repack_ready = false;
    sweep = 0;
    measuring = undefined;          // pictures whose borders the graphics card is looking for
    ticks = 0;                      // updates so far
    longest = 0;                    // microseconds of the longest update so far
    slow = {};                      // each kind of work: microseconds of the longest piece, of all together, how many
    names = ds_map_create();        // name -> entry

    static find = function(_sprite)
    {
        if (!is_numeric(_sprite) && !is_handle(_sprite)) return undefined;
        return lookup[? real(_sprite)];
    };

    static busy = function() { return array_length(waiting) > 0 || repack_left != undefined; };

    /// Takes a new sprite in. Its picture may still be loading.
    static take = function(_sprite, _callback, _async)
    {
        if (!sprite_exists(_sprite))
        {
            if (_callback != undefined) _callback(-1, false);
            return -1;
        }
        __atlas_worker();
        var _entry = new __atlas_entry(_sprite, _callback);
        array_push(entries, _entry);
        lookup[? real(_sprite)] = _entry;
        if (_async) array_push(loading, _entry); else want(_entry, _sprite);
        return _sprite;
    };

    /// The event of a loaded picture
    static loaded = function(_id, _status)
    {
        for (var _i = 0; _i < array_length(pages); _i++) if (pages[_i].picture_here(_id, _status)) return;
        for (var _i = array_length(loading) - 1; _i >= 0; _i--)
        {
            var _entry = loading[_i];
            if (real(_entry.sprite) != real(_id)) continue;
            array_delete(loading, _i, 1);
            if (!_entry.alive) return;
            if (_status < 0 || !sprite_exists(_entry.sprite) || sprite_get_width(_entry.sprite) < 1) _entry.finish(AtlasState.Failed);
            else want(_entry, _entry.sprite);
            return;
        }
    };

    /// Queues an entry for a place. The pixels come from a sprite: its own, or another one when the picture is replaced.
    static want = function(_entry, _source)
    {
        for (var _i = array_length(waiting) - 1; _i >= 0; _i--)
        {
            if (waiting[_i].entry != _entry) continue;
            if (waiting[_i].source != _entry.sprite && waiting[_i].source != _source) sprite_delete(waiting[_i].source);
            array_delete(waiting, _i, 1);
        }
        if (_entry.now == undefined) _entry.state = AtlasState.Waiting;
        array_push(waiting, { entry: _entry, source: _source, frames: undefined, width: sprite_get_width(_source), height: sprite_get_height(_source) });
    };

    /// Finds the empty borders of the next waiting pictures, first half: all of them go on one sheet, and the graphics card
    /// adds up their columns and lines. Reading the answer straight away would make the game wait for the card.
    static measure = function()
    {
        static _u_step = shader_get_uniform(shd_atlas_profile, "u_atlas_step");
        var _jobs = [], _x = 0, _y = 0, _shelf = 0, _n = array_length(waiting), _rows = 0;
        for (var _i = 0; _i < _n && _i < 200 && _rows < 96; _i++)
        {
            var _w = waiting[_i];
            if (_w.frames != undefined || !_w.entry.alive || !sprite_exists(_w.source)) continue;
            var _count = sprite_get_number(_w.source), _frames = array_create(_count);
            for (var _f = 0; _f < _count; _f++) _frames[_f] = new __atlas_frame(0, 0, _w.width, _w.height);
            if (trim && max(_w.width, _w.height) <= page_size && min(_w.width, _w.height) >= 8 && _count <= 48)
            {
                // the passes go in steps of 64 pixels, so every picture gets a room that can be divided by 64
                var _cw = ceil(_w.width / 64) * 64, _ch = ceil(_w.height / 64) * 64, _at = [], _fits = true, _bx = _x, _by = _y, _bs = _shelf;
                for (var _f = 0; _f < _count; _f++)
                {
                    if (_x + _cw > page_size) { _x = 0; _y += _shelf; _shelf = 0; }
                    if (_y + _ch > page_size) { _fits = false; break; }
                    array_push(_at, _x, _y);
                    _x += _cw;
                    _shelf = max(_shelf, _ch);
                }
                if (_fits)
                {
                    array_push(_jobs, { job: _w, at: _at, frames: _frames });
                    _rows += _count * 2;
                    continue;
                }
                _x = _bx; _y = _by; _shelf = _bs;
                if (_rows > 0) break;       // it goes on the next sheet
            }
            _w.frames = _frames;
        }
        if (_rows == 0) return;

        var _sw = page_size, _sh = max(64, _y + _shelf), _sheet = __atlas_surface(_sw, _sh), _line = surface_create(page_size, _rows), _row = 0;
        __atlas_draw_begin(_sheet);
        for (var _i = 0; _i < array_length(_jobs); _i++)
        {
            var _j = _jobs[_i], _source = _j.job.source, _nine = __atlas_nine_off(_source);
            for (var _f = 0; _f < array_length(_j.frames); _f++) draw_sprite_part(_source, _f, 0, 0, _j.job.width, _j.job.height, _j.at[_f * 2], _j.at[_f * 2 + 1]);
            if (_nine != undefined) { draw_flush(); __atlas_nine_on(_source, _nine); }
        }
        __atlas_draw_end();

        __atlas_draw_begin(_line);
        draw_clear_alpha(c_black, 0);
        shader_set(shd_atlas_profile);
        gpu_set_blendenable(true);
        gpu_set_blendmode_ext(bm_one, bm_one);
        for (var _pass = 0; _pass < 2; _pass++)
        {
            // each pass adds up 64 pixels: of every column for the first row of a picture, of every line for the second
            shader_set_uniform_f(_u_step, _pass == 0 ? 0 : 1 / _sw, _pass == 0 ? 1 / _sh : 0);
            draw_primitive_begin_texture(pr_trianglelist, surface_get_texture(_sheet));
            _row = 0;
            var _vertices = 0;
            for (var _i = 0; _i < array_length(_jobs); _i++)
            {
                var _j = _jobs[_i], _pw = _j.job.width, _ph = _j.job.height;
                for (var _f = 0; _f < array_length(_j.frames); _f++)
                {
                    var _px = _j.at[_f * 2], _py = _j.at[_f * 2 + 1];
                    for (var _p = 0; _p < (_pass == 0 ? _ph : _pw); _p += 64)
                    {
                        if (_pass == 0) __atlas_line(_row, _pw, _px / _sw, (_py + _p + 0.5) / _sh, (_px + _pw) / _sw, (_py + _p + 0.5) / _sh);
                        else __atlas_line(_row + 1, _ph, (_px + _p + 0.5) / _sw, _py / _sh, (_px + _p + 0.5) / _sw, (_py + _ph) / _sh);
                        _vertices += 6;
                        if (_vertices < 900) continue;
                        draw_primitive_end();
                        draw_primitive_begin_texture(pr_trianglelist, surface_get_texture(_sheet));
                        _vertices = 0;
                    }
                    _row += 2;
                }
            }
            draw_primitive_end();
        }
        __atlas_draw_end();
        surface_free(_sheet);
        measuring = { jobs: _jobs, line: _line, rows: _rows, tick: ticks };
    };

    /// Is the surface still the one that was made? See has_surface of the pages.
    static has_line = function(_m) { return surface_exists(_m.line) && surface_get_width(_m.line) == page_size && surface_get_height(_m.line) == _m.rows; };

    /// The second half. False when the card may still be busy with it.
    static measured = function(_hurry)
    {
        if (!_hurry && ticks < measuring.tick + 2) return false;
        var _m = measuring;
        measuring = undefined;
        if (!has_line(_m)) return true;      // lost: the pictures are measured again
        var _stride = page_size * 4, _buffer = buffer_create(_stride * _m.rows, buffer_fixed, 1), _row = 0;
        buffer_get_surface(_buffer, _m.line, 0);
        surface_free(_m.line);
        for (var _i = 0; _i < array_length(_m.jobs); _i++)
        {
            var _j = _m.jobs[_i], _width = _j.job.width, _height = _j.job.height;
            for (var _f = 0; _f < array_length(_j.frames); _f++)
            {
                var _x = __atlas_used(_buffer, _row * _stride, _width), _y = __atlas_used(_buffer, (_row + 1) * _stride, _height);
                _row += 2;
                // an empty frame keeps one pixel. One empty pixel stays on each side, so filtering sees the same neighbours.
                if (_x[1] < 0 || _y[1] < 0) { _j.frames[_f] = new __atlas_frame(0, 0, 1, 1); continue; }
                var _l = max(0, _x[0] - 1), _t = max(0, _y[0] - 1);
                _j.frames[_f] = new __atlas_frame(_l, _t, min(_width, _x[1] + 2) - _l, min(_height, _y[1] + 2) - _t);
            }
            _j.job.frames = _j.frames;
        }
        buffer_delete(_buffer);
        // the highest pictures first: that packs better and is found faster
        var _ready = [];
        while (array_length(waiting) > 0 && waiting[0].frames != undefined) array_push(_ready, array_shift(waiting));
        array_sort(_ready, function(_a, _b) { return _b.frames[0].h - _a.frames[0].h; });
        waiting = array_concat(_ready, waiting);
        return true;
    };

    /// Finds a place for a list of frames and makes it; undefined when that is not possible, -1 when a page must be read first
    static settle = function(_entry, _frames, _width, _height, _source, _only)
    {
        var _need = 0, _pad = padding * 2;
        for (var _i = 0; _i < array_length(_frames); _i++) _need += (_frames[_i].w + _pad) * (_frames[_i].h + _pad);
        var _limit = page_size * page_size, _page = undefined;
        for (var _i = 0; _i < array_length(pages) && _page == undefined; _i++)
        {
            var _p = pages[_i];
            if (_p.closed || (_only != undefined && _p.number < _only) || _p.packer.used + _need > _limit || _p.picture != -1) continue;
            if (_p.fit(_frames)) { _page = _p; break; }
            if (_p.stage == "read" && _p.packer.can_grow()) return -1;
            while (_p.packer.grow()) if (_p.fit(_frames)) { _page = _p; break; }
        }
        if (_page == undefined)
        {
            _page = new __atlas_page(self);
            array_push(pages, _page);
            while (!_page.fit(_frames))
            {
                if (_page.packer.grow()) continue;
                _page.destroy();
                array_pop(pages);
                return undefined;
            }
        }
        var _place = new __atlas_place(_entry, _page, _frames, _source, _width, _height);
        array_push(_page.places, _place);
        array_push(_page.fresh, _place);
        return _place;
    };

    /// Can these frames be in one page at all?
    static too_large = function(_frames)
    {
        var _area = 0, _pad = padding * 2;
        for (var _i = 0; _i < array_length(_frames); _i++)
        {
            var _w = _frames[_i].w + _pad, _h = _frames[_i].h + _pad;
            if (_w > page_size || _h > page_size) return true;
            _area += _w * _h;
        }
        return _area > page_size * page_size;
    };

    /// Gives the first waiting picture its place
    static place_next = function()
    {
        var _w = waiting[0], _entry = _w.entry;
        if (!_entry.alive || !sprite_exists(_entry.sprite) || !sprite_exists(_w.source))
        {
            if (_w.source != _entry.sprite && sprite_exists(_w.source)) sprite_delete(_w.source);
            array_delete(waiting, 0, 1);
            return true;
        }
        var _place = (!__atlas_can_share() || too_large(_w.frames)) ? undefined : settle(_entry, _w.frames, _w.width, _w.height, _w.source, undefined);
        if (_place == -1) return false;
        array_delete(waiting, 0, 1);
        if (_place == undefined)
        {
            if (_w.source != _entry.sprite) alone_with(_entry, _w.source);
            _entry.finish(AtlasState.Alone);
            return true;
        }
        if (_entry.next != undefined) drop(_entry.next);
        _entry.next = _place;
        if (_entry.now == undefined) _entry.state = AtlasState.Placed;
        if (auto_repack && repack_left == undefined) look_for_holes();
        return true;
    };

    /// A replaced picture that can't be in a page: the sprite gets a texture of its own again
    static alone_with = function(_entry, _source)
    {
        if (_entry.next != undefined) { drop(_entry.next); _entry.next = undefined; }
        __atlas_web_detach(_entry.sprite, _entry.now == undefined);
        sprite_assign(_entry.sprite, _source);
        if (_entry.now != undefined) { _entry.now.release(); _entry.now = undefined; }
        if (__atlas_is_web() && !__atlas_can_share())
        {
            // the two share one texture, and only deleting a sprite frees it: the old one now, this one later
            if (sprite_exists(_entry.held)) sprite_delete(_entry.held);
            _entry.held = _source;
            return;
        }
        __atlas_web_detach(_source);
        sprite_delete(_source);
    };

    /// @ignore a place that was never used
    static drop = function(_place)
    {
        if (_place.source != undefined && !is_struct(_place.source) && _place.source != _place.entry.sprite && sprite_exists(_place.source)) sprite_delete(_place.source);
        _place.release();
    };

    /// Points a sprite at the new generation of its page
    static move = function(_place, _job, _index)
    {
        var _entry = _place.entry;
        if (!_entry.alive || (_place != _entry.now && _place != _entry.next)) return;
        if (!sprite_exists(_entry.sprite)) { forget(_entry); return; }
        var _replaces = _place.source != undefined && !is_struct(_place.source) && _place.source != _entry.sprite;
        if (__atlas_is_web())
        {
            var _own = _entry.now == undefined;     // its texture is still its own: free it
            if (_replaces) { __atlas_web_detach(_entry.sprite, _own); sprite_assign(_entry.sprite, _place.source); _own = false; }
            for (var _i = 0; _i < array_length(_place.frames); _i++)
            {
                var _f = _place.frames[_i];
                __atlas_web_share(_entry.sprite, _i, _job.sprite, _f, _place.width, _place.height, _own);
            }
        }
        else __atlas_assign(_entry, asset_get_index(_job.names + "_" + string(_index)), _replaces ? _place.source : _entry.sprite);
        if (_place != _entry.next) return;
        if (_replaces) sprite_delete(_place.source);
        _place.source = undefined;
        if (_entry.now != undefined) _entry.now.release();
        _entry.now = _place;
        _entry.next = undefined;
        _entry.finish(AtlasState.Shared);
    };

    /// Takes an entry out. Its sprite is the caller's business.
    static forget = function(_entry)
    {
        if (!_entry.alive) return;
        _entry.alive = false;
        ds_map_delete(lookup, real(_entry.sprite));
        if (_entry.name != "") ds_map_delete(names, _entry.name);
        if (sprite_exists(_entry.held)) sprite_delete(_entry.held);
        var _at = array_get_index(entries, _entry);
        if (_at >= 0) array_delete(entries, _at, 1);
        if (_entry.next != undefined) drop(_entry.next);
        if (_entry.now != undefined) _entry.now.release();
        _entry.next = undefined;
        _entry.now = undefined;
    };

    /// Are there pages so full of holes that packing them again saves a whole page?
    static look_for_holes = function()
    {
        var _used = 0, _open = 0, _loose = false;
        for (var _i = 0; _i < array_length(pages); _i++)
        {
            if (pages[_i].closed) return;
            _used += pages[_i].packer.used;
            _open++;
            if (!pages[_i].tight) _loose = true;
        }
        if (_loose && _open > 1 && _used < (_open - 1) * page_size * page_size * 0.8) repack(undefined);
    };

    /// Packs everything again into new pages, the highest pictures first. The sprites stay as they are.
    static repack = function(_callback)
    {
        if (_callback != undefined) array_push(repack_calls, _callback);
        if (repack_left != undefined) return;
        repack_left = [];
        repack_from = next_page;
        for (var _i = 0; _i < array_length(pages); _i++) pages[_i].tight = true;
        repack_ready = false;
    };

    /// @ignore one slice of packing again
    static repack_step = function()
    {
        if (!repack_ready)
        {
            // places can only be copied from pages that the game already sees
            for (var _i = 0; _i < array_length(pages); _i++) if (!pages[_i].clean()) return false;
            for (var _i = 0; _i < array_length(pages); _i++)
            {
                pages[_i].closed = true;
                for (var _k = 0; _k < array_length(pages[_i].places); _k++) array_push(repack_left, pages[_i].places[_k]);
            }
            array_sort(repack_left, function(_a, _b) { return _a.frames[0].h - _b.frames[0].h; });     // taken from the end
            repack_ready = true;
            return true;
        }
        if (array_length(repack_left) > 0)
        {
            var _old = repack_left[array_length(repack_left) - 1], _entry = _old.entry;
            if (!_old.alive || _old != _entry.now || _entry.next != undefined) { array_pop(repack_left); return true; }
            var _frames = array_create(array_length(_old.frames));
            for (var _i = 0; _i < array_length(_frames); _i++) _frames[_i] = new __atlas_frame(_old.frames[_i].cut_x, _old.frames[_i].cut_y, _old.frames[_i].w, _old.frames[_i].h);
            var _place = settle(_entry, _frames, _old.width, _old.height, _old, repack_from);
            if (_place == -1) return false;
            array_pop(repack_left);
            _entry.next = _place;
            if (_entry.next != undefined) _entry.next.page.tight = true;
            return true;
        }
        // old pages go when nothing is on them any more
        var _left = 0;
        for (var _i = array_length(pages) - 1; _i >= 0; _i--)
        {
            if (!pages[_i].closed) continue;
            if (array_length(pages[_i].places) > 0) { _left++; continue; }
            pages[_i].destroy();
            array_delete(pages, _i, 1);
        }
        if (_left > 0) return false;
        repack_left = undefined;
        var _calls = repack_calls;
        repack_calls = [];
        for (var _i = 0; _i < array_length(_calls); _i++) _calls[_i](self);
        return true;
    };

    static note = function(_kind, _from)
    {
        var _t = get_timer() - _from;
        var _all = slow[$ _kind];
        if (_all == undefined) { _all = [0, 0, 0]; slow[$ _kind] = _all; }
        _all[0] = max(_all[0], _t); _all[1] += _t; _all[2]++;
    };

    static update = function(_ms)
    {
        var _start = get_timer(), _deadline = _start + _ms * 1000, _hurry = is_infinity(_ms), _did = true;
        ticks++;
        for (var _i = 0; _i < array_length(pages); _i++) pages[_i].look_after_surface();
        // sprites that the game deleted by itself
        repeat (min(20, array_length(entries)))
        {
            sweep = (sweep + 1) mod array_length(entries);
            if (!sprite_exists(entries[sweep].sprite)) { forget(entries[sweep]); if (array_length(entries) == 0) break; }
        }
        // Every update does at least one piece of work, however short its time is. Every second one starts with the pages,
        // so that they go on while many pictures wait.
        var _pages_first = ticks mod 2 == 1;
        while (_did)
        {
            _did = false;
            if (!_pages_first)
            {
                if (array_length(waiting) > 0 && (repack_left == undefined || repack_ready))
                {
                    var _t0 = get_timer(), _w = waiting[0];
                    if (_w.frames != undefined || !_w.entry.alive || !sprite_exists(_w.source)) { _did = place_next(); note("place", _t0); }
                    else if (measuring == undefined) { measure(); note("measure", _t0); _did = true; }
                    else { _did = measured(_hurry); note("measured", _t0); }
                    if (_did && !_hurry && get_timer() >= _deadline) break;
                }
                if (repack_left != undefined)
                {
                    var _t1 = get_timer();
                    if (repack_step()) _did = true;
                    note("repack", _t1);
                    if (_did && !_hurry && get_timer() >= _deadline) break;
                }
            }
            var _n = array_length(pages), _late = false;
            for (var _i = 0; _i < _n && !_late; _i++)
            {
                var _t2 = get_timer(), _page = pages[(_i + ticks) mod _n], _stage = _page.stage;
                if (_page.step(_deadline, _hurry)) { _did = true; _late = !_hurry && get_timer() >= _deadline; }
                note(_stage, _t2);
            }
            // a page that became empty goes, but one stays for the next picture
            for (var _i = array_length(pages) - 1; _i >= 0 && array_length(pages) > 1; _i--)
            {
                if (pages[_i].closed || pages[_i].stage != "idle" || array_length(pages[_i].places) > 0) continue;
                pages[_i].destroy();
                array_delete(pages, _i, 1);
            }
            if (_late) break;
            if (_pages_first) { _pages_first = false; _did = true; }
        }
        if (!_hurry) longest = max(longest, get_timer() - _start);
    };

    static ready = function()
    {
        if (array_length(loading) > 0 || busy()) return false;
        for (var _i = 0; _i < array_length(pages); _i++) if (!pages[_i].clean()) return false;
        return true;
    };

    static destroy = function()
    {
        if (!alive) return;
        if (measuring != undefined && has_line(measuring)) surface_free(measuring.line);
        measuring = undefined;
        alive = false;
        while (array_length(waiting) > 0)
        {
            var _w = array_pop(waiting);
            if (_w.source != _w.entry.sprite && sprite_exists(_w.source)) sprite_delete(_w.source);
        }
        for (var _i = array_length(entries) - 1; _i >= 0; _i--)
        {
            var _entry = entries[_i], _shared = _entry.now != undefined;
            if (_entry.next != undefined) drop(_entry.next);
            if (sprite_exists(_entry.held)) sprite_delete(_entry.held);
            if (!sprite_exists(_entry.sprite)) continue;
            if (_shared) __atlas_web_detach(_entry.sprite);
            sprite_delete(_entry.sprite);
            _entry.alive = false;
        }
        for (var _i = 0; _i < array_length(pages); _i++) pages[_i].destroy();
        pages = []; entries = []; loading = [];
        ds_map_destroy(lookup);
        ds_map_destroy(names);
    };
}

/// @ignore a line of a picture as two triangles, one pixel high on the target
function __atlas_line(_y, _length, _u0, _v0, _u1, _v1)
{
    draw_vertex_texture(0, _y, _u0, _v0); draw_vertex_texture(_length, _y, _u1, _v1); draw_vertex_texture(0, _y + 1, _u0, _v0);
    draw_vertex_texture(_length, _y, _u1, _v1); draw_vertex_texture(_length, _y + 1, _u1, _v1); draw_vertex_texture(0, _y + 1, _u0, _v0);
}

/// @ignore first and last of _n pixels with something in them, [0, -1] when there is none
function __atlas_used(_buffer, _at, _n)
{
    var _first = 0, _last = _n - 1;
    while (_last >= 0 && buffer_peek(_buffer, _at + _last * 4 + 3, buffer_u8) == 0) _last--;
    while (_first < _last && buffer_peek(_buffer, _at + _first * 4 + 3, buffer_u8) == 0) _first++;
    return [_first, _last];
}
