import QtQuick
import Quickshell.Hyprland
import ".."

// Карточка меню у бара (с той стороны, где середина экрана), которая «вырастает» из элемента бара: из его «таблетки» плавно
// меняются положение, размер, скругление и цвет. Закрывается обратным превращением.
// Содержимое сразу разложено в конечном размере (не пересчитывается на каждом кадре) и проявляется во второй половине.
Rectangle {
    id: card

    // Открыто ли меню
    property bool shown: false
    // Начало и длина элемента бара вдоль бара, из которого растёт карточка; длина 0 — элемент неизвестен
    // (меню открыли командой), тогда карточка растёт из маленькой «таблетки» напротив своего места
    property real sourceStart: 0
    property real sourceLength: 0
    // Центр вдоль бара, напротив которого стоит открытая карточка, и её конечный размер
    property real anchorAt: 100000
    property real openWidth: 400
    property real openHeight: 400

    default property alias content: holder.data

    // Карточка по центру экрана, без роста из бара: появляется плавным проявлением и лёгким увеличением.
    // Так открывается главная панель во всех стилях бара, кроме «рамки»
    property bool centered: false

    // Стиль бара «рамка»: форму рисует рамка в окне бара (BlobFrame), а карточка только держит содержимое в её видимой
    // части. Тогда «прогресс» один на всё меню (externalProgress: его крутит само меню), потому что по нему растёт и форма
    property bool blob: false
    property real externalProgress: 0

    // Полноэкранное окно на воркспейсе: бара (и рамки) не видно, расти из него нечему. Тогда меню открывается на своём
    // обычном месте без морфинга: просто проявляется и чуть увеличивается. Меню, что и так по центру, остаётся по центру
    property bool fullscreenActive: false
    function updateFullscreen() {
        const ws = Hyprland.focusedWorkspace
        fullscreenActive = !!(ws && ws.lastIpcObject && ws.lastIpcObject.hasfullscreen)
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "fullscreen") {
                card.fullscreenActive = event.data === "1"
            } else if (event.name === "workspace" || event.name === "workspacev2"
                    || event.name === "focusedmon" || event.name === "focusedmonv2") {
                Hyprland.refreshWorkspaces()
            }
        }
        function onFocusedWorkspaceChanged() { card.updateFullscreen() }
    }
    Connections {
        target: Hyprland.focusedWorkspace
        function onLastIpcObjectChanged() { card.updateFullscreen() }
    }
    onShownChanged: if (shown) Hyprland.refreshWorkspaces()

    readonly property bool useBlob: blob && !fullscreenActive
    // Проявление вместо роста: у «центрированных» и у любых меню в полноэкранном режиме
    readonly property bool fade: centered || fullscreenActive

    // 0 — «таблетка» в баре, 1 — открытое меню. Во время «отскока» бывает чуть больше 1
    property real progress: useBlob ? externalProgress : 0
    // Нужно ли ещё показывать окно: меню открыто или не доиграло закрытие
    readonly property bool active: shown || progress > 0

    function mix(a, b, t) { return a + (b - a) * t }
    function clamp01(v) { return Math.max(0, Math.min(1, v)) }

    readonly property bool vertical: Settings.vertical
    readonly property rect bar: Settings.barGeometry(parent.width, parent.height)

    // Конечное положение: напротив anchorAt, но не выходя за края экрана
    function along(size, room) {
        return Math.max(Settings.barSideMargin, Math.min(room - size - Settings.barSideMargin, anchorAt - size / 2))
    }
    readonly property real openX: Settings.atLeft ? bar.x + bar.width + 8
        : Settings.atRight ? bar.x - 8 - openWidth
        : along(openWidth, parent.width)
    readonly property real openY: vertical ? along(openHeight, parent.height)
        : Settings.atBottom ? bar.y - 8 - openHeight : bar.y + bar.height + 8
    // Начальная «таблетка» внутри бара
    readonly property real pillThickness: Settings.barThickness - 8
    readonly property real pillLength: sourceLength > 0 ? sourceLength : 96
    readonly property real pillStart: sourceLength > 0 ? sourceStart
        : vertical ? openY + (openHeight - pillLength) / 2 : openX + (openWidth - pillLength) / 2
    readonly property real pillWidth: vertical ? pillThickness : pillLength
    readonly property real pillHeight: vertical ? pillLength : pillThickness
    readonly property real pillX: vertical ? bar.x + 4 : pillStart
    readonly property real pillY: vertical ? pillStart : bar.y + 4

    // Видимая часть панели в стиле «рамка»: те же числа, что у формы в BlobFrame
    readonly property rect blobRect: BlobGeometry.visibleRect(Settings.barPosition, parent.width, parent.height,
        Settings.blobStrip, anchorAt, sourceStart + sourceLength / 2, sourceLength, openWidth, openHeight, progress,
        vertical ? Settings.blobInset("top") : Settings.blobInset("left"),
        vertical ? Settings.blobInset("bottom") : Settings.blobInset("right"), Settings.blobSnap)

    x: centered ? (parent.width - width) / 2 : fade ? openX : useBlob ? blobRect.x : mix(pillX, openX, progress)
    y: centered ? (parent.height - height) / 2 : fade ? openY : useBlob ? blobRect.y : mix(pillY, openY, progress)
    width: fade ? openWidth : useBlob ? blobRect.width : mix(pillWidth, openWidth, progress)
    height: fade ? openHeight : useBlob ? blobRect.height : mix(pillHeight, openHeight, progress)
    radius: fade ? Settings.r(24)
          : useBlob ? 0 : Math.max(0, mix(Settings.barRounded ? pillThickness / 2 : 0, Settings.r(24), clamp01(progress)))

    readonly property color pillColor: Colors[Settings.barColor] ?? Colors.primaryContainer
    readonly property real colorMix: clamp01(progress)
    color: fade ? Qt.rgba(Colors.surfaceContainer.r, Colors.surfaceContainer.g, Colors.surfaceContainer.b, 0.92)
         : useBlob ? "transparent"
         : Qt.rgba(mix(pillColor.r, Colors.surfaceContainer.r, colorMix),
                   mix(pillColor.g, Colors.surfaceContainer.g, colorMix),
                   mix(pillColor.b, Colors.surfaceContainer.b, colorMix),
                   mix(1, 0.95, colorMix))
    border.width: useBlob ? 0 : 1
    border.color: Qt.rgba(Colors.primary.r, Colors.primary.g, Colors.primary.b, 0.35)
    // Только в самом начале и конце: чтобы «таблетка» не появлялась и не пропадала рывком
    opacity: fade ? (shown ? 1 : 0) : useBlob ? 1 : clamp01(progress / 0.15)
    scale: fade ? (shown ? 1 : 0.95) : 1
    clip: true

    Behavior on opacity { enabled: card.fade; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    Behavior on scale   { enabled: card.fade; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    // Смена высоты уже открытого меню (другая вкладка) тоже плавная.
    // В стиле «рамка» её сглаживает само меню, чтобы форма и содержимое менялись вместе
    Behavior on openHeight {
        enabled: card.progress === 1 && !card.useBlob
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    states: State {
        name: "open"
        when: card.shown && !card.useBlob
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
        // Содержимое держится за ту сторону карточки, что у бара: карточка растёт от неё
        x: card.fade || !(Settings.atLeft || Settings.atRight) ? (card.width - width) / 2
           : Settings.atLeft ? 0 : card.width - width
        y: card.fade ? (card.height - height) / 2
           : Settings.atBottom ? card.height - height : card.vertical ? (card.height - height) / 2 : 0
        width: card.openWidth
        height: card.openHeight
        opacity: card.fade ? 1 : card.clamp01((card.progress - 0.45) / 0.5)
    }
}
