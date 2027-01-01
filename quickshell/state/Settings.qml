pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import ".."

Singleton {
    property alias barColor: adapter.barColor
    property alias uiFont: adapter.uiFont
    property alias monoFont: adapter.monoFont
    property alias barSize: adapter.barSize
    property alias showLogo: adapter.showLogo
    property alias barRounded: adapter.barRounded
    property alias barStyle: adapter.barStyle
    property alias barAttached: adapter.barAttached
    property alias barPosition: adapter.barPosition
    property alias barZones: adapter.barZones
    property alias statStyle: adapter.statStyle
    property alias netStyle: adapter.netStyle
    property alias cpuStyle: adapter.cpuStyle
    property alias ramStyle: adapter.ramStyle
    property alias cpuLabel: adapter.cpuLabel
    property alias ramLabel: adapter.ramLabel
    property alias cpuShowTemp: adapter.cpuShowTemp
    property alias ramValue: adapter.ramValue
    property alias uiRounded: adapter.uiRounded
    property alias panelStyle: adapter.panelStyle
    property alias wsMode: adapter.wsMode
    property alias barLeft: adapter.barLeft
    property alias barCenter: adapter.barCenter
    property alias barRight: adapter.barRight
    property alias barOff: adapter.barOff
    property alias indGroups: adapter.indGroups
    property alias dnd: adapter.dnd
    property alias clockSeconds: adapter.clockSeconds
    property alias clock24: adapter.clock24
    property alias clockDate: adapter.clockDate
    property alias clockCustom: adapter.clockCustom
    property alias mediaSource: adapter.mediaSource
    property alias blobBorder: adapter.blobBorder
    property alias barGlass: adapter.barGlass
    property alias glassRefraction: adapter.glassRefraction
    property alias glassBlur: adapter.glassBlur
    property alias glassTint: adapter.glassTint
    property alias updateAutoCheck: adapter.updateAutoCheck
    property alias updateAutoRice: adapter.updateAutoRice
    property alias updateInterval: adapter.updateInterval
    property alias recordingMode: adapter.recordingMode

    // Стекло на баре; стиль «рамка» рисуется своим шейдером, там его нет
    readonly property bool glass: barGlass && !blob
    // Непрозрачность фона меню: у стекла сквозь него видны размытые окна. Должна оставаться выше ignore_alpha
    // из правила слоя rice-menu (conf/rules.lua), иначе Hyprland перестанет размывать
    function menuAlpha(normal) { return glass ? 0.6 + glassTint * 0.003 : normal }
    // Текущие обои (их путь пишет matugen/wallpaper-sync.sh): стекло преломляет их копию
    readonly property string wallpaperPath: wallpaperCache.text().trim()
    FileView {
        id: wallpaperCache
        path: Quickshell.env("HOME") + "/.cache/current-wallpaper"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }

    // Формат часов в баре (Qt.formatDateTime): свой, если задан, иначе из настроек часов
    readonly property string clockFormat: {
        if (clockCustom !== "") return clockCustom
        const time = clock24 ? (clockSeconds ? "HH:mm:ss" : "HH:mm")
                             : (clockSeconds ? "h:mm:ss AP" : "h:mm AP")
        const date = clockDate === "short" ? "d MMM"
                   : clockDate === "weekday" ? "ddd, d MMM"
                   : clockDate === "numeric" ? "ddd dd.MM"
                   : ""
        return date !== "" ? date + "  " + time : time
    }
    // Нужно ли часам тикать каждую секунду
    readonly property bool clockTicksSeconds: clockCustom !== "" ? clockCustom.indexOf("s") >= 0 : clockSeconds

    // Отступ бара от боковых краёв экрана (его используют shell.qml и QuickMenu)
    readonly property int barSideMargin: 16
    // Стиль «острова»: у бара нет общей подложки, у каждой зоны (слева, по центру, справа) своя «таблетка»
    readonly property bool islands: barStyle === "islands"
    // Стиль «рамка»: сторона бара становится толстой стороной рамки экрана, а меню вырастают из неё одной формой
    // (blob/BlobFrame.qml). Это один из вариантов стиля бара, поэтому с «Сплошной» и «Острова» не конфликтует
    readonly property bool blob: barStyle === "frame"
    // Положение самого бара: «Плавающий» добавляет отступы, «К краям экрана» убирает их, в том числе у островов
    // (они прижимаются к кромке экрана, форма влияет только на скругление).
    readonly property bool attached: barAttached
    readonly property int barEdge: attached ? 0 : barSideMargin
    // Край экрана, у которого стоит бар, и отступ бара от этого края. Меню и уведомления открываются с той же стороны.
    // «Начало» и «конец» бара: у горизонтального это лево и право, у вертикального — верх и низ
    // (поэтому barLeft и barRight у бокового бара означают верхнюю и нижнюю зоны)
    readonly property bool atBottom: barPosition === "bottom"
    readonly property bool atLeft: barPosition === "left"
    readonly property bool atRight: barPosition === "right"
    readonly property bool vertical: atLeft || atRight
    readonly property int barGap: attached ? 0 : 8
    // Толщина бара. Боковой шире: часы и значения в нём должны помещаться по ширине
    readonly property int barThickness: vertical ? barHeight + 10 : barHeight
    // Толщина стороны рамки в стиле «рамка»: бар и поровну отступа с двух сторон («К краям экрана» отступов не даёт)
    readonly property int blobStrip: barThickness + 2 * barGap
    // Толщина рамки на стороне edge: на стороне бара полоса бара, на остальных blobBorder
    function blobInset(side) { return barPosition === side ? blobStrip : blobBorder }
    // Ближе стольких пикселей к боковой рамке панель меню прижимается к ней вплотную и сливается с ней (иначе остаётся узкая щель)
    readonly property int blobSnap: 48

    // Где стоит бар на экране screenWidth × screenHeight
    function barGeometry(screenWidth, screenHeight) {
        if (vertical)
            return Qt.rect(atRight ? screenWidth - barGap - barThickness : barGap, barEdge,
                           barThickness, screenHeight - 2 * barEdge)
        return Qt.rect(barEdge, atBottom ? screenHeight - barGap - barThickness : barGap,
                       screenWidth - 2 * barEdge, barThickness)
    }
    // Отрезок, который элемент бара занимает вдоль бара (в координатах экрана): из него вырастают меню
    function barSpan(item) {
        const a = item.mapToItem(null, 0, 0)
        const b = item.mapToItem(null, item.width, item.height)
        const start = vertical ? a.y : a.x
        const length = (vertical ? b.y : b.x) - start
        return { start: start, length: length, center: start + length / 2 }
    }

    // Заливка кнопок, плиток и строк вместо обводки: оттенок от цвета текста,
    // поэтому в тёмной теме светлее фона карточки, в светлой темнее
    // Тёмный текст на светлом фоне даёт слабый контраст, поэтому в светлой теме заливка сильнее
    // Цвета элементов бара. Фон бара выбирается отдельно (barColor), поэтому цвет темы на нём может не читаться
    // (например, белый на светло-сером в монохроме): тогда берётся тёмный или светлый, что контрастнее
    function luminance(c) {
        const lin = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
        return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)
    }
    function contrast(a, b) {
        const x = luminance(a), y = luminance(b)
        return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05)
    }
    // У слабо окрашенного стекла цвет бара почти не виден, и контраст считается по тёмному (или светлому) фону темы
    readonly property color barBg: glass && glassTint < 50 ? Colors.surface : (Colors[barColor] ?? Colors.primaryContainer)
    readonly property color barText: contrast(Colors.text, barBg) >= 4.5 ? Colors.text
        : luminance(barBg) > 0.18 ? "#111111" : "#f2f2f2"
    readonly property color barAccent: contrast(Colors.primary, barBg) >= 2 ? Colors.primary : barText
    readonly property color barAccentText: contrast(Colors.textOnPrimary, barAccent) >= 3 ? Colors.textOnPrimary : barBg

    readonly property bool lightTheme: Colors.surface.hslLightness > 0.5
    readonly property color fill: Qt.tint(Colors.surfaceContainer, Qt.alpha(Colors.text, lightTheme ? 0.16 : 0.10))
    // Выбранная строка или пункт под курсором: нейтральная, сильнее наведения, без акцентного цвета
    readonly property color fillActive: Qt.tint(Colors.surfaceContainer, Qt.alpha(Colors.text, lightTheme ? 0.32 : 0.24))
    readonly property color fillHover: Qt.tint(Colors.surfaceContainer, Qt.alpha(Colors.text, lightTheme ? 0.25 : 0.17))

    // Форма интерфейса (панель, меню, уведомления, плитки, кнопки, ползунки) не зависит от формы бара.
    // Радиус любого такого элемента — Settings.r(радиус), в прямом режиме он 0. Форму самого бара задаёт barRounded.
    function r(radius) { return uiRounded ? radius : 0 }

    // Открыт ли режим редактирования бара (BarEditMode.qml); в файл не сохраняется
    property bool barEditing: false
    // Что произойдёт, если отпустить перетаскиваемый элемент бара; в файл не сохраняется
    property string barDragHint: ""
    // Перетаскивание выключенного модуля из панели в бар: координаты от левого верхнего угла экрана.
    // barAddHint — куда он встанет (пишет BarItems), пусто — здесь отпускать некуда
    signal barAddMoved(string key, real x, real y)
    signal barAddDropped(string key, real x, real y)
    property string barAddHint: ""
    // Монитор с панелью редактирования и место, которое она занимает на экране
    property string barEditMonitor: ""
    property rect barCardRect: Qt.rect(0, 0, 0, 0)
    // Клик по модулю на баре в режиме редактирования
    signal barModuleClicked(string id)

    // Включён ли модуль бара (выключенные перечислены в barOff)
    function moduleOn(key) { return barOff.split(",").indexOf(key) < 0 }
    function setModule(key, on) {
        const list = barOff.split(",").filter(x => x !== "" && x !== key)
        if (!on) list.push(key)
        barOff = list.join(",")
    }

    // Вид показателя CPU или памяти: "text", "gauge" (кольцо) или "bar" (сегментная полоска).
    // Свой выбор модуля (cpuStyle, ramStyle), а пока он пуст — общий statStyle, как было до страниц настроек модулей
    function statMode(kind) {
        const own = kind === "ram" ? ramStyle : cpuStyle
        return own !== "" ? own : statStyle
    }
    function setStatMode(kind, mode) {
        if (kind === "ram") ramStyle = mode
        else cpuStyle = mode
    }
    // Что стоит перед значением в видах «Текст» и «Полоса»: "icon" — значок, "text" — подпись (cpu, ram), "none" — ничего
    function statLabel(kind) { return kind === "ram" ? ramLabel : cpuLabel }
    function setStatLabel(kind, label) {
        if (kind === "ram") ramLabel = label
        else cpuLabel = label
    }

    // Высота бара по выбранному размеру; остальные элементы бара считаются от неё
    readonly property int barHeight: barSize === "medium" ? 32 : barSize === "large" ? 40 : 26

    // Шрифт бара и панели: пока шрифт не выбран, берётся системный sans-serif из fontconfig
    readonly property string uiFontFamily: adapter.uiFont !== "" ? adapter.uiFont : "sans-serif"

    FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/settings.json"
        // Читаем файл сразу, до создания бара: иначе первые кадры идут со значениями по умолчанию
        // (скруглённый бар с отступами), и только потом подтягиваются сохранённые
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()

        JsonAdapter {
            id: adapter
            property string barColor: "primaryContainer"
            property string uiFont: ""
            property string monoFont: "JetBrains Mono"
            property string barSize: "small"
            property bool showLogo: true
            // Форма бара: true — скруглённый «таблеткой» с отступами, false — прямой и во всю ширину экрана
            property bool barRounded: true
            // Стиль бара: "solid" — одна общая подложка, "islands" — отдельная «таблетка» на каждую зону,
            // "frame" — бар как сторона рамки экрана, из которой вырастают меню
            property string barStyle: "solid"
            // Сплошной бар прижат к краям экрана (без отступов), независимо от скругления элементов
            property bool barAttached: false
            // Край экрана для бара: "top", "bottom", "left" или "right"
            property string barPosition: "top"
            // Число зон бара: 3 — начало, центр и конец; 2 — только начало и конец
            property int barZones: 3
            // Вид CPU и памяти в баре по умолчанию: "text" — значок и значение, "gauge" — кольцо-«спидометр» без стрелки,
            // "bar" — сегментная полоска. Пока у модуля нет своего выбора (cpuStyle, ramStyle), берётся этот
            property string statStyle: "text"
            // Вид модуля «Сеть» в баре: "icon" — значок, "speed" — скорость ↓ ↑, "both" — значок и скорость
            property string netStyle: "icon"
            // Свой вид модуля: "" — как statStyle, иначе "text", "gauge" или "bar"
            property string cpuStyle: ""
            property string ramStyle: ""
            // Подпись перед значением в видах «Текст» и «Полоса»: "icon", "text" или "none"
            property string cpuLabel: "icon"
            property string ramLabel: "icon"
            // Температура рядом с загрузкой CPU (показывается, пока датчик найден)
            property bool cpuShowTemp: true
            // Значение памяти: "gb" — занято в ГиБ, "pct" — процент от всей
            property string ramValue: "gb"
            // Форма остального интерфейса: true — скруглённый, false — прямой (не зависит от формы бара)
            property bool uiRounded: true
            // Главное меню: "classic" — компактный список, "sidebar" — боковая навигация
            property string panelStyle: "sidebar"
            // Рабочие столы в баре: "used" — только используемые, "5" — 1–5, "10" — 1–10
            property string wsMode: "used"
            // Раскладка бара: ключи элементов через запятую по зонам (logo, workspaces, clock, media, cava, tray, network, bluetooth, sound, notifications, ram, cpu, layout, power)
            property string barLeft: "logo,workspaces"
            property string barCenter: "clock"
            property string barRight: "network,bluetooth,sound,notifications"
            // Выключенные модули бара через запятую (workspaces, clock, media, cava, tray, network, bluetooth, sound, notifications)
            property string barOff: ""
            // Группы значков справа: группы через "|", модули в группе через ",".
            // Модули идут в порядке network, bluetooth, sound, notifications; группа — одна «таблетка»
            property string indGroups: "network,bluetooth,sound,notifications"
            // Режим «не беспокоить»: всплывающие уведомления не показываются (срочные показываются)
            property bool dnd: false
            // Часы в баре: секунды, 24-часовой формат, дата ("none", "short", "weekday", "numeric"), свой формат (пусто — не используется)
            property bool clockSeconds: false
            property bool clock24: true
            property string clockDate: "none"
            property string clockCustom: ""
            // Источник трека для бара и плеера: пусто — «авто», иначе приложение (desktopEntry или имя плеера, см. media/MediaState.qml)
            property string mediaSource: ""
            // Стиль бара «рамка»: толщина рамки на трёх остальных сторонах экрана, пиксели (0 — только бар и скруглённые углы)
            property int blobBorder: 8
            // «Жидкое стекло» на сплошном баре и островах; сила преломления, размытие и насыщенность цветом бара: 0–100
            property bool barGlass: false
            property int glassRefraction: 50
            property int glassBlur: 20
            property int glassTint: 35
            // Обновления: по умолчанию только автоматическая проверка, без установки пакетов
            property bool updateAutoCheck: false
            property bool updateAutoRice: false
            property string updateInterval: "daily"
            property string recordingMode: "auto"
        }
    }
}
