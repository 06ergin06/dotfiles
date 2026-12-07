import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Io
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

    readonly property var batteryDevice: {
        const devices = UPower.devices.values
        for (let i = 0; i < devices.length; i++) {
            const device = devices[i]
            if (device.type === UPowerDeviceType.Battery && device.isPresent)
                return device
        }
        return null
    }

    readonly property bool healthSupported: root.batteryDevice
        ? root.batteryDevice.healthSupported
        : false
    readonly property int healthPercent: root.healthSupported
        ? Math.round(root.batteryDevice.healthPercentage)
        : -1

    property int chargeLimit: 0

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

    // UPower.devices modelini doldur (health bilgisi için)
    Repeater {
        model: UPower.devices
        Item {
            required property var modelData
            visible: false
            width: 0
            height: 0
        }
    }

    Process {
        id: readChargeLimit
        command: ["asusctl", "battery", "info"]
        stdout: StdioCollector {
            onStreamFinished: {
                const match = this.text.match(/charge limit:\s*(\d+)/i)
                if (match)
                    root.chargeLimit = parseInt(match[1])
            }
        }
    }

    Process {
        id: setChargeLimit
        command: ["asusctl", "battery", "limit", "80"]
        onExited: readChargeLimit.running = true
    }

    function applyChargeLimit(value) {
        root.chargeLimit = value
        setChargeLimit.command = ["asusctl", "battery", "limit", String(value)]
        setChargeLimit.running = true
    }

    Component.onCompleted: readChargeLimit.running = true

    // ── Bardaki görünüm: pil kabuğu, mod simgesi ve yüzde içinde ───────────
    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 0

        Item {
            id: barBattery
            implicitWidth: barBody.width + 3
            implicitHeight: 22

            Rectangle {
                id: barBody
                width: 56
                height: 22
                radius: 5
                color: "transparent"
                border.color: Theme.fgFaint
                border.width: 1

                Rectangle {
                    x: 2
                    y: barBody.height - 3
                    height: 2
                    width: Math.max(0, (barBody.width - 4) * Math.min(1, root.percent / 100))
                    radius: 1
                    color: root.levelColor
                }

                RowLayout {
                    anchors.centerIn: parent
                    width: barBody.width - 8
                    spacing: 2

                    Text {
                        text: root.profileIcon
                        font.family: Theme.iconFont
                        font.pixelSize: 8
                        color: Theme.fgMuted
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.percent + "%"
                        font.family: Theme.dot
                        font.pixelSize: 10
                        color: root.levelColor
                    }
                }
            }

            Rectangle {
                x: barBody.width
                y: (barBody.height - 8) / 2
                width: 3
                height: 8
                radius: 1
                color: Theme.fgFaint
            }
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

        onVisibleChanged: {
            if (visible)
                readChargeLimit.running = true
        }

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

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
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

                Rectangle {
                    Layout.fillWidth: true
                    height: 6
                    radius: 3
                    color: Theme.surfaceVariant

                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, root.percent / 100))
                        height: parent.height
                        radius: 3
                        color: root.levelColor
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: infoColumn.implicitHeight + 20
                    radius: Theme.controlRadius
                    color: Theme.surfaceVariant

                    ColumnLayout {
                        id: infoColumn
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        Rectangle {
                            Layout.fillWidth: true
                            height: 28
                            radius: 4
                            color: profileMouse.containsMouse ? Theme.surfaceHigh : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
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

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 18
                            visible: root.healthSupported

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6

                                Text {
                                    Layout.fillWidth: true
                                    text: "HEALTH"
                                    font.family: Theme.mono
                                    font.pixelSize: 8
                                    font.letterSpacing: 1
                                    color: Theme.fgMuted
                                }

                                Text {
                                    text: root.healthPercent + "%"
                                    font.family: Theme.dot
                                    font.pixelSize: 11
                                    color: Theme.fg
                                }
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 18
                            visible: root.chargeLimit > 0

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6

                                Text {
                                    Layout.fillWidth: true
                                    text: "CHARGE LIMIT"
                                    font.family: Theme.mono
                                    font.pixelSize: 8
                                    font.letterSpacing: 1
                                    color: Theme.fgMuted
                                }

                                Text {
                                    text: root.chargeLimit + "%"
                                    font.family: Theme.dot
                                    font.pixelSize: 11
                                    color: Theme.fg
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            visible: root.chargeLimit > 0

                            Repeater {
                                model: [80, 90, 100]

                                delegate: Rectangle {
                                    required property int modelData
                                    Layout.fillWidth: true
                                    height: 24
                                    radius: Theme.controlRadius
                                    color: root.chargeLimit === modelData ? Theme.accent : Theme.surface
                                    border.color: root.chargeLimit === modelData ? Theme.accent : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData + "%"
                                        font.family: Theme.mono
                                        font.pixelSize: 8
                                        color: root.chargeLimit === modelData ? Theme.accentFg : Theme.fgMuted
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.applyChargeLimit(modelData)
                                    }
                                }
                            }
                        }
                    }
                }

                Item {
                    Layout.fillHeight: true
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "CLICK POWER MODE TO CYCLE"
                    font.family: Theme.mono
                    font.pixelSize: 7
                    font.letterSpacing: 1
                    color: Theme.fgFaint
                }
            }
        }
    }
}
