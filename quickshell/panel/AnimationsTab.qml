import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import ".."

// Пресеты анимации переключения рабочих столов. Сами пресеты — в hypr/conf/workspace_presets.lua,
// выбранный хранится в ~/.config/hypr/workspace-preset; записывает и применяет его set-workspace-preset.sh.
ColumnLayout {
    id: tab
    spacing: 6

    readonly property string config: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")
    // Пока файла нет, действует «Затухание» (так же считает и конфиг Hyprland)
    readonly property string current: presetFile.text().trim() || "fade"

    FileView {
        id: presetFile
        path: tab.config + "/hypr/workspace-preset"
        // До первого выбора файла нет, это не ошибка
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }

    Process {
        id: applier
        property string target: ""
        command: ["bash", tab.config + "/quickshell/scripts/set-workspace-preset.sh", target]
        // Если файл только что создан, наблюдатель его ещё не видит
        onExited: presetFile.reload()
    }

    function apply(id) {
        if (applier.running) return
        applier.target = id
        applier.running = true
    }

    Repeater {
        model: [
            { id: "fade",          title: "Затухание",           subtitle: "Один стол растворяется в другом" },
            { id: "slide",         title: "Сдвиг",               subtitle: "Столы листаются по горизонтали" },
            { id: "slidevert",     title: "Сдвиг по вертикали",  subtitle: "Столы листаются вверх и вниз" },
            { id: "slidefade",     title: "Мягкий сдвиг",        subtitle: "Короткий сдвиг вбок с затуханием" },
            { id: "slidefadevert", title: "Мягкий по вертикали", subtitle: "Короткий сдвиг вверх-вниз с затуханием" },
            { id: "bounce",        title: "Пружина",             subtitle: "Сдвиг с лёгким отскоком" },
            { id: "none",          title: "Без анимации",        subtitle: "Мгновенное переключение" }
        ]

        Rectangle {
            id: row
            required property var modelData
            readonly property bool selected: tab.current === modelData.id

            Layout.fillWidth: true
            Layout.preferredHeight: 48
            radius: Settings.r(16)
            color: selected ? Colors.primary
                 : mouse.containsMouse ? Settings.fillHover
                 : Settings.fill

            Column {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 16
                spacing: 1

                Text {
                    text: row.modelData.title
                    color: row.selected ? Colors.textOnPrimary : Colors.text
                    font.family: Settings.uiFontFamily
                    font.pixelSize: 13
                    font.bold: true
                }
                Text {
                    text: row.modelData.subtitle
                    color: row.selected ? Colors.textOnPrimary : Colors.text
                    opacity: 0.7
                    font.family: Settings.uiFontFamily
                    font.pixelSize: 11
                }
            }

            KeyboardMouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: tab.apply(row.modelData.id)
            }
        }
    }

    Item { Layout.fillHeight: true }
}
