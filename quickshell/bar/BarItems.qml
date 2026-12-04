import Quickshell
import QtQuick
import ".."

// Содержимое бара: четыре элемента (логотип, рабочие столы, часы, значки справа).
// Каждый стоит в одной из трёх зон — слева, по центру или справа — и его можно перетащить
// мышью, как значки на панели задач Windows: остальные расступаются прямо во время
// перетаскивания, а положение запоминается в Settings (barLeft / barCenter / barRight).
// Позиции считаются здесь, а не Row'ом, чтобы элемент мог переехать в другую зону,
// не пересоздаваясь посреди перетаскивания.
Item {
    id: root

    // id активного рабочего стола на этом мониторе, QuickMenu и имя монитора (передаёт shell.qml)
    property int activeId: -1
    property var menu: null
    property var clockMenu: null
    property var statMenu: null
    property string screenName: ""
    property int screenHeight: 0

    readonly property int gap: 6
    // Двигать элементы можно только в режиме редактирования (BarEditMode.qml)
    readonly property bool editing: Settings.barEditing
    readonly property var zones: ["left", "center", "right"]
    // Зона по умолчанию для каждого элемента: сюда попадают новые и потерянные
    readonly property var defaultZone: ({
        logo: "left", workspaces: "left", clock: "center", media: "center", cava: "center",
        tray: "right",
        network: "right", bluetooth: "right", sound: "right", notifications: "right",
        ram: "right", cpu: "right", layout: "right", power: "right"
    })
    // Старый ключ «indicators» (все значки одним блоком) заменяется на четыре отдельных
    readonly property var legacyKeys: ({
        indicators: ["network", "bluetooth", "sound", "notifications"]
    })

    // Элементы по ключам: для расчёта позиций
    readonly property var slots: ({
        logo: logoSlot, workspaces: wsSlot, clock: clockSlot, media: mediaSlot, cava: cavaSlot, tray: traySlot,
        network: netSlot, bluetooth: btSlot, sound: sndSlot, notifications: ntfSlot,
        ram: ramSlot, cpu: cpuSlot, layout: layoutSlot, power: pwrSlot
    })

    // ---- Раскладка ----
    function parseList(s) {
        return s.split(",").map(x => x.trim()).filter(x => x.length > 0)
    }

    // Приводит сохранённую раскладку к корректной: без неизвестных и повторов, с недостающими
    function normalize(l) {
        const seen = {}
        const out = { left: [], center: [], right: [] }
        for (const z of zones)
            for (const k0 of l[z])
                for (const k of (legacyKeys[k0] ?? [k0]))
                    if (defaultZone[k] !== undefined && !seen[k]) { seen[k] = true; out[z].push(k) }
        for (const k of Object.keys(defaultZone))
            if (!seen[k]) out[defaultZone[k]].push(k)
        return out
    }

    readonly property var stored: normalize({
        left: parseList(Settings.barLeft),
        center: parseList(Settings.barCenter),
        right: parseList(Settings.barRight)
    })

    // Во время перетаскивания показываем предварительную раскладку, сохраняем при отпускании
    property var preview: null
    readonly property var layout: preview !== null ? preview : stored

    // ---- Группы значков ----
    // Значки справа можно собирать в «папки»: бросить один на другой, и они объединятся в одну
    // «таблетку»; потянуть значок из группы вниз, и он выйдет из неё. Группы хранятся в
    // Settings.indGroups: группы через "|", значки в группе через ",".
    readonly property var indOrder: ["network", "bluetooth", "sound", "notifications"]

    readonly property var groups: parseGroups(Settings.indGroups)

    function isInd(k) { return indOrder.indexOf(k) >= 0 }

    function parseGroups(s) {
        const seen = {}
        const res = []
        for (const g of s.split("|")) {
            const m = g.split(",").map(x => x.trim()).filter(k => isInd(k) && !seen[k])
            for (const k of m) seen[k] = true
            if (m.length > 0) res.push(m)
        }
        for (const k of indOrder) if (!seen[k]) res.push([k])
        return res
    }

    function serializeGroups(gs) { return gs.map(g => g.join(",")).join("|") }

    // Группа хранится в элементе своего первого значка; у остальных членов группы своего элемента нет
    function groupOf(leader) { return groups.find(g => g[0] === leader) }
    function followers(key) { const g = groupOf(key); return g ? g.slice(1) : [] }
    // Что реально показывать в группе: только включённые модули (Bluetooth ещё и если есть адаптер)
    function activeMembers(leader) {
        const g = groupOf(leader)
        if (!g) return []
        return g.filter(m => Settings.moduleOn(m) && (m !== "bluetooth" || SysState.hasBluetooth))
    }

    // У группы настройки есть только у «Сети»
    function openSettings(key) {
        const g = groupOf(key)
        Settings.barModuleClicked(g && g.indexOf("network") >= 0 ? "network" : key)
    }

    // ---- Позиции ----
    function isVisible(k) { return slots[k].visible }
    function naturalWidthOf(k) { return slots[k].width }

    // Все три зоны раньше раскладывались независимо. Если их суммарная ширина
    // становилась больше ширины бара, зоны начинали пересекаться (особенно это
    // было заметно в режиме островов). Уменьшаем все элементы одинаково, чтобы
    // даже перегруженная раскладка оставалась неперекрывающейся.
    readonly property real layoutScale: {
        let required = 0
        for (const z of zones) {
            const visible = layout[z].filter(isVisible)
            for (const k of visible) required += naturalWidthOf(k)
            if (visible.length > 1) required += gap * (visible.length - 1)
        }
        // Оставляем небольшой зазор и между соседними зонами. Эти зазоры
        // используются ниже при ограничении центральной зоны.
        const occupied = zones.filter(z => layout[z].some(isVisible))
        if (occupied.length > 1) required += gap * (occupied.length - 1)
        if (layout.left.some(isVisible)) required += edgeOf(layout.left.find(isVisible))
        if (layout.right.some(isVisible)) {
            const right = layout.right.filter(isVisible)
            required += edgeOf(right[right.length - 1])
        }
        return required > 0 && width > 0 ? Math.min(1, width / required) : 1
    }

    function widthOf(k) { return naturalWidthOf(k) * layoutScale }
    // Крайним круглым элементам нужен небольшой отступ, квадратикам столов побольше
    function edgeOf(k) { return k === "logo" || k === "power" || indOrder.indexOf(k) >= 0 ? 4 : 10 }

    // ---- Острова ----
    // В стиле «острова» у каждой непустой зоны своя «таблетка» (BarIsland): она охватывает видимые
    // элементы зоны с теми же отступами, что и у краёв сплошного бара. Границы считаются по той же
    // раскладке, что и позиции, поэтому острова двигаются вместе с элементами при перетаскивании.
    readonly property bool islands: Settings.islands

    function zoneSpan(zone) {
        const items = layout[zone].filter(isVisible)
        if (items.length === 0) return null
        const first = items[0]
        const last = items[items.length - 1]
        // Центр по умолчанию — часы, у них уже есть свои поля, поэтому отступ острова меньше
        const padL = (zone === "center" ? 4 : edgeOf(first)) * layoutScale
        const padR = (zone === "center" ? 4 : edgeOf(last)) * layoutScale
        const x0 = layoutX(first) - padL
        const x1 = layoutX(last) + widthOf(last) + padR
        return { x: x0, w: x1 - x0 }
    }

    BarIsland { id: leftIsland;   span: root.islands ? root.zoneSpan("left") : null }
    BarIsland { id: centerIsland; span: root.islands ? root.zoneSpan("center") : null }
    BarIsland { id: rightIsland;  span: root.islands ? root.zoneSpan("right") : null }
    // Нужны shell.qml для маски кликов (между островами клики идут в окна под баром)
    readonly property var islandItems: [leftIsland, centerIsland, rightIsland]

    function layoutX(key) {
        const L = layout
        const left = L.left.filter(isVisible)
        const center = L.center.filter(isVisible)
        const right = L.right.filter(isVisible)

        let i = left.indexOf(key)
        if (i >= 0) {
            let x = edgeOf(left[0]) * layoutScale
            for (let j = 0; j < i; j++) x += widthOf(left[j]) + gap
            return x
        }

        i = right.indexOf(key)
        if (i >= 0) {
            let x = width - edgeOf(right[right.length - 1]) * layoutScale
            for (let j = right.length - 1; j >= i; j--) {
                x -= widthOf(right[j])
                if (j > i) x -= gap
            }
            return x
        }

        i = center.indexOf(key)
        if (i < 0) return 0
        let total = gap * (center.length - 1)
        for (const k of center) total += widthOf(k)
        // Центрируем среднюю зону, но не даём ей пересечь левую или правую,
        // если одна из боковых зон заметно шире другой.
        const leftEnd = left.length > 0
            ? edgeOf(left[0]) * layoutScale + left.reduce((n, k) => n + widthOf(k), 0)
                + gap * Math.max(0, left.length - 1) + gap
            : 0
        const rightStart = right.length > 0
            ? width - edgeOf(right[right.length - 1]) * layoutScale
                - right.reduce((n, k) => n + widthOf(k), 0)
                - gap * Math.max(0, right.length - 1) - gap
            : width
        let x = Math.max(leftEnd, Math.min((width - total) / 2, rightStart - total))
        for (let j = 0; j < i; j++) x += widthOf(center[j]) + gap
        return x
    }

    // ---- Подсказки при перетаскивании ----
    // Зона, в которую попадёт перетаскиваемый элемент: те же трети бара, что и в dragMoved
    readonly property string dragZone: {
        if (addX >= 0) return zoneAt(addX)
        if (dragKey === "" || dragOut || dragAway) return ""
        const c = dragX + widthOf(dragKey) / 2
        return c < width / 3 ? "left" : c > width * 2 / 3 ? "right" : "center"
    }
    function zoneAt(x) { return x < width / 3 ? "left" : x > width * 2 / 3 ? "right" : "center" }

    // ---- Добавление модуля перетаскиванием из панели ----
    // Курсор над баром с модулем из панели (в координатах бара); -1 — не над баром
    property real addX: -1

    // Расстояние точки экрана от того края, у которого стоит бар
    function fromEdge(y) { return Settings.atBottom ? screenHeight - y : y }
    function overBar(y) { return fromEdge(y) >= 0 && fromEdge(y) <= Settings.barGap + Settings.barHeight + 4 }

    // Номер места в зоне: после последнего видимого соседа, чей центр левее x
    function insertIndex(list, x) {
        let at = 0
        for (let j = 0; j < list.length; j++)
            if (isVisible(list[j]) && layoutX(list[j]) + widthOf(list[j]) / 2 < x) at = j + 1
        return at
    }

    // Где нарисовать черту вставки
    function insertX(x) {
        const list = layout[zoneAt(x)].filter(isVisible)
        if (list.length === 0)
            return zoneAt(x) === "left" ? 4 : zoneAt(x) === "right" ? width - 6 : width / 2
        const at = insertIndex(list, x)
        return at < list.length ? layoutX(list[at]) - gap / 2 - 1
                                : layoutX(list[at - 1]) + widthOf(list[at - 1]) + gap / 2 - 1
    }

    function addModule(key, x) {
        const L = {}
        for (const z of zones) L[z] = stored[z].slice()

        // Значок встаёт отдельно, а не в группу, где был до выключения
        if (isInd(key)) {
            const next = []
            for (const g of groups) {
                if (g.indexOf(key) < 0) { next.push(g); continue }
                const rest = g.filter(m => m !== key)
                // Если добавляемый был первым в группе, остаток занимает его место
                if (rest.length > 0 && g[0] === key) {
                    for (const z of zones) {
                        L[z] = L[z].filter(k => k !== rest[0])
                        const i = L[z].indexOf(g[0])
                        if (i >= 0) L[z].splice(i + 1, 0, rest[0])
                    }
                }
                if (rest.length > 0) next.push(rest)
                next.push([key])
            }
            Settings.indGroups = serializeGroups(next)
        }

        for (const z of zones) L[z] = L[z].filter(k => k !== key)
        const target = L[zoneAt(x)]
        target.splice(insertIndex(target, x), 0, key)
        writeLayout(L)

        if (key === "logo") Settings.showLogo = true
        else Settings.setModule(key, true)
    }

    Connections {
        target: Settings
        function onBarAddMoved(key, x, y) {
            if (root.screenName !== Settings.barEditMonitor) return
            root.addX = root.overBar(y) ? Math.max(0, Math.min(root.width, x - Settings.barEdge)) : -1
            const z = root.addX >= 0 ? root.zoneAt(root.addX) : ""
            Settings.barAddHint = z === "left" ? "Встанет слева" : z === "right" ? "Встанет справа"
                                : z === "center" ? "Встанет по центру" : ""
        }
        function onBarAddDropped(key, x, y) {
            if (root.screenName !== Settings.barEditMonitor) return
            root.addX = -1
            Settings.barAddHint = ""
            if (root.overBar(y))
                root.addModule(key, Math.max(0, Math.min(root.width, x - Settings.barEdge)))
        }
    }

    // Черта там, куда встанет модуль из панели
    Rectangle {
        visible: root.addX >= 0
        x: visible ? Math.max(0, Math.min(root.width - width, root.insertX(root.addX))) : 0
        y: 1
        z: 12
        width: 3
        height: root.height - 2
        color: Colors.text
    }

    readonly property var indNames: ({
        network: "Сеть", bluetooth: "Bluetooth", sound: "Звук", notifications: "Уведомления"
    })
    // Что произойдёт, если отпустить сейчас: этот текст показывает панель в BarEditMode
    readonly property string dragHint: {
        if (dragKey === "") return ""
        if (dragOut) return "Отпустите, чтобы убрать из бара"
        if (dragAway) return "Сюда нельзя: элемент вернётся на место"
        if (mergeTarget !== "") return "Отпустите, чтобы объединить со значком «" + indNames[mergeTarget] + "»"
        if (mergeCand !== "") return "Задержите, чтобы объединить со значком «" + indNames[mergeCand] + "»"
        return dragZone === "left" ? "Встанет слева" : dragZone === "right" ? "Встанет справа" : "Встанет по центру"
    }

    // У каждого монитора свой бар: подсказку пишет только тот, где тащат
    Binding {
        target: Settings
        property: "barDragHint"
        value: root.dragHint
        when: root.dragKey !== ""
    }

    // Три зоны: видны во время перетаскивания, выбранная подсвечена
    Repeater {
        model: root.zones

        Rectangle {
            required property string modelData
            required property int index
            readonly property bool current: root.dragZone === modelData

            visible: root.dragKey !== "" || root.addX >= 0
            x: index * root.width / 3 + 2
            y: 2
            z: -0.5
            width: root.width / 3 - 4
            height: root.height - 4
            radius: Settings.barRounded ? height / 2 : 0
            color: Qt.alpha(Colors.primary, current ? 0.28 : 0.06)
            border.width: 1
            border.color: Qt.alpha(Colors.text, current ? 0.7 : 0.25)
        }
    }

    // Место вставки: рамка там, куда элемент встанет после отпускания
    Rectangle {
        visible: root.dragKey !== "" && root.dragZone !== "" && root.mergeCand === ""
        x: visible ? root.layoutX(root.dragKey) : 0
        y: 1
        z: 9
        width: visible ? root.widthOf(root.dragKey) : 0
        height: root.height - 2
        radius: Settings.barRounded ? height / 2 : 0
        color: "transparent"
        border.width: 2
        border.color: Colors.text
        Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    }

    // Цель объединения: тонкая рамка, пока идёт пауза, затем яркая
    Rectangle {
        readonly property bool ready: root.mergeTarget !== ""
        visible: root.mergeCand !== ""
        x: visible ? root.layoutX(root.mergeCand) - 2 : 0
        y: 1
        z: 11
        width: visible ? root.widthOf(root.mergeCand) + 4 : 0
        height: root.height - 2
        radius: Settings.barRounded ? height / 2 : 0
        color: Qt.alpha(Colors.primary, ready ? 0.3 : 0)
        border.width: ready ? 2 : 1
        border.color: ready ? Colors.text : Qt.alpha(Colors.text, 0.5)
    }

    // ---- Перетаскивание ----
    property string dragKey: ""
    property real dragX: 0
    // Где в баре стояла мышь при нажатии и на каком расстоянии от левого края элемента
    // (grab < 0 — держать за середину)
    property real pointerX0: 0
    property real grab: 0
    // Над каким значком завис перетаскиваемый (mergeCand) и готов ли он к слиянию (mergeTarget)
    property string mergeCand: ""
    property string mergeTarget: ""
    // Элемент держат над складом (BarEditMode): при отпускании он уберётся
    property bool dragOut: false
    // Элемент не над баром и не над складом: при отпускании вернётся, где был
    property bool dragAway: false
    // Смещение перетаскиваемого элемента от бара по вертикали
    property real dragY: 0

    // Высота курсора в окне бара в момент нажатия
    property real pressY0: 0

    function beginDrag(slot, pressX, pressY) {
        pressY0 = pressY
        pointerX0 = layoutX(slot.key) + pressX
        grab = pressX
        dragX = layoutX(slot.key)
        mergeCand = ""
        mergeTarget = ""
        dragOut = false
        dragAway = false
        dragY = 0
        dragKey = slot.key
        preview = layout
    }

    // Правый клик по группе в режиме редактирования: все значки снова по отдельности,
    // на том же месте и в том же порядке
    function ungroup(leader) {
        const g = groupOf(leader)
        if (!g || g.length < 2) return

        const L = {}
        for (const z of zones) L[z] = stored[z].filter(k => k === leader || g.indexOf(k) < 0)
        const z = zones.find(z => L[z].indexOf(leader) >= 0)
        if (z !== undefined) L[z].splice(L[z].indexOf(leader) + 1, 0, ...g.slice(1))

        const next = []
        for (const other of groups) {
            if (other[0] === leader) for (const m of other) next.push([m])
            else next.push(other)
        }
        writeLayout(L)
        Settings.indGroups = serializeGroups(next)
    }

    // Лежит ли точка (x в координатах бара, distance — от края экрана с баром) над панелью редактирования (складом).
    // Панель есть только на мониторе, где открыта панель редактирования; размеры те же, что в BarEditMode
    function overRemoveZone(x, distance) {
        if (screenName !== Settings.barEditMonitor) return false
        const screenWidth = width + 2 * Settings.barEdge
        const cardWidth = Math.min(screenWidth - 48, 720)
        const barEnd = Settings.barHeight + Settings.barGap
        return Math.abs(x - width / 2) <= cardWidth / 2
            && distance >= barEnd + 4 && distance <= barEnd + 12 + Settings.barCardHeight
    }

    function dragMoved(tx, ty) {
        if (dragKey === "") return

        const w = widthOf(dragKey)
        const distance = fromEdge(Settings.barY(screenHeight) + pressY0 + ty)
        const onBar = distance <= Settings.barGap + Settings.barHeight + 4
        // На баре элемент держится в его строке и границах, вне бара свободно идёт за курсором
        dragX = onBar ? Math.max(0, Math.min(width - w, pointerX0 + tx - grab)) : pointerX0 + tx - grab
        dragY = onBar ? 0 : ty
        const c = dragX + w / 2

        // Курсор над складом: раскладку не трогаем, при отпускании элемент уберётся из бара.
        // Просто увести мимо бара и склада ничего не удаляет
        dragOut = overRemoveZone(pointerX0 + tx, distance)
        dragAway = !onBar && !dragOut
        // Неверное место: предварительную раскладку возвращаем к сохранённой
        if (dragAway) preview = stored
        if (dragOut || dragAway) {
            if (mergeCand !== "") {
                mergeCand = ""
                mergeTarget = ""
                mergeTimer.stop()
            }
            return
        }

        // Завис над другим значком: пока он там, порядок не меняем, а через паузу готовим слияние
        let cand = ""
        if (isInd(dragKey)) {
            for (const k of indOrder) {
                if (k === dragKey || !groupOf(k) || !isVisible(k)) continue
                const half = Math.max(8, widthOf(k) * 0.35)
                if (Math.abs(c - (layoutX(k) + widthOf(k) / 2)) < half) cand = k
            }
        }
        if (cand !== "") {
            if (cand !== mergeCand) {
                mergeCand = cand
                mergeTarget = ""
                mergeTimer.restart()
            }
            return
        }
        if (mergeCand !== "") {
            mergeCand = ""
            mergeTarget = ""
            mergeTimer.stop()
        }

        // Зона по центру перетаскиваемого элемента: треть бара слева, в середине, справа
        const zone = c < width / 3 ? "left" : c > width * 2 / 3 ? "right" : "center"

        // Группа значков переезжает целиком: остальные её члены встают следом за первым
        const fol = followers(dragKey)
        const next = {}
        for (const z of zones) next[z] = layout[z].filter(k => k !== dragKey && fol.indexOf(k) < 0)

        // Куда вставить: после последнего видимого соседа, чей центр левее
        let at = 0
        const others = next[zone]
        for (let j = 0; j < others.length; j++) {
            if (isVisible(others[j]) && layoutX(others[j]) + widthOf(others[j]) / 2 < c) at = j + 1
        }
        others.splice(at, 0, dragKey, ...fol)

        if (JSON.stringify(next) !== JSON.stringify(layout)) preview = next
    }

    function writeLayout(L) {
        Settings.barLeft = L.left.join(",")
        Settings.barCenter = L.center.join(",")
        Settings.barRight = L.right.join(",")
    }

    // Бросили на значок: группа key вливается в группу target и встаёт сразу после неё
    function merge(key, target) {
        const gs = parseGroups(Settings.indGroups)
        const ga = gs.find(g => g[0] === key)
        const gt = gs.find(g => g[0] === target)
        if (!ga || !gt) return
        const next = gs.filter(g => g !== ga).map(g => g === gt ? g.concat(ga) : g)

        const L = {}
        for (const z of zones) L[z] = stored[z].filter(k => ga.indexOf(k) < 0)
        const tz = zones.find(z => L[z].indexOf(target) >= 0)
        if (tz !== undefined) L[tz].splice(L[tz].indexOf(target) + 1, 0, ...ga)

        Settings.indGroups = serializeGroups(next)
        writeLayout(L)
    }

    function endDrag() {
        if (dragKey === "") return
        const key = dragKey
        const target = mergeTarget
        const p = preview
        const out = dragOut
        const away = dragAway
        const members = [key].concat(followers(key))
        mergeTimer.stop()
        dragKey = ""
        mergeCand = ""
        mergeTarget = ""
        dragOut = false
        dragAway = false
        preview = null

        if (away) return
        if (target !== "") {
            merge(key, target)
            return
        }
        if (out) {
            for (const m of members) {
                if (m === "logo") Settings.showLogo = false
                else Settings.setModule(m, false)
            }
            return
        }
        if (p !== null && JSON.stringify(p) !== JSON.stringify(stored)) writeLayout(p)
    }

    // Пауза над значком: после неё он «раскрывается» для слияния
    Timer {
        id: mergeTimer
        interval: 400
        onTriggered: if (root.mergeCand !== "") root.mergeTarget = root.mergeCand
    }

    SystemClock { id: clock; precision: Settings.clockTicksSeconds ? SystemClock.Seconds : SystemClock.Minutes }

    // Кнопка с логотипом: открывает панель, как SUPER+S
    BarSlot {
        id: logoSlot
        key: "logo"
        host: root
        visible: Settings.showLogo

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Settings.barHeight - 8
            height: width
            radius: Settings.barRounded ? width / 2 : 0
            color: buttonMouse.containsMouse ? Qt.alpha(Colors.text, 0.18) : "transparent"

            // Значок — глиф Nerd Font (U+F303), тот же, что в терминале.
            // Нужен установленный шрифт Symbols Nerd Font; без него Qt ищет глиф в других шрифтах
            Text {
                anchors.centerIn: parent
                text: ""
                color: Colors.text
                font.family: "Symbols Nerd Font"
                font.pixelSize: Math.round(Settings.barHeight * 0.55)
            }

            MouseArea {
                id: buttonMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Quickshell.execDetached(["quickshell", "ipc", "call", "panel", "toggle"])
            }
        }
    }

    // Рабочие столы: режим и вид задаются в Style -> Бар (см. Workspaces.qml)
    BarSlot {
        id: wsSlot
        key: "workspaces"
        host: root
        visible: Settings.moduleOn("workspaces")

        Workspaces {
            anchors.verticalCenter: parent.verticalCenter
            activeId: root.activeId
        }
    }

    // Часы
    BarSlot {
        id: clockSlot
        key: "clock"
        host: root
        visible: Settings.moduleOn("clock")

        // Клик открывает меню часов (ClockMenu.qml)
        Rectangle {
            id: clockButton
            anchors.verticalCenter: parent.verticalCenter
            width: clockText.implicitWidth + 20
            height: Settings.barHeight - 8
            radius: Settings.barRounded ? height / 2 : 0
            color: clockMouse.containsMouse
                   || (root.clockMenu !== null && root.clockMenu.shown && root.clockMenu.monitor === root.screenName)
                   ? Qt.alpha(Colors.text, 0.18) : "transparent"

            Text {
                id: clockText
                anchors.centerIn: parent
                color: Colors.text
                font.family: Settings.uiFontFamily
                font.pixelSize: Math.round(Settings.barHeight * 0.5)
                text: Qt.formatDateTime(clock.date, Settings.clockFormat)
            }

            MouseArea {
                id: clockMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    const left = clockButton.mapToItem(null, 0, 0).x
                    const right = clockButton.mapToItem(null, clockButton.width, 0).x
                    root.clockMenu?.toggle(root.screenName, (left + right) / 2, left, right - left)
                }
            }
        }
    }

    // Название играющего трека (BarMedia.qml): виден, только когда что-то играет или стоит на паузе
    BarSlot {
        id: mediaSlot
        key: "media"
        host: root
        visible: Settings.moduleOn("media") && mediaLoader.item !== null && mediaLoader.item.shown

        Loader {
            id: mediaLoader
            anchors.verticalCenter: parent.verticalCenter
            source: "BarMedia.qml"
        }
    }

    // Cava: столбики-эквалайзер (BarCava.qml), виден, только если cava установлена
    BarSlot {
        id: cavaSlot
        key: "cava"
        host: root
        visible: Settings.moduleOn("cava") && cavaLoader.item !== null && cavaLoader.item.shown

        Loader {
            id: cavaLoader
            anchors.verticalCenter: parent.verticalCenter
            source: "BarCava.qml"
        }
    }

    // Трей: значки приложений (BarTray.qml), виден, только если в трее что-то есть
    BarSlot {
        id: traySlot
        key: "tray"
        host: root
        visible: Settings.moduleOn("tray") && trayLoader.item !== null && trayLoader.item.count > 0

        Loader {
            id: trayLoader
            anchors.verticalCenter: parent.verticalCenter
            source: "BarTray.qml"
        }
    }

    // Значки справа: сеть, Bluetooth, звук, уведомления. Каждый можно выключить, а соседние —
    // объединять в группы (Style -> Бар); группа — одна «таблетка» (см. BarIndicators.qml).
    // Четыре одинаковых элемента: группа живёт в элементе своего первого модуля.
    BarSlot {
        id: netSlot
        key: "network"
        host: root
        visible: root.activeMembers("network").length > 0

        BarIndicators {
            anchors.verticalCenter: parent.verticalCenter
            menu: root.menu
            screenName: root.screenName
            modules: root.activeMembers("network")
        }
    }

    BarSlot {
        id: btSlot
        key: "bluetooth"
        host: root
        visible: root.activeMembers("bluetooth").length > 0

        BarIndicators {
            anchors.verticalCenter: parent.verticalCenter
            menu: root.menu
            screenName: root.screenName
            modules: root.activeMembers("bluetooth")
        }
    }

    BarSlot {
        id: sndSlot
        key: "sound"
        host: root
        visible: root.activeMembers("sound").length > 0

        BarIndicators {
            anchors.verticalCenter: parent.verticalCenter
            menu: root.menu
            screenName: root.screenName
            modules: root.activeMembers("sound")
        }
    }

    BarSlot {
        id: ntfSlot
        key: "notifications"
        host: root
        visible: root.activeMembers("notifications").length > 0

        BarIndicators {
            anchors.verticalCenter: parent.verticalCenter
            menu: root.menu
            screenName: root.screenName
            modules: root.activeMembers("notifications")
        }
    }

    // Память и загрузка процессора (BarStat.qml, данные: state/SysStats.qml)
    BarSlot {
        id: ramSlot
        key: "ram"
        host: root
        visible: Settings.moduleOn("ram")

        BarStat {
            anchors.verticalCenter: parent.verticalCenter
            kind: "ram"
            menu: root.statMenu
            screenName: root.screenName
        }
    }

    BarSlot {
        id: cpuSlot
        key: "cpu"
        host: root
        visible: Settings.moduleOn("cpu")

        BarStat {
            anchors.verticalCenter: parent.verticalCenter
            kind: "cpu"
            menu: root.statMenu
            screenName: root.screenName
        }
    }

    // Текущая раскладка клавиатуры (state/KeyboardState.qml): клик переключает на следующую
    BarSlot {
        id: layoutSlot
        key: "layout"
        host: root
        visible: Settings.moduleOn("layout") && KeyboardState.code !== ""

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: layoutText.implicitWidth + 16
            height: Settings.barHeight - 8
            radius: Settings.barRounded ? height / 2 : 0
            color: layoutMouse.containsMouse ? Qt.alpha(Colors.text, 0.18) : "transparent"

            Text {
                id: layoutText
                anchors.centerIn: parent
                text: KeyboardState.code
                color: Colors.text
                font.family: Settings.uiFontFamily
                font.pixelSize: Math.round(Settings.barHeight * 0.45)
                font.bold: true
            }

            MouseArea {
                id: layoutMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"])
            }
        }
    }

    // Кнопка выхода: открывает страницу System в панели (сон, перезагрузка, выключение)
    BarSlot {
        id: pwrSlot
        key: "power"
        host: root
        visible: Settings.moduleOn("power")

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Settings.barHeight - 8
            height: width
            radius: Settings.barRounded ? width / 2 : 0
            color: powerMouse.containsMouse ? Qt.alpha(Colors.text, 0.18) : "transparent"

            // Глиф Nerd Font «sign-out» (U+F08B)
            Text {
                anchors.centerIn: parent
                text: "\uf08b"
                color: Colors.text
                font.family: "Symbols Nerd Font"
                font.pixelSize: Math.round(Settings.barHeight * 0.5)
            }

            MouseArea {
                id: powerMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Quickshell.execDetached(["quickshell", "ipc", "call", "panel", "system"])
            }
        }
    }
}
