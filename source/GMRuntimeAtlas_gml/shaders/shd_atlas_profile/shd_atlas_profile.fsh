// GMRuntimeAtlas: adds up the alpha of 64 pixels in a row, to find a picture's empty borders.
// Past the end of the picture the last pixel counts again, which changes nothing: only "empty or not" matters.
varying vec2 v_atlas_uv;
uniform vec2 u_atlas_step;

void main()
{
    float sum = 0.0;
    for (int i = 0; i < 64; i++)
    {
        vec2 at = v_atlas_uv + u_atlas_step * float(i);
        sum += texture2D(gm_BaseTexture, min(at, vec2(1.0) - 0.5 * u_atlas_step)).a;
    }
    gl_FragColor = vec4(min(sum, 1.0));
}
