import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import ".."

// Модуль бара «Трей»: значки приложений (StatusNotifierItem: nm-applet, Discord, Steam, Telegram...).
// Левая кнопка — действие приложения, средняя — второе действие, правая — его меню.
// Меню приложения рисуется здесь же, в цветах темы (а не нативным меню Qt): пункты, разделители,
// галочки и подменю (подменю открывается на месте, сверху строка «назад»).
// Грузится через Loader и в qmldir не регистрируется: если в этой сборке Quickshell нет
// модуля Quickshell.Services.SystemTray, ломается только он, а не весь бар.
Rectangle {
    id: pill

    readonly property int count: SystemTray.items.values.length
    readonly property int iconSize: Math.round(Settings.barHeight * 0.55)

    height: Settings.vertical ? row.implicitHeight + 12 : Settings.barHeight - 8
    width: Settings.vertical ? Settings.barHeight - 4 : row.implicitWidth + 12
    radius: Settings.barRounded ? Math.min(width, height) / 2 : 0
    color: Qt.alpha(Colors.text, 0.10)

    Grid {
        id: row
        anchors.centerIn: parent
        columns: Settings.vertical ? 1 : 100
        spacing: 6

        Repeater {
            model: SystemTray.items

            MouseArea {
                id: area
                required property var modelData

                width: pill.iconSize
                height: pill.iconSize
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

                // Экран этого бара и состояние меню: на несколько мониторов бар свой, меню одно (TrayState)
                readonly property string screenName: area.QsWindow.window?.screen?.name ?? ""
                // Центр значка вдоль бара в координатах экрана
                property real anchorAt: 0
                // Открытые подменю (самое глубокое последним); пусто — корневое меню приложения
                property var stack: []
                readonly property var current:
                    stack.length > 0 ? stack[stack.length - 1] : area.modelData.menu

                // Показывает меню у значка: запоминает его центр вдоль бара
                function openMenu() {
                    if (TrayState.openItem === area.modelData && TrayState.screenName === area.screenName) {
                        TrayState.openItem = null
                        return
                    }
                    area.stack = []
                    area.anchorAt = Settings.barSpan(area).center
                    TrayState.screenName = area.screenName
                    TrayState.openItem = area.modelData
                }

                onClicked: ev => {
                    if (ev.button === Qt.RightButton) {
                        if (modelData.hasMenu) openMenu()
                    } else if (ev.button === Qt.MiddleButton) {
                        modelData.secondaryActivate()
                    } else if (modelData.onlyMenu && modelData.hasMenu) {
                        openMenu()
                    } else {
                        modelData.activate()
                    }
                }

                IconImage {
                    anchors.fill: parent
                    source: area.modelData.icon
                    opacity: area.containsMouse ? 1 : 0.85
                }

                QsMenuOpener {
                    id: opener
                    menu: area.current
                }

                // Окна меню: на каждом экране прозрачный слой ниже бара, как у QuickMenu. Любой клик
                // вне карточки (по окнам, обоям, на любом мониторе) закрывает меню; бары остаются
                // кликабельными, поэтому клик по другому значку трея сразу переключает меню.
                // Карточка рисуется только на экране, где меню открыли.
                Variants {
                    model: Quickshell.screens

                PanelWindow {
                    id: popup
                    required property var modelData
                    readonly property bool origin: modelData.name === area.screenName

                    visible: TrayState.openItem === area.modelData && TrayState.screenName === area.screenName
                    screen: modelData
                    anchors { top: true; bottom: true; left: true; right: true }
                    // Бар остаётся свободным, с какой бы стороны он ни стоял
                    margins.top: Settings.barPosition === "top" ? Settings.barGap + Settings.barThickness : 0
                    margins.bottom: Settings.atBottom ? Settings.barGap + Settings.barThickness : 0
                    margins.left: Settings.atLeft ? Settings.barGap + Settings.barThickness : 0
                    margins.right: Settings.atRight ? Settings.barGap + Settings.barThickness : 0
                    color: "transparent"
                    exclusionMode: ExclusionMode.Ignore
                    WlrLayershell.layer: WlrLayer.Overlay
                    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        onPressed: TrayState.openItem = null
                    }

                    Rectangle {
                        id: card
                        visible: popup.origin
                        width: implicitWidth
                        height: implicitHeight
                        // Вплотную к бару, а вдоль него — напротив значка, не выходя за экран
                        x: Settings.atLeft ? 6 : Settings.atRight ? popup.width - width - 6
                           : Math.max(8, Math.min(popup.width - width - 8, area.anchorAt - width / 2))
                        y: Settings.vertical
                           ? Math.max(8, Math.min(popup.height - height - 8, area.anchorAt - height / 2))
                           : Settings.atBottom ? popup.height - height - 6 : 6
                        implicitWidth: Math.max(180, Math.min(340, col.implicitWidth + 12))
                        implicitHeight: col.implicitHeight + 12
                        radius: Settings.r(12)
                        color: Qt.rgba(Colors.surfaceContainer.r, Colors.surfaceContainer.g,
                                       Colors.surfaceContainer.b, 0.97)
                        border.width: 1
                        border.color: Qt.rgba(Colors.primary.r, Colors.primary.g, Colors.primary.b, 0.35)

                        // Клик по самой карточке (поля, разделители) меню не закрывает
                        MouseArea { anchors.fill: parent }

                        ColumnLayout {
                            id: col
                            x: 6
                            y: 6
                            width: card.width - 12
                            spacing: 2

                            // Назад из подменю
                            Rectangle {
                                visible: area.stack.length > 0
                                Layout.fillWidth: true
                                implicitHeight: 28
                                radius: Settings.r(8)
                                color: backMouse.containsMouse ? Settings.fillHover : "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 8
                                    Text {
                                        text: ""
                                        color: Colors.text
                                        font.family: "Symbols Nerd Font"
                                        font.pixelSize: 11
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: "Назад"
                                        color: Colors.text
                                        font.family: Settings.uiFontFamily
                                        font.pixelSize: 13
                                    }
                                }
                                MouseArea {
                                    id: backMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: area.stack = area.stack.slice(0, -1)
                                }
                            }

                            Repeater {
                                model: opener.children

                                Rectangle {
                                    id: entry
                                    required property var modelData
                                    readonly property bool sep: modelData.isSeparator

                                    Layout.fillWidth: true
                                    implicitWidth: sep ? 0 : entryRow.implicitWidth + 20
                                    implicitHeight: sep ? 9 : 28
                                    radius: Settings.r(8)
                                    color: !sep && modelData.enabled && entryMouse.containsMouse
                                           ? Settings.fillHover : "transparent"

                                    // Разделитель
                                    Rectangle {
                                        visible: entry.sep
                                        anchors.centerIn: parent
                                        width: parent.width - 16
                                        height: 1
                                        color: Colors.text
                                        opacity: 0.15
                                    }

                                    RowLayout {
                                        id: entryRow
                                        visible: !entry.sep
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 8
                                        opacity: entry.modelData.enabled ? 1 : 0.4

                                        // Галочка у переключаемых пунктов
                                        Text {
                                            visible: entry.modelData.buttonType !== QsMenuButtonType.None
                                            text: entry.modelData.checkState === Qt.Checked ? "" : ""
                                            color: Colors.primary
                                            font.family: "Symbols Nerd Font"
                                            font.pixelSize: 11
                                            Layout.preferredWidth: 12
                                        }

                                        IconImage {
                                            visible: entry.modelData.icon !== ""
                                            source: entry.modelData.icon
                                            implicitSize: 16
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: entry.modelData.text
                                            elide: Text.ElideRight
                                            color: Colors.text
                                            font.family: Settings.uiFontFamily
                                            font.pixelSize: 13
                                        }

                                        // Стрелка у пунктов с подменю
                                        Text {
                                            visible: entry.modelData.hasChildren
                                            text: ""
                                            color: Colors.text
                                            font.family: "Symbols Nerd Font"
                                            font.pixelSize: 11
                                        }
                                    }

                                    MouseArea {
                                        id: entryMouse
                                        anchors.fill: parent
                                        enabled: !entry.sep && entry.modelData.enabled
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (entry.modelData.hasChildren) {
                                                area.stack = area.stack.concat([entry.modelData])
                                            } else {
                                                entry.modelData.triggered()
                                                TrayState.openItem = null
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                }
            }
        }
    }
}
