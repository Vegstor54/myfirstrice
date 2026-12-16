import Quickshell
import Quickshell.Wayland
import QtQuick
import ".."

// Невидимая полоска вдоль одной из сторон экрана: только резервирует место под бар или рамку (стиль «рамка»),
// чтобы окна приложений не заезжали под них. Саму рамку рисует окно бара (BlobFrame в shell.qml).
// Клики она не принимает.
Variants {
    id: root

    // "left", "right", "top" или "bottom"
    property string side: "left"
    readonly property bool sideways: side === "left" || side === "right"

    // Сколько зарезервировать: со стороны бара его полоса, с остальных толщина рамки (0 — рамки нет)
    readonly property int zone: Settings.blobInset(side)
    model: Settings.blob && zone > 0 ? Quickshell.screens : []

    PanelWindow {
        required property var modelData
        screen: modelData

        anchors {
            top: root.sideways || root.side === "top"
            bottom: root.sideways || root.side === "bottom"
            left: !root.sideways || root.side === "left"
            right: !root.sideways || root.side === "right"
        }
        implicitWidth: root.sideways ? root.zone : 0
        implicitHeight: root.sideways ? 0 : root.zone
        exclusiveZone: root.zone
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "blob-side"
        // Пустая область ввода: клики проходят насквозь
        mask: Region {}
    }
}
