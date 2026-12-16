import QtQuick

// Рамка экрана и выезжающая из неё панель как одна форма: на стыке получаются вогнутые скруглённые углы,
// будто панель вытекает из рамки. Всё считает шейдер blob.frag (расстояние до форм + гладкий минимум).
// Здесь только геометрия панели и цвета. Содержимое панели кладётся поверх, в прямоугольник contentRect.
//
// Шейдеры лежат готовыми (.qsb); после правки blob.frag или blob.vert пересоберите их скриптом build.sh.
// Имена size, innerRadius, panelRadius, blend, inset, panel, color, panelColor совпадают с uniform-ами шейдера.
ShaderEffect {
    id: root

    // С какой стороны рамка-бар, из которой растёт панель: "top", "bottom", "left", "right"
    property string edge: "bottom"
    // 0: панель спрятана в рамке, 1: открыта (в отскоке бывает чуть больше)
    property real progress: 0
    // Размер открытой панели (ширина и высота, какой бы ни был край)
    property real panelWidth: 630
    property real panelHeight: 360
    // Где вдоль края центр открытой панели (меньше нуля: посередине), и откуда она растёт (sourceLength 0: неизвестно)
    property real anchorAt: -1
    property real sourceCenter: 0
    property real sourceLength: 0
    // Ближе стольких пикселей к боковой рамке панель прижимается к ней вплотную и сливается с ней
    property real snap: 48

    // Толщина рамки с каждой стороны. На стороне, откуда растёт панель, это толщина бара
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
    // Панель продолжается внутрь рамки и за край экрана на panelRadius: её углы у основания прячутся в рамке и не торчат
    readonly property vector4d panel: {
        const v = contentRect
        if (v.width < 0.5 || v.height < 0.5)
            return Qt.vector4d(0, 0, 0, 0)
        const extra = strip + panelRadius
        if (edge === "bottom") return Qt.vector4d(v.x, v.y, v.width, v.height + extra)
        if (edge === "top")    return Qt.vector4d(v.x, v.y - extra, v.width, v.height + extra)
        if (edge === "left")   return Qt.vector4d(v.x - extra, v.y, v.width + extra, v.height)
        return Qt.vector4d(v.x, v.y, v.width + extra, v.height)
    }
    property color color: "#1e1e2e"
    property color panelColor: "#2a2a3c"

    // Толщина рамки на стороне edge
    readonly property real strip: edge === "bottom" ? insetBottom : edge === "top" ? insetTop
                                : edge === "left" ? insetLeft : insetRight
    // Видимая часть панели за внутренним краем рамки (для содержимого и области кликов)
    readonly property bool sideways: edge === "left" || edge === "right"
    readonly property rect contentRect: BlobGeometry.visibleRect(edge, width, height, strip, anchorAt, sourceCenter,
        sourceLength, panelWidth, panelHeight, progress, sideways ? insetTop : insetLeft, sideways ? insetBottom : insetRight, snap)

    vertexShader: Qt.resolvedUrl("blob.vert.qsb")
    fragmentShader: Qt.resolvedUrl("blob.frag.qsb")
}
