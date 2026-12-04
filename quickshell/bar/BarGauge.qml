import QtQuick
import ".."

// Кольцевой индикатор загрузки, «спидометр» без стрелки: дуга в 270° (разрыв внизу) заполняется
// слева направо по мере роста значения, в центре число. Справа подпись и подробность (для памяти — ГиБ).
// Используется в BarStat.qml, когда включён вид «Кольцо» (Settings.statStyle).
Item {
    id: gauge

    property string label: "CPU"
    property real percent: 0          // 0–100
    property string detail: ""        // вторая строка справа, например «5.2G»; пусто — только подпись
    property bool hot: false          // подробность красным (перегрев процессора)

    readonly property int ringSize: Settings.barHeight - 6
    readonly property bool vertical: Settings.vertical
    width: vertical ? Settings.barThickness : ringSize + 6 + labels.implicitWidth + 12
    height: vertical ? ringSize + labels.implicitHeight + 6 : Settings.barHeight

    GaugeRing {
        x: gauge.vertical ? (gauge.width - width) / 2 : 6
        y: gauge.vertical ? 2 : (gauge.height - height) / 2
        size: gauge.ringSize
        percent: gauge.percent
    }

    Column {
        id: labels
        x: gauge.vertical ? 2 : 6 + gauge.ringSize + 6
        y: gauge.vertical ? gauge.ringSize + 3 : (gauge.height - height) / 2
        width: gauge.vertical ? gauge.width - 4 : implicitWidth
        spacing: -1

        Text {
            text: gauge.label
            width: gauge.vertical ? parent.width : implicitWidth
            horizontalAlignment: Text.AlignHCenter
            color: Colors.text
            opacity: 0.7
            font.family: Settings.uiFontFamily
            font.pixelSize: Math.round(Settings.barHeight * 0.32)
        }
        Text {
            visible: gauge.detail !== ""
            // Ширина по самому широкому значению, чтобы бар не дёргался
            width: gauge.vertical ? parent.width : Math.max(implicitWidth, detailMetrics.width)
            horizontalAlignment: gauge.vertical ? Text.AlignHCenter : Text.AlignLeft
            fontSizeMode: gauge.vertical ? Text.HorizontalFit : Text.FixedSize
            minimumPixelSize: 6
            text: gauge.detail
            color: gauge.hot ? Colors.error : Colors.text
            font.family: Settings.uiFontFamily
            font.pixelSize: Math.round(Settings.barHeight * 0.36)
            font.bold: true
        }
    }

    TextMetrics {
        id: detailMetrics
        font.family: Settings.uiFontFamily
        font.pixelSize: Math.round(Settings.barHeight * 0.36)
        font.bold: true
        text: gauge.detail !== "" ? "99.9G" : ""
    }
}
