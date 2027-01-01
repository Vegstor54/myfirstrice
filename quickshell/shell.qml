import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick

ShellRoot {
    UpdateDaemon {}
    Panel {
        id: mainPanel
        onLauncherRequested: appLauncher.toggle()
        onShownChanged: if (shown) appLauncher.close()
    }
    AppLauncher {
        id: appLauncher
        blocked: mainPanel.closeLocked
        onOpening: mainPanel.close()
        onOpenBlocked: mainPanel.closeBlocked()
    }

    // Режим редактирования бара: экран с обоями поверх окон и панель убранных модулей
    BarEditMode {}

    // Выезжающее меню у бара: уведомления, интернет, звук (открывается из BarIndicators)
    QuickMenu { id: quickMenu }

    // Выбор источника трека (правый клик на треке в баре); без модуля Mpris не загрузится, остальное работает
    LazyLoader { id: mediaMenuLoader; active: true; source: "menus/MediaMenu.qml" }

    // Стиль «рамка»: резерв места под бар и рамку по всем четырём сторонам (окно бара само ничего не резервирует)
    BlobSide { side: "left" }
    BlobSide { side: "right" }
    BlobSide { side: "top" }
    BlobSide { side: "bottom" }

    // Всплывающие карточки уведомлений (сам сервер уведомлений: NotificationState.qml)
    NotificationPopups {}

    // Меню часов: громкость, плеер, время и календарь (открывается кликом на часы в баре)
    ClockMenu { id: clockMenuScope }

    // Большая версия CPU и памяти (открывается кликом на кольцо или значение в баре)
    StatMenu { id: statMenuScope }

    // Блокнот анекдотов (открывается кнопкой на баре)
    JokesMenu { id: jokesMenuScope }

    // История буфера обмена (Super+V, quickshell ipc call clipboard toggle): cliphist
    ClipboardMenu {}

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            // Монитор Hyprland, на котором этот бар: по нему определяется активный воркспейс
            readonly property var monitor: Hyprland.monitorFor(modelData)
            readonly property int activeWorkspaceId:
                monitor?.activeWorkspace?.id ?? Hyprland.focusedWorkspace?.id ?? -1

            // На этом мониторе открыто полноэкранное окно (именно «fullscreen», не «maximize»): бар прячем сами,
            // а не полагаемся на Hyprland: у второго монитора он оставался виден поверх окна
            property bool fullscreenCovered: false
            function updateFullscreen() {
                const tops = monitor?.activeWorkspace?.toplevels?.values ?? []
                fullscreenCovered = tops.some(t => (t.lastIpcObject?.fullscreen ?? 0) === 2)
            }
            Connections {
                target: Hyprland
                function onRawEvent(event) {
                    if (["fullscreen", "workspace", "workspacev2", "focusedmon", "focusedmonv2",
                         "movewindow", "movewindowv2", "closewindow"].indexOf(event.name) >= 0) {
                        Hyprland.refreshToplevels()
                        Hyprland.refreshWorkspaces()
                    }
                }
                function onFocusedWorkspaceChanged() { win.updateFullscreen() }
            }
            Connections {
                target: win.monitor?.activeWorkspace?.toplevels ?? null
                function onValuesChanged() { win.updateFullscreen() }
            }
            Connections {
                target: win.monitor
                function onActiveWorkspaceChanged() { win.updateFullscreen() }
            }
            Timer {
                // lastIpcObject окон обновляется после refreshToplevels, а не вместе с событием
                interval: 150; running: true; repeat: true
                onTriggered: win.updateFullscreen()
            }
            visible: Settings.barEditing || !fullscreenCovered

            // Окно всегда во всю длину края без отступов, а отступы бара делает его прямоугольник внутри.
            // Раньше отступы были полями самого окна и после перезапуска не всегда обновлялись под сохранённую форму:
            // бар оставался «плавающим» даже в прямом режиме. Свойства прямоугольника обновляются всегда.
            anchors {
                top: !Settings.atBottom
                bottom: Settings.atBottom || Settings.vertical
                left: !Settings.atRight
                right: Settings.atRight || !Settings.vertical
            }
            // Окно всегда размером с экран, чтобы перетаскиваемый элемент было видно где угодно. Размер не меняется:
            // при изменении высоты на входе в режим редактирования мелькал растянутый кадр.
            // Место под окна (exclusiveZone) и область кликов (mask) остаются размером с бар
            implicitWidth: modelData.width
            implicitHeight: modelData.height
            // В стиле «рамка» окно бара рисует рамку и должно лежать ровно по краям экрана, поэтому оно игнорирует резервы
            // других окон (-1), а место под бар и рамку резервируют невидимые полоски BlobSide. Иначе, когда бар меняет слой
            // (режим редактирования), его окно сдвигалось на ширину резервов, и между рамкой и краем экрана была пустота
            exclusiveZone: Settings.blob ? -1 : Settings.barThickness + Settings.barGap
            color: "transparent"
            // В режиме редактирования бар поднимается над экраном с обоями (BarEditMode, слой Top)
            WlrLayershell.layer: Settings.barEditing ? WlrLayer.Overlay : WlrLayer.Top
            // Клики принимает только сам бар, а не прозрачные поля вокруг него. В стиле «острова»
            // общей подложки нет, поэтому принимают только три острова: между ними клики идут в окна позади
            mask: Region {
                item: Settings.islands ? null : barRect
                Region {
                    x: barRect.x + barItems.islandItems[0].x
                    y: barRect.y + barItems.islandItems[0].y
                    width: barItems.islandItems[0].width
                    height: barItems.islandItems[0].height
                }
                Region {
                    x: barRect.x + barItems.islandItems[1].x
                    y: barRect.y + barItems.islandItems[1].y
                    width: barItems.islandItems[1].width
                    height: barItems.islandItems[1].height
                }
                Region {
                    x: barRect.x + barItems.islandItems[2].x
                    y: barRect.y + barItems.islandItems[2].y
                    width: barItems.islandItems[2].width
                    height: barItems.islandItems[2].height
                }
            }

            // Стиль «рамка»: рамка экрана с толстой стороной под бар и панель меню, выросшая из неё (blob/BlobFrame.qml).
            // Лежит под барRect, поэтому элементы бара остаются поверх. Содержимое меню рисует окно самого меню (QuickMenu)
            BlobFrame {
                id: blobFrame
                anchors.fill: parent
                visible: Settings.blob
                // Меню, которое сейчас раскрыто на этом мониторе: из него и растёт панель
                readonly property var menu: {
                    for (const m of [quickMenu, clockMenuScope, statMenuScope, mediaMenuLoader.item, mainPanel, jokesMenuScope])
                        if (m && m.monitor === win.modelData.name && m.progress > 0) return m
                    return null
                }

                edge: Settings.barPosition
                insetTop: Settings.blobInset("top")
                insetBottom: Settings.blobInset("bottom")
                insetLeft: Settings.blobInset("left")
                insetRight: Settings.blobInset("right")
                // Скругление бара задаёт углы рамки, скругление интерфейса — углы панели
                innerRadius: Settings.barRounded ? 24 : 0
                panelRadius: Settings.r(24)
                color: Colors[Settings.barColor] ?? Colors.primaryContainer
                panelColor: Qt.rgba(Colors.surfaceContainer.r, Colors.surfaceContainer.g, Colors.surfaceContainer.b, 0.95)

                progress: menu ? menu.progress : 0
                panelWidth: menu ? menu.cardWidth : 0
                panelHeight: menu ? menu.shownHeight : 0
                anchorAt: menu ? menu.anchorAt : -1
                sourceCenter: menu ? menu.sourceStart + menu.sourceLength / 2 : 0
                sourceLength: menu ? menu.sourceLength : 0
                snap: Settings.blobSnap
            }

            Rectangle {
                id: barRect
                // Положение задано числами, а не якорями: так переключение края не зависит от смены якорей
                readonly property rect place: Settings.barGeometry(parent.width, parent.height)
                x: place.x
                y: place.y
                width: place.width
                height: place.height
                // Прижатый к краям бар без скруглённых концов: «таблетка» у самой кромки экрана выглядела бы странно
                radius: Settings.barRounded && !Settings.attached && !Settings.blob ? 999 : 0
                // В стиле «острова» подложку рисуют сами острова (BarIsland в BarItems), в стиле «рамка» — рамка (BlobFrame)
                color: Settings.islands || Settings.blob || Settings.glass ? "transparent" : (Colors[Settings.barColor] ?? Colors.primaryContainer)
                border.width: Settings.islands || Settings.blob || Settings.glass ? 0 : 1
                border.color: Qt.lighter(Colors[Settings.barColor] ?? Colors.primaryContainer, 1.3)

                // Стекло сплошного бара (у островов своё, в BarIsland)
                Loader {
                    anchors.fill: parent
                    active: Settings.glass && !Settings.islands
                    sourceComponent: GlassSurface {
                        origin: Qt.point(barRect.x, barRect.y)
                        screenSize: Qt.size(win.modelData.width, win.modelData.height)
                        topLeftRadius: barRect.radius
                        topRightRadius: barRect.radius
                        bottomRightRadius: barRect.radius
                        bottomLeftRadius: barRect.radius
                    }
                }

                // Элементы бара (логотип, столы, часы, значки) и их перетаскивание: см. BarItems.qml
                BarItems {
                    id: barItems
                    anchors.fill: parent
                    activeId: win.activeWorkspaceId
                    menu: quickMenu
                    clockMenu: clockMenuScope
                    statMenu: statMenuScope
                    mediaMenu: mediaMenuLoader.item
                    panelMenu: mainPanel
                    jokesMenu: jokesMenuScope
                    screenName: win.modelData.name
                    screenWidth: win.modelData.width
                    screenHeight: win.modelData.height
                }
            }
        }
    }
}
