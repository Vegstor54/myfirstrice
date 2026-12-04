import QtQuick
import ".."

// Сегментная полоска загрузки: ряд блоков, закрашенных по проценту слева направо
// (в боковом баре — столбик, снизу вверх).
// Выше 85% закрашенные блоки краснеют. Используется в BarStat.qml, когда выбран вид «Полоса».
Grid {
    id: seg

    property real percent: 0          // 0–100
    property int segments: 8
    property int segWidth: Math.max(3, Math.round(Settings.barHeight * 0.16))
    property int segHeight: Math.round(Settings.barHeight * 0.42)

    readonly property int filled: Math.round(Math.max(0, Math.min(100, percent)) / 100 * segments)
    readonly property color fillColor: percent >= 85 ? Colors.error : Colors.text

    columns: Settings.vertical ? 1 : 100
    spacing: 2

    Repeater {
        model: seg.segments

        Rectangle {
            required property int index
            width: Settings.vertical ? seg.segHeight : seg.segWidth
            height: Settings.vertical ? seg.segWidth : seg.segHeight
            radius: 1
            color: (Settings.vertical ? index >= seg.segments - seg.filled : index < seg.filled)
                   ? seg.fillColor : Qt.alpha(Colors.text, 0.2)
        }
    }
}
