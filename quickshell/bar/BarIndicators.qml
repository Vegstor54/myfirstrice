import QtQuick
import ".."

// Правая часть бара: сеть, Bluetooth, звук, уведомления в одной группе.
// Клик по значку открывает выезжающее меню (QuickMenu.qml) на нужной вкладке.
// Колесо мыши на значке звука меняет громкость, средняя кнопка включает и выключает звук.
// Значки — глифы Nerd Font (Symbols Nerd Font), как у кнопки с логотипом.
Rectangle {
    id: group

    // QuickMenu из shell.qml и имя монитора этого бара
    property var menu: null
    property string screenName: ""
    // Какие значки показывать в этой группе: network, bluetooth, sound, notifications
    property var modules: ["network", "bluetooth", "sound", "notifications"]
    function has(m) { return modules.indexOf(m) >= 0 }

    // Выбрана ли вкладка меню, открытая на этом мониторе
    function isActive(tabId) {
        return menu !== null && menu.shown && menu.tab === tabId && menu.monitor === screenName
    }

    // Открывает меню у значка: передаёт его центр вдоль бара в координатах экрана
    function openMenu(tabId, button) {
        const at = Settings.barSpan(button).center
        // Карточка вырастает из всей «таблетки» группы
        const span = Settings.barSpan(group)
        // Меню покажет вкладки только этой группы значков
        menu?.toggle(tabId, screenName, at, modules, span.start, span.length)
    }

    height: Settings.vertical ? row.implicitHeight + 4 : Settings.barHeight - 8
    width: Settings.vertical ? Settings.barThickness - 6 : row.implicitWidth + 4
    radius: Settings.barRounded ? Math.min(width, height) / 2 : 0
    color: Qt.alpha(Colors.text, 0.10)

    Grid {
        id: row
        anchors.centerIn: parent
        columns: Settings.vertical ? 1 : 100
        spacing: 2

        // Сеть:  — wifi,  — проводное подключение; без сети значок тусклый
        IndicatorButton {
            id: netBtn
            visible: group.has("network")
            glyph: Settings.netStyle === "speed" ? "" : (SysState.net === "ethernet" ? "" : "")
            label: Settings.netStyle === "icon" ? ""
                 : Settings.vertical ? SysState.netSpeedShort : SysState.netSpeedText
            labelSample: Settings.netStyle !== "icon" && !Settings.vertical ? "↓ 888 kB/s  ↑ 888 kB/s" : ""
            dim: SysState.net === "none" ? 0.35 : 1
            active: group.isActive("network")
            onClicked: group.openMenu("network", netBtn)
        }

        // Bluetooth:  — значок bluetooth (виден, только если установлен bluez и есть адаптер)
        IndicatorButton {
            id: btBtn
            visible: group.has("bluetooth") && SysState.hasBluetooth
            glyph: ""
            active: group.isActive("bluetooth")
            onClicked: group.openMenu("bluetooth", btBtn)
        }

        // Звук:  — громко,  — тихо,  — выключено
        IndicatorButton {
            id: sndBtn
            visible: group.has("sound")
            glyph: SysState.muted || SysState.volume <= 0 ? "" : SysState.volume < 0.5 ? "" : ""
            label: Math.round(SysState.volume * 100) + "%"
            dim: SysState.muted ? 0.4 : 1
            active: group.isActive("sound")
            onClicked: group.openMenu("sound", sndBtn)
            onMiddleClicked: SysState.toggleMute()
            onScrolled: delta => SysState.changeVolume(delta > 0 ? 0.05 : -0.05)
        }

        // Уведомления:  — колокольчик
        IndicatorButton {
            id: ntfBtn
            visible: group.has("notifications")
            glyph: NotificationState.dnd ? "\uf1f6" : "\uf0f3"
            label: NotificationState.count > 0 ? String(NotificationState.count) : ""
            active: group.isActive("notifications")
            onClicked: group.openMenu("notifications", ntfBtn)
        }
    }
}
