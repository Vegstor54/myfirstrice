import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."

ColumnLayout {
    id: rail

    required property var pages
    property string activeTab: "menu"
    property bool compact: false
    signal activated(string page)
    spacing: 12

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 44
        radius: Settings.r(16)
        color: rail.activeTab === "menu" ? Colors.primaryContainer
             : homeMouse.containsMouse ? Qt.alpha(Colors.text, 0.07) : "transparent"

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 12

            PanelIcon {
                name: "menu"
                Layout.preferredWidth: 20
                color: rail.activeTab === "menu" ? Colors.primary : Colors.text
            }
            Text {
                Layout.fillWidth: true
                visible: !rail.compact
                text: "Главная"
                color: Colors.text
                font.family: Settings.uiFontFamily
                font.pixelSize: 13
                font.weight: Font.Medium
            }
        }
        KeyboardMouseArea {
            id: homeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: rail.activated("menu")
            ToolTip.visible: rail.compact && containsMouse
            ToolTip.text: "Главная"
        }
        Behavior on color { ColorAnimation { duration: 140 } }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.leftMargin: 12
        Layout.rightMargin: 12
        Layout.preferredHeight: 1
        color: Qt.alpha(Colors.text, 0.08)
    }

    Flickable {
        id: scroll
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentWidth: width
        contentHeight: sections.implicitHeight
        acceptedButtons: Qt.NoButton
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        ScrollBar.vertical: ThinScrollBar {}

        function reveal(target) {
            const top = target.mapToItem(contentItem, 0, 0).y
            contentY = Math.max(0, Math.min(Math.max(0, contentHeight - height),
                top < contentY ? top : Math.max(contentY, top + target.height - height)))
        }

        ColumnLayout {
            id: sections
            width: scroll.width
            spacing: 5

            Repeater {
                model: rail.pages

                Rectangle {
                    id: section
                    required property var modelData
                    readonly property bool current: rail.activeTab === modelData.id
                        || rail.activeTab.startsWith(modelData.id + "/")

                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    radius: Settings.r(16)
                    color: current ? Qt.tint(Colors.surface, Qt.alpha(Colors.primary, 0.18))
                         : mouse.containsMouse ? Qt.alpha(Colors.text, 0.07) : "transparent"
                    Behavior on color { ColorAnimation { duration: 140 } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 12
                        spacing: 12

                        PanelIcon {
                            name: section.modelData.id
                            Layout.preferredWidth: 20
                            color: section.current ? Colors.primary : Qt.alpha(Colors.text, 0.7)
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: !rail.compact
                            text: section.modelData.navTitle ?? section.modelData.title
                            elide: Text.ElideRight
                            color: section.current ? Colors.primary : Colors.text
                            font.family: Settings.uiFontFamily
                            font.pixelSize: 13
                            font.weight: section.current ? Font.DemiBold : Font.Normal
                        }
                    }
                    KeyboardMouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: rail.activated(section.modelData.id)
                        onActiveFocusChanged: if (activeFocus) scroll.reveal(section)
                        ToolTip.visible: rail.compact && containsMouse
                        ToolTip.text: section.modelData.navTitle ?? section.modelData.title
                    }
                }
            }
        }
    }

    Text {
        Layout.fillWidth: true
        Layout.leftMargin: rail.compact ? 0 : 14
        Layout.bottomMargin: 8
        horizontalAlignment: rail.compact ? Text.AlignHCenter : Text.AlignLeft
        text: rail.compact ? "Esc" : "SUPER + S  ·  закрыть"
        color: Qt.alpha(Colors.text, 0.4)
        font.family: Settings.uiFontFamily
        font.pixelSize: 10
    }
}
