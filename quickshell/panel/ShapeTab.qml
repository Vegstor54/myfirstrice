import QtQuick
import QtQuick.Layouts
import ".."

// Форма панели, меню, уведомлений, плиток, кнопок и ползунков.
// Форма и положение самого бара настраиваются на странице «Бар».
ColumnLayout {
    id: tab
    spacing: 16

    Text {
        text: "Интерфейс"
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
            selected: Settings.uiRounded
            onClicked: Settings.uiRounded = true
        }
        BarChip {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            label: "Прямой"
            selected: !Settings.uiRounded
            onClicked: Settings.uiRounded = false
        }
    }

    Text {
        Layout.fillWidth: true
        text: "Меняет форму панели, меню, уведомлений, плиток, кнопок и ползунков. Форма и положение бара находятся в разделе «Бар»."
        wrapMode: Text.WordWrap
        color: Colors.text
        opacity: 0.7
        font.family: Settings.uiFontFamily
        font.pixelSize: 13
    }

    Item { Layout.fillHeight: true }
}
