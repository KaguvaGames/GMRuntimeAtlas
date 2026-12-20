// GMRuntimeAtlas, HTML5 only: GameMaker's web runner has no texturegroup_add, so a sprite's texture entry is pointed at
// the shared page here. sprite_get_texture hands out the entry itself. Its fields have short names in a finished game,
// but they keep the order of the runner's source (Storage.js: x, y, w, h, XOffset, YOffset, CropWidth, CropHeight, ow, oh).
// runtime_atlas_web_test proves that on a sprite of a known size first; when it does not fit, nothing is changed and
// every picture keeps its own texture.
var __runtime_atlas_web = { ok: false, keys: null, entry: "", texture: "", link: "", empty: { width: 1, height: 1, complete: true } };

function __runtime_atlas_entry(handle)
{
    if (!handle || typeof handle !== "object") return null;
    for (var key in handle)
    {
        var value = handle[key];
        if (!value || typeof value !== "object") continue;
        var keys = Object.keys(value);
        if (keys.length > 11 && keys.slice(0, 11).every(function (k) { return typeof value[k] === "number"; })) return { entry: value, keys: keys, name: key };
    }
    return null;
}

/// handle: the texture of a sprite of width x height without anything cut off. 1 when entries can be changed.
function runtime_atlas_web_test(handle, width, height)
{
    var state = __runtime_atlas_web;
    state.ok = false;
    try
    {
        var found = __runtime_atlas_entry(handle);
        if (!found) return 0;
        var k = found.keys, e = found.entry;
        if (e[k[0]] !== 0 || e[k[1]] !== 0 || e[k[4]] !== 0 || e[k[5]] !== 0) return 0;
        if (e[k[8]] !== width || e[k[9]] !== height || e[k[2]] !== e[k[6]] || e[k[3]] !== e[k[7]] || e[k[2]] < width || e[k[3]] < height) return 0;
        var other = null;
        for (var key in handle) if (key !== found.name && handle[key] && typeof handle[key] === "object") other = handle[key];
        var texture = k.filter(function (name) { return other && e[name] === other; })[0];
        if (!texture) return 0;
        // the field of the texture that holds the graphics card's side of it
        var link = Object.keys(other).filter(function (name) { return __runtime_atlas_gl(other[name]); })[0];
        if (!link) return 0;
        state.keys = k.slice(0, 11);
        state.texture = texture;
        state.link = link;
        state.ok = true;
        return 1;
    }
    catch (error) { return 0; }
}

function __runtime_atlas_gl(value)
{
    if (!value || typeof value !== "object") return null;
    // the runner makes these fields with defineProperties: "for in" does not see them
    var names = Object.getOwnPropertyNames(value);
    for (var i = 0; i < names.length; i++) if (value[names[i]] instanceof WebGLTexture) return value[names[i]];
    return null;
}

function __runtime_atlas_free(texture)
{
    var state = __runtime_atlas_web, canvas = document.getElementById("canvas");
    var gl = canvas && (canvas.getContext("webgl2") || canvas.getContext("webgl") || canvas.getContext("experimental-webgl"));
    var handle = texture && __runtime_atlas_gl(texture[state.link]);
    if (gl && handle) gl.deleteTexture(handle);
    if (texture) texture[state.link] = null;
}

/// Points a sprite's frame at a rectangle of the page. free_own: the frame's own texture is not needed any more.
function runtime_atlas_web_share(handle, page, x, y, w, h, cut_x, cut_y, width, height, free_own)
{
    var state = __runtime_atlas_web, to = __runtime_atlas_entry(handle), from = __runtime_atlas_entry(page);
    if (!state.ok || !to || !from) return 0;
    var e = to.entry, k = state.keys, old = e[state.texture];
    var values = [x, y, w, h, cut_x, cut_y, w, h, width, height, from.entry[k[10]]];
    for (var i = 0; i < 11; i++) e[k[i]] = values[i];
    e[state.texture] = from.entry[state.texture];
    if (free_own && old && old !== e[state.texture]) __runtime_atlas_free(old);
    return 1;
}

/// Takes the texture away from a frame, so that deleting the sprite leaves the page alone
function runtime_atlas_web_detach(handle, free_own)
{
    var state = __runtime_atlas_web, to = __runtime_atlas_entry(handle);
    if (!state.ok || !to) return 0;
    var old = to.entry[state.texture];
    to.entry[state.texture] = state.empty;
    to.entry[state.keys[10]] = -1;      // the number of the texture: sprite_delete would take the page out of the list
    if (free_own) __runtime_atlas_free(old);
    return 1;
}
