#version 440
// Wallpaper that moves with the music: a breathing zoom on the bass, colour
// split and a pink edge glow on each kick, a faint shimmer with the loudness.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float bass;
    float kick;
    float level;
    float time;
    float intensity;
    float aspect;
    vec4 tint;
};

layout(binding = 1) uniform sampler2D source;

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 c = uv - 0.5;
    float zoom = 1.0 + (0.018 * bass + 0.012 * kick) * intensity;
    // A slow sway so the picture never sits perfectly still while music plays.
    vec2 sway = vec2(sin(time * 0.35), cos(time * 0.27)) * 0.003 * level * intensity;
    vec2 q = c / zoom + 0.5 + sway;

    vec2 dir = c * vec2(aspect, 1.0);
    float split = 0.0045 * kick * intensity;
    vec2 off = normalize(dir + 1e-5) * split / vec2(aspect, 1.0) * length(dir) * 2.0;
    float r = texture(source, q + off).r;
    float g = texture(source, q).g;
    float b = texture(source, q - off).b;
    vec3 col = vec3(r, g, b);

    // Edges light up pink on a kick; the middle brightens a touch with the bass.
    float edge = smoothstep(0.25, 0.75, length(dir) / length(vec2(aspect, 1.0) * 0.5));
    col += tint.rgb * edge * kick * 0.22 * intensity;
    col *= 1.0 + 0.05 * bass * intensity * (1.0 - edge);

    fragColor = vec4(col, 1.0) * qt_Opacity;
}
