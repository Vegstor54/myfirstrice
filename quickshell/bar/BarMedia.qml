import QtQuick
import ".."
import "../media"

// Модуль бара «Трек»: название играющего трека (MPRIS: Spotify, браузеры, mpv с mpv-mpris, VLC...).
// Клик открывает окно с плеером (время, кнопки) и выбором источника (MediaMenu.qml), правая кнопка ставит на паузу
// или продолжает, средняя — следующий трек.
// Грузится через Loader и в qmldir не регистрируется: если в этой сборке Quickshell нет
// модуля Quickshell.Services.Mpris, ломается только он, а не весь бар.
Rectangle {
    id: pill

    // Меню выбора источника и монитор этого бара (задаёт BarItems)
    property var menu: null
    property string screenName: ""

    // Текущий плеер: его выбирает MediaState (так же, как в плеере меню часов)
    readonly property var player: MediaState.active
    readonly property string title: player !== null ? (player.trackTitle || "") : ""
    // В «авто» модуль виден, только когда есть плеер с названием трека. Источник выбран вручную — виден всегда,
    // иначе его нечем было бы сменить; если приложения нет, так и написано
    readonly property bool shown: Settings.mediaSource !== "" || (player !== null && title !== "")
    readonly property string label: title !== "" ? title
        : MediaState.sourceMissing ? "Источник не запущен" : "Ничего не играет"
    readonly property bool playing: player !== null && player.isPlaying

    readonly property int maxTextWidth: 220

    readonly property bool vertical: Settings.vertical
    height: vertical ? row.implicitWidth + 20 : Settings.barHeight - 8
    width: vertical ? Settings.barHeight - 4 : row.implicitWidth + 20
    radius: Settings.barRounded ? Math.min(width, height) / 2 : 0
    color: mouse.containsMouse ? Qt.alpha(Colors.text, 0.18) : Qt.alpha(Colors.text, 0.10)

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6
        // В боковом баре строка поворачивается: слева читается снизу вверх, справа сверху вниз
        rotation: !pill.vertical ? 0 : Settings.atLeft ? -90 : 90

        // Нота; на паузе тусклая
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: ""
            color: Colors.text
            opacity: pill.playing ? 1 : 0.45
            font.family: "Symbols Nerd Font"
            font.pixelSize: Math.round(Settings.barHeight * 0.45)
        }

        Text {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, pill.maxTextWidth)
            text: pill.label
            elide: Text.ElideRight
            color: Colors.text
            opacity: pill.playing ? 1 : 0.6
            font.family: Settings.uiFontFamily
            font.pixelSize: Math.round(Settings.barHeight * 0.45)
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: ev => {
            if (ev.button === Qt.LeftButton) {
                const span = Settings.barSpan(pill)
                pill.menu?.toggle(pill.screenName, span.center, span.start, span.length)
                return
            }
            if (pill.player === null) return
            if (ev.button === Qt.MiddleButton) {
                if (pill.player.canGoNext) pill.player.next()
            } else if (pill.player.canTogglePlaying) {
                pill.player.togglePlaying()
            }
        }
    }
}
