/// GMRuntimeAtlas: the atlas, its pages and the places on them. Nothing here is for games to call.

/// @ignore the room one sprite has on a page. An entry has a place "now" (what the game sees) and may have a "next" one.
function __atlas_place(_entry, _page, _frames, _source, _width, _height) constructor
{
    entry = _entry;
    page = _page;
    frames = _frames;
    source = _source;       // where the pixels come from until the page has them: a sprite, or another place
    width = _width;         // of the sprite, with the empty borders
    height = _height;
    alive = true;

    static release = function()
    {
        if (!alive) return;
        alive = false;
        var _pad = page.atlas.padding * 2;
        for (var _i = 0; _i < array_length(frames); _i++) page.packer.remove(frames[_i].x - page.atlas.padding, frames[_i].y - page.atlas.padding, frames[_i].w + _pad, frames[_i].h + _pad);
        source = undefined;
        var _at = array_get_index(page.places, self);
        if (_at >= 0) array_delete(page.places, _at, 1);
        page.tight = false;
    };
}

/// @ignore
function __atlas_page(_atlas) constructor
{
    atlas = _atlas;
    number = _atlas.next_page++;
    packer = new __atlas_packer(_atlas.start_size, _atlas.start_size, _atlas.page_size, _atlas.page_size);
    places = [];
    surface = -1;
    surface_w = 0;          // the size it was made with, see has_surface
    surface_h = 0;
    sprite = -1;            // the whole page of the generation the game sees
    group = "";
    buffer = -1;
    buffer_w = 0;
    buffer_h = 0;
    generation = 0;
    stage = "idle";
    dirty_top = infinity;
    dirty_bottom = 0;
    dirty_since = 0;
    ready_at = 0;           // not before this time again: many small changes are collected
    took = 0;               // microseconds from the start to the end of the last generation
    cost = 0;               // microseconds that the last generation took
    closed = false;         // is being packed again into other pages, gets no new pictures
    tight = false;          // packing again would not help
    job = undefined;
    lost = 0;               // how often in a row the surface vanished before it was read
    fresh = [];             // places that are not drawn on the surface yet
    picture = -1;           // a saved page that is being loaded, a sprite

    /// The file of a saved page is here
    static picture_here = function(_id, _status)
    {
        if (stage != "picture" || real(_id) != real(picture)) return false;
        stage = "idle";
        if (_status >= 0 && sprite_get_width(picture) == packer.width && sprite_get_height(picture) == packer.height) return true;
        // without its picture nothing on this page can be shown
        var _all = array_concat(places, []);
        for (var _i = 0; _i < array_length(_all); _i++)
        {
            _all[_i].entry.next = undefined;
            _all[_i].release();
            _all[_i].entry.finish(AtlasState.Failed);
        }
        fresh = [];
        sprite_delete(picture);
        picture = -1;
        dirty_top = infinity; dirty_bottom = 0;
        return true;
    };

    static dirty = function() { return dirty_bottom > dirty_top; };

    /// Does the game see everything that is on this page?
    static clean = function() { return stage == "idle" && !dirty() && array_length(fresh) == 0; };

    static mark = function(_top, _bottom)
    {
        if (!dirty()) dirty_since = get_timer();
        dirty_top = min(dirty_top, _top);
        dirty_bottom = max(dirty_bottom, _bottom);
    };

    /// Is the surface still the page's own? The number of a lost surface may belong to a new one of the game by now (HTML5 gives
    /// a free number to the next surface at once): that one must not be drawn on, and not be freed.
    static has_surface = function()
    {
        return surface != -1 && surface_exists(surface) && surface_get_width(surface) == surface_w && surface_get_height(surface) == surface_h;
    };

    /// Called in every update, so that a lost surface's number is not kept
    static look_after_surface = function()
    {
        if (surface == -1 || has_surface()) return;
        surface = -1;
        if (!clean()) lost++;       // a finished page doesn't need it: it is made again with the next change
    };

    /// The surface with everything that belongs on it. Surfaces vanish; this brings the pictures back.
    static need_surface = function()
    {
        look_after_surface();
        var _old = surface;
        if (_old != -1 && surface_w == packer.width && surface_h == packer.height) return;
        surface = __atlas_surface(packer.width, packer.height);
        surface_w = packer.width;
        surface_h = packer.height;
        mark(0, packer.height);
        if (_old != -1)
        {
            // the page has grown
            __atlas_draw_begin(surface);
            draw_surface(_old, 0, 0);
            __atlas_draw_end();
            surface_free(_old);
            return;
        }
        if (__atlas_is_web())
        {
            if (sprite != -1) { __atlas_draw_begin(surface); draw_sprite(sprite, 0, 0, 0); __atlas_draw_end(); }
        }
        else if (buffer != -1)
        {
            var _whole = surface_create(buffer_w, buffer_h);
            buffer_set_surface(buffer, _whole, 16);
            __atlas_draw_begin(surface);
            draw_surface(_whole, 0, 0);
            __atlas_draw_end();
            surface_free(_whole);
        }
        if (picture != -1) { __atlas_draw_begin(surface); draw_sprite(picture, 0, 0, 0); __atlas_draw_end(); }
        // what came after the last generation still has its source
        fresh = [];
        for (var _i = 0; _i < array_length(places); _i++) if (places[_i].source != undefined) array_push(fresh, places[_i]);
    };

    /// Draws up to _most new places from their source, with the repeated edge around them
    static draw_fresh = function(_most)
    {
        need_surface();
        var _list = [], _pad = atlas.padding;
        while (array_length(_list) < _most && array_length(fresh) > 0)
        {
            var _place = array_pop(fresh);
            if (!_place.alive) continue;
            if (is_struct(_place.source)) _place.source.page.need_surface();
            array_push(_list, _place);
        }
        if (array_length(_list) == 0) return;
        __atlas_draw_begin(surface);
        shader_set(shd_atlas_clear);
        var _vertices = 0;
        draw_primitive_begin(pr_trianglelist);
        for (var _k = 0; _k < array_length(_list); _k++)
        {
            var _frames = _list[_k].frames;
            for (var _i = 0; _i < array_length(_frames); _i++)
            {
                var _x0 = _frames[_i].x - _pad, _y0 = _frames[_i].y - _pad, _x1 = _frames[_i].x + _frames[_i].w + _pad, _y1 = _frames[_i].y + _frames[_i].h + _pad;
                draw_vertex(_x0, _y0); draw_vertex(_x1, _y0); draw_vertex(_x0, _y1);
                draw_vertex(_x1, _y0); draw_vertex(_x1, _y1); draw_vertex(_x0, _y1);
                mark(_y0, _y1);
                _vertices += 6;
                if (_vertices >= 900) { draw_primitive_end(); draw_primitive_begin(pr_trianglelist); _vertices = 0; }
            }
        }
        draw_primitive_end();
        shader_set(shd_atlas_copy);
        for (var _k = 0; _k < array_length(_list); _k++) draw_place(_list[_k]);
        __atlas_draw_end();
    };

    /// @ignore
    static draw_place = function(_place)
    {
        var _pad = atlas.padding, _source = _place.source, _frames = _place.frames, _copy = is_struct(_source), _nine = _copy ? undefined : __atlas_nine_off(_source);
        for (var _i = 0; _i < array_length(_frames); _i++)
        {
            var _f = _frames[_i], _x = _f.x, _y = _f.y, _w = _f.w, _h = _f.h;
            if (_copy)
            {
                var _from = _source.frames[_i];
                draw_surface_part(_source.page.surface, _from.x - _pad, _from.y - _pad, _w + _pad * 2, _h + _pad * 2, _x - _pad, _y - _pad);
                continue;
            }
            var _l = _f.cut_x, _t = _f.cut_y, _r = _l + _w - 1, _b = _t + _h - 1;
            draw_sprite_part(_source, _i, _l, _t, _w, _h, _x, _y);
            if (_pad == 0) continue;
            draw_sprite_part_ext(_source, _i, _l, _t, _w, 1, _x, _y - _pad, 1, _pad, c_white, 1);
            draw_sprite_part_ext(_source, _i, _l, _b, _w, 1, _x, _y + _h, 1, _pad, c_white, 1);
            draw_sprite_part_ext(_source, _i, _l, _t, 1, _h, _x - _pad, _y, _pad, 1, c_white, 1);
            draw_sprite_part_ext(_source, _i, _r, _t, 1, _h, _x + _w, _y, _pad, 1, c_white, 1);
            draw_sprite_part_ext(_source, _i, _l, _t, 1, 1, _x - _pad, _y - _pad, _pad, _pad, c_white, 1);
            draw_sprite_part_ext(_source, _i, _r, _t, 1, 1, _x + _w, _y - _pad, _pad, _pad, c_white, 1);
            draw_sprite_part_ext(_source, _i, _l, _b, 1, 1, _x - _pad, _y + _h, _pad, _pad, c_white, 1);
            draw_sprite_part_ext(_source, _i, _r, _b, 1, 1, _x + _w, _y + _h, _pad, _pad, c_white, 1);
        }
        if (_nine != undefined) __atlas_nine_on(_source, _nine);
    };

    /// Finds room for all frames, or takes none. Frames get their x and y.
    static fit = function(_frames)
    {
        var _pad = atlas.padding, _done = 0, _n = array_length(_frames);
        while (_done < _n)
        {
            var _at = packer.insert(_frames[_done].w + _pad * 2, _frames[_done].h + _pad * 2);
            if (_at == undefined) break;
            _frames[_done].x = _at[0] + _pad;
            _frames[_done].y = _at[1] + _pad;
            _done++;
        }
        if (_done == _n) return true;
        for (var _i = 0; _i < _done; _i++) packer.remove(_frames[_i].x - _pad, _frames[_i].y - _pad, _frames[_i].w + _pad * 2, _frames[_i].h + _pad * 2);
        return false;
    };

    /// One stage of making the next generation. True when it did something, false when there is nothing to do or to wait for.
    static step = function(_deadline, _hurry)
    {
        if (lost < 3 || (stage != "idle" && stage != "read")) return step_once(_deadline, _hurry);
        // the surface vanished again and again: draw and read everything now, before that can happen once more
        var _did = false;
        repeat (8)
        {
            if (!step_once(_deadline, true)) break;
            _did = true;
            if (stage != "idle" && stage != "read") break;
        }
        return _did;
    };

    /// @ignore
    static step_once = function(_deadline, _hurry)
    {
        var _t = get_timer();
        switch (stage)
        {
            case "picture":
                return false;

            case "idle":
                if (closed) return false;
                if (array_length(fresh) > 0)
                {
                    draw_fresh(_hurry ? infinity : 8);
                    atlas.note("draw", _t);
                    return true;
                }
                if (!dirty()) return false;
                if (!_hurry && (_t < ready_at || (atlas.busy() && _t - dirty_since < max(500000, took * 3)))) return false;
                if (!has_surface() || surface_w != packer.width || surface_h != packer.height) { need_surface(); return true; }
                job = { tick: atlas.ticks, top: dirty_top, bottom: dirty_bottom, places: array_concat(places, []), at: 0, group: "", buffer: buffer, sprite: -1, started: _t, cost: 0, names: "", sprites: undefined };
                dirty_top = infinity; dirty_bottom = 0;
                if (__atlas_is_web())
                {
                    // at once: the surface is here now, and may be gone in the next step
                    job.sprite = sprite_create_from_surface(surface, 0, 0, packer.width, packer.height, false, false, 0, 0);
                    if (job.sprite == -1) { cancel(); return true; }
                    lost = 0;
                    stage = "load";
                    break;
                }
                if (buffer == -1 || buffer_w != packer.width || buffer_h != packer.height)
                {
                    job.buffer = buffer_create(16 + packer.width * packer.height * 4, buffer_fixed, 1);
                    buffer_write(job.buffer, buffer_u32, $20574152);      // "RAW "
                    buffer_write(job.buffer, buffer_s32, packer.width);
                    buffer_write(job.buffer, buffer_s32, packer.height);
                    buffer_write(job.buffer, buffer_s32, 0);
                    job.top = 0; job.bottom = packer.height;
                }
                job.w = packer.width; job.h = packer.height;
                job.at = floor(job.top / __ATLAS_BAND) * __ATLAS_BAND;
                stage = "read";
                break;

            case "read":
                // what was just drawn may still be on its way: reading now would make the game wait
                if (!_hurry && atlas.ticks < job.tick + 2) return false;
                // the page must not change its size or lose its surface half-way: then this starts again
                if (!has_surface() || packer.width != job.w || packer.height != job.h) { cancel(); return true; }
                var _rows = min(__ATLAS_BAND, job.h), _band = surface_create(job.w, _rows);
                do
                {
                    surface_copy_part(_band, 0, 0, surface, 0, job.at, job.w, _rows);
                    buffer_get_surface(job.buffer, _band, 16 + job.at * job.w * 4);
                    job.at += _rows;
                }
                until (job.at >= job.bottom || (!_hurry && get_timer() > _deadline));
                surface_free(_band);
                if (job.at < job.bottom) break;
                lost = 0;
                stage = "describe";
                break;

            case "describe":
                if (job.sprites == undefined)
                {
                    generation++;
                    job.names = "__atlas_" + string(atlas.number) + "_" + string(number) + "_" + string(generation);
                    job.sprites = {};
                    job.sprites[$ job.names + "_page"] = { width: job.w, height: job.h, frames: [{ x: 0, y: 0, w: job.w, h: job.h }] };
                    job.at = 0;
                }
                var _many = array_length(job.places);
                while (job.at < _many)
                {
                    if (job.places[job.at].alive) job.sprites[$ job.names + "_" + string(job.at)] = describe(job.places[job.at]);
                    job.at++;
                    if (!_hurry && get_timer() > _deadline) break;
                }
                if (job.at < _many) break;
                job.group = job.names;
                stage = "make";
                break;

            case "make":
                texturegroup_add(job.group, job.buffer, { sprites: job.sprites });
                atlas.note("add", _t);
                var _t3 = get_timer();
                texturegroup_load(job.group, true);
                atlas.note("ask", _t3);
                job.sprites = undefined;
                job.sprite = asset_get_index(job.names + "_page");
                job.at = 0;
                stage = "load";
                break;

            case "load":
                if (!__atlas_is_web() && texturegroup_get_status(job.group) != texturegroup_status_fetched) return false;
                stage = "move";
                break;

            case "move":
                var _n = array_length(job.places), _from = job.at;
                while (job.at < _n && (_hurry || get_timer() < _deadline || job.at == _from))
                {
                    if (job.places[job.at].alive) atlas.move(job.places[job.at], job, job.at);
                    job.at++;
                }
                if (job.at < _n) break;
                // nothing uses the old generation any more
                draw_flush();
                var _old_group = group, _old_buffer = buffer, _old_sprite = sprite;
                group = job.group; buffer = job.buffer; sprite = job.sprite; buffer_w = packer.width; buffer_h = packer.height;
                if (!__atlas_is_web()) { buffer_w = job.w; buffer_h = job.h; }
                if (_old_group != "") texturegroup_delete(_old_group);
                else if (_old_sprite != -1) sprite_delete(_old_sprite);
                if (_old_buffer != -1 && _old_buffer != buffer) buffer_delete(_old_buffer);
                took = get_timer() - job.started;
                cost = job.cost + get_timer() - _t;
                ready_at = get_timer() + max(100000, cost * 8);
                if (picture != -1) { sprite_delete(picture); picture = -1; }
                job = undefined;
                stage = "idle";
                return true;
        }
        job.cost += get_timer() - _t;
        return true;
    };

    /// @ignore
    static describe = function(_place)
    {
        var _frames = array_create(array_length(_place.frames));
        for (var _i = 0; _i < array_length(_frames); _i++)
        {
            var _f = _place.frames[_i];
            _frames[_i] = { x: _f.x, y: _f.y, w: _f.w, h: _f.h, x_offset: _f.cut_x, y_offset: _f.cut_y, crop_width: _f.w, crop_height: _f.h };
        }
        return { width: _place.width, height: _place.height, frames: _frames };
    };

    /// @ignore gives up the generation that is being made; everything it had to do is marked again
    static cancel = function()
    {
        if (job == undefined) return;
        if (job.group != "" && texturegroup_exists(job.group)) texturegroup_delete(job.group);
        else if (job.sprite != -1) sprite_delete(job.sprite);
        if (job.buffer != -1 && job.buffer != buffer) buffer_delete(job.buffer);
        mark(job.top, job.bottom);
        job = undefined;
        stage = "idle";
    };

    static destroy = function()
    {
        cancel();
        if (picture != -1) { sprite_delete(picture); picture = -1; }
        if (group != "") texturegroup_delete(group);
        else if (sprite != -1) sprite_delete(sprite);
        if (buffer != -1) buffer_delete(buffer);
        if (has_surface()) surface_free(surface);
        group = ""; sprite = -1; buffer = -1; surface = -1;
    };
}
