import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import Quickshell._Window

// ── Bildirim merkezi ────────────────────────────────────────────────────────
Item {
    id: root

    implicitWidth: 20
    implicitHeight: 22

    property var barWindow: null

    readonly property int count: NotificationStore.items.length
    readonly property bool dnd: DnDManager.dndEnabled

    Text {
        anchors.centerIn: parent
        text: root.dnd ? "󰪑" : "󰂜"
        font.pixelSize: 15
        font.family: Theme.iconFont
        color: root.dnd || root.count > 0 ? Theme.fg : Theme.fgMuted
    }

    Rectangle {
        visible: root.dnd || root.count > 0
        anchors.top: parent.top
        anchors.right: parent.right
        width: 4
        height: 4
        radius: 2
        color: Theme.red
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: popup.visible ? popup.visible = false : popup.visible = true
    }

    Item {
        id: anchorPoint
        x: -40
        y: root.height + 20
        width: root.width
        height: 1
    }

    PopupWindow {
        id: popup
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
            popupWindow: popup

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "NOTIFICATIONS"
                        font.family: Theme.dot
                        font.pixelSize: 20
                        color: Theme.fg
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Text {
                        text: "DND"
                        font.family: Theme.mono
                        font.pixelSize: 7
                        font.letterSpacing: 1
                        color: Theme.fgMuted
                    }

                    Rectangle {
                        id: dndToggle
                        width: 36
                        height: 20
                        radius: 10
                        color: root.dnd ? Theme.accent : Theme.surfaceVariant
                        border.color: Theme.border
                        border.width: 1

                        Rectangle {
                            width: 14
                            height: 14
                            radius: 7
                            color: root.dnd ? Theme.accentFg : Theme.fg
                            x: root.dnd ? dndToggle.width - width - 3 : 3
                            y: 2
                            Behavior on x {
                                NumberAnimation { duration: 150 }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: DnDManager.dndEnabled = !DnDManager.dndEnabled
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ListView {
                        id: list
                        anchors.fill: parent
                        visible: root.count > 0
                        clip: true
                        model: NotificationStore.items
                        spacing: 4

                        delegate: Rectangle {
                            id: row
                            required property var modelData

                            width: ListView.view ? ListView.view.width : 0
                            height: 64
                            radius: Theme.controlRadius
                            color: rowHover.hovered ? Theme.surfaceVariant : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 8

                                Rectangle {
                                    width: 22
                                    height: 22
                                    radius: Theme.controlRadius
                                    color: Theme.surfaceVariant
                                    border.color: Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.appName.charAt(0).toUpperCase()
                                        font.family: Theme.ui
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                        color: Theme.fg
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 5

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.appName.toUpperCase()
                                            font.family: Theme.mono
                                            font.pixelSize: 7
                                            font.letterSpacing: 0.8
                                            color: Theme.fgMuted
                                            elide: Text.ElideRight
                                        }

                                        Rectangle {
                                            visible: modelData.urgency === NotificationUrgency.Critical
                                            width: 4
                                            height: 4
                                            radius: 2
                                            color: Theme.red
                                        }

                                        Text {
                                            text: Qt.formatTime(new Date(modelData.time), "HH:mm")
                                            font.family: Theme.mono
                                            font.pixelSize: 7
                                            color: Theme.fgFaint
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.summary
                                        font.family: Theme.ui
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                        color: Theme.fg
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        visible: modelData.body !== ""
                                        text: modelData.body
                                        font.family: Theme.ui
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        elide: Text.ElideRight
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 2
                                    }
                                }

                                Rectangle {
                                    Layout.alignment: Qt.AlignTop
                                    width: 20
                                    height: 20
                                    radius: Theme.controlRadius
                                    color: closeMouse.containsMouse ? Theme.surfaceHigh : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: "×"
                                        font.pixelSize: 13
                                        color: closeMouse.containsMouse ? Theme.red : Theme.fgFaint
                                    }

                                    MouseArea {
                                        id: closeMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: NotificationStore.remove(modelData.id)
                                    }
                                }
                            }

                            HoverHandler {
                                id: rowHover
                            }
                        }
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        width: parent.width - 40
                        spacing: 4
                        visible: root.count === 0

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "NO NOTIFICATIONS"
                            font.family: Theme.mono
                            font.pixelSize: 9
                            font.letterSpacing: 1.2
                            color: Theme.fgMuted
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: "You're all caught up."
                            font.family: Theme.ui
                            font.pixelSize: 10
                            color: Theme.fgFaint
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        Layout.fillWidth: true
                        text: root.count + (root.count === 1 ? " ITEM" : " ITEMS")
                        font.family: Theme.mono
                        font.pixelSize: 7
                        font.letterSpacing: 1
                        color: Theme.fgMuted
                    }

                    Rectangle {
                        visible: root.count > 0
                        width: 74
                        height: 24
                        radius: Theme.controlRadius
                        color: clearMouse.containsMouse ? Theme.surfaceHigh : Theme.surface
                        border.color: Theme.border
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "CLEAR ALL"
                            font.family: Theme.mono
                            font.pixelSize: 7
                            font.letterSpacing: 0.5
                            color: Theme.fg
                        }

                        MouseArea {
                            id: clearMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: NotificationStore.clear()
                        }
                    }
                }
            }
        }
    }
}
