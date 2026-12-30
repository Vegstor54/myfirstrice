import QtQuick
import Quickshell.Io
import ".."

// «Жидкое стекло»: линза поверх копии обоев. Окна под баром она не захватывает.
// Без текстуры или шейдера остаётся прозрачная поверхность с бликами.
Item {
    id: glass

    // Где левый верхний угол стекла на экране и размер самого экрана
    property point origin: Qt.point(0, 0)
    property size screenSize: Qt.size(1, 1)

    property real topLeftRadius: 0
    property real topRightRadius: 0
    property real bottomRightRadius: 0
    property real bottomLeftRadius: 0

    property bool shaderBuilt: false
    readonly property bool ready: shaderBuilt && image.status === Image.Ready

    FileView {
        path: Qt.resolvedUrl("glass.frag.qsb").toString().replace("file://", "")
        printErrors: false
        onLoaded: glass.shaderBuilt = true
    }

    Image {
        id: image
        visible: false
        source: Settings.wallpaperPath !== "" ? "file://" + encodeURI(Settings.wallpaperPath).replace(/#/g, "%23").replace(/\?/g, "%3F") : Qt.resolvedUrl("../../wallpapers/default.jpg")
        sourceSize: glass.screenSize
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        mipmap: true
    }

    Rectangle {
        anchors.fill: parent
        visible: !glass.ready
        color: Qt.alpha(Colors[Settings.barColor] ?? Colors.primaryContainer,
                        0.08 + Settings.glassTint * 0.0012)
        topLeftRadius: glass.topLeftRadius
        topRightRadius: glass.topRightRadius
        bottomRightRadius: glass.bottomRightRadius
        bottomLeftRadius: glass.bottomLeftRadius

        GlassRim {
            topLeftRadius: glass.topLeftRadius
            topRightRadius: glass.topRightRadius
            bottomRightRadius: glass.bottomRightRadius
            bottomLeftRadius: glass.bottomLeftRadius
        }
    }

    Loader {
        anchors.fill: parent
        active: glass.ready
        sourceComponent: ShaderEffect {
            // Стекло слегка мягче обычного интерфейса, поэтому половинного разрешения достаточно.
            // Это уменьшает число фрагментов примерно в четыре раза на баре и карточках.
            readonly property real renderScale: 0.5
            layer.enabled: true
            layer.smooth: true
            layer.textureSize: Qt.size(Math.max(1, Math.ceil(width * renderScale)),
                                       Math.max(1, Math.ceil(height * renderScale)))

            property var wallpaper: image
            readonly property real refraction: Settings.glassRefraction / 100 * Math.min(width, height) * 0.75
            readonly property real blur: Settings.glassBlur * 0.16
            readonly property size size: Qt.size(width, height)
            readonly property point origin: glass.origin
            readonly property size screenSize: glass.screenSize
            readonly property size wallpaperSize: Qt.size(Math.max(1, image.implicitWidth), Math.max(1, image.implicitHeight))
            readonly property vector4d radii: Qt.vector4d(glass.topLeftRadius, glass.topRightRadius,
                                                          glass.bottomRightRadius, glass.bottomLeftRadius)
            readonly property vector4d flush: Qt.vector4d(
                glass.origin.x <= 0 ? 1 : 0,
                glass.origin.y <= 0 ? 1 : 0,
                glass.origin.x + width >= glass.screenSize.width ? 1 : 0,
                glass.origin.y + height >= glass.screenSize.height ? 1 : 0)
            readonly property color tint: Qt.alpha(Colors[Settings.barColor] ?? Colors.primaryContainer,
                                                   Settings.glassTint / 100)

            vertexShader: Qt.resolvedUrl("glass.vert.qsb")
            fragmentShader: Qt.resolvedUrl("glass.frag.qsb")
        }
    }
}
