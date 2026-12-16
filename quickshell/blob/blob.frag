#version 440

layout(location = 0) in vec2 coord;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float innerRadius;
    float panelRadius;
    float blend;
    vec4 inset;
    vec4 panel;
    vec4 color;
    vec4 panelColor;
};

// Расстояние до скруглённого прямоугольника: меньше нуля внутри
float sdRoundBox(vec2 p, vec2 halfSize, float r) {
    r = min(r, min(halfSize.x, halfSize.y));
    vec2 q = abs(p) - halfSize + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// Гладкий минимум: объединение форм со скруглёнными стыками
float smin(float a, float b, float k) {
    k = max(k, 0.0001);
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

void main() {
    // Рамка: всё, что снаружи внутреннего «окна»
    vec2 innerMin = vec2(inset.x, inset.y);
    vec2 innerMax = size - vec2(inset.z, inset.w);
    vec2 innerCenter = (innerMin + innerMax) * 0.5;
    float dFrame = -sdRoundBox(coord - innerCenter, (innerMax - innerMin) * 0.5, innerRadius);

    // Панель: прямоугольник, который «растёт» из рамки
    float d = dFrame;
    if (panel.z > 0.5 && panel.w > 0.5) {
        vec2 panelCenter = panel.xy + panel.zw * 0.5;
        float dPanel = sdRoundBox(coord - panelCenter, panel.zw * 0.5, panelRadius);
        d = smin(dFrame, dPanel, blend);
    }

    // Сглаживание края на один пиксель; Qt ждёт premultiplied alpha
    float a = 1.0 - smoothstep(-0.5, 0.5, d);

    // Цвет: сама рамка (бар) своего цвета, а всё, что вылезло в «окно» над ней (панель и стыки), цвета панели.
    // Граница проходит по внутреннему краю рамки
    float inHole = smoothstep(-1.5, 1.5, dFrame);
    vec4 c = mix(color, panelColor, inHole);
    fragColor = vec4(c.rgb * a, a) * c.a * qt_Opacity;
}
