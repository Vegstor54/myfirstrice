import Quickshell
import QtQuick

// Окно для проверки: обычное плавающее окно, без влияния на настоящий бар
ShellRoot {
    FloatingWindow {
        implicitWidth: 1280
        implicitHeight: 720
        BlobDemo { anchors.fill: parent }
    }
}
