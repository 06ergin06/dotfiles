import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell._Window

// ── Güç menüsü ─────────────────────────────────────────────────────────────
Item {
    id: root

    implicitWidth: powerIcon.implicitWidth
    implicitHeight: powerIcon.implicitHeight

    property var barWindow: null

    readonly property var actions: [
        { icon: "󰍁", label: "Lock", command: ["hyprlock"] },
        { icon: "󰍃", label: "Logout", command: ["hyprctl", "dispatch", "hl.dsp.exit()"] },
        { icon: "󰤄", label: "Suspend", command: ["systemctl", "suspend"] },
        { icon: "󰜉", label: "Reboot", command: ["systemctl", "reboot"] },
        { icon: "󰐥", label: "Shutdown", command: ["systemctl", "poweroff"], danger: true }
    ]

    Text {
        id: powerIcon
        anchors.centerIn: parent
        text: "󰐥"
        font.pixelSize: 15
        font.family: Theme.iconFont
        color: powerMouse.containsMouse ? Theme.accent : Theme.fg
    }

    MouseArea {
        id: powerMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: powerMenu.visible = !powerMenu.visible
    }

    Item {
        id: anchorPoint
        x: -40
        y: root.height + 20
        width: root.width
        height: 1
    }

    PopupWindow {
        id: powerMenu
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
            popupWindow: powerMenu

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "POWER"
                        font.family: Theme.dot
                        font.pixelSize: 22
                        color: Theme.fg
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Text {
                        text: "SESSION"
                        font.family: Theme.mono
                        font.pixelSize: 8
                        font.letterSpacing: 1.2
                        color: Theme.fgMuted
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
                }

                Repeater {
                    model: root.actions

                    delegate: Rectangle {
                        id: actionRow
                        required property var modelData

                        Layout.fillWidth: true
                        height: 38
                        radius: Theme.controlRadius
                        color: rowMouse.containsMouse ? Theme.surfaceVariant : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 10

                            Text {
                                text: modelData.icon
                                font.pixelSize: 15
                                font.family: Theme.iconFont
                                color: rowMouse.containsMouse ? Theme.fg : Theme.fgMuted
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.label
                                font.family: Theme.ui
                                font.pixelSize: 12
                                color: modelData.danger ? Theme.red : Theme.fg
                            }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                powerMenu.visible = false
                                Quickshell.execDetached(modelData.command)
                            }
                        }
                    }
                }
            }
        }
    }
}
