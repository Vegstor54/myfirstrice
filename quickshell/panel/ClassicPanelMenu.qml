import QtQuick
import QtQuick.Layouts
import ".."

ColumnLayout {
    id: menu
    property var entries: []
    property int currentIndex: 0
    property string confirming: ""
    required property var scrollView
    signal activated(string page)
    signal selected(int index)
    spacing: 8

    Repeater {
        model: menu.entries

        Rectangle {
            id: item
            required property var modelData
            required property int index
            readonly property bool selected: menu.currentIndex === index
            readonly property bool asking: menu.confirming === modelData.id
            onSelectedChanged: if (selected) menu.scrollView.reveal(item)

            Layout.fillWidth: true
            Layout.preferredHeight: 56
            radius: Settings.r(16)
            color: selected || hover.activeFocus ? Settings.fillActive : Settings.fill
            border.width: 0

            ColumnLayout {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    text: item.modelData.title
                    color: Colors.text
                    font.family: Settings.uiFontFamily
                    font.pixelSize: 15
                    font.bold: true
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    text: item.asking ? "Нажми ещё раз для подтверждения" : item.modelData.subtitle
                    color: item.asking ? Colors.error : Colors.text
                    opacity: item.asking ? 1 : 0.6
                    font.family: Settings.uiFontFamily
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
            }

            KeyboardMouseArea {
                id: hover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onActiveFocusChanged: if (activeFocus) {
                    menu.selected(item.index)
                    menu.scrollView.reveal(item)
                }
                onPositionChanged: event => {
                    const p = hover.mapToItem(menu.scrollView, event.x, event.y)
                    const last = menu.scrollView.pointer
                    menu.scrollView.pointer = p
                    if (last && (Math.abs(p.x - last.x) > 1 || Math.abs(p.y - last.y) > 1))
                        menu.selected(item.index)
                }
                onClicked: menu.activated(item.modelData.id)
            }
        }
    }

    Item { Layout.fillHeight: true }
}
