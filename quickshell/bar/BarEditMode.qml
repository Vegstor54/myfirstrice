import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import ".."

// Режим редактирования бара, как «Редактировать панель» в Plasma, и единственное место настроек бара.
// Открывается командой `quickshell ipc call baredit toggle` (для бинда) или пунктом Style → Бар.
// Окна закрываются непрозрачным экраном с обоями; поверх него остаётся сам бар (shell.qml поднимает
// его на слой выше), и в баре элементы можно таскать: между зонами, по порядку, а чтобы убрать
// элемент, его надо перетащить на панель настроек. Рядом с баром панель настроек:
//   «Модули» — список доступных модулей; настройки открываются кликом по модулю на баре;
//   «Вид»    — форма, положение, отступы, стиль и размер бара (BarTab.qml);
//   «Цвет»   — цвет бара.
// Выход: Esc или «Готово».
Scope {
    id: root

    readonly property string home: Quickshell.env("HOME")
    // Монитор, на котором показана панель настроек (остальные получают только фон)
    property string anchorMonitor: ""
    // Открытая вкладка панели: "modules", "view" или "color"; modulePage — страница настроек модуля
    property string page: "modules"
    property string modulePage: ""

    // Все модули бара; settings: у модуля есть своя страница настроек
    readonly property var catalog: [
        { id: "logo",          label: "Лого",        settings: false },
        { id: "workspaces",    label: "Столы",       settings: true },
        { id: "clock",         label: "Часы",        settings: true },
        { id: "media",         label: "Трек",        settings: false },
        { id: "cava",          label: "Cava",        settings: false },
        { id: "tray",          label: "Трей",        settings: false },
        { id: "network",       label: "Сеть",        settings: true },
        { id: "bluetooth",     label: "Bluetooth",   settings: false },
        { id: "sound",         label: "Звук",        settings: false },
        { id: "notifications", label: "Уведомления", settings: false },
        { id: "ram",           label: "Память",      settings: true },
        { id: "cpu",           label: "CPU",         settings: true },
        { id: "layout",        label: "Раскладка",   settings: false },
        { id: "power",         label: "Выход",       settings: false }
    ]

    function labelOf(id) {
        const m = catalog.find(x => x.id === id)
        return m ? m.label : ""
    }

    function exit() { Settings.barEditing = false }

    // Модуль, который тащат из панели, и положение курсора на экране
    property string addKey: ""
    property point addPos: Qt.point(0, 0)
    property string addLabel: ""
    // Неверное место: ярлык летит обратно на склад
    property point addOrigin: Qt.point(0, 0)
    property bool returning: false

    function flyBack() {
        returning = true
        addPos = addOrigin
        returnTimer.restart()
    }
    Timer {
        id: returnTimer
        interval: 200
        onTriggered: {
            root.addKey = ""
            root.returning = false
        }
    }

    // Склад: модули, которых нет на баре
    readonly property var stock: catalog.filter(m => m.id === "logo" ? !Settings.showLogo : !Settings.moduleOn(m.id))

    // Клик по модулю на баре открывает его настройки, если они есть
    function openSettings(id) {
        const m = catalog.find(x => x.id === id)
        if (!m || !m.settings) return
        page = "modules"
        modulePage = id
    }

    Connections {
        target: Settings
        function onBarModuleClicked(id) { root.openSettings(id) }
        // Потащили модуль с бара: показываем склад, чтобы было видно, куда он уйдёт
        function onBarDragHintChanged() {
            if (Settings.barDragHint === "") return
            root.page = "modules"
            root.modulePage = ""
        }
    }

    // ---- Отмена ----
    // Всё, что можно поменять в этом режиме: расположение, модули, вид, цвет и настройки модулей
    readonly property var editKeys: [
        "barLeft", "barCenter", "barRight", "indGroups", "barOff", "showLogo",
        "barColor", "barSize", "barRounded", "barStyle", "barAttached", "barPosition", "barZones", "uiRounded",
        "wsMode", "netStyle", "statStyle", "cpuStyle", "ramStyle", "cpuLabel", "ramLabel",
        "cpuShowTemp", "ramValue",
        "clockSeconds", "clock24", "clockDate", "clockCustom"
    ]
    // Текущие значения одной строкой: меняется при любом изменении из editKeys
    readonly property string current: {
        const o = {}
        for (const k of editKeys) o[k] = Settings[k]
        return JSON.stringify(o)
    }
    property string initial: ""     // как было при входе в режим
    property string committed: ""   // последний записанный шаг
    property var history: []        // предыдущие шаги

    readonly property bool canUndo: history.length > 0 || current !== committed
    readonly property bool canRevert: initial !== "" && current !== initial

    // Одно действие меняет несколько настроек подряд, поэтому шаг записывается после паузы
    onCurrentChanged: if (Settings.barEditing) stepTimer.restart()

    Timer {
        id: stepTimer
        interval: 300
        onTriggered: root.commit()
    }

    function commit() {
        stepTimer.stop()
        if (current === committed) return
        history = history.concat([committed])
        committed = current
    }

    function apply(data) {
        const o = JSON.parse(data)
        for (const k of editKeys)
            if (Settings[k] !== o[k]) Settings[k] = o[k]
        stepTimer.stop()
    }

    function undo() {
        commit()
        if (history.length === 0) return
        const previous = history[history.length - 1]
        history = history.slice(0, -1)
        committed = previous
        apply(previous)
    }

    // Возврат к состоянию на входе; сам тоже отменяется кнопкой «Отменить»
    function revert() {
        commit()
        apply(initial)
        commit()
    }

    Connections {
        target: Settings
        function onBarEditingChanged() {
            if (!Settings.barEditing) {
                stepTimer.stop()
                return
            }
            root.initial = root.current
            root.committed = root.current
            root.history = []
            root.anchorMonitor = Hyprland.focusedMonitor?.name ?? ""
            Settings.barEditMonitor = root.anchorMonitor
            root.page = "modules"
            root.modulePage = ""
        }
    }

    IpcHandler {
        target: "baredit"

        function toggle(): void { Settings.barEditing = !Settings.barEditing }
        function enter(): void { Settings.barEditing = true }
        function exit(): void { Settings.barEditing = false }
    }

    // Обои читаются из того же файла, что и на странице «Обои»
    FileView {
        id: wallFile
        path: root.home + "/.cache/current-wallpaper"
        watchChanges: true
        onFileChanged: reload()
    }
    readonly property string wallpaper: wallFile.text().trim()

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            readonly property bool isFocused: root.anchorMonitor === modelData.name

            visible: Settings.barEditing
            anchors { top: true; bottom: true; left: true; right: true }
            color: "black"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: (Settings.barEditing && isFocused) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            Connections {
                target: Settings
                function onBarEditingChanged() {
                    if (Settings.barEditing) Qt.callLater(() => { if (win.isFocused) keys.forceActiveFocus() })
                }
            }

            Item {
                id: keys
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: {
                    // Из страницы модуля Esc возвращает к списку, иначе закрывает режим
                    if (root.modulePage !== "") root.modulePage = ""
                    else root.exit()
                }

                Image {
                    anchors.fill: parent
                    source: root.wallpaper !== "" ? "file://" + root.wallpaper : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }

                // Затемнение: сам бар остаётся хорошо виден
                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(0, 0, 0, 0.6)
                }

                // Клики по фону ничего не делают и не проходят к окнам под экраном
                MouseArea { anchors.fill: parent }

                Rectangle {
                    id: card
                    visible: win.isFocused
                    // Вплотную к бару, чтобы не гонять мышь через весь экран
                    readonly property int barOffset: Settings.barThickness + Settings.barGap + 12
                    width: Math.min(parent.width - (Settings.vertical ? barOffset + 24 : 48), 720)
                    height: Math.min(parent.height - (Settings.vertical ? 48 : barOffset + 24), 500)
                    x: Settings.atLeft ? barOffset : Settings.atRight ? parent.width - barOffset - width
                       : (parent.width - width) / 2
                    y: Settings.vertical ? (parent.height - height) / 2
                       : Settings.atBottom ? parent.height - barOffset - height : barOffset
                    radius: Settings.r(24)
                    color: Qt.rgba(Colors.surfaceContainer.r, Colors.surfaceContainer.g, Colors.surfaceContainer.b, 0.95)
                    border.width: 1
                    border.color: Qt.rgba(Colors.primary.r, Colors.primary.g, Colors.primary.b, 0.35)

                    MouseArea { anchors.fill: parent }

                    // Вся панель принимает модули с бара: что бросили сюда, уходит на склад
                    Binding {
                        target: Settings
                        property: "barCardRect"
                        value: Qt.rect(card.x, card.y, card.width, card.height)
                        when: win.isFocused
                    }
                    Rectangle {
                        anchors.fill: parent
                        z: 5
                        visible: Settings.barDragHint !== ""
                        radius: card.radius
                        readonly property bool over: Settings.barDragHint.indexOf("убрать из бара") >= 0
                        color: Qt.alpha(Colors.primary, over ? 0.25 : 0)
                        border.width: over ? 3 : 1
                        border.color: Colors.primary

                        Rectangle {
                            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 16 }
                            width: stockText.implicitWidth + 32
                            height: 36
                            radius: Settings.r(18)
                            color: Colors.primary

                            Text {
                                id: stockText
                                anchors.centerIn: parent
                                text: parent.parent.over ? "Отпустите, чтобы убрать из бара" : "Перетащите сюда, чтобы убрать"
                                color: Colors.textOnPrimary
                                font.family: Settings.uiFontFamily
                                font.pixelSize: 13
                            }
                        }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 20
                        spacing: 12

                        // Шапка: вкладки (или «назад» на странице модуля) и «Готово»
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            BarChip {
                                visible: root.modulePage !== ""
                                Layout.preferredWidth: 220
                                Layout.preferredHeight: 36
                                selected: true
                                label: "‹   " + root.labelOf(root.modulePage)
                                onClicked: root.modulePage = ""
                            }

                            Repeater {
                                model: [
                                    { id: "modules", label: "Модули" },
                                    { id: "view",    label: "Вид" },
                                    { id: "color",   label: "Цвет" }
                                ]

                                BarChip {
                                    required property var modelData
                                    visible: root.modulePage === ""
                                    Layout.preferredWidth: 110
                                    Layout.preferredHeight: 36
                                    selected: root.page === modelData.id
                                    label: modelData.label
                                    onClicked: root.page = modelData.id
                                }
                            }

                            Item { Layout.fillWidth: true }

                            BarChip {
                                Layout.preferredWidth: 110
                                Layout.preferredHeight: 36
                                selected: true
                                label: "Готово"
                                onClicked: root.exit()
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            BarChip {
                                Layout.preferredWidth: 130
                                Layout.preferredHeight: 32
                                enabled: root.canUndo
                                opacity: enabled ? 1 : 0.4
                                label: "Отменить"
                                onClicked: root.undo()
                            }
                            BarChip {
                                Layout.preferredWidth: 170
                                Layout.preferredHeight: 32
                                enabled: root.canRevert
                                opacity: enabled ? 1 : 0.4
                                label: "Вернуть как было"
                                onClicked: root.revert()
                            }
                            Item { Layout.fillWidth: true }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: root.modulePage === "" || Settings.barDragHint !== ""
                            text: Settings.barDragHint !== "" ? Settings.barDragHint
                                : "Перетаскивайте модули по бару и из списка на бар. Чтобы убрать, перетащите модуль на эту панель. Клик по модулю открывает настройки, правый клик по группе разъединяет её. Esc закрывает режим."
                            wrapMode: Text.WordWrap
                            color: Colors.text
                            opacity: 0.65
                            font.family: Settings.uiFontFamily
                            font.pixelSize: 12
                        }

                        Loader {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            sourceComponent: root.page === "view" ? viewPage
                                           : root.page === "color" ? colorPage
                                           : root.modulePage === "workspaces" ? workspacesPage
                                           : root.modulePage === "clock" ? clockPage
                                           : root.modulePage === "network" ? networkPage
                                           : root.modulePage === "ram" ? ramPage
                                           : root.modulePage === "cpu" ? cpuPage
                                           : modulesPage
                        }
                    }
                }
            }

            // Модуль под курсором, пока его тащат из панели
            Rectangle {
                visible: root.addKey !== "" && win.isFocused
                // Ярлык со стороны середины экрана от курсора, чтобы не закрывать место вставки.
                // Возвращаясь на склад, он встаёт по центру своей плитки
                x: root.returning || !Settings.vertical ? root.addPos.x - width / 2
                   : Settings.atRight ? root.addPos.x - 12 - width : root.addPos.x + 12
                y: root.returning || Settings.vertical ? root.addPos.y - height / 2
                   : Settings.atBottom ? root.addPos.y - 12 - height : root.addPos.y + 12
                Behavior on x { enabled: root.returning; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on y { enabled: root.returning; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                width: ghostText.implicitWidth + 24
                height: 32
                radius: Settings.r(16)
                color: Colors.primary

                Text {
                    id: ghostText
                    anchors.centerIn: parent
                    text: root.addLabel
                          + (Settings.barAddHint !== "" ? " · " + Settings.barAddHint : "")
                    color: Colors.textOnPrimary
                    font.family: Settings.uiFontFamily
                    font.pixelSize: 13
                }
            }

            // Модули: склад убранных модулей
            Component {
                id: modulesPage

                Flickable {
                    clip: true
                    contentWidth: width
                    contentHeight: mcol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: mcol
                        width: parent.width
                        spacing: 14

                        // Склад: только то, чего нет на баре. Модуль берут отсюда перетаскиванием
                        Text {
                            text: root.stock.length > 0 ? "Доступные модули" : "Все модули уже на баре"
                            color: Colors.text
                            font.family: Settings.uiFontFamily
                            font.pixelSize: 14
                            font.bold: true
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 8

                            Repeater {
                                model: root.stock

                                Rectangle {
                                    id: mc
                                    required property var modelData

                                    width: 154
                                    height: 44
                                    radius: Settings.r(14)
                                    color: mcMouse.containsMouse ? Settings.fillHover : Settings.fill
                                    // Пока модуль в руке, на складе остаётся бледное место
                                    opacity: root.addKey === modelData.id ? 0.3 : 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: mc.modelData.label
                                        color: Colors.text
                                        font.family: Settings.uiFontFamily
                                        font.pixelSize: 13
                                    }

                                    MouseArea {
                                        id: mcMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                        preventStealing: true

                                        property point start
                                        property bool moved: false

                                        onPressed: mouse => {
                                            start = Qt.point(mouse.x, mouse.y)
                                            moved = false
                                        }
                                        onPositionChanged: mouse => {
                                            if (!pressed) return
                                            if (!moved && Math.hypot(mouse.x - start.x, mouse.y - start.y) < 8) return
                                            if (!moved) {
                                                returnTimer.stop()
                                                root.returning = false
                                                root.addOrigin = mc.mapToItem(null, mc.width / 2, mc.height / 2)
                                            }
                                            moved = true
                                            const p = mapToItem(null, mouse.x, mouse.y)
                                            root.addKey = mc.modelData.id
                                            root.addLabel = mc.modelData.label
                                            root.addPos = p
                                            Settings.barAddMoved(mc.modelData.id, p.x, p.y)
                                        }
                                        onReleased: mouse => {
                                            if (!moved) return
                                            const p = mapToItem(null, mouse.x, mouse.y)
                                            const id = mc.modelData.id
                                            // Подсказка есть, только когда курсор над баром
                                            if (Settings.barAddHint === "") root.flyBack()
                                            else root.addKey = ""
                                            // Последним: добавленный модуль пропадает со склада вместе с этой плиткой
                                            Settings.barAddDropped(id, p.x, p.y)
                                        }
                                        onCanceled: {
                                            root.addKey = ""
                                            Settings.barAddMoved(mc.modelData.id, -1, -1)
                                        }
                                    }
                                }
                            }
                        }

                        BarChip {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 40
                            label: "Сбросить расположение"
                            onClicked: {
                                Settings.barLeft = "logo,workspaces"
                                Settings.barCenter = "clock"
                                Settings.barRight = "network,bluetooth,sound,notifications"
                            }
                        }
                    }
                }
            }

            // Вид: форма, положение, стиль и размер (BarTab.qml)
            Component {
                id: viewPage
                BarTab {}
            }

            // Цвет бара
            Component {
                id: colorPage

                Flickable {
                    clip: true
                    contentWidth: width
                    contentHeight: ccol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: ccol
                        width: parent.width
                        spacing: 12

                        Text {
                            text: "Цвет бара"
                            color: Colors.text
                            font.family: Settings.uiFontFamily
                            font.pixelSize: 14
                            font.bold: true
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 10

                            Repeater {
                                model: ["primary", "primaryContainer", "secondary", "secondaryContainer",
                                        "tertiary", "tertiaryContainer", "surface", "surfaceVariant",
                                        "surfaceContainer", "surfaceContainerHigh", "surfaceContainerHighest",
                                        "error", "errorContainer"]

                                Rectangle {
                                    required property string modelData
                                    width: 40
                                    height: 40
                                    radius: Settings.r(20)
                                    color: Colors[modelData]
                                    border.width: Settings.barColor === modelData ? 3 : 1
                                    border.color: Settings.barColor === modelData ? Colors.text : Qt.darker(color, 1.3)

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Settings.barColor = parent.modelData
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Страницы настроек модулей (открываются кликом по модулю на баре)
            Component {
                id: workspacesPage

                Flickable {
                    clip: true
                    contentWidth: width
                    contentHeight: ws.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    WorkspacesSettingsTab {
                        id: ws
                        width: parent.width
                    }
                }
            }

            Component {
                id: clockPage
                ClockSettingsTab {}
            }

            Component {
                id: networkPage
                NetSettingsTab {}
            }

            Component {
                id: ramPage
                StatSettingsTab { kind: "ram" }
            }

            Component {
                id: cpuPage
                StatSettingsTab { kind: "cpu" }
            }
        }
    }
}
