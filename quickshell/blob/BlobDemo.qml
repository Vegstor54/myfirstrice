import QtQuick

// Пробная страница: «обои» из градиента, рамка с толстой стороной (как бар) и панель, растущая из неё.
// Клик или пробел открывает и закрывает панель, клавиши 1–4 меняют сторону (снизу, сверху, слева, справа).
// Запуск: quickshell -p ~/myfirstrice/quickshell/blob/BlobDemoShell.qml
Rectangle {
    id: root
    width: 1280
    height: 720
    focus: true

    property bool open: false
    // Для проверки без клика
    property real startOpen: 0
    property string edge: "bottom"
    readonly property real strip: 44
    readonly property real thin: 6

    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: "#3b6ea5" }
        GradientStop { position: 1; color: "#c26a8a" }
    }

    BlobFrame {
        id: frame
        anchors.fill: parent
        edge: root.edge
        progress: root.startOpen > 0 ? root.startOpen : (root.open ? 1 : 0)
        insetTop: root.edge === "top" ? root.strip : root.thin
        insetBottom: root.edge === "bottom" ? root.strip : root.thin
        insetLeft: root.edge === "left" ? root.strip : root.thin
        insetRight: root.edge === "right" ? root.strip : root.thin
        panelWidth: 520
        panelHeight: 340
        // Растёт из «значка» в баре левее центра
        anchorAt: (root.edge === "left" || root.edge === "right") ? height * 0.35 : width * 0.62
        sourceCenter: (root.edge === "left" || root.edge === "right") ? height * 0.3 : width * 0.55
        sourceLength: 90
        color: "#c0c8f0"
        panelColor: "#1e1e2e"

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
    Keys.onPressed: event => {
        const e = { [Qt.Key_1]: "bottom", [Qt.Key_2]: "top", [Qt.Key_3]: "left", [Qt.Key_4]: "right" }[event.key]
        if (e) root.edge = e
    }
}
