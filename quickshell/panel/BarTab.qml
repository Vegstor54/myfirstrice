import QtQuick
import QtQuick.Layouts
import ".."

// Настройки бара: форма, положение, стиль (сплошной или острова) и размер. Кнопка с логотипом — в «Модули бара» (плитка «Лого»).
// Рабочие столы, часы, CPU и память настраиваются на страницах своих модулей (Модули бара, шестерёнка).
// Всё сохраняется в Settings (settings.json), бар меняется сразу.
Flickable {
    id: tab
    clip: true
    contentWidth: width
    contentHeight: col.implicitHeight
    boundsBehavior: Flickable.StopAtBounds

    // Панель закрывается перед режимом редактирования бара
    signal closeRequested()

    ColumnLayout {
        id: col
        width: tab.width
        spacing: 16

        Text {
            text: "Форма бара"
            color: Colors.text
            font.family: Settings.uiFontFamily
            font.pixelSize: 14
            font.bold: true
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            BarChip {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                label: "Скруглённый"
                selected: Settings.barRounded
                onClicked: Settings.barRounded = true
            }
            BarChip {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                label: "Прямой"
                selected: !Settings.barRounded
                onClicked: Settings.barRounded = false
            }
        }

        Text {
            text: "Положение бара"
            color: Colors.text
            font.family: Settings.uiFontFamily
            font.pixelSize: 14
            font.bold: true
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            BarChip {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                label: "Плавающий"
                selected: !Settings.barAttached
                onClicked: Settings.barAttached = false
            }
            BarChip {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                label: "К краям экрана"
                selected: Settings.barAttached
                onClicked: Settings.barAttached = true
            }
        }

        Text {
            Layout.fillWidth: true
            text: "«К краям экрана» работает в стиле «Сплошной»: бар занимает всю верхнюю кромку без отступов. У «Островов» общей подложки нет, поэтому они всегда плавают."
            wrapMode: Text.WordWrap
            color: Colors.text
            opacity: 0.7
            font.family: Settings.uiFontFamily
            font.pixelSize: 13
        }

        Text {
            text: "Стиль бара"
            color: Colors.text
            font.family: Settings.uiFontFamily
            font.pixelSize: 14
            font.bold: true
        }

        // «Сплошной» — одна общая подложка; «Острова» — отдельная «таблетка» на левую, центральную и правую часть
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: [
                    { id: "solid",   label: "Сплошной" },
                    { id: "islands", label: "Острова" }
                ]

                Rectangle {
                    id: styleChip
                    required property var modelData
                    readonly property bool selected: Settings.barStyle === modelData.id

                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    radius: Settings.r(999)
                    color: selected ? Colors.primary
                         : styleMouse.containsMouse ? Settings.fillHover
                         : Settings.fill
                    border.width: 0

                    Text {
                        anchors.centerIn: parent
                        text: styleChip.modelData.label
                        color: styleChip.selected ? Colors.textOnPrimary : Colors.text
                        font.family: Settings.uiFontFamily
                        font.pixelSize: 13
                    }
                    KeyboardMouseArea {
                        id: styleMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Settings.barStyle = styleChip.modelData.id
                    }
                }
            }
        }

        Text {
            text: "Размер бара"
            color: Colors.text
            font.family: Settings.uiFontFamily
            font.pixelSize: 14
            font.bold: true
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: [
                    { id: "small",  label: "Маленький" },
                    { id: "medium", label: "Средний" },
                    { id: "large",  label: "Большой" }
                ]

                Rectangle {
                    id: sizeChip
                    required property var modelData
                    readonly property bool selected: Settings.barSize === modelData.id

                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    radius: Settings.r(999)
                    color: selected ? Colors.primary
                         : sizeMouse.containsMouse ? Settings.fillHover
                         : Settings.fill
                    border.width: 0

                    Text {
                        anchors.centerIn: parent
                        text: sizeChip.modelData.label
                        color: sizeChip.selected ? Colors.textOnPrimary : Colors.text
                        font.family: Settings.uiFontFamily
                        font.pixelSize: 13
                    }
                    KeyboardMouseArea {
                        id: sizeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Settings.barSize = sizeChip.modelData.id
                    }
                }
            }
        }

        Text {
            text: "Расположение элементов"
            color: Colors.text
            font.family: Settings.uiFontFamily
            font.pixelSize: 14
            font.bold: true
        }

        Text {
            Layout.fillWidth: true
            text: "Элементы бара двигаются в режиме редактирования: влево, в центр или вправо, а убрать элемент можно, утащив его вниз."
            wrapMode: Text.WordWrap
            color: Colors.text
            opacity: 0.7
            font.family: Settings.uiFontFamily
            font.pixelSize: 13
        }

        BarChip {
            Layout.fillWidth: true
            Layout.preferredHeight: 40
            selected: true
            label: "Редактировать бар"
            onClicked: {
                Settings.barEditing = true
                tab.closeRequested()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            radius: Settings.r(999)
            color: resetMouse.containsMouse ? Settings.fillHover : Settings.fill
            border.width: 0

            Text {
                anchors.centerIn: parent
                text: "Сбросить расположение"
                color: Colors.text
                font.family: Settings.uiFontFamily
                font.pixelSize: 13
            }
            KeyboardMouseArea {
                id: resetMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    Settings.barLeft = "logo,workspaces"
                    Settings.barCenter = "clock"
                    Settings.barRight = "network,bluetooth,sound,notifications"
                }
            }
        }
    }
}
