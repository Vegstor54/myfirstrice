import QtQuick
import ".."

// Подложка одного острова бара (стиль «острова»): «таблетка» вокруг элементов своей зоны.
// Границы приходят от BarItems.zoneSpan; пока зона пуста или стиль «сплошной», остров скрыт.
Rectangle {
    id: island

    property var span: null    // { pos, len } вдоль бара или null

    readonly property bool vertical: Settings.vertical

    visible: span !== null
    x: !vertical && span ? span.pos : 0
    y: vertical && span ? span.pos : 0
    width: span ? (vertical ? parent.width : span.len) : 0
    height: span ? (vertical ? span.len : parent.height) : 0
    z: -1
    radius: Settings.barRounded ? Math.min(width, height) / 2 : 0
    // Прижатый к кромке остров: сторона у кромки плоская, скруглены только углы с другой стороны
    readonly property bool flatTop: Settings.attached && Settings.barPosition === "top"
    readonly property bool flatBottom: Settings.attached && Settings.atBottom
    readonly property bool flatLeft: Settings.attached && Settings.atLeft
    readonly property bool flatRight: Settings.attached && Settings.atRight
    topLeftRadius: flatTop || flatLeft ? 0 : radius
    topRightRadius: flatTop || flatRight ? 0 : radius
    bottomLeftRadius: flatBottom || flatLeft ? 0 : radius
    bottomRightRadius: flatBottom || flatRight ? 0 : radius
    color: Colors[Settings.barColor] ?? Colors.primaryContainer
    border.width: 1
    border.color: Qt.lighter(color, 1.3)

    // Так же плавно, как сдвигаются сами элементы (BarSlot)
    Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    Behavior on y { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
}
