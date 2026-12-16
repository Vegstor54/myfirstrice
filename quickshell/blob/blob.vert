#version 440

layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 coord;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;          // размер окна в пикселях
    float innerRadius;  // скругление «окна» внутри рамки
    float panelRadius;  // скругление панели
    float blend;        // радиус слияния рамки и панели, пиксели
    vec4 inset;         // толщина рамки: слева, сверху, справа, снизу
    vec4 panel;         // панель: x, y, ширина, высота (в пикселях)
    vec4 color;         // цвет рамки (без premultiply)
    vec4 panelColor;    // цвет панели (без premultiply)
};

void main() {
    coord = qt_MultiTexCoord0 * size;
    gl_Position = qt_Matrix * qt_Vertex;
}
