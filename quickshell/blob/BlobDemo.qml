import QtQuick

// Пробная страница: «обои» из градиента, рамка и панель снизу. Клик или пробел открывает и закрывает панель.
// Запуск: quickshell -p ~/.config/quickshell/blob/BlobDemoShell.qml
Rectangle {
    id: root
    width: 1280
    height: 720
    focus: true

    property bool open: false
    // Для проверки без клика: BlobDemo { startOpen: 1 }
    property real startOpen: 0

    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: "#3b6ea5" }
        GradientStop { position: 1; color: "#c26a8a" }
    }

    BlobFrame {
        id: frame
        anchors.fill: parent
        progress: root.startOpen > 0 ? root.startOpen : (root.open ? 1 : 0)

        Behavior on progress {
            enabled: root.startOpen === 0
            NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 0.8 }
        }

        Text {
            x: frame.contentRect.x
            y: frame.contentRect.y
            width: frame.contentRect.width
            height: frame.contentRect.height
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: "#cdd6f4"
            font.pixelSize: 22
            text: "Панель выросла из рамки"
            opacity: Math.max(0, (frame.progress - 0.5) * 2)
        }
    }

    MouseArea { anchors.fill: parent; onClicked: root.open = !root.open }
    Keys.onSpacePressed: root.open = !root.open
}
