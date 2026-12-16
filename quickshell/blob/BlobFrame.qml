import QtQuick

// Рамка экрана и выезжающая из неё панель как одна форма: на стыке получаются вогнутые скруглённые углы,
// будто панель вытекает из рамки. Всё считает шейдер blob.frag (расстояние до форм + гладкий минимум).
// Здесь только геометрия панели (progress от нижнего края) и цвет. Содержимое панели кладётся поверх
// в прямоугольник contentRect.
//
// Шейдеры лежат готовыми (.qsb); после правки blob.frag пересоберите их скриптом build.sh.
// Имена свойств size, innerRadius, panelRadius, blend, inset, panel, color совпадают с uniform-ами шейдера.
ShaderEffect {
    id: root

    // 0: панель спрятана в рамке, 1: открыта
    property real progress: 0
    property real panelWidth: 630
    property real panelHeight: 360

    // Толщина рамки с каждой стороны. На стороне бара это толщина бара
    property real insetLeft: 8
    property real insetTop: 8
    property real insetRight: 8
    property real insetBottom: 8

    // --- uniform-ы шейдера ---
    readonly property size size: Qt.size(width, height)
    property real innerRadius: 24
    property real panelRadius: 24
    // Насколько далеко «тянется» стык панели и рамки, пиксели
    property real blend: 28
    readonly property vector4d inset: Qt.vector4d(insetLeft, insetTop, insetRight, insetBottom)
    // Панель выходит за нижний край на panelRadius: нижние углы прячутся в рамке и не торчат
    readonly property vector4d panel: visibleHeight > 0.5
        ? Qt.vector4d((width - panelWidth) / 2, height - insetBottom - visibleHeight,
                      panelWidth, visibleHeight + insetBottom + panelRadius)
        : Qt.vector4d(0, 0, 0, 0)
    property color color: "#1e1e2e"

    // Видимая часть панели над рамкой и её прямоугольник (для содержимого и области кликов)
    readonly property real visibleHeight: panelHeight * progress
    readonly property rect contentRect: Qt.rect((width - panelWidth) / 2, height - insetBottom - visibleHeight,
                                                 panelWidth, visibleHeight)

    vertexShader: Qt.resolvedUrl("blob.vert.qsb")
    fragmentShader: Qt.resolvedUrl("blob.frag.qsb")
}
