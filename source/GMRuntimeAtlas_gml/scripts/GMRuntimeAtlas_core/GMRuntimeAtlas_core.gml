/// GMRuntimeAtlas: the part that does the work. Nothing here is for games to call.
///
/// A page is a surface where pictures are composed. Surfaces can vanish and can't be the texture of a sprite, so what the
/// game sees is a "generation" made from it:
///   everywhere but HTML5: a texture group (texturegroup_add) on a buffer with the page's pixels. GameMaker loads the
///                         texture from that buffer, again whenever it has to, so nothing is lost with the surfaces.
///   HTML5:                a sprite made from the surface; the sprites' texture entries are pointed at it.
/// When a page changes, a new generation is made beside the old one. Only when it is ready are the sprites moved, so no
/// frame ever shows a half-made page.

#macro __ATLAS_BAND 128            // rows copied from a page to its buffer at once

/// @ignore
function __atlas_system()
{
    static _system = { atlases: [], next_id: 0, next_file: 0, empty: -1 };
    return _system;
}

/// @ignore
function __atlas_is_web()
{
    static _web = os_browser != browser_not_a_browser;
    return _web;
}

/// @ignore the object that calls atlas_update every step and hears about loaded pictures
function __atlas_worker()
{
    if (!instance_exists(obj_atlas_worker)) instance_create_depth(0, 0, 0, obj_atlas_worker);
}

/// @ignore "png", "jpeg", "gif" or ""
function __atlas_picture_type(_buffer, _at)
{
    var _a = buffer_peek(_buffer, _at, buffer_u8), _b = buffer_peek(_buffer, _at + 1, buffer_u8), _c = buffer_peek(_buffer, _at + 2, buffer_u8);
    if (_a == $89 && _b == $50 && _c == $4E) return "png";
    if (_a == $FF && _b == $D8 && _c == $FF) return "jpeg";
    if (_a == $47 && _b == $49 && _c == $46) return "gif";
    return "";
}

/// @ignore
function __atlas_surface(_w, _h)
{
    var _old = surface_get_depth_disable();
    surface_depth_disable(true);
    var _surface = surface_create(_w, _h);
    surface_depth_disable(_old);
    __atlas_draw_begin(_surface);
    draw_clear_alpha(c_black, 0);
    __atlas_draw_end();
    return _surface;
}

/// @ignore drawing that copies all four channels as they are, whatever the game has set
function __atlas_draw_begin(_surface)
{
    gpu_push_state();
    gpu_set_blendenable(false);
    gpu_set_alphatestenable(false);
    gpu_set_colourwriteenable(true, true, true, true);
    gpu_set_ztestenable(false);
    gpu_set_zwriteenable(false);
    gpu_set_cullmode(cull_noculling);
    gpu_set_fog(false, c_black, 0, 1);
    gpu_set_tex_filter(false);
    gpu_set_tex_repeat(false);
    surface_set_target(_surface);
    __atlas_system().matrix = matrix_get(matrix_world);
    matrix_set(matrix_world, matrix_build_identity());
    __atlas_system().shader = shader_current();
    shader_set(shd_atlas_copy);
}

/// @ignore
function __atlas_draw_end()
{
    shader_reset();
    matrix_set(matrix_world, __atlas_system().matrix);
    surface_reset_target();
    gpu_pop_state();
    if (__atlas_system().shader != -1) shader_set(__atlas_system().shader);
}

/// @ignore GameMaker refuses draw_sprite_part on a sprite with nine-slice. This switches it off and returns what
/// __atlas_nine_on needs to switch it on again.
function __atlas_nine_off(_sprite)
{
    var _nine = sprite_get_nineslice(_sprite);
    if (!is_struct(_nine) || !_nine.enabled) return undefined;
    _nine.enabled = false;
    sprite_set_nineslice(_sprite, _nine);
    return _nine;
}

/// @ignore
function __atlas_nine_on(_sprite, _nine)
{
    if (_nine == undefined) return;
    _nine.enabled = true;
    sprite_set_nineslice(_sprite, _nine);
}

/// @ignore one picture of a sprite's frames: its place in the page (padding left out) and what was cut off around it
function __atlas_frame(_cut_x, _cut_y, _w, _h) constructor
{
    cut_x = _cut_x; cut_y = _cut_y;
    w = _w; h = _h;
    x = 0; y = 0;
}

/// @ignore one sprite in an atlas
function __atlas_entry(_sprite, _callback) constructor
{
    sprite = _sprite;
    callback = _callback;
    state = AtlasState.Loading;
    name = "";
    now = undefined;        // the place the game sees
    next = undefined;       // the place that is being made
    held = -1;              // HTML5 without sharing: the sprite whose texture this one uses
    mask = undefined;       // arguments of sprite_collision_mask, see atlas_sprite_collision_mask
    alive = true;

    static finish = function(_state)
    {
        state = _state;
        var _call = callback;
        callback = undefined;
        if (_call != undefined) _call(sprite, _state == AtlasState.Shared);
    };
}

/// @ignore sprite_assign also takes over what belongs to the sprite and not to its picture. This puts it back, from the
/// sprite itself or from the one whose picture it gets.
function __atlas_assign(_entry, _from, _like)
{
    var _sprite = _entry.sprite;
    var _ox = sprite_get_xoffset(_like), _oy = sprite_get_yoffset(_like), _speed = sprite_get_speed(_like), _type = sprite_get_speed_type(_like), _nine = sprite_get_nineslice(_like);
    var _mode = sprite_get_bbox_mode(_like), _l = sprite_get_bbox_left(_like), _t = sprite_get_bbox_top(_like), _r = sprite_get_bbox_right(_like), _b = sprite_get_bbox_bottom(_like);
    sprite_assign(_sprite, _from);
    sprite_set_offset(_sprite, _ox, _oy);
    sprite_set_speed(_sprite, _speed, _type);
    if (is_struct(_nine) && _nine.enabled) sprite_set_nineslice(_sprite, _nine);
    sprite_set_bbox_mode(_sprite, _mode);
    sprite_set_bbox(_sprite, _l, _t, _r, _b);
    if (_entry.mask != undefined) __atlas_mask(_entry);
}

/// @ignore
function __atlas_mask(_entry)
{
    var _m = _entry.mask;
    sprite_collision_mask(_entry.sprite, _m[0], _m[1], _m[2], _m[3], _m[4], _m[5], _m[6], _m[7]);
}

// HTML5: see extensions/GMRuntimeAtlasWeb. The functions of that extension only exist there.

/// @ignore can sprites share a page here?
function __atlas_can_share()
{
    static _can = undefined;
    if (_can != undefined) return _can;
    _can = true;
    if (__atlas_is_web())
    {
        var _surface = __atlas_surface(24, 40), _sprite = sprite_create_from_surface(_surface, 0, 0, 24, 40, false, false, 0, 0);
        // the runner puts a sprite on the graphics card when it is drawn for the first time
        __atlas_draw_begin(_surface);
        draw_sprite(_sprite, 0, 0, 0);
        __atlas_draw_end();
        draw_flush();
        surface_free(_surface);
        _can = runtime_atlas_web_test(sprite_get_texture(_sprite, 0), 24, 40) == 1;
        sprite_delete(_sprite);
    }
    return _can;
}

/// @ignore
function __atlas_web_share(_sprite, _index, _page_sprite, _f, _width, _height, _free_own)
{
    if (_free_own) draw_flush();
    runtime_atlas_web_share(sprite_get_texture(_sprite, _index), sprite_get_texture(_page_sprite, 0), _f.x, _f.y, _f.w, _f.h, _f.cut_x, _f.cut_y, _width, _height, _free_own);
}

/// @ignore
function __atlas_web_detach(_sprite, _free_own = false)
{
    if (!__atlas_is_web() || !sprite_exists(_sprite)) return;
    if (_free_own) draw_flush();        // nothing that still waits to be drawn may need the texture
    for (var _i = 0; _i < sprite_get_number(_sprite); _i++) runtime_atlas_web_detach(sprite_get_texture(_sprite, _i), _free_own);
}
