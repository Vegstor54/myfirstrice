import QtQuick
import ".."

Text {
    property string name: "menu"

    readonly property var glyphs: ({
        menu: "\uf015", apps: "\uf00a", hyprland: "\uf2d0",
        control: "\uf1de", defaults: "\uf0ad", style: "\uf1fc",
        displays: "\uf108", updates: "\uf021", system: "\uf011",
        tools: "\uf0ad", recording: "\uf03d",
        network: "\uf1eb", bluetooth: "\uf293", sound: "\uf028",
        notifications: "\uf0f3", colors: "\uf1fc", opacity: "\uf042",
        rules: "\uf132", font: "\uf031", bar: "\uf2d1",
        shape: "\uf096", animations: "\uf0d0", wallpaper: "\uf03e",
        suspend: "\uf186", hibernate: "\uf2dc", reboot: "\uf021",
        poweroff: "\uf011"
    })

    text: glyphs[name.split("/").pop()] ?? "\uf013"
    color: Colors.primary
    font.family: "Symbols Nerd Font"
    font.pixelSize: 18
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
}
