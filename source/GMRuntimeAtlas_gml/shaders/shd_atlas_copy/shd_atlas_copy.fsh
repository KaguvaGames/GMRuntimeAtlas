// GMRuntimeAtlas: copies a picture as it is. The built-in shader leaves out pixels with alpha 0 on HTML5, and then their
// colour is lost, which shows as dark edges when a game draws with filtering.
varying vec2 v_atlas_uv;

void main()
{
    gl_FragColor = texture2D(gm_BaseTexture, v_atlas_uv);
}
