/// GMRuntimeAtlas: finding room for rectangles on one page. Only numbers here, no textures.
///
/// New rectangles go on a "skyline": the list of steps that the upper edge of the used part makes (y grows downwards, so
/// the skyline is the lowest used row of each stretch). Room that is lost under a step, and room given back by a deleted
/// picture, goes to a list of holes, which is tried first. Nothing that has a place ever moves.

#macro __ATLAS_THIN 6   // free strips thinner than this are forgotten until the page is empty or packed again

#macro __ATLAS_HOLES 200 // free places remembered at most

/// @ignore
function __atlas_packer(_width, _height, _limit_width, _limit_height) constructor
{
    width = _width;                 // the size now
    height = _height;
    limit_width = _limit_width;     // the size it may grow to
    limit_height = _limit_height;
    sky_x = [0];                    // steps from left to right
    sky_y = [0];
    sky_w = [_width];
    holes = [];                     // free rectangles [x, y, w, h], they never overlap
    used = 0;                       // pixels handed out
    count = 0;

    /// Takes room of w x h. Returns [x, y], or undefined when there is none (the page does not grow by itself).
    static insert = function(_w, _h)
    {
        if (_w <= 0 || _h <= 0) return undefined;
        var _place = __insert_hole(_w, _h);
        if (_place == undefined) _place = __insert_sky(_w, _h);
        if (_place != undefined) { used += _w * _h; count++; }
        return _place;
    };

    /// Gives room back.
    static remove = function(_x, _y, _w, _h)
    {
        used -= _w * _h;
        count--;
        if (count <= 0) { clear(); return; }
        __add_hole(_x, _y, _w, _h);
    };

    static clear = function()
    {
        sky_x = [0]; sky_y = [0]; sky_w = [width];
        holes = [];
        used = 0;
        count = 0;
    };

    static can_grow = function() { return width < limit_width || height < limit_height; };

    /// Doubles the shorter side (the height first). False at the limit.
    static grow = function()
    {
        var _can_w = width < limit_width, _can_h = height < limit_height;
        if (!_can_w && !_can_h) return false;
        if (_can_h && (height <= width || !_can_w)) { height = min(height * 2, limit_height); return true; }
        var _new = min(width * 2, limit_width);
        array_push(sky_x, width); array_push(sky_y, 0); array_push(sky_w, _new - width);
        width = _new;
        return true;
    };

    /// @ignore the hole that fits most tightly
    static __insert_hole = function(_w, _h)
    {
        var _best = -1, _best_rest = infinity, _n = array_length(holes);
        for (var _i = 0; _i < _n; _i++)
        {
            var _hole = holes[_i];
            if (_hole[2] < _w || _hole[3] < _h) continue;
            var _rest = min(_hole[2] - _w, _hole[3] - _h);
            if (_rest < _best_rest) { _best = _i; _best_rest = _rest; if (_rest == 0) break; }
        }
        if (_best < 0) return undefined;
        var _r = holes[_best], _x = _r[0], _y = _r[1], _right = _r[2] - _w, _below = _r[3] - _h;
        array_delete(holes, _best, 1);
        // cut the rest so that the larger piece stays as large as possible
        if (_right > _below)
        {
            if (_right >= __ATLAS_THIN) array_push(holes, [_x + _w, _y, _right, _r[3]]);
            if (_below >= __ATLAS_THIN) array_push(holes, [_x, _y + _h, _w, _below]);
        }
        else
        {
            if (_below >= __ATLAS_THIN) array_push(holes, [_x, _y + _h, _r[2], _below]);
            if (_right >= __ATLAS_THIN) array_push(holes, [_x + _w, _y, _right, _h]);
        }
        return [_x, _y];
    };

    /// @ignore the place on the skyline whose lower edge comes out highest; of equals, the one that wastes least
    static __insert_sky = function(_w, _h)
    {
        var _n = array_length(sky_x), _best = -1, _best_y = infinity, _best_waste = infinity;
        for (var _i = 0; _i < _n; _i++)
        {
            if (sky_x[_i] + _w > width) break;
            var _y = 0, _left = _w, _j = _i, _area = 0;
            var _highest = min(_best_y, height - _h);
            while (_left > 0 && _j < _n && _y <= _highest)
            {
                _y = max(_y, sky_y[_j]);
                _left -= sky_w[_j];
                _j++;
            }
            if (_y > _highest) continue;
            _left = _w; _j = _i;
            while (_left > 0)
            {
                _area += (_y - sky_y[_j]) * min(_left, sky_w[_j]);
                _left -= sky_w[_j];
                _j++;
            }
            if (_y < _best_y || _area < _best_waste) { _best = _i; _best_y = _y; _best_waste = _area; }
        }
        if (_best < 0) return undefined;

        // room under the new rectangle is lost to the skyline: remember it
        var _x = sky_x[_best], _rest = _w, _k = _best;
        while (_rest > 0)
        {
            var _part = min(_rest, sky_w[_k]);
            if (sky_y[_k] < _best_y) __add_hole(sky_x[_k], sky_y[_k], _part, _best_y - sky_y[_k]);
            _rest -= _part;
            if (_part == sky_w[_k]) _k++;
            else { sky_x[_k] += _part; sky_w[_k] -= _part; }
        }
        array_delete(sky_x, _best, _k - _best); array_delete(sky_y, _best, _k - _best); array_delete(sky_w, _best, _k - _best);
        array_insert(sky_x, _best, _x); array_insert(sky_y, _best, _best_y + _h); array_insert(sky_w, _best, _w);
        // steps of the same height become one
        for (var _i = min(_best + 1, array_length(sky_x) - 1); _i > 0 && _i >= _best; _i--)
        {
            if (sky_y[_i] != sky_y[_i - 1]) continue;
            sky_w[_i - 1] += sky_w[_i];
            array_delete(sky_x, _i, 1); array_delete(sky_y, _i, 1); array_delete(sky_w, _i, 1);
        }
        return [_x, _best_y];
    };

    /// @ignore adds free room; holes that share a whole side become one
    static __add_hole = function(_x, _y, _w, _h)
    {
        for (var _i = array_length(holes) - 1; _i >= 0; _i--)
        {
            var _o = holes[_i], _joined = true;
            if (_o[0] == _x && _o[2] == _w && _o[1] + _o[3] == _y) { _y = _o[1]; _h += _o[3]; }
            else if (_o[0] == _x && _o[2] == _w && _y + _h == _o[1]) _h += _o[3];
            else if (_o[1] == _y && _o[3] == _h && _o[0] + _o[2] == _x) { _x = _o[0]; _w += _o[2]; }
            else if (_o[1] == _y && _o[3] == _h && _x + _w == _o[0]) _w += _o[2];
            else _joined = false;
            if (!_joined) continue;
            array_delete(holes, _i, 1);
            _i = array_length(holes);      // the larger hole may now fit another one
        }
        if (min(_w, _h) < __ATLAS_THIN) return;
        array_push(holes, [_x, _y, _w, _h]);
        if (array_length(holes) <= __ATLAS_HOLES) return;
        // too many to look through for every picture: forget the smaller half until the page is packed again
        array_sort(holes, function(_a, _b) { return _b[2] * _b[3] - _a[2] * _a[3]; });
        array_resize(holes, __ATLAS_HOLES div 2);
    };
}
