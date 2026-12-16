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
    //   margin        минимальный отступ панели от углов экрана вдоль края
    function visibleRect(edge, W, H, strip, anchorAt, sourceCenter, sourceLength, openW, openH, progress, margin) {
        const horizontal = edge === "top" || edge === "bottom"
        const room = horizontal ? W : H
        const along = horizontal ? openW : openH
        const depth = (horizontal ? openH : openW) * progress

        const lo = margin + along / 2
        const hi = room - margin - along / 2
        const wanted = anchorAt < 0 ? room / 2 : anchorAt
        const openCenter = lo > hi ? room / 2 : Math.max(lo, Math.min(hi, wanted))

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
