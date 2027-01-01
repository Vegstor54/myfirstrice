import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import ".."

ColumnLayout {
    id: tab
    property bool active: false
    signal closeRequested()
    spacing: 14

    readonly property string script: Quickshell.env("HOME") + "/.config/quickshell/scripts/record-screen.py"
    property var report: ({})
    readonly property bool recording: ["starting", "recording", "stopping"].indexOf(report.state) >= 0

    function refresh() {
        if (active && !statusProc.running) statusProc.running = true
    }
    onActiveChanged: refresh()
    Component.onCompleted: refresh()

    Process {
        id: statusProc
        command: ["python3", tab.script, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { tab.report = JSON.parse(text) }
                catch (e) { tab.report = { state: "error", message: "Не удалось прочитать состояние записи" } }
            }
        }
        onExited: code => {
            if (code !== 0) tab.report = { state: "error", message: "Скрипт записи недоступен" }
        }
    }
    Timer {
        interval: 2000
        repeat: true
        running: tab.active
        onTriggered: tab.refresh()
    }

    Text {
        Layout.fillWidth: true
        text: "Super + Print — начать или остановить запись"
        color: Colors.text
        font.family: Settings.uiFontFamily
        font.pixelSize: 14
        font.bold: true
        wrapMode: Text.WordWrap
    }
    Text {
        Layout.fillWidth: true
        text: "Записывается монитор с фокусом, без звука. Формат: MP4 · H.264 · 30 кадров/с."
        color: Qt.alpha(Colors.text, 0.65)
        font.family: Settings.uiFontFamily
        font.pixelSize: 12
        wrapMode: Text.WordWrap
    }
    Text {
        text: "Кодирование"
        color: Colors.text
        font.family: Settings.uiFontFamily
        font.pixelSize: 14
        font.bold: true
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: [{ id: "auto", label: "Авто" }, { id: "cpu", label: "CPU" }, { id: "gpu", label: "GPU" }]
            RecordingButton {
                required property var modelData
                Layout.fillWidth: true
                label: modelData.label
                accent: Settings.recordingMode === modelData.id
                onClicked: Settings.recordingMode = modelData.id
            }
        }
    }
    Text {
        Layout.fillWidth: true
        text: Settings.recordingMode === "cpu" ? "CPU: программное кодирование libx264."
            : Settings.recordingMode === "gpu" ? "GPU: NVENC (NVIDIA) или VA-API (AMD / Intel). Если аппаратное кодирование недоступно, запись не начнётся — появится ошибка."
            : "Авто: проверка NVENC и VA-API, затем CPU, если подходящего аппаратного кодировщика нет."
        color: Qt.alpha(Colors.text, 0.65)
        font.family: Settings.uiFontFamily
        font.pixelSize: 12
        wrapMode: Text.WordWrap
    }
    Text {
        Layout.fillWidth: true
        text: "Режим применяется к следующей записи. Старые GPU поддерживаются в пределах возможностей оборудования и драйвера."
        color: Qt.alpha(Colors.text, 0.5)
        font.family: Settings.uiFontFamily
        font.pixelSize: 12
        wrapMode: Text.WordWrap
    }
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: details.implicitHeight + 28
        radius: Settings.r(16)
        color: Settings.fill
        ColumnLayout {
            id: details
            anchors.fill: parent
            anchors.margins: 14
            spacing: 6
            Text {
                Layout.fillWidth: true
                text: tab.report.message || "Запись не запущена"
                color: tab.report.state === "error" ? Colors.error : Colors.text
                font.family: Settings.uiFontFamily
                font.pixelSize: 13
                font.bold: true
                wrapMode: Text.WrapAnywhere
                textFormat: Text.PlainText
            }
            Text {
                Layout.fillWidth: true
                visible: !!tab.report.backend
                text: (tab.recording ? "Кодировщик: " : "Последний кодировщик: ") + (tab.report.backend || "")
                color: Colors.text
                font.family: Settings.uiFontFamily
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }
            Text {
                Layout.fillWidth: true
                text: "Папка: " + (tab.report.directory || "Определяется через XDG Videos")
                color: Qt.alpha(Colors.text, 0.65)
                font.family: Settings.uiFontFamily
                font.pixelSize: 12
                wrapMode: Text.WrapAnywhere
                textFormat: Text.PlainText
            }
            Text {
                Layout.fillWidth: true
                visible: !!tab.report.file
                text: "Файл: " + (tab.report.file || "")
                color: Qt.alpha(Colors.text, 0.65)
                font.family: Settings.uiFontFamily
                font.pixelSize: 12
                wrapMode: Text.WrapAnywhere
                textFormat: Text.PlainText
            }
        }
    }
    RecordingButton {
        Layout.fillWidth: true
        label: tab.recording ? "Остановить и сохранить" : "Начать запись"
        accent: true
        enabled: tab.report.state !== "stopping"
        onClicked: {
            if (tab.recording) {
                Quickshell.execDetached(["python3", tab.script, "stop"])
            } else {
                // The controller survives the page being unloaded when the menu closes.
                Quickshell.execDetached(["python3", tab.script, "start"])
                tab.closeRequested()
            }
        }
    }
    Text {
        Layout.fillWidth: true
        text: "При запуске придёт уведомление с CPU/GPU и кодировщиком. После остановки — уведомление с полным путём к сохранённому файлу."
        color: Qt.alpha(Colors.text, 0.5)
        font.family: Settings.uiFontFamily
        font.pixelSize: 12
        wrapMode: Text.WordWrap
    }
    Item { Layout.fillHeight: true }

    component RecordingButton: Rectangle {
        property string label: ""
        property bool accent: false
        signal clicked()
        implicitHeight: 38
        radius: Settings.r(999)
        color: enabled && accent ? Colors.primary : (enabled && mouse.containsMouse ? Settings.fillHover : Settings.fill)
        Text {
            anchors.centerIn: parent
            text: parent.label
            color: parent.enabled && parent.accent ? Colors.textOnPrimary : Colors.text
            opacity: parent.enabled ? 1 : 0.6
            font.family: Settings.uiFontFamily
            font.pixelSize: 12
            font.bold: true
        }
        KeyboardMouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: parent.enabled
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.clicked()
        }
    }
}
