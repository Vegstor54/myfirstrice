pragma Singleton
import QtQuick

// Где лежит панель, растущая из рамки. Одни и те же числа нужны и шейдеру (BlobFrame рисует форму в окне бара),
// и карточке с содержимым (MorphCard в окне меню), поэтому расчёт один и общий.
QtObject {
    function mix(a, b, t) { return a + (b - a) * t }

    // Видимая часть панели за внутренним краем рамки (в координатах окна).
    //   edge          край экрана, у которого рамка/бар: "top", "bottom", "left", "right"
    //   W, H          размер окна
    //   strip         толщина рамки на стороне edge
    //   anchorAt      где вдоль края стоит центр открытой панели; меньше нуля — в середине
    //   sourceCenter  где вдоль края центр элемента, из которого она растёт; sourceLength 0 — неизвестно
    //   openW, openH  размер открытой панели; progress от 0 («таблетка» в рамке) до 1 (открыта), в отскоке бывает больше 1
    //   lo, hi        толщина рамки по краям вдоль бара (слева и справа у горизонтального бара, сверху и снизу у вертикального)
    //   snap          если до боковой рамки меньше стольких пикселей, панель прижимается к ней вплотную и сливается с ней
    function visibleRect(edge, W, H, strip, anchorAt, sourceCenter, sourceLength, openW, openH, progress, lo, hi, snap) {
        const horizontal = edge === "top" || edge === "bottom"
        const room = horizontal ? W : H
        const along = horizontal ? openW : openH
        const depth = (horizontal ? openH : openW) * progress

        // Где начинается панель вдоль бара: центр на anchorAt, но не вылезая за боковую рамку; рядом с ней прижимается
        const first = lo
        const last = room - hi - along
        let begin = (anchorAt < 0 ? room / 2 : anchorAt) - along / 2
        if (last < first) {
            begin = (room - along) / 2
        } else {
            begin = Math.max(first, Math.min(last, begin))
            if (begin - first < snap) begin = first
            else if (last - begin < snap) begin = last
        }
        const openCenter = begin + along / 2

        const pill = sourceLength > 0 ? sourceLength : 96
        const from = sourceLength > 0 ? sourceCenter : openCenter
        const length = Math.max(0, mix(pill, along, progress))
        const center = mix(from, openCenter, progress)
        const d = Math.max(0, depth)

        if (edge === "bottom") return Qt.rect(center - length / 2, H - strip - d, length, d)
        if (edge === "left")   return Qt.rect(strip, center - length / 2, d, length)
        if (edge === "right")  return Qt.rect(W - strip - d, center - length / 2, d, length)
        return Qt.rect(center - length / 2, strip, length, d)
    }
}
