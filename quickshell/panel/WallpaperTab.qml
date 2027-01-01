import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."

ColumnLayout {
    id: tab
    spacing: 12
    signal closeRequested()

    readonly property string home: Quickshell.env("HOME")
    readonly property string galleryScript: home + "/.config/quickshell/scripts/wallpaper-gallery.py"
    property var entries: []
    property string filter: "all"
    property bool favoritesOnly: false
    property string message: ""
    property bool busy: applyProcess.running
    readonly property var visibleEntries: entries.filter(entry =>
        (!favoritesOnly || entry.favorite) && (filter === "all" || entry.kind === filter))

    function refresh() { listProcess.running = true }
    function apply(path) {
        message = ""
        applyProcess.path = path
        applyProcess.running = true
    }

    Process {
        id: listProcess
        command: ["python3", tab.galleryScript, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { tab.entries = JSON.parse(text) }
                catch (e) { tab.message = "Не удалось прочитать список обоев" }
            }
        }
    }
    Process {
        id: toggleProcess
        property string path: ""
        command: ["python3", tab.galleryScript, "toggle", path]
        stdout: StdioCollector { onStreamFinished: { try { tab.entries = JSON.parse(text) } catch (e) {} } }
    }
    Process {
        id: applyProcess
        property string path: ""
        command: ["python3", tab.galleryScript, "apply", path]
        onExited: code => {
            if (code !== 0) tab.message = "Не удалось применить обои. Проверь mpvpaper и ffmpeg для MP4."
            else Quickshell.reload(false)
        }
    }

    Component.onCompleted: refresh()

    RowLayout {
        Layout.fillWidth: true
        Text {
            text: "Обои"
            color: Colors.text
            font.family: Settings.uiFontFamily
            font.pixelSize: 16
            font.bold: true
            Layout.fillWidth: true
        }
        Row {
            spacing: 6
            Repeater {
                model: [
                    { id: "all", glyph: "\uf00a", hint: "Все обои" },
                    { id: "image", glyph: "\uf03e", hint: "Только фото" },
                    { id: "video", glyph: "\uf03d", hint: "Только видео" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    width: 38; height: 36
                    radius: Settings.r(10)
                    color: tab.filter === modelData.id ? Settings.fillActive : Settings.fill
                    Text {
                        anchors.centerIn: parent
                        text: modelData.glyph
                        color: tab.filter === modelData.id ? Colors.primary : Colors.text
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 17
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: tab.filter = modelData.id
                        hoverEnabled: true
                        ToolTip.visible: containsMouse
                        ToolTip.text: modelData.hint
                    }
                }
            }
            Rectangle {
                width: 38; height: 36
                radius: Settings.r(10)
                color: tab.favoritesOnly ? Settings.fillActive : Settings.fill
                Text {
                    anchors.centerIn: parent
                    text: "\uf004"
                    color: tab.favoritesOnly ? Colors.primary : Colors.text
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: 17
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: tab.favoritesOnly = !tab.favoritesOnly
                    hoverEnabled: true
                    ToolTip.visible: containsMouse
                    ToolTip.text: "Только избранные"
                }
            }
        }
    }

    Text {
        Layout.fillWidth: true
        text: tab.visibleEntries.length === 0
            ? (tab.favoritesOnly ? "Нет избранных обоев" : "Добавь фото или MP4 в ~/Изображения/Обои") : ""
        visible: text !== ""
        color: Qt.alpha(Colors.text, 0.6)
        font.family: Settings.uiFontFamily
        font.pixelSize: 12
        wrapMode: Text.WordWrap
    }

    GridView {
        id: gallery
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        cellWidth: Math.max(120, width / 2)
        cellHeight: 156
        model: tab.visibleEntries
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ThinScrollBar {}

        delegate: Item {
            required property var modelData
            property string thumbnailPath: ""
            width: gallery.cellWidth
            height: gallery.cellHeight
            Process {
                id: thumbnailProcess
                command: ["python3", tab.galleryScript, "thumbnail", modelData.path]
                stdout: StdioCollector {
                    onStreamFinished: thumbnailPath = text.trim()
                }
            }
            Component.onCompleted: {
                if (modelData.kind === "video") thumbnailProcess.running = true
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: 5
                radius: Settings.r(14)
                color: Settings.fill
                clip: true
                Image {
                    anchors.fill: parent
                    visible: modelData.kind === "image" || thumbnailPath !== ""
                    source: modelData.kind === "image"
                        ? "file://" + encodeURIComponent(modelData.path).replace(/%2F/g, "/")
                        : thumbnailPath !== "" ? "file://" + encodeURIComponent(thumbnailPath).replace(/%2F/g, "/") : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    sourceSize.width: 360
                    sourceSize.height: 200
                }
                Text {
                    anchors.centerIn: parent
                    visible: modelData.kind === "video" && thumbnailPath === ""
                    text: "\uf03d"
                    color: Colors.primary
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: 42
                }
                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    height: 36
                    color: Qt.rgba(0, 0, 0, 0.58)
                    Text {
                        anchors.left: parent.left; anchors.right: heart.left
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 9
                        text: modelData.name
                        color: "white"
                        font.family: Settings.uiFontFamily
                        font.pixelSize: 11
                        elide: Text.ElideMiddle
                    }
                    Text {
                        id: heart
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.rightMargin: 9
                        text: modelData.favorite ? "\uf004" : "\uf08a"
                        color: modelData.favorite ? "#ff6688" : "white"
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 18
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -8
                            onClicked: {
                                toggleProcess.path = modelData.path
                                toggleProcess.running = true
                            }
                        }
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    color: "transparent"
                    border.width: 1
                    border.color: Colors.primary
                    radius: Settings.r(14)
                    MouseArea {
                        anchors.fill: parent
                        anchors.bottomMargin: 36
                        enabled: !tab.busy
                        onClicked: tab.apply(modelData.path)
                    }
                }
            }
        }
    }

    Text {
        Layout.fillWidth: true
        visible: tab.message !== ""
        text: tab.message
        color: Colors.error
        wrapMode: Text.WordWrap
        font.family: Settings.uiFontFamily
        font.pixelSize: 12
    }
}
