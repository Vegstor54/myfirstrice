import Quickshell
import Quickshell.Wayland
import QtQuick
import ".."

// Невидимая полоска вдоль одной из трёх сторон экрана без бара: только резервирует место под рамку (стиль «рамка»),
// чтобы окна приложений не заезжали под неё. Саму рамку рисует окно бара (BlobFrame в shell.qml).
// Клики она не принимает.
Variants {
    id: root

    // "left", "right", "top" или "bottom"
    property string side: "left"
    readonly property bool sideways: side === "left" || side === "right"

    // Сторона бара резервируется самим баром, а при толщине 0 рамки нет
    model: Settings.blob && Settings.blobBorder > 0 && Settings.barPosition !== side ? Quickshell.screens : []

    PanelWindow {
        required property var modelData
        screen: modelData

        anchors {
            top: root.sideways || root.side === "top"
            bottom: root.sideways || root.side === "bottom"
            left: !root.sideways || root.side === "left"
            right: !root.sideways || root.side === "right"
        }
        implicitWidth: root.sideways ? Settings.blobBorder : 0
        implicitHeight: root.sideways ? 0 : Settings.blobBorder
        exclusiveZone: Settings.blobBorder
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "blob-side"
        // Пустая область ввода: клики проходят насквозь
        mask: Region {}
    }
}
