import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

// Ortada kısa süre görünen ses/parlaklık göstergesi.
// Panel penceresi tam kart boyutunda; ekranın ortasına hizalanır.
PanelWindow {
    id: win

    visible: OsdService.shown
    color: "transparent"

    property var activeScreen: {
        const monName = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
        for (let i = 0; i < Quickshell.screens.length; i++) {
            if (Quickshell.screens[i].name === monName)
                return Quickshell.screens[i]
        }
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    }

    screen: activeScreen

    anchors.top: true
    anchors.left: true
    margins.top: Math.max(0, ((win.screen ? win.screen.height : 960) - win.implicitHeight) / 2 - Theme.barHeight)
    margins.left: Math.max(0, ((win.screen ? win.screen.width : 1536) - win.implicitWidth) / 2)

    implicitWidth: 200
    implicitHeight: 152

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.exclusiveZone: 0

    Rectangle {
        id: card
        anchors.fill: parent
        radius: Theme.panelRadius
        color: Theme.surface
        border.color: Theme.border
        border.width: 1
        opacity: OsdService.shown ? 1 : 0
        scale: OsdService.shown ? 1 : 0.97

        Behavior on opacity {
            NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
        }

        Column {
            anchors.centerIn: parent
            spacing: 9

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: OsdService.label
                font.family: Theme.mono
                font.pixelSize: 8
                font.letterSpacing: 1.2
                color: Theme.fgMuted
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: OsdService.icon
                font.family: Theme.iconFont
                font.pixelSize: 26
                color: Theme.fg
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Math.round(OsdService.value * 100) + "%"
                font.family: Theme.dot
                font.pixelSize: 34
                color: Theme.fg
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 160
                height: 6
                radius: 3
                color: Theme.surfaceHigh

                Rectangle {
                    width: parent.width * OsdService.value
                    height: parent.height
                    radius: 3
                    color: Theme.fg

                    Behavior on width {
                        NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
                    }
                }
            }
        }
    }
}
