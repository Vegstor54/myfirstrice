#version 440

layout(location = 0) in vec2 coord;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float refraction;   // сила линзы, пиксели
    float blur;         // радиус размытия, пиксели
    vec2 size;
    vec2 origin;
    vec2 screenSize;
    vec2 wallpaperSize; // не imageSize: это встроенное имя GLSL
    vec4 radii;         // tl, tr, br, bl
    vec4 flush;         // стороны у кромки экрана: left, top, right, bottom
    vec4 tint;          // Qt передаёт цвет с premultiplied alpha
};

layout(binding = 1) uniform sampler2D wallpaper;

float sdGlass(vec2 p) {
    vec2 lo = -flush.xy * 100.0;
    vec2 hi = size + flush.zw * 100.0;
    vec2 q = p - (lo + hi) * 0.5;
    float r = q.x < 0.0 ? (q.y < 0.0 ? radii.x : radii.w) : (q.y < 0.0 ? radii.y : radii.z);
    r = min(r, min(size.x, size.y) * 0.5);
    vec2 d = abs(q) - (hi - lo) * 0.5 + r;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}

// Обои центрируются и обрезаются так же, как в awww.
vec3 sampleWallpaper(vec2 screenPos, float lod) {
    float scale = max(screenSize.x / wallpaperSize.x, screenSize.y / wallpaperSize.y);
    vec2 uv = (screenPos - screenSize * 0.5) / (wallpaperSize * scale) + 0.5;
    return textureLod(wallpaper, clamp(uv, 0.0, 1.0), lod).rgb;
}

vec3 blurred(vec2 screenPos) {
    if (blur < 0.5)
        return sampleWallpaper(screenPos, 0.0);

    // Mipmap уже даёт основное размытие. Четырёхточечная подвыборка сохраняет мягкость,
    // но заметно дешевле прежних 13 выборок на каждый пиксель.
    float scale = max(screenSize.x / wallpaperSize.x, screenSize.y / wallpaperSize.y);
    float lod = max(0.0, log2(max(blur / scale / 3.0, 1.0)));
    float radius = blur * 0.5;
    vec3 sum = sampleWallpaper(screenPos + vec2(radius, 0.0), lod);
    sum += sampleWallpaper(screenPos - vec2(radius, 0.0), lod);
    sum += sampleWallpaper(screenPos + vec2(0.0, radius), lod);
    sum += sampleWallpaper(screenPos - vec2(0.0, radius), lod);
    return sum * 0.25;
}

void main() {
    float d = sdGlass(coord);
    float aa = max(fwidth(d), 0.65);
    float shape = 1.0 - smoothstep(-aa * 0.5, aa * 0.5, d);
    if (shape <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    float depth = max(-d, 0.0);
    float bevel = clamp(min(size.x, size.y) * 0.48, 1.0, 24.0);
    float edge = 1.0 - clamp(depth / bevel, 0.0, 1.0);
    vec2 n = vec2(0.0, -1.0);
    // В центре поверхности нормаль не влияет на результат, поэтому не считаем
    // четыре дополнительных SDF-выборки там, где нет кромки.
    if (depth < bevel * 1.1) {
        vec2 grad = vec2(sdGlass(coord + vec2(0.5, 0.0)) - sdGlass(coord - vec2(0.5, 0.0)),
                         sdGlass(coord + vec2(0.0, 0.5)) - sdGlass(coord - vec2(0.0, 0.5)));
        n = grad / max(length(grad), 0.0001);
    }

    // Выпуклая линза: фон стягивается внутрь, а не просто сдвигается целиком.
    float curvature = edge * edge * (0.35 + 0.65 * edge);
    vec2 shift = -n * min(refraction, bevel * 1.6) * curvature;
    vec2 p = origin + coord + shift;
    vec3 c = blurred(p);
    if (refraction > 0.01) {
        float dispersion = min(refraction * 0.045, 1.1) * curvature;
        c.r = mix(c.r, sampleWallpaper(p - n * dispersion, 0.0).r, edge * 0.65);
        c.b = mix(c.b, sampleWallpaper(p + n * dispersion, 0.0).b, edge * 0.65);
    }

    // Оттенок — примесь, не серая подложка. Сначала снимаем premultiplied alpha Qt.
    vec3 tintColor = tint.a > 0.0001 ? tint.rgb / tint.a : vec3(0.0);
    c = mix(c, tintColor, tint.a * 0.24);

    vec2 lightDir = normalize(vec2(-0.45, -1.0));
    float facing = dot(n, lightDir);
    float lit = max(facing, 0.0);
    float opposite = max(-facing, 0.0);
    vec3 normal = vec3(n * edge * 0.94, sqrt(max(1.0 - edge * edge * 0.8836, 0.0)));
    vec3 halfLight = normalize(vec3(-0.38, -0.62, 1.0));
    float specular = pow(max(dot(normal, halfLight), 0.0), 42.0);
    float fresnel = pow(1.0 - normal.z, 3.0);

    // Узкий светлый кант, тёмная внутренняя грань и вторичный каустический блик.
    float rim = exp(-depth * 1.65);
    float innerOffset = (depth - 1.8) / 1.15;
    float causticOffset = (depth - bevel * 0.32) / max(bevel * 0.14, 0.8);
    float inner = exp(-innerOffset * innerOffset);
    float caustic = exp(-causticOffset * causticOffset);
    c *= 1.0 - inner * (0.035 + opposite * 0.11);
    c += vec3(0.90, 0.96, 1.0) * specular * 0.19;
    c += vec3(0.88, 0.95, 1.0) * rim * (0.10 + 0.48 * lit * lit + 0.15 * opposite * opposite);
    c += vec3(1.0, 0.94, 0.84) * caustic * opposite * opposite * 0.10;
    c += vec3(0.80, 0.90, 1.0) * fresnel * 0.055;

    float a = shape * qt_Opacity;
    fragColor = vec4(clamp(c, 0.0, 1.0) * a, a);
}
