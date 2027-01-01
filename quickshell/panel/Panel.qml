import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."

Scope {
    id: root
    property bool shown: false
    signal launcherRequested()
    // "menu" — главный экран с пунктами, иначе id страницы из pages
    property string activeTab: "menu"
    property string anchorMonitor: ""
    property int menuIndex: 0

    // Панель растёт из бара под кнопкой, которую нажали (как остальные меню у бара): где вдоль бара её центр
    // и из какого элемента она растёт (sourceLength 0: из «таблетки» напротив своего места, если открыли клавишами)
    property real anchorAt: 0
    property real sourceStart: 0
    property real sourceLength: 0
    // Для рамки в окне бара (shell.qml): монитор, размеры и прогресс раскрытия, как у других меню
    readonly property string monitor: anchorMonitor
    readonly property bool classic: Settings.panelStyle === "classic"
    readonly property var panelScreen: Quickshell.screens.find(s => s.name === anchorMonitor) ?? Quickshell.screens[0]
    readonly property real availableWidth: Math.max(0, (panelScreen?.width ?? 1280)
        - (Settings.blob && Settings.vertical ? Settings.blobStrip : 0) - 40)
    readonly property real availableHeight: Math.max(0, (panelScreen?.height ?? 800)
        - (Settings.blob && !Settings.vertical ? Settings.blobStrip : 0) - 40)
    readonly property real cardHeight: Math.min(classic ? (activeTab === "displays" ? 680 : 544)
        : (activeTab === "displays" ? 740 : 640), availableHeight)
    readonly property real cardWidth: motion.shownWidth
    MenuMotion {
        id: motion
        shown: root.shown
        targetHeight: root.cardHeight
        targetWidth: Math.min(root.classic ? (root.activeTab === "displays" ? 560 : 384)
            : (root.activeTab === "displays" ? 1040 : 960), root.availableWidth)
    }
    readonly property real progress: motion.progress
    readonly property real shownHeight: motion.shownHeight

    // Пока true, панель нельзя закрыть и нельзя уйти со страницы: страница «Дисплеи» ждёт ответа
    // «Оставить / Откатить» на применённую раскладку. Любая попытка закрыть даёт closeBlocked().
    property bool closeLocked: false
    signal closeBlocked()

    // Единственный путь закрытия панели (Esc, клик по фону, ✕, повторный SUPER+S)
    function close() {
        if (closeLocked) {
            closeBlocked()
            return
        }
        shown = false
    }

    // Пункты главного меню
    readonly property var pages: [
        { id: "apps",     title: "Apps",     navTitle: "Приложения", subtitle: "Открыть лаунчер приложений", launcher: true },
        { id: "hyprland", title: "Hyprland", navTitle: "Hyprland", subtitle: "Конфигурация оконного менеджера" },
        { id: "control",  title: "Control Center", navTitle: "Управление", subtitle: "Сеть, Bluetooth, звук, уведомления" },
        { id: "defaults", title: "Defaults", navTitle: "По умолчанию", subtitle: "Приложения по умолчанию" },
        { id: "style",    title: "Style",    navTitle: "Оформление", subtitle: "Цвета, шрифт, бар и обои" },
        { id: "displays", title: "Displays", navTitle: "Дисплеи", subtitle: "Мониторы: расположение и режим" },
        { id: "tools",    title: "Инструменты", navTitle: "Инструменты", subtitle: "Запись экрана и утилиты" },
        { id: "updates",  title: "Автообновление", navTitle: "Обновления", subtitle: "Райс и пакеты системы" },
        { id: "system",   title: "System",   navTitle: "Питание", subtitle: "Сон, гибернация, перезагрузка, выключение" }
    ]

    // Пункт с полем action не открывает страницу, а запускает scripts/power.sh <action>.
    // confirm: true — нужно нажать второй раз.
    property string confirming: ""
    onMenuIndexChanged: confirming = ""
    onActiveTabChanged: confirming = ""

    Process {
        id: powerProc
        property string action: ""
        command: [Quickshell.env("HOME") + "/.config/quickshell/scripts/power.sh", action]
    }

    // Вложенные меню: id страницы-меню -> её пункты.
    // id подпункта = "<id родителя>/<имя>", по нему находится родитель при возврате.
    // Новый подпункт: запись здесь + Component и ветка в Loader ниже.
    readonly property var subpages: ({
        // Control Center: те же вкладки, что открывают значки в баре, но доступные и при выключенных модулях
        "control": [
            { id: "control/network",       title: "Интернет",    subtitle: "Статус сети и настройки" },
            { id: "control/bluetooth",     title: "Bluetooth",   subtitle: "Устройства и сопряжение" },
            { id: "control/sound",         title: "Звук",        subtitle: "Громкость, устройства, микрофон" },
            { id: "control/notifications", title: "Уведомления", subtitle: "История и «не беспокоить»" }
        ].filter(i => i.id !== "control/bluetooth" || SysState.hasBluetooth),
        "style": [
            { id: "style/colors", title: "Цветовая схема", subtitle: "Тема и палитра" },
            { id: "style/opacity", title: "Прозрачность",  subtitle: "Терминал, окна и размытие" },
            { id: "style/rules",  title: "Исключения",     subtitle: "Приложения без прозрачности и размытия" },
            { id: "style/font",   title: "Шрифт",          subtitle: "Шрифт интерфейса и терминала" },
            { id: "style/bar",    title: "Бар",            subtitle: "Редактирование и все настройки бара" },
            { id: "style/shape",  title: "Форма",          subtitle: "Скругление панели, меню и уведомлений" },
            { id: "style/animations", title: "Анимации столов", subtitle: "Переключение рабочих столов" },
            { id: "style/wallpaper", title: "Обои",         subtitle: "Картинка рабочего стола и палитра" }
        ],
        "tools": [
            { id: "tools/recording", title: "Запись экрана", subtitle: "CPU, GPU, папка записей и управление" }
        ],
        "system": [
            { id: "system/suspend",   title: "Сон",         subtitle: "Спящий режим",                    action: "suspend" },
            { id: "system/hibernate", title: "Гибернация",  subtitle: "Сохранить сессию на диск и выключить", action: "hibernate" },
            { id: "system/reboot",    title: "Перезагрузка", subtitle: "Перезагрузить компьютер",        action: "reboot", confirm: true },
            { id: "system/poweroff",  title: "Выключить",   subtitle: "Выключить компьютер",             action: "poweroff", confirm: true }
        ]
    })

    function itemById(id) {
        const all = pages.concat(...Object.values(subpages))
        for (let i = 0; i < all.length; i++)
            if (all[i].id === id) return all[i]
        return null
    }

    function isMenu(id) { return id === "menu" || subpages[id] !== undefined }

    // Пункты меню с данным id: главное меню или вложенное
    function itemsOf(menuId) { return menuId === "menu" ? pages : (subpages[menuId] ?? []) }

    function parentOf(id) {
        const slash = id.lastIndexOf("/")
        return slash >= 0 ? id.substring(0, slash) : "menu"
    }

    function titleOf(id) {
        if (id === "menu") return "Главная"
        const item = itemById(id)
        return item ? (root.classic ? item.title : (item.navTitle ?? item.title)) : ""
    }

    function openPage(id) {
        if (root.closeLocked) {
            root.closeBlocked()
            return
        }
        // Все настройки бара живут в режиме редактирования (bar/BarEditMode.qml)
        if (id === "style/bar") {
            root.shown = false
            Settings.barEditing = true
            return
        }
        const item = itemById(id)
        if (item && item.launcher) {
            root.launcherRequested()
            return
        }
        if (item && item.action) {
            if (item.confirm && root.confirming !== id) {
                root.confirming = id
                return
            }
            root.shown = false
            powerProc.action = item.action
            powerProc.running = true
            return
        }
        root.activeTab = id
        if (isMenu(id)) root.menuIndex = 0
    }

    // Назад на уровень выше; курсор остаётся на пункте, откуда пришли
    function back() {
        if (root.closeLocked) {
            root.closeBlocked()
            return
        }
        const parent = parentOf(root.activeTab)
        const items = itemsOf(parent)
        for (let i = 0; i < items.length; i++)
            if (items[i].id === root.activeTab) root.menuIndex = i
        root.activeTab = parent
    }

    // Открывает страницу page под элементом бара или закрывает, если она уже открыта. page "menu" — главное меню:
    // его кнопка закрывает панель с любой страницы. center, start, length — где элемент вдоль бара (Settings.barSpan);
    // из клавиш их нет (undefined), тогда карточка стоит у края (anchorAt) или по центру
    function toggleAt(page, monitorName, anchor, start, length) {
        if (root.shown && root.closeLocked) {
            root.closeBlocked()
            return
        }
        if (root.shown && (page === "menu" || root.activeTab === page)) {
            root.shown = false
            return
        }
        root.anchorMonitor = monitorName
        root.anchorAt = anchor
        root.sourceStart = start ?? 0
        root.sourceLength = length ?? 0
        root.activeTab = page
        root.menuIndex = 0
        root.shown = true
    }

    IpcHandler {
        target: "panel"

        // SUPER+S: главное меню панели (у логотипа слева)
        function toggle(): void {
            const m = Hyprland.focusedMonitor?.name ?? ""
            root.toggleAt("menu", m, 0)
        }

        // Кнопка выхода в баре: сразу страница System (или закрыть, если она уже открыта); у правого края
        function system(): void {
            const m = Hyprland.focusedMonitor?.name ?? ""
            root.toggleAt("system", m, 100000)
        }

        // Совместимость со старым биндом: лаунчер теперь открывается отдельно от панели
        function launcher(): void { root.launcherRequested() }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            readonly property bool isFocused: root.anchorMonitor === modelData.name

            visible: root.shown || fade.running || card.active
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "rice-menu"
            WlrLayershell.keyboardFocus: (root.shown && isFocused) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            // Клавиатурный фокус получает затемнённый фон; карточка ловит Esc и Backspace от дочерних кнопок.
            Connections {
                target: root
                function onShownChanged() {
                    if (root.shown && win.isFocused) dim.forceActiveFocus()
                }
                function onActiveTabChanged() {
                    if (root.shown && win.isFocused) dim.forceActiveFocus()
                }
            }

            function focusNext(forward) {
                const next = (dim.Window.activeFocusItem || dim).nextItemInFocusChain(forward)
                if (next && next !== dim) {
                    next.forceActiveFocus()
                    pageScroll.reveal(next)
                }
            }

            function cyclePage(delta) {
                const ids = ["menu"].concat(root.pages.filter(p => !p.launcher).map(p => p.id))
                const current = ids.indexOf(root.activeTab.split("/")[0])
                root.openPage(ids[(current + delta + ids.length) % ids.length])
            }

            Shortcut {
                sequence: "Ctrl+Tab"
                enabled: root.shown && win.isFocused
                onActivated: win.cyclePage(1)
            }
            Shortcut {
                sequence: "Ctrl+Shift+Tab"
                enabled: root.shown && win.isFocused
                onActivated: win.cyclePage(-1)
            }

            function navigate(event) {
                if (event.key === Qt.Key_Backspace) {
                    if (root.activeTab !== "menu" && !event.isAutoRepeat) root.back()
                } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                    win.focusNext(event.key === Qt.Key_Tab && !(event.modifiers & Qt.ShiftModifier))
                } else if (root.isMenu(root.activeTab) && dim.activeFocus) {
                    const items = root.itemsOf(root.activeTab)
                    if (items.length === 0) return
                    const columns = pageLoader.item?.columns ?? 1
                    if (event.key === Qt.Key_Down || event.key === Qt.Key_Up
                            || event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
                        const step = event.key === Qt.Key_Down ? columns
                                   : event.key === Qt.Key_Up ? -columns
                                   : event.key === Qt.Key_Right ? 1 : -1
                        root.menuIndex = (root.menuIndex + step + items.length) % items.length
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                        root.openPage(items[root.menuIndex].id)
                    } else return
                } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down) {
                    win.focusNext(true)
                } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up) {
                    win.focusNext(false)
                } else return
                event.accepted = true
            }

            Rectangle {
                id: dim
                anchors.fill: parent
                color: "black"
                // В стиле «рамка» без затемнения: рамка и панель и так отделены от окон
                opacity: root.shown && !Settings.blob ? 0.3 : 0
                focus: true

                Keys.onEscapePressed: root.close()
                Keys.onPressed: event => win.navigate(event)

                Behavior on opacity { NumberAnimation { id: fade; duration: 180; easing.type: Easing.OutCubic } }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.close()
                }
            }

            // Карточка панели (MorphCard): по центру экрана; в стиле бара «рамка» растёт из бара, форму рисует рамка в окне бара
            MorphCard {
                id: card
                visible: win.isFocused
                shown: root.shown
                anchorAt: root.anchorAt
                sourceStart: root.sourceStart
                sourceLength: root.sourceLength
                // Без рамки панель по центру экрана, как раньше; в стиле «рамка» растёт из бара под кнопкой
                centered: !Settings.blob || fullscreenActive
                blob: Settings.blob
                externalProgress: root.progress
                opaqueSurface: true
                openWidth: root.cardWidth
                openHeight: Settings.blob ? root.shownHeight : root.cardHeight

                color: card.useBlob ? "transparent" : root.classic ? Colors.surfaceContainer : Colors.surface
                border.color: Qt.alpha(Colors.primary, root.classic ? 0.35 : 0.18)
                Keys.onEscapePressed: root.close()
                Keys.onPressed: event => win.navigate(event)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: root.classic ? 16 : 12
                    spacing: root.classic ? 16 : 8

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        visible: !root.classic

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 14
                            anchors.verticalCenter: parent.verticalCenter
                            text: "VGST54OS"
                            color: Qt.alpha(Colors.text, 0.45)
                            font.family: Settings.uiFontFamily
                            font.pixelSize: 10
                            font.letterSpacing: 2
                            visible: card.openWidth >= 760
                        }
                        Text {
                            anchors.centerIn: parent
                            text: "Настройки"
                            color: Colors.text
                            font.family: Settings.uiFontFamily
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                        }
                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 32
                            height: 32
                            radius: Settings.r(999)
                            color: closeMouse.containsMouse ? Qt.alpha(Colors.text, 0.1) : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                color: Colors.text
                                font.pixelSize: 22
                            }
                            KeyboardMouseArea {
                                id: closeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.close()
                                ToolTip.visible: containsMouse
                                ToolTip.text: "Закрыть · Esc"
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        visible: root.classic && root.activeTab !== "menu" && root.activeTab !== "displays"
                        radius: Settings.r(999)
                        color: classicBackMouse.containsMouse ? Settings.fillHover : Settings.fill

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 16
                            text: "‹   " + root.titleOf(root.activeTab)
                            color: Colors.text
                            font.family: Settings.uiFontFamily
                            font.pixelSize: 14
                            font.bold: true
                        }
                        KeyboardMouseArea {
                            id: classicBackMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.back()
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 12

                        PanelSidebar {
                            visible: !root.classic
                            Layout.preferredWidth: compact ? 48 : 184
                            Layout.minimumWidth: Layout.preferredWidth
                            Layout.maximumWidth: Layout.preferredWidth
                            Layout.fillWidth: false
                            Layout.fillHeight: true
                            compact: card.openWidth < 760
                            pages: root.pages
                            activeTab: root.activeTab
                            onActivated: page => root.openPage(page)
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: root.classic ? 0 : Settings.r(20)
                            color: root.classic ? "transparent" : Colors.surfaceContainer

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: root.classic ? 0 : 22
                                spacing: root.classic ? 0 : 18

                                RowLayout {
                                    Layout.fillWidth: true
                                    visible: !root.classic && root.activeTab !== "displays"
                                    spacing: 12

                                    Rectangle {
                                        Layout.preferredWidth: 30
                                        Layout.preferredHeight: 30
                                        visible: root.activeTab !== "menu"
                                        radius: Settings.r(999)
                                        color: backMouse.containsMouse ? Qt.alpha(Colors.text, 0.1) : "transparent"
                                        Text {
                                            anchors.centerIn: parent
                                            text: "‹"
                                            color: Colors.text
                                            font.pixelSize: 26
                                        }
                                        KeyboardMouseArea {
                                            id: backMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.back()
                                            ToolTip.visible: containsMouse
                                            ToolTip.text: "Назад · Backspace"
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 4
                                        Text {
                                            Layout.fillWidth: true
                                            text: root.titleOf(root.activeTab)
                                            color: Colors.text
                                            font.family: Settings.uiFontFamily
                                            font.pixelSize: 20
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: root.activeTab === "menu" ? "Всё для вашего рабочего стола"
                                                : (root.itemById(root.activeTab)?.subtitle ?? "")
                                            color: Qt.alpha(Colors.text, 0.5)
                                            font.family: Settings.uiFontFamily
                                            font.pixelSize: 12
                                            wrapMode: Text.WordWrap
                                        }
                                    }
                                }

                                Flickable {
                                    id: pageScroll
                                    property var pointer: null
                                    ScrollBar.vertical: ThinScrollBar {}
                                    acceptedButtons: Qt.NoButton
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    clip: true
                                    contentWidth: width
                                    contentHeight: pageLoader.height
                                    boundsBehavior: Flickable.StopAtBounds
                                    interactive: contentHeight > height

                                    function reveal(target) {
                                        let ancestor = target
                                        while (ancestor && ancestor !== pageLoader) ancestor = ancestor.parent
                                        if (!ancestor) return
                                        const top = target.mapToItem(contentItem, 0, 0).y
                                        const nextY = top < contentY ? top
                                            : Math.max(contentY, top + target.height - height)
                                        contentY = Math.max(0, Math.min(Math.max(0, contentHeight - height), nextY))
                                    }

                                    Connections {
                                        target: root
                                        function onActiveTabChanged() {
                                            pageScroll.contentY = 0
                                            pageScroll.pointer = null
                                        }
                                        function onClassicChanged() {
                                            pageScroll.contentY = 0
                                            pageScroll.pointer = null
                                        }
                                    }

                                    Loader {
                                        id: pageLoader
                                        width: pageScroll.width - (pageScroll.interactive ? 14 : 0)
                                        height: Math.max(pageScroll.height, item ? item.implicitHeight : 0)
                                        sourceComponent: root.isMenu(root.activeTab) ? (root.classic ? classicMenuPage : menuPage)
                                                       : root.activeTab === "defaults" ? defaultsTab
                                                       : root.activeTab === "hyprland" ? hyprlandTab
                                                       : root.activeTab === "displays" ? displaysTab
                                                       : root.activeTab === "tools/recording" ? screenRecordingTab
                                                       : root.activeTab === "updates" ? updatesTab
                                                       : root.activeTab === "control/network" ? networkTab
                                                       : root.activeTab === "control/bluetooth" ? bluetoothPage
                                                       : root.activeTab === "control/sound" ? soundTab
                                                       : root.activeTab === "control/notifications" ? notificationsTab
                                                       : root.activeTab === "style/font" ? fontTab
                                                       : root.activeTab === "style/shape" ? shapeTab
                                                       : root.activeTab === "style/wallpaper" ? wallpaperTab
                                                       : root.activeTab === "style/animations" ? animationsTab
                                                       : root.activeTab === "style/opacity" ? opacityTab
                                                       : root.activeTab === "style/rules" ? opaqueTab
                                                       : colorsTab
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Component {
                id: classicMenuPage
                ClassicPanelMenu {
                    entries: root.itemsOf(root.activeTab)
                    currentIndex: root.menuIndex
                    confirming: root.confirming
                    scrollView: pageScroll
                    onActivated: page => root.openPage(page)
                    onSelected: index => root.menuIndex = index
                }
            }

            Component {
                id: menuPage
                GridLayout {
                    id: grid
                    columns: root.activeTab === "menu" && width >= 440 ? 2 : 1
                    columnSpacing: 10
                    rowSpacing: 10

                    Repeater {
                        model: root.itemsOf(root.activeTab)

                        Rectangle {
                            id: item
                            required property var modelData
                            required property int index
                            readonly property bool selected: root.menuIndex === index
                            readonly property bool asking: root.confirming === modelData.id
                            readonly property bool home: root.activeTab === "menu"
                            onSelectedChanged: if (selected) pageScroll.reveal(item)

                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: home ? 100 : 64
                            radius: Settings.r(16)
                            color: asking ? Qt.tint(Colors.surfaceContainer, Qt.alpha(Colors.error, 0.12))
                                 : selected || hover.activeFocus ? Qt.tint(Colors.surfaceContainer, Qt.alpha(Colors.primary, 0.12))
                                 : hover.containsMouse ? Qt.tint(Colors.surfaceContainer, Qt.alpha(Colors.text, 0.07))
                                 : Qt.tint(Colors.surfaceContainer, Qt.alpha(Colors.text, 0.035))
                            border.width: selected || hover.activeFocus ? 1 : 0
                            border.color: Qt.alpha(Colors.primary, 0.2)
                            Behavior on color { ColorAnimation { duration: 140 } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 14

                                PanelIcon {
                                    name: item.modelData.id
                                    Layout.preferredWidth: 26
                                    font.pixelSize: item.home ? 23 : 19
                                    color: item.asking ? Colors.error : Colors.primary
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 5
                                    Text {
                                        Layout.fillWidth: true
                                        text: item.modelData.navTitle ?? item.modelData.title
                                        color: Colors.text
                                        font.family: Settings.uiFontFamily
                                        font.pixelSize: 14
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: item.asking ? "Нажми ещё раз для подтверждения" : item.modelData.subtitle
                                        color: item.asking ? Colors.error : Qt.alpha(Colors.text, 0.5)
                                        font.family: Settings.uiFontFamily
                                        font.pixelSize: 11
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                    }
                                }
                                Text {
                                    visible: !item.home
                                    text: "›"
                                    color: Qt.alpha(Colors.text, 0.35)
                                    font.pixelSize: 22
                                }
                            }

                            KeyboardMouseArea {
                                id: hover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onActiveFocusChanged: if (activeFocus) {
                                    root.menuIndex = item.index
                                    pageScroll.reveal(item)
                                }
                                onPositionChanged: event => {
                                    const p = hover.mapToItem(pageScroll, event.x, event.y)
                                    const last = pageScroll.pointer
                                    pageScroll.pointer = p
                                    if (last && (Math.abs(p.x - last.x) > 1 || Math.abs(p.y - last.y) > 1))
                                        root.menuIndex = item.index
                                }
                                onClicked: root.openPage(item.modelData.id)
                            }
                        }
                    }

                    Item {
                        Layout.columnSpan: grid.columns
                        Layout.fillHeight: true
                    }
                }
            }

            Component {
                id: hyprlandTab
                HyprlandTab {
                    onCloseRequested: root.shown = false
                }
            }

            Component {
                id: displaysTab
                DisplaysTab {
                    id: displays
                    onCloseRequested: root.close()
                    onBackRequested: root.back()

                    // Окон панели по одному на монитор, и вкладка создаётся в каждом:
                    // замок ставит и снимает только экземпляр в окне сфокусированного монитора
                    onLockedChanged: if (win.isFocused) root.closeLocked = locked
                    Component.onDestruction: if (win.isFocused) root.closeLocked = false

                    Connections {
                        target: root
                        function onCloseBlocked() { if (win.isFocused) displays.nudge() }
                    }
                }
            }

            Component {
                id: screenRecordingTab
                ScreenRecordingTab {
                    active: root.shown && win.isFocused && root.activeTab === "tools/recording"
                    onCloseRequested: root.shown = false
                }
            }

            Component {
                id: updatesTab
                UpdateTab {
                    onCloseRequested: root.shown = false
                }
            }

            Component {
                id: networkTab
                NetworkTab {
                    onCloseRequested: root.shown = false
                }
            }

            // Bluetooth грузится по строке и только в окне сфокусированного монитора:
            // окон панели по одному на монитор, два экземпляра вкладки запускали бы поиск дважды
            Component {
                id: bluetoothPage
                Loader {
                    active: win.isFocused && root.shown
                    source: "../tabs/BluetoothTab.qml"
                }
            }

            Component {
                id: soundTab
                SoundTab {}
            }

            Component {
                id: notificationsTab
                NotificationsTab {}
            }

            Component {
                id: fontTab
                FontTab {}
            }

            Component {
                id: shapeTab
                ShapeTab {}
            }

            Component {
                id: animationsTab
                AnimationsTab {}
            }

            Component {
                id: opaqueTab
                OpaqueTab {}
            }

            Component {
                id: opacityTab
                OpacityTab {}
            }

            Component {
                id: wallpaperTab
                WallpaperTab {
                    onCloseRequested: root.shown = false
                }
            }

            Component {
                id: colorsTab
                ColumnLayout {
                    spacing: 16

                    ThemeModeRow { Layout.fillWidth: true }

                    Item { Layout.fillHeight: true }
                }
            }

            Component {
                id: defaultsTab
                ColumnLayout {
                    spacing: 16
                    DefaultsRow { label: "Terminal";     category: "terminal" }
                    DefaultsRow { label: "File Manager"; category: "filemanager" }
                    DefaultsRow { label: "Browser";      category: "browser" }
                    DefaultsRow { label: "Editor";       category: "editor" }
                    Item { Layout.fillHeight: true }
                }
            }
        }
    }
}
