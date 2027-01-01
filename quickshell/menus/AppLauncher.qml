import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import ".."

Scope {
    id: root
    property bool shown: false
    property string monitor: ""
    property bool blocked: false
    signal opening()
    signal openBlocked()

    function close() { shown = false }

    function toggle() {
        if (shown) {
            close()
            return
        }
        if (blocked) {
            openBlocked()
            return
        }
        monitor = Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? ""
        opening()
        shown = true
    }

    IpcHandler {
        target: "launcher"
        readonly property bool shown: root.shown
        function toggle(): void { root.toggle() }
        function close(): void { root.close() }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            readonly property bool isTarget: root.monitor === modelData.name

            visible: isTarget && (root.shown || fade.running || card.active)
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "rice-menu"
            WlrLayershell.keyboardFocus: root.shown && isTarget ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            Rectangle {
                anchors.fill: parent
                color: "black"
                opacity: root.shown ? 0.3 : 0
                Behavior on opacity { NumberAnimation { id: fade; duration: 180; easing.type: Easing.OutCubic } }
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.close()
                }
            }

            MorphCard {
                id: card
                shown: root.shown && win.isTarget
                centered: true
                opaqueSurface: true
                openWidth: Math.max(0, Math.min(384, win.modelData.width - 40))
                openHeight: Math.max(0, Math.min(544, win.modelData.height - 40))
                Keys.onEscapePressed: root.close()

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        Text {
                            Layout.fillWidth: true
                            text: "Приложения"
                            color: Colors.text
                            font.family: Settings.uiFontFamily
                            font.pixelSize: 16
                            font.bold: true
                        }
                        Text {
                            text: "Super + Space · Esc"
                            color: Colors.text
                            opacity: 0.5
                            font.family: Settings.uiFontFamily
                            font.pixelSize: 11
                        }
                    }

                    AppsTab {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        active: root.shown && win.isTarget
                        onCloseRequested: root.close()
                    }
                }
            }
        }
    }
}
