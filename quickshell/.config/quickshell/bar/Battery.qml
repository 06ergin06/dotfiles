import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import Quickshell._Window

// ── Pil göstergesi ve detay menüsü ──────────────────────────────────────────
Item {
    id: root

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight
    visible: root.present

    property var barWindow: null
    property var bat: UPower.displayDevice

    readonly property int percent: bat ? Math.round(bat.percentage * 100) : 0
    readonly property bool charging: bat ? (bat.state === UPowerDeviceState.Charging) : false
    readonly property bool present: bat ? (bat.isPresent || bat.percentage > 0) : false

    readonly property real remainingSeconds: bat ? (charging ? bat.timeToFull : bat.timeToEmpty) : 0

    readonly property string remainingText: {
        const seconds = Math.max(0, Math.round(root.remainingSeconds))
        if (!seconds) return "--"
        const hours = Math.floor(seconds / 3600)
        const minutes = Math.floor((seconds % 3600) / 60)
        if (hours > 0)
            return hours + "h " + String(minutes).padStart(2, "0") + "m"
        return Math.max(1, minutes) + "m"
    }

    readonly property int profile: PowerProfiles.profile

    readonly property string profileIcon: {
        if (root.profile === PowerProfile.PowerSaver) return ""
        if (root.profile === PowerProfile.Performance) return ""
        return ""
    }

    readonly property string profileLabel: {
        if (root.profile === PowerProfile.PowerSaver) return "Power Saver"
        if (root.profile === PowerProfile.Performance) return "Performance"
        return "Balanced"
    }

    readonly property color levelColor: {
        if (root.percent <= 15) return Theme.red
        return root.charging ? Theme.accent : Theme.fg
    }

    readonly property string icon: {
        if (root.charging) return ""
        if (root.percent >= 90) return ""
        if (root.percent >= 75) return ""
        if (root.percent >= 50) return ""
        if (root.percent >= 25) return ""
        return ""
    }

    function cycleProfile() {
        if (PowerProfiles.profile === PowerProfile.PowerSaver)
            PowerProfiles.profile = PowerProfile.Balanced
        else if (PowerProfiles.profile === PowerProfile.Balanced)
            PowerProfiles.profile = PowerProfile.Performance
        else
            PowerProfiles.profile = PowerProfile.PowerSaver
    }

    // ── Bardaki görünüm ─────────────────────────────────────────────────────
    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 3

        Text {
            text: root.icon
            font.pixelSize: 13
            font.family: Theme.iconFont
            color: root.levelColor
        }

        Text {
            text: root.percent + "%"
            font.family: Theme.dot
            font.pixelSize: 12
            color: root.levelColor
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: batteryMenu.visible ? batteryMenu.visible = false : batteryMenu.visible = true
    }

    Item {
        id: anchorPoint
        x: -40
        y: root.height + 20
        width: root.width
        height: 1
    }

    // ── Detay menüsü ────────────────────────────────────────────────────────
    PopupWindow {
        id: batteryMenu
        visible: false
        implicitWidth: Theme.popupWidth
        implicitHeight: Theme.popupHeight
        grabFocus: true

        anchor.window: root.barWindow
        anchor.item: anchorPoint
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Bottom

        color: "transparent"

        PopupContent {
            popupWindow: batteryMenu

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "BATTERY"
                        font.family: Theme.mono
                        font.pixelSize: 9
                        font.letterSpacing: 1.2
                        color: Theme.fgMuted
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Text {
                        text: root.charging ? "CHARGING" : "ON BATTERY"
                        font.family: Theme.mono
                        font.pixelSize: 8
                        font.letterSpacing: 1
                        color: root.charging ? Theme.accent : Theme.fgMuted
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Text {
                        text: root.percent + "%"
                        font.family: Theme.dot
                        font.pixelSize: 34
                        color: root.levelColor
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    ColumnLayout {
                        spacing: 0

                        Text {
                            Layout.alignment: Qt.AlignRight
                            text: root.remainingText
                            font.family: Theme.dot
                            font.pixelSize: 14
                            color: Theme.fg
                        }

                        Text {
                            Layout.alignment: Qt.AlignRight
                            text: root.charging ? "until full" : "remaining"
                            font.family: Theme.mono
                            font.pixelSize: 8
                            font.letterSpacing: 1
                            color: Theme.fgMuted
                        }
                    }
                }

                Item {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 216
                    implicitHeight: 56

                    Rectangle {
                        id: bigBody
                        width: 210
                        height: 54
                        radius: 8
                        color: "transparent"
                        border.color: Theme.fgFaint
                        border.width: 1

                        Rectangle {
                            x: 4
                            y: 4
                            width: Math.max(0, (bigBody.width - 8) * Math.min(1, root.percent / 100))
                            height: bigBody.height - 8
                            radius: 4
                            color: root.levelColor
                        }
                    }

                    Rectangle {
                        x: bigBody.width
                        y: (bigBody.height - 20) / 2
                        width: 6
                        height: 20
                        radius: 2
                        color: Theme.fgFaint
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 36
                    radius: Theme.controlRadius
                    color: profileMouse.containsMouse ? Theme.surfaceHigh : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        Text {
                            text: root.profileIcon
                            font.family: Theme.iconFont
                            font.pixelSize: 14
                            color: Theme.fg
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "POWER MODE"
                            font.family: Theme.mono
                            font.pixelSize: 8
                            font.letterSpacing: 1
                            color: Theme.fgMuted
                        }

                        Text {
                            text: root.profileLabel
                            font.family: Theme.ui
                            font.pixelSize: 11
                            color: Theme.fg
                        }

                        Text {
                            text: "›"
                            font.pixelSize: 14
                            color: Theme.fgMuted
                        }
                    }

                    MouseArea {
                        id: profileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.cycleProfile()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
                    visible: root.bat && root.bat.healthSupported
                }

                RowLayout {
                    Layout.fillWidth: true
                    visible: root.bat && root.bat.healthSupported

                    Text {
                        Layout.fillWidth: true
                        text: "HEALTH"
                        font.family: Theme.mono
                        font.pixelSize: 8
                        font.letterSpacing: 1
                        color: Theme.fgMuted
                    }

                    Text {
                        text: root.bat && root.bat.healthSupported
                            ? root.bat.healthPercentage + "%"
                            : "--"
                        font.family: Theme.dot
                        font.pixelSize: 11
                        color: Theme.fg
                    }
                }

                Item {
                    Layout.fillHeight: true
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "RIGHT CLICK CYCLES POWER MODE"
                    font.family: Theme.mono
                    font.pixelSize: 7
                    font.letterSpacing: 1
                    color: Theme.fgFaint
                }
            }
        }
    }
}
