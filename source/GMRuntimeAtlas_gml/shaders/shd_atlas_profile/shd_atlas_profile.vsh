// GMRuntimeAtlas: adds up the alpha of 64 pixels in a row
attribute vec3 in_Position;
attribute vec4 in_Colour;
attribute vec2 in_TextureCoord;
varying vec2 v_atlas_uv;

void main()
{
    gl_Position = gm_Matrices[MATRIX_WORLD_VIEW_PROJECTION] * vec4(in_Position, 1.0);
    v_atlas_uv = in_TextureCoord;
}
