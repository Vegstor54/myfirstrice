import Quickshell
import Quickshell.Io
import QtQuick
import ".."

// Модуль бара «Cava»: столбики-эквалайзер от звука, который сейчас играет; столбики растут снизу вверх.
// cava запускается с cava.conf (вывод цифрами в stdout, 12 столбиков, 30 кадров в секунду),
// каждая строка вывода — один кадр вида «12;45;80;...».
// Показывается, только если cava установлена (`pacman -S cava`); пока модуль выключен, процесс не работает.
// Грузится через Loader и в qmldir не регистрируется: если что-то пойдёт не так, ломается только он.
Rectangle {
    id: pill

    // Число столбиков должно совпадать с bars в cava.conf
    readonly property int barCount: 12
    readonly property int barWidth: Math.max(2, Math.round(Settings.barHeight * 0.1))
    // Наибольшая длина столбика: поперёк бара
    readonly property int maxBarHeight: (vertical ? pill.width : pill.height) - 6

    property bool available: false
    property var values: []

    readonly property bool shown: available

    readonly property bool vertical: Settings.vertical
    height: vertical ? row.implicitHeight + 20 : Settings.barHeight - 8
    width: vertical ? Settings.barThickness - 8 : row.implicitWidth + 20
    radius: Settings.barRounded ? Math.min(width, height) / 2 : 0
    color: Qt.alpha(Colors.text, 0.10)

    // Есть ли cava в системе
    Process {
        command: ["sh", "-c", "command -v cava"]
        running: true
        onExited: code => pill.available = code === 0
    }

    // Сам cava: работает, только пока модуль включён и cava установлена
    Process {
        id: cava
        command: ["cava", "-p", Quickshell.env("HOME") + "/.config/quickshell/bar/cava.conf"]
        running: pill.available && Settings.moduleOn("cava")
        stdout: SplitParser {
            onRead: line => {
                const v = line.split(";").filter(s => s !== "").map(s => Number(s))
                if (v.length > 0) pill.values = v
            }
        }
        // Выключили модуль или cava закрылась: столбики опускаются
        onRunningChanged: if (!running) pill.values = []
    }

    // Столбики стоят на общем крае и тянутся от него: в горизонтальном баре вверх,
    // в боковом — от края экрана к его середине
    Grid {
        id: row
        anchors.centerIn: parent
        columns: pill.vertical ? 1 : pill.barCount
        spacing: Math.max(1, Math.round(pill.barWidth / 2))

        Repeater {
            model: pill.barCount

            Item {
                id: cell
                required property int index
                readonly property real level: Math.min(1, Math.max(0, (pill.values[index] ?? 0) / 100))
                readonly property int length: Math.max(2, Math.round(level * pill.maxBarHeight))

                width: pill.vertical ? pill.maxBarHeight : pill.barWidth
                height: pill.vertical ? pill.barWidth : pill.maxBarHeight

                Rectangle {
                    x: Settings.atRight ? parent.width - width : 0
                    y: pill.vertical ? 0 : parent.height - height
                    width: pill.vertical ? cell.length : parent.width
                    height: pill.vertical ? parent.height : cell.length
                    radius: Settings.barRounded ? pill.barWidth / 2 : 0
                    color: Colors.text
                    opacity: 0.45 + 0.55 * cell.level
                }
            }
        }
    }
}
