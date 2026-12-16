import QtQuick

// Как раскрыто меню у бара в стиле «рамка»: прогресс 0..1 (по нему растёт и форма в окне бара, и содержимое в окне меню)
// и высота с плавной сменой. Меню кладёт сюда shown и targetHeight, а bar-окно читает progress и shownHeight через меню.
QtObject {
    id: motion

    property bool shown: false
    // Высота, к которой стремится карточка
    property real targetHeight: 0
    // Ширина, если она у меню меняется (страницы панели разной ширины); иначе не нужна
    property real targetWidth: 0

    // 0 — закрыто, 1 — открыто (в отскоке чуть больше)
    property real progress: 0
    // Высота со сглаживанием: смена вкладки или состава меню не дёргает форму
    property real shownHeight: targetHeight
    Behavior on shownHeight {
        enabled: motion.progress === 1
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    property real shownWidth: targetWidth
    Behavior on shownWidth {
        enabled: motion.progress === 1
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    readonly property NumberAnimation openAnim: NumberAnimation {
        target: motion
        property: "progress"
        to: 1
        duration: 320
        easing.type: Easing.OutBack
        easing.overshoot: 0.8
    }
    readonly property NumberAnimation closeAnim: NumberAnimation {
        target: motion
        property: "progress"
        to: 0
        duration: 220
        easing.type: Easing.InOutCubic
    }

    onShownChanged: {
        if (shown) {
            closeAnim.stop()
            openAnim.restart()
        } else {
            openAnim.stop()
            closeAnim.restart()
        }
    }
}
