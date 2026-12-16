import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import ".."
import "../media"

// Окно модуля «Трек»: сверху плеер (обложка, название, время и перемотка, кнопки), ниже выбор источника
// для бара и плеера в меню часов: «Авто» или конкретное приложение (Spotify, браузер, mpv...).
// Растёт из бара по клику на трек, закрывается кликом вне меню или Esc.
// Грузится через LazyLoader (shell.qml): без модуля Mpris ломается только оно.
Scope {
    id: root

    property bool shown: false
    property string monitor: ""
    property real anchorAt: 100000
    // Элемент бара, из которого растёт карточка (см. MorphCard.qml)
    property real sourceStart: 0
    property real sourceLength: 0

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

    // Для проверки и бинда: quickshell ipc call media toggle (открывает на сфокусированном мониторе)
    IpcHandler {
        target: "media"
        function toggle(): void {
            root.toggle(Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "")
        }
    }

    // Плеер сверху, потом заголовок и строки источников: «Авто» и по строке на каждый плеер (больше четырёх прокручиваются)
    readonly property int playerHeight: 240
    readonly property int rowHeight: 56
    readonly property int visibleRows: Math.min(4, MediaState.list.length + 1)
    readonly property real cardWidth: 380
    readonly property real cardHeight: 32 + playerHeight + 10 + 22 + 10 + visibleRows * rowHeight + (visibleRows - 1) * 6

    // Прогресс раскрытия и высота со сглаживанием: их читает и окно бара в стиле «рамка» (см. MenuMotion.qml)
    MenuMotion { id: motion; shown: root.shown; targetHeight: root.cardHeight }
    readonly property real progress: motion.progress
    readonly property real shownHeight: motion.shownHeight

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

            visible: card.active
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: (root.shown && isTarget) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            Connections {
                target: root
                function onShownChanged() {
                    if (root.shown && win.isTarget) catcher.forceActiveFocus()
                }
            }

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
                visible: win.isTarget
                shown: root.shown
                anchorAt: root.anchorAt
                sourceStart: root.sourceStart
                sourceLength: root.sourceLength
                blob: Settings.blob
                externalProgress: root.progress
                openWidth: root.cardWidth
                openHeight: Settings.blob ? root.shownHeight : root.cardHeight

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 10

                    // Плеер: тот же, что в меню часов (MediaPlayer.qml), только с маленькой обложкой
                    Loader {
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.playerHeight
                        active: win.isTarget && root.shown
                        source: "MediaPlayer.qml"
                        onLoaded: item.coverSize = 96
                    }

                    Text {
                        text: "Источник"
                        color: Colors.text
                        font.family: Settings.uiFontFamily
                        font.pixelSize: 15
                        font.bold: true
                    }

                    ListView {
                        id: rows
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 6
                        boundsBehavior: Flickable.StopAtBounds
                        // Первая строка — «Авто» (null), дальше плееры
                        model: [null].concat(MediaState.list)

                        delegate: Rectangle {
                            id: row
                            required property var modelData
                            readonly property bool isAuto: modelData === null
                            readonly property string key: isAuto ? "" : MediaState.keyOf(modelData)
                            readonly property bool selected: Settings.mediaSource === key
                            readonly property string iconSource: isAuto || !modelData.desktopEntry
                                ? "" : Quickshell.iconPath(modelData.desktopEntry, true)

                            width: ListView.view.width
                            height: root.rowHeight
                            radius: Settings.r(12)
                            color: selected ? Colors.primary
                                 : rowMouse.containsMouse ? Settings.fillHover
                                 : Settings.fill

                            Image {
                                id: appIcon
                                x: 12
                                anchors.verticalCenter: parent.verticalCenter
                                width: 28
                                height: 28
                                sourceSize: Qt.size(28, 28)
                                source: row.iconSource
                                visible: status === Image.Ready
                            }

                            ColumnLayout {
                                anchors.left: parent.left
                                anchors.leftMargin: appIcon.visible ? 52 : 14
                                anchors.right: toggleButton.left
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                Text {
                                    Layout.fillWidth: true
                                    text: row.isAuto ? "Авто" : row.modelData.identity
                                    elide: Text.ElideRight
                                    color: row.selected ? Colors.textOnPrimary : Colors.text
                                    font.family: Settings.uiFontFamily
                                    font.pixelSize: 14
                                    font.bold: true
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: row.isAuto
                                        ? "Играющий; из нескольких тот, что включили последним"
                                        : (row.modelData.trackTitle
                                            ? row.modelData.trackTitle + (row.modelData.trackArtist ? " · " + row.modelData.trackArtist : "")
                                            : "Ничего не воспроизводится")
                                    elide: Text.ElideRight
                                    color: row.selected ? Colors.textOnPrimary : Colors.text
                                    opacity: 0.7
                                    font.family: Settings.uiFontFamily
                                    font.pixelSize: 12
                                }
                            }

                            // Пауза или воспроизведение именно этого плеера, не меняя выбор
                            Rectangle {
                                id: toggleButton
                                visible: !row.isAuto
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                width: 32
                                height: 32
                                radius: Settings.r(999)
                                color: toggleMouse.containsMouse ? Qt.alpha(Colors.text, 0.2) : Qt.alpha(Colors.text, 0.1)
                                opacity: !row.isAuto && row.modelData.canTogglePlaying ? 1 : 0.35

                                Text {
                                    anchors.centerIn: parent
                                    text: !row.isAuto && row.modelData.isPlaying ? "❚❚" : "▶"
                                    color: row.selected ? Colors.textOnPrimary : Colors.text
                                    font.pixelSize: 12
                                }
                                MouseArea {
                                    id: toggleMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (!row.isAuto && row.modelData.canTogglePlaying) row.modelData.togglePlaying()
                                }
                            }

                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                z: -1
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Settings.mediaSource = row.key
                            }
                        }
                    }
                }
            }
        }
    }
}
