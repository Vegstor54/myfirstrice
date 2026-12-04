import QtQuick
import ".."

// Карточка меню у бара (под верхним, над нижним), которая «вырастает» из элемента бара: из его «таблетки» плавно
// меняются положение, размер, скругление и цвет. Закрывается обратным превращением.
// Содержимое сразу разложено в конечном размере (не пересчитывается на каждом кадре) и проявляется во второй половине.
Rectangle {
    id: card

    // Открыто ли меню
    property bool shown: false
    // Левый край и ширина элемента бара, из которого растёт карточка; ширина 0 — элемент неизвестен
    // (меню открыли командой), тогда карточка растёт из маленькой «таблетки» над своим местом
    property real sourceX: 0
    property real sourceWidth: 0
    // Центр, под которым стоит открытая карточка, и её конечный размер
    property real anchorX: 100000
    property real openWidth: 400
    property real openHeight: 400

    default property alias content: holder.data

    // 0 — «таблетка» в баре, 1 — открытое меню. Во время «отскока» бывает чуть больше 1
    property real progress: 0
    // Нужно ли ещё показывать окно: меню открыто или не доиграло закрытие
    readonly property bool active: shown || progress > 0

    function mix(a, b, t) { return a + (b - a) * t }
    function clamp01(v) { return Math.max(0, Math.min(1, v)) }

    // Конечное положение: под anchorX, но не выходя за края экрана
    readonly property real openX: Math.max(Settings.barSideMargin,
        Math.min(parent.width - openWidth - Settings.barSideMargin, anchorX - openWidth / 2))
    readonly property real openY: Settings.atBottom
        ? Settings.barY(parent.height) - 8 - openHeight
        : Settings.barGap + Settings.barHeight + 8
    // Начальная «таблетка» внутри бара
    readonly property real pillHeight: Settings.barHeight - 8
    readonly property real pillWidth: sourceWidth > 0 ? sourceWidth : 96
    readonly property real pillX: sourceWidth > 0 ? sourceX : openX + (openWidth - pillWidth) / 2
    readonly property real pillY: Settings.barY(parent.height) + 4

    x: mix(pillX, openX, progress)
    y: mix(pillY, openY, progress)
    width: mix(pillWidth, openWidth, progress)
    height: mix(pillHeight, openHeight, progress)
    radius: Math.max(0, mix(Settings.barRounded ? pillHeight / 2 : 0, Settings.r(24), clamp01(progress)))

    readonly property color pillColor: Colors[Settings.barColor] ?? Colors.primaryContainer
    readonly property real colorMix: clamp01(progress)
    color: Qt.rgba(mix(pillColor.r, Colors.surfaceContainer.r, colorMix),
                   mix(pillColor.g, Colors.surfaceContainer.g, colorMix),
                   mix(pillColor.b, Colors.surfaceContainer.b, colorMix),
                   mix(1, 0.95, colorMix))
    border.width: 1
    border.color: Qt.rgba(Colors.primary.r, Colors.primary.g, Colors.primary.b, 0.35)
    // Только в самом начале и конце: чтобы «таблетка» не появлялась и не пропадала рывком
    opacity: clamp01(progress / 0.15)
    clip: true

    // Смена высоты уже открытого меню (другая вкладка) тоже плавная
    Behavior on openHeight {
        enabled: card.progress === 1
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    states: State {
        name: "open"
        when: card.shown
        PropertyChanges { card.progress: 1 }
    }
    transitions: [
        Transition {
            to: "open"
            NumberAnimation { property: "progress"; duration: 320; easing.type: Easing.OutBack; easing.overshoot: 0.8 }
        },
        Transition {
            from: "open"
            NumberAnimation { property: "progress"; duration: 220; easing.type: Easing.InOutCubic }
        }
    ]

    // Клики по карточке не должны закрывать меню
    MouseArea { anchors.fill: parent }

    Item {
        id: holder
        anchors.horizontalCenter: parent.horizontalCenter
        // У нижнего бара содержимое держится за нижний край карточки: она растёт вверх
        y: Settings.atBottom ? card.height - height : 0
        width: card.openWidth
        height: card.openHeight
        opacity: card.clamp01((card.progress - 0.45) / 0.5)
    }
}
