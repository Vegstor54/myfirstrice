import QtQuick
import ".."

// ---- Кнопка группы: значок и необязательная подпись ----
Rectangle {
    id: btn
    property string glyph: ""
    property string label: ""
    // Самая широкая подпись: ширина подписи не меньше неё, чтобы меняющееся значение (скорость сети) не двигало соседей
    property string labelSample: ""
    property real dim: 1
    property bool active: false
    signal clicked()
    signal middleClicked()
    signal scrolled(int delta)

    // В боковом баре подпись стоит под значком
    readonly property int side: Settings.barHeight - 12
    height: Settings.vertical ? Math.max(side, content.implicitHeight + 6) : side
    width: Settings.vertical ? Settings.barThickness - 10 : Math.max(side, content.implicitWidth + 12)
    radius: Settings.barRounded ? Math.min(width, height) / 2 : 0
    color: active ? Qt.alpha(Colors.text, 0.24)
         : area.containsMouse ? Qt.alpha(Colors.text, 0.16)
         : "transparent"

    Grid {
        id: content
        anchors.centerIn: parent
        columns: Settings.vertical ? 1 : 100
        spacing: Settings.vertical ? 1 : 4
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        opacity: btn.dim

        TextMetrics {
            id: sample
            text: btn.labelSample
            font.family: Settings.uiFontFamily
            font.pixelSize: Math.round(Settings.barHeight * 0.4)
        }

        Text {
            visible: btn.glyph !== ""
            text: btn.glyph
            color: Colors.text
            font.family: "Symbols Nerd Font"
            font.pixelSize: Math.round(Settings.barHeight * 0.45)
        }
        Text {
            visible: btn.label !== ""
            width: Settings.vertical ? Settings.barThickness - 10 : Math.max(implicitWidth, sample.width)
            horizontalAlignment: Text.AlignHCenter
            fontSizeMode: Settings.vertical ? Text.HorizontalFit : Text.FixedSize
            minimumPixelSize: 6
            text: btn.label
            color: Colors.text
            font.family: Settings.uiFontFamily
            font.pixelSize: Math.round(Settings.barHeight * 0.4)
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) btn.middleClicked()
            else btn.clicked()
        }
        onWheel: wheel => btn.scrolled(wheel.angleDelta.y)
    }
}
