import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import ".."

// Режим редактирования бара, как «Редактировать панель» в Plasma.
// Открывается командой `quickshell ipc call baredit toggle` (для бинда) или кнопкой в Style → Бар.
// Окна закрываются непрозрачным экраном с обоями; поверх него остаётся сам бар (shell.qml поднимает
// его на слой выше), и в баре элементы можно таскать: между зонами, по порядку, а чтобы убрать
// элемент, его надо утащить вниз. Скрытые модули возвращаются кликом в панели внизу экрана.
// Выход: Esc или «Готово».
Scope {
    id: root

    readonly property string home: Quickshell.env("HOME")
    // Монитор, на котором показана панель с модулями (остальные получают только фон)
    property string anchorMonitor: ""

    // Все модули бара: тот же набор, что на странице «Модули бара»
    readonly property var catalog: [
        { id: "logo",          label: "Лого" },
        { id: "workspaces",    label: "Столы" },
        { id: "clock",         label: "Часы" },
        { id: "media",         label: "Трек" },
        { id: "cava",          label: "Cava" },
        { id: "tray",          label: "Трей" },
        { id: "network",       label: "Сеть" },
        { id: "bluetooth",     label: "Bluetooth" },
        { id: "sound",         label: "Звук" },
        { id: "notifications", label: "Уведомления" },
        { id: "ram",           label: "Память" },
        { id: "cpu",           label: "CPU" },
        { id: "layout",        label: "Раскладка" },
        { id: "power",         label: "Выход" }
    ]
    // Выключенные сейчас: их можно вернуть на бар
    readonly property var hidden: catalog.filter(m => m.id === "logo" ? !Settings.showLogo : !Settings.moduleOn(m.id))

    function setVisible(id, on) {
        if (id === "logo") Settings.showLogo = on
        else Settings.setModule(id, on)
    }

    function exit() { Settings.barEditing = false }

    Connections {
        target: Settings
        function onBarEditingChanged() {
            if (Settings.barEditing) root.anchorMonitor = Hyprland.focusedMonitor?.name ?? ""
        }
    }

    IpcHandler {
        target: "baredit"

        function toggle(): void { Settings.barEditing = !Settings.barEditing }
        function enter(): void { Settings.barEditing = true }
        function exit(): void { Settings.barEditing = false }
    }

    // Обои читаются из того же файла, что и на странице «Обои»
    FileView {
        id: wallFile
        path: root.home + "/.cache/current-wallpaper"
        watchChanges: true
        onFileChanged: reload()
    }
    readonly property string wallpaper: wallFile.text().trim()

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            readonly property bool isFocused: root.anchorMonitor === modelData.name

            visible: Settings.barEditing
            anchors { top: true; bottom: true; left: true; right: true }
            color: "black"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: (Settings.barEditing && isFocused) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            Connections {
                target: Settings
                function onBarEditingChanged() {
                    if (Settings.barEditing) Qt.callLater(() => { if (win.isFocused) keys.forceActiveFocus() })
                }
            }

            Item {
                id: keys
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: root.exit()

                Image {
                    anchors.fill: parent
                    source: root.wallpaper !== "" ? "file://" + root.wallpaper : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }

                // Затемнение: бар сверху остаётся хорошо виден
                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(0, 0, 0, 0.6)
                }

                // Клики по фону ничего не делают и не проходят к окнам под экраном
                MouseArea { anchors.fill: parent }

                Rectangle {
                    id: palette
                    visible: win.isFocused
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 56
                    width: Math.min(parent.width - 48, 640)
                    height: pcol.implicitHeight + 40
                    radius: Settings.r(24)
                    color: Qt.rgba(Colors.surfaceContainer.r, Colors.surfaceContainer.g, Colors.surfaceContainer.b, 0.95)
                    border.width: 1
                    border.color: Qt.rgba(Colors.primary.r, Colors.primary.g, Colors.primary.b, 0.35)

                    MouseArea { anchors.fill: parent }

                    ColumnLayout {
                        id: pcol
                        anchors.fill: parent
                        anchors.margins: 20
                        spacing: 12

                        Text {
                            text: "Редактирование бара"
                            color: Colors.text
                            font.family: Settings.uiFontFamily
                            font.pixelSize: 18
                            font.bold: true
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Перетаскивайте элементы в баре: между зонами и по порядку. Чтобы убрать элемент, утащите его вниз. Esc или «Готово» закрывает режим."
                            wrapMode: Text.WordWrap
                            color: Colors.text
                            opacity: 0.7
                            font.family: Settings.uiFontFamily
                            font.pixelSize: 13
                        }

                        Text {
                            text: "Убранные модули"
                            color: Colors.text
                            font.family: Settings.uiFontFamily
                            font.pixelSize: 14
                            font.bold: true
                        }

                        Text {
                            visible: root.hidden.length === 0
                            text: "Все модули уже на баре"
                            color: Colors.text
                            opacity: 0.6
                            font.family: Settings.uiFontFamily
                            font.pixelSize: 13
                        }

                        Flow {
                            Layout.fillWidth: true
                            visible: root.hidden.length > 0
                            spacing: 8

                            Repeater {
                                model: root.hidden

                                BarChip {
                                    required property var modelData
                                    width: 118
                                    height: 36
                                    label: "+  " + modelData.label
                                    onClicked: root.setVisible(modelData.id, true)
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 6
                            spacing: 10

                            BarChip {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 44
                                label: "Сбросить расположение"
                                onClicked: {
                                    Settings.barLeft = "logo,workspaces"
                                    Settings.barCenter = "clock"
                                    Settings.barRight = "network,bluetooth,sound,notifications"
                                }
                            }
                            BarChip {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 44
                                selected: true
                                label: "Готово"
                                onClicked: root.exit()
                            }
                        }
                    }
                }
            }
        }
    }
}
