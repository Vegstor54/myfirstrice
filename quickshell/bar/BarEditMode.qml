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
// элемент, его надо перетащить в зону «Убрать». Под баром панель настроек:
//   «Модули» — включить или выключить модуль, шестерёнка открывает настройки модуля;
//   «Вид»    — форма, положение, стиль и размер бара (BarTab.qml);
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

    function setVisible(id, on) {
        if (id === "logo") Settings.showLogo = on
        else Settings.setModule(id, on)
    }

    function exit() { Settings.barEditing = false }

    // Модуль, который тащат из панели, и положение курсора на экране
    property string addKey: ""
    property point addPos: Qt.point(0, 0)

    // ---- Отмена ----
    // Всё, что можно поменять в этом режиме: расположение, модули, вид, цвет и настройки модулей
    readonly property var editKeys: [
        "barLeft", "barCenter", "barRight", "indGroups", "barOff", "showLogo",
        "barColor", "barSize", "barRounded", "barStyle", "barAttached", "uiRounded",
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

                // Затемнение: бар сверху остаётся хорошо виден
                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(0, 0, 0, 0.6)
                }

                // Клики по фону ничего не делают и не проходят к окнам под экраном
                MouseArea { anchors.fill: parent }

                Rectangle {
                    id: card
                    visible: win.isFocused
                    anchors.horizontalCenter: parent.horizontalCenter
                    // Сразу под баром, чтобы не гонять мышь через весь экран
                    anchors.top: parent.top
                    anchors.topMargin: Settings.barHeight + Settings.barTop + 12
                    width: Math.min(parent.width - 48, 720)
                    height: Math.min(parent.height - anchors.topMargin - 24, 500)
                    radius: Settings.r(24)
                    color: Qt.rgba(Colors.surfaceContainer.r, Colors.surfaceContainer.g, Colors.surfaceContainer.b, 0.95)
                    border.width: 1
                    border.color: Qt.rgba(Colors.primary.r, Colors.primary.g, Colors.primary.b, 0.35)

                    MouseArea { anchors.fill: parent }

                    // Зона «Убрать»: поверх шапки, пока что-то перетаскивают в баре
                    Rectangle {
                        anchors { top: parent.top; left: parent.left; right: parent.right }
                        height: Settings.barRemoveHeight
                        z: 5
                        visible: Settings.barDragHint !== ""
                        radius: card.radius
                        // Подсказка этой строкой означает, что курсор уже над зоной (см. BarItems.dragHint)
                        readonly property bool over: Settings.barDragHint.indexOf("убрать из бара") >= 0
                        color: over ? Colors.error : Colors.surfaceContainerHighest
                        border.width: 2
                        border.color: Colors.error

                        Text {
                            anchors.centerIn: parent
                            text: parent.over ? "Отпустите, чтобы убрать" : "Убрать: перетащите сюда"
                            color: parent.over ? Colors.surface : Colors.text
                            font.family: Settings.uiFontFamily
                            font.pixelSize: 14
                            font.bold: true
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
                                : "Перетаскивайте элементы в баре: между зонами и по порядку. Чтобы убрать элемент, перетащите его в зону «Убрать», которая появится под баром. Выключенный модуль можно перетащить из списка прямо на нужное место в баре. Правый клик по группе значков разъединяет её. Esc закрывает режим."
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
                x: root.addPos.x - width / 2
                y: root.addPos.y + 12
                width: ghostText.implicitWidth + 24
                height: 32
                radius: Settings.r(16)
                color: Colors.primary

                Text {
                    id: ghostText
                    anchors.centerIn: parent
                    text: root.labelOf(root.addKey)
                          + (Settings.barAddHint !== "" ? " · " + Settings.barAddHint : "")
                    color: Colors.textOnPrimary
                    font.family: Settings.uiFontFamily
                    font.pixelSize: 13
                }
            }

            // Модули: плитка включает и выключает модуль, шестерёнка открывает его настройки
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

                        Flow {
                            Layout.fillWidth: true
                            spacing: 8

                            Repeater {
                                model: root.catalog

                                Rectangle {
                                    id: mc
                                    required property var modelData
                                    readonly property bool on: modelData.id === "logo"
                                        ? Settings.showLogo : Settings.moduleOn(modelData.id)

                                    width: 154
                                    height: 44
                                    radius: Settings.r(14)
                                    color: on ? Colors.primary
                                         : mcMouse.containsMouse ? Settings.fillHover
                                         : Settings.fill
                                    border.width: 0

                                    // Клик включает и выключает. Выключенный модуль можно ещё и перетащить в бар
                                    MouseArea {
                                        id: mcMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        preventStealing: !mc.on

                                        property point start
                                        property bool moved: false

                                        onPressed: mouse => {
                                            start = Qt.point(mouse.x, mouse.y)
                                            moved = false
                                        }
                                        onPositionChanged: mouse => {
                                            if (!pressed || mc.on) return
                                            if (!moved && Math.hypot(mouse.x - start.x, mouse.y - start.y) < 8) return
                                            moved = true
                                            const p = mapToItem(null, mouse.x, mouse.y)
                                            root.addKey = mc.modelData.id
                                            root.addPos = p
                                            Settings.barAddMoved(mc.modelData.id, p.x, p.y)
                                        }
                                        onReleased: mouse => {
                                            if (!moved) return
                                            const p = mapToItem(null, mouse.x, mouse.y)
                                            root.addKey = ""
                                            Settings.barAddDropped(mc.modelData.id, p.x, p.y)
                                        }
                                        onCanceled: {
                                            root.addKey = ""
                                            Settings.barAddMoved(mc.modelData.id, -1, -1)
                                        }
                                        onClicked: if (!moved) root.setVisible(mc.modelData.id, !mc.on)
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.leftMargin: 14
                                        anchors.right: gear.visible ? gear.left : parent.right
                                        anchors.rightMargin: 6
                                        elide: Text.ElideRight
                                        text: mc.modelData.label
                                        color: mc.on ? Colors.textOnPrimary : Colors.text
                                        opacity: mc.on ? 1 : 0.7
                                        font.family: Settings.uiFontFamily
                                        font.pixelSize: 13
                                        font.bold: mc.on
                                    }

                                    Rectangle {
                                        id: gear
                                        visible: mc.modelData.settings
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.right: parent.right
                                        anchors.rightMargin: 7
                                        width: 30
                                        height: 30
                                        radius: 15
                                        color: gearMouse.containsMouse ? Qt.alpha(mc.on ? Colors.textOnPrimary : Colors.text, 0.2) : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: "⚙"
                                            color: mc.on ? Colors.textOnPrimary : Colors.text
                                            font.pixelSize: 16
                                        }
                                        MouseArea {
                                            id: gearMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.modulePage = mc.modelData.id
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

            // Страницы настроек модулей (те же, что раньше открывала шестерёнка в «Модули бара»)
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
