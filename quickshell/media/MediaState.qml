pragma Singleton
import Quickshell
import Quickshell.Services.Mpris
import QtQuick
import ".."

// Какой плеер считается «текущим» для бара и карточки плеера. Один на всех, чтобы они не расходились.
// Файл в отдельной папке со своим qmldir и не в общем: если в сборке Quickshell нет Quickshell.Services.Mpris,
// ломаются только те, кто его подключает (BarMedia, MediaPlayer, MediaMenu), а не вся оболочка.
Singleton {
    id: root

    // Все плееры, которые сейчас есть в системе (MPRIS)
    readonly property var list: {
        const out = []
        const ps = Mpris.players.values
        for (let i = 0; i < ps.length; i++) out.push(ps[i])
        return out
    }

    // Ключ источника, по которому его запоминает выбор: пока приложение то же, он не меняется между запусками
    // (у браузера имя на шине каждый раз новое, а desktopEntry «firefox» один и тот же)
    function keyOf(p) { return p.desktopEntry || p.identity }

    // Выбранный источник из настроек: пусто — «авто»
    readonly property string selected: Settings.mediaSource

    // Кто начал играть последним: в «авто» из нескольких играющих побеждает он, а не первый в списке
    property string lastKey: ""
    Instantiator {
        model: Mpris.players
        delegate: QtObject {
            required property var modelData
            readonly property bool playing: modelData.isPlaying
            onPlayingChanged: if (playing) root.lastKey = root.keyOf(modelData)
            Component.onCompleted: if (playing) root.lastKey = root.keyOf(modelData)
        }
    }

    // Текущий плеер. Выбран источник — только он (если его нет, то null: бар скажет, что источник не запущен).
    // «Авто» — играющий, при нескольких тот, что включили последним; если никто не играет, последний игравший
    readonly property var active: {
        const ps = list
        if (selected !== "") {
            const mine = ps.filter(p => keyOf(p) === selected)
            return mine.find(p => p.isPlaying) ?? mine[0] ?? null
        }
        const playing = ps.filter(p => p.isPlaying)
        if (playing.length > 0)
            return playing.find(p => keyOf(p) === lastKey) ?? playing[0]
        return ps.find(p => keyOf(p) === lastKey) ?? ps[0] ?? null
    }
    // Источник выбран, но приложения сейчас нет
    readonly property bool sourceMissing: selected !== "" && active === null
}
