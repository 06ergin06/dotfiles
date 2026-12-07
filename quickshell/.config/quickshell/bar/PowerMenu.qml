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
        { icon: "", label: "Lock", command: ["hyprlock"] },
        { icon: "", label: "Logout", command: ["hyprctl", "dispatch", "exit"] },
        { icon: "", label: "Suspend", command: ["systemctl", "suspend"] },
        { icon: "", label: "Reboot", command: ["systemctl", "reboot"] },
        { icon: "", label: "Shutdown", command: ["systemctl", "poweroff"] }
    ]

    Text {
        id: powerIcon
        anchors.centerIn: parent
        text: "⏻"
        font.pixelSize: 14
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
        implicitWidth: 210
        implicitHeight: 282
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
                anchors.margins: 10
                spacing: 4

                Text {
                    Layout.leftMargin: 4
                    Layout.bottomMargin: 4
                    text: "Power"
                    font.pixelSize: 14
                    font.bold: true
                    color: Theme.fg
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    Layout.bottomMargin: 4
                    color: Theme.surface
                }

                Repeater {
                    model: root.actions

                    delegate: Rectangle {
                        id: actionRow
                        required property var modelData

                        Layout.fillWidth: true
                        height: 38
                        radius: 8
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
                                color: Theme.fg
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.label
                                font.pixelSize: 12
                                color: Theme.fg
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
