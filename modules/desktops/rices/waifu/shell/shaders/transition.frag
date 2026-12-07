#version 440
// Wallpaper transitions: every effect in one shader, picked by `mode`.
// progress runs 0 → 1; origin is where it starts (0..1, from the cursor or the
// centre); aspect is width / height so circles stay round.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;
    float aspect;
    float seed;
    float mode;
    vec2 origin;
    vec4 tint;
};

layout(binding = 1) uniform sampler2D fromTex;
layout(binding = 2) uniform sampler2D toTex;

const float PI = 3.14159265;

float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21) + seed);
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

float fbm(vec2 p) {
    float v = 0.0, a = 0.5;
    for (int i = 0; i < 5; i++) {
        v += a * noise(p);
        p *= 2.03;
        a *= 0.5;
    }
    return v;
}

vec4 A(vec2 uv) { return texture(fromTex, clamp(uv, 0.0, 1.0)); }
vec4 B(vec2 uv) { return texture(toTex, clamp(uv, 0.0, 1.0)); }

float ease(float t) { return t < 0.5 ? 4.0 * t * t * t : 1.0 - pow(-2.0 * t + 2.0, 3.0) / 2.0; }

// Distance from the origin to the farthest corner, in aspect-corrected units.
float reach() {
    vec2 o = origin * vec2(aspect, 1.0);
    float d = 0.0;
    d = max(d, length(o));
    d = max(d, length(o - vec2(aspect, 0.0)));
    d = max(d, length(o - vec2(0.0, 1.0)));
    d = max(d, length(o - vec2(aspect, 1.0)));
    return d;
}

float sdHeart(vec2 p) {
    p.x = abs(p.x);
    if (p.y + p.x > 1.0)
        return sqrt(dot(p - vec2(0.25, 0.75), p - vec2(0.25, 0.75))) - sqrt(2.0) / 4.0;
    vec2 a = p - vec2(0.0, 1.0);
    vec2 b = p - 0.5 * max(p.x + p.y, 0.0);
    return sqrt(min(dot(a, a), dot(b, b))) * sign(p.x - p.y);
}

// A soft pink ring along an edge, fading out as the transition ends.
vec4 glowEdge(vec4 c, float d, float width) {
    float g = exp(-abs(d) / width) * (1.0 - progress) * smoothstep(0.0, 0.08, progress);
    return c + tint * g * 0.9;
}

void main() {
    vec2 uv = qt_TexCoord0;
    float p = clamp(progress, 0.0, 1.0);
    int m = int(mode + 0.5);
    vec4 col;

    if (m == 0) {
        // Circle from the origin
        float d = length((uv - origin) * vec2(aspect, 1.0));
        float r = ease(p) * (reach() + 0.05);
        float k = smoothstep(r, r - 0.012, d);
        col = glowEdge(mix(A(uv), B(uv), k), d - r, 0.02);
    } else if (m == 1) {
        // Heart that grows from the origin
        vec2 q = (uv - origin) * vec2(aspect, 1.0);
        q.y = -q.y;
        float s = ease(p) * reach() * 2.6 + 0.0001;
        float d = sdHeart(q / s + vec2(0.0, 0.5)) * s;
        float k = smoothstep(0.006, -0.006, d);
        col = glowEdge(mix(A(uv), B(uv), k), d, 0.018);
    } else if (m == 2) {
        // Cross-fade, the new one settling in from a slight zoom
        float e = ease(p);
        vec2 z = (uv - 0.5) / (1.06 - 0.06 * e) + 0.5;
        col = mix(A(uv), B(z), e);
    } else if (m == 3) {
        // Push: the old one slides out left, the new one in from the right
        float e = ease(p);
        if (uv.x < 1.0 - e)
            col = A(uv + vec2(e, 0.0)) * (1.0 - 0.3 * e);
        else
            col = B(uv - vec2(1.0 - e, 0.0));
        col += tint * 0.6 * exp(-abs(uv.x - (1.0 - e)) * 90.0) * sin(p * PI);
    } else if (m == 4) {
        // Soft diagonal wipe
        float x = (uv.x * aspect + (1.0 - uv.y) * 0.45) / (aspect + 0.45);
        float e = ease(p) * 1.2 - 0.1;
        float k = smoothstep(e - 0.06, e + 0.06, x);
        col = glowEdge(mix(B(uv), A(uv), k), x - e, 0.03);
    } else if (m == 5) {
        // Pixelate out, swap, pixelate back in
        float a = 1.0 - abs(2.0 * p - 1.0);
        float cells = mix(900.0, 22.0, pow(a, 0.6));
        vec2 grid = vec2(cells * aspect, cells);
        vec2 q = (floor(uv * grid) + 0.5) / grid;
        col = p < 0.5 ? A(q) : B(q);
    } else if (m == 6) {
        // Blinds turning one after another
        float n = 14.0;
        float i = floor(uv.x * n);
        float f = fract(uv.x * n);
        float local = clamp(p * 1.7 - i / n * 0.7, 0.0, 1.0);
        float k = step(abs(f - 0.5) * 2.0, ease(local));
        col = mix(A(uv), B(uv), k);
        col *= 1.0 - 0.25 * sin(local * PI) * abs(f - 0.5) * 2.0;
    } else if (m == 7) {
        // Water ripple spreading from the origin
        vec2 v = (uv - origin) * vec2(aspect, 1.0);
        float d = length(v);
        float r = ease(p) * (reach() + 0.2);
        float wave = sin((d - r) * 70.0) * exp(-abs(d - r) * 12.0) * 0.018 * (1.0 - p);
        vec2 off = normalize(v + 1e-5) * wave / vec2(aspect, 1.0);
        float k = smoothstep(r, r - 0.08, d);
        col = mix(A(uv + off), B(uv + off), k);
    } else if (m == 8) {
        // Swirl around the centre
        vec2 c = vec2(0.5);
        vec2 v = (uv - c) * vec2(aspect, 1.0);
        float d = length(v);
        float ang = sin(p * PI) * 6.0 * smoothstep(0.9, 0.0, d);
        float s = sin(ang), co = cos(ang);
        v = mat2(co, -s, s, co) * v;
        vec2 q = v / vec2(aspect, 1.0) + c;
        col = mix(A(q), B(q), smoothstep(0.35, 0.65, p));
    } else if (m == 9) {
        // Burn: the old one chars away along noise, with a glowing edge
        float n = fbm(uv * vec2(aspect, 1.0) * 3.0);
        float e = p * 1.25 - 0.1;
        float k = smoothstep(e, e - 0.03, n);
        float edge = smoothstep(0.07, 0.0, abs(n - e)) * step(0.001, p) * step(p, 0.999);
        col = mix(A(uv), B(uv), k);
        col.rgb += edge * mix(vec3(1.0, 0.55, 0.2), tint.rgb, 0.45) * 1.4;
    } else if (m == 10) {
        // Honeycomb: hex cells flip by their distance from the origin
        vec2 q = uv * vec2(aspect, 1.0) * 14.0;
        vec2 r = vec2(1.0, 1.7320508);
        vec2 h = r * 0.5;
        vec2 a = mod(q, r) - h;
        vec2 b = mod(q - h, r) - h;
        vec2 g = dot(a, a) < dot(b, b) ? a : b;
        vec2 id = q - g;
        float d = length((id / 14.0 / vec2(aspect, 1.0)) - origin) / 1.3;
        float local = clamp((p * 1.6 - d * 0.6) * 1.0, 0.0, 1.0);
        float hexd = max(abs(g.x) * 0.866 + abs(g.y) * 0.5, abs(g.y));
        float k = step(hexd, ease(local) * 0.58);
        col = mix(A(uv), B(uv), k);
        col += tint * 0.5 * smoothstep(0.05, 0.0, abs(hexd - ease(local) * 0.58)) * (1.0 - local) * step(0.001, local);
    } else if (m == 11) {
        // Glitch: torn blocks and split colour, then a hard cut
        float t = floor(p * 18.0);
        float amt = sin(p * PI);
        float row = floor(uv.y * 24.0);
        float tear = (hash(vec2(row, t)) - 0.5) * 0.18 * amt * step(0.6, hash(vec2(t, row * 0.3)));
        vec2 q = uv + vec2(tear, 0.0);
        float split = 0.012 * amt;
        float cut = step(hash(vec2(floor(uv * vec2(8.0, 20.0)) + t)), smoothstep(0.25, 0.75, p));
        vec4 c1 = mix(A(q + vec2(split, 0.0)), B(q + vec2(split, 0.0)), cut);
        vec4 c2 = mix(A(q), B(q), cut);
        vec4 c3 = mix(A(q - vec2(split, 0.0)), B(q - vec2(split, 0.0)), cut);
        col = vec4(c1.r, c2.g, c3.b, 1.0);
        col.rgb += (hash(uv * 400.0 + t) - 0.5) * 0.12 * amt;
    } else if (m == 12) {
        // Dream: zoom-blur through a bright haze
        vec2 c = origin;
        vec4 acc = vec4(0.0);
        float strength = sin(p * PI) * 0.12;
        for (int i = 0; i < 10; i++) {
            float s = 1.0 - strength * float(i) / 10.0;
            vec2 q = (uv - c) * s + c;
            acc += mix(A(q), B(q), smoothstep(0.3, 0.7, p));
        }
        col = acc / 10.0;
        col.rgb += tint.rgb * 0.25 * sin(p * PI);
    } else {
        // Sakura: petals open across the screen to show the new one
        // Each cell grows a petal; petals overlap their neighbours, so every
        // pixel looks at the 3x3 cells around it.
        vec2 q = uv * vec2(aspect, 1.0) * 7.0;
        vec2 base = floor(q);
        float k = 0.0, rim = 0.0;
        for (int j = -1; j <= 1; j++) {
            for (int i = -1; i <= 1; i++) {
                vec2 id = base + vec2(float(i), float(j));
                float rnd = hash(id);
                vec2 f = q - id - 0.5 - (vec2(hash(id + 7.1), hash(id + 3.3)) - 0.5) * 0.4;
                float ang = rnd * PI * 2.0;
                f = mat2(cos(ang), -sin(ang), sin(ang), cos(ang)) * f;
                float local = clamp(p * 1.7 - rnd * 0.7, 0.0, 1.0);
                float s = ease(local) * 2.8;
                // A petal: an oval with a little notch at its tip.
                vec2 pf = f / max(s, 1e-4);
                float petal = (length(vec2(pf.x * 1.7, pf.y + 0.15)) - 0.5 + 0.12 * smoothstep(0.1, 0.0, abs(pf.x)) * step(0.25, pf.y)) * s;
                k = max(k, smoothstep(0.02, -0.02, petal));
                rim = max(rim, smoothstep(0.05, 0.0, abs(petal)) * (1.0 - local) * step(0.001, local));
            }
        }
        col = mix(A(uv), B(uv), k);
        col += tint * 0.6 * rim * (1.0 - k * 0.5);
    }

    fragColor = vec4(col.rgb, 1.0) * qt_Opacity;
}
