import QtQuick
import ".."

// Обёртка элемента бара: его можно схватить мышью и перетащить (логика в BarItems.qml).
// Обычный клик доходит до содержимого; перетаскивание начинается, когда мышь сдвинули
// на несколько пикселей, и тогда DragHandler забирает жест у кнопок внутри.
Item {
    id: slot

    required property string key
    required property var host

    default property alias content: holder.data

    readonly property bool dragging: host.dragKey === key

    width: holder.childrenRect.width
    height: host.height
    z: dragging ? 10 : 0
    opacity: dragging ? (host.dragOut ? 0.3 : 0.85) : 1
    // При переполнении BarItems уменьшает масштаб слотов. Масштабируем от
    // левого края, иначе визуальная ширина смещалась бы относительно расчётной
    // позиции и остров снова мог бы частично перекрыть соседний.
    transformOrigin: Item.TopLeft

    // Над этим элементом завис другой значок: он «раскрывается» и готов принять его в группу
    scale: host.layoutScale * (host.mergeTarget === key ? 1.15 : dragging && host.mergeTarget !== "" ? 0.85 : 1)
    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

    // Остальные элементы плавно сдвигаются; сам перетаскиваемый идёт строго за мышью
    x: dragging ? host.dragX : host.layoutX(key)
    Behavior on x {
        enabled: !slot.dragging
        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
    }

    y: dragging ? host.dragY : 0
    Behavior on y {
        enabled: !slot.dragging
        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
    }

    Item {
        id: holder
        width: childrenRect.width
        height: slot.height
    }

    // Режим редактирования: рамка вокруг элемента, а клики до содержимого не доходят
    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        z: 19
        visible: slot.host.editing
        color: "transparent"
        radius: 6
        border.width: 1.5
        border.color: Colors.primary
        opacity: 0.8
    }
    MouseArea {
        anchors.fill: parent
        z: 20
        enabled: slot.host.editing
        cursorShape: slot.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        // Клик без перетаскивания открывает настройки (перетаскивание забирает жест раньше)
        onClicked: slot.host.openSettings(slot.key)
    }

    // Правый клик разъединяет группу значков
    TapHandler {
        enabled: slot.host.editing
        acceptedButtons: Qt.RightButton
        onTapped: slot.host.ungroup(slot.key)
    }

    DragHandler {
        enabled: slot.host.editing
        acceptedButtons: Qt.LeftButton
        target: null
        xAxis.enabled: true
        yAxis.enabled: true
        onActiveChanged: {
            if (active) slot.host.beginDrag(slot, centroid.pressPosition.x, centroid.pressPosition.y)
            else slot.host.endDrag()
        }
        onTranslationChanged: {
            if (active) slot.host.dragMoved(translation.x, translation.y)
        }
    }
}
