import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import ".."

// Меню часов: растёт из бара по клику на часы.
// Слева вертикальный ползунок громкости, в середине плеер (обложка, трек, кнопки),
// справа крупное время с часовым поясом и календарь.
// Закрывается кликом вне меню или Esc.
Scope {
    id: root

    property bool shown: false
    // Имя монитора, на котором открыто меню, и центр часов вдоль бара: напротив них карточка
    property string monitor: ""
    property real anchorAt: 100000
    // Элемент бара, из которого растёт карточка (см. MorphCard.qml)
    property real sourceStart: 0
    property real sourceLength: 0

    // Размер карточки и прогресс раскрытия (читает и окно бара в стиле «рамка», см. MenuMotion.qml)
    readonly property real cardWidth: 700
    readonly property real cardHeight: 400
    MenuMotion { id: motion; shown: root.shown; targetHeight: root.cardHeight }
    readonly property real progress: motion.progress
    readonly property real shownHeight: motion.shownHeight

    // Название часового пояса (Asia/Vladivostok), читается один раз
    property string timezone: ""

    readonly property var weekdays: ["воскресенье", "понедельник", "вторник", "среда", "четверг", "пятница", "суббота"]
    readonly property var monthsGen: ["января", "февраля", "марта", "апреля", "мая", "июня",
                                      "июля", "августа", "сентября", "октября", "ноября", "декабря"]

    function toggle(monitorName, centerX, srcX, srcWidth) {
        if (shown && monitor === monitorName) {
            shown = false
            return
        }
        monitor = monitorName
        if (centerX !== undefined) anchorAt = centerX
        sourceStart = srcX ?? 0
        sourceLength = srcWidth ?? 0
        shown = true
    }

    // Для проверки и бинда: quickshell ipc call clock toggle (открывает на сфокусированном мониторе)
    IpcHandler {
        target: "clock"
        function toggle(): void {
            root.toggle(Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "")
        }
    }

    function two(n) { return String(n).padStart(2, "0") }

    // «UTC+10», «UTC+5:30»
    function utcLabel(d) {
        const m = -d.getTimezoneOffset()
        const a = Math.abs(m)
        return "UTC" + (m < 0 ? "-" : "+") + Math.floor(a / 60) + (a % 60 ? ":" + two(a % 60) : "")
    }

    Process {
        command: ["timedatectl", "show", "-p", "Timezone", "--value"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.timezone = text.trim()
        }
    }

    // Секунды нужны, только пока меню открыто
    SystemClock {
        id: clock
        precision: root.shown ? SystemClock.Seconds : SystemClock.Minutes
    }

    // Курсор ушёл на другой монитор (Hyprland сменил сфокусированный): закрываем меню.
    // Работает для любого числа мониторов и не зависит от того, дошёл ли клик до перехватчика
    Connections {
        target: Hyprland
        function onFocusedMonitorChanged() {
            if (root.shown && Hyprland.focusedMonitor && Hyprland.focusedMonitor.name !== root.monitor)
                root.shown = false
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            readonly property bool isTarget: root.monitor === modelData.name

            // Окно есть на каждом мониторе: клик вне меню на любом из них закрывает его
            visible: card.active
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: (root.shown && isTarget) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            Connections {
                target: root
                function onShownChanged() {
                    if (root.shown && win.isTarget) {
                        catcher.forceActiveFocus()
                        calendar.reset()
                    }
                }
            }

            // Прозрачный фон на весь экран, в том числе поверх бара: клик вне меню закрывает его
            Item {
                id: catcher
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: root.shown = false

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.shown = false
                }
            }

            MorphCard {
                id: card
                // Сама карточка рисуется только на целевом мониторе
                visible: win.isTarget
                shown: root.shown
                anchorAt: root.anchorAt
                sourceStart: root.sourceStart
                sourceLength: root.sourceLength
                blob: Settings.blob
                externalProgress: root.progress
                openWidth: root.cardWidth
                openHeight: Settings.blob ? root.shownHeight : root.cardHeight

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 16

                    // 1. Громкость
                    VolumeSlider {
                        Layout.fillHeight: true
                        Layout.preferredWidth: 48
                    }

                    // 2. Плеер (грузится через Loader: см. MediaPlayer.qml)
                    Item {
                        Layout.fillHeight: true
                        Layout.preferredWidth: 200

                        Loader {
                            id: player
                            anchors.fill: parent
                            active: win.isTarget && root.shown
                            source: "MediaPlayer.qml"
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: player.status === Loader.Error
                            text: "Плеер недоступен"
                            color: Colors.text
                            opacity: 0.6
                            font.family: Settings.uiFontFamily
                            font.pixelSize: 12
                        }
                    }

                    // 3. Время, часовой пояс и календарь
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 4

                        RowLayout {
                            spacing: 6
                            Text {
                                text: root.two(clock.date.getHours()) + ":" + root.two(clock.date.getMinutes())
                                color: Colors.text
                                font.family: Settings.uiFontFamily
                                font.pixelSize: 64
                                font.bold: true
                                Layout.alignment: Qt.AlignBaseline
                            }
                            Text {
                                text: ":" + root.two(clock.date.getSeconds())
                                color: Colors.text
                                opacity: 0.6
                                font.family: Settings.uiFontFamily
                                font.pixelSize: 24
                                Layout.alignment: Qt.AlignBaseline
                            }
                        }

                        Text {
                            text: root.weekdays[clock.date.getDay()] + ", " + clock.date.getDate() + " "
                                + root.monthsGen[clock.date.getMonth()]
                            color: Colors.text
                            font.family: Settings.uiFontFamily
                            font.pixelSize: 15
                        }

                        Text {
                            text: (root.timezone !== "" ? root.timezone.replace(/_/g, " ") + " · " : "")
                                + root.utcLabel(clock.date)
                            color: Colors.text
                            opacity: 0.6
                            font.family: Settings.uiFontFamily
                            font.pixelSize: 12
                        }

                        Item { Layout.preferredHeight: 8 }

                        CalendarView {
                            id: calendar
                            Layout.fillWidth: true
                            today: clock.date
                        }

                        Item { Layout.fillHeight: true }
                    }
                }
            }
        }
    }
}
