import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Notifications
import "../bar"

Rectangle {
    id: bubble
    required property var notification

    signal dismissed()

    implicitWidth: 360
    implicitHeight: layout.implicitHeight + 20

    radius: Theme.cardRadius
    color: Theme.surface
    border.color: Theme.border
    border.width: 1
    clip: false

    opacity: 0
    Component.onCompleted: opacity = 1

    property bool hovered: false
    property bool isDismissing: false

    Timer {
        id: dismissTimer
        interval: 5000
        running: !bubble.hovered && !bubble.isDismissing
        onTriggered: dismissGracefully()
    }

    Behavior on opacity {
        NumberAnimation { duration: 300 }
    }

    ColumnLayout {
        id: layout
        x: 10
        y: 10
        width: parent.width - 20
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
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
                    text: {
                        var name = bubble.notification.appName || "?"
                        return name.charAt(0).toUpperCase()
                    }
                    font.family: Theme.ui
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: Theme.fg
                }
            }

            Text {
                Layout.fillWidth: true
                text: (bubble.notification.appName || "Unknown").toUpperCase()
                font.family: Theme.mono
                font.pixelSize: 7
                font.letterSpacing: 0.8
                color: Theme.fgMuted
                elide: Text.ElideRight
            }

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                width: 6
                height: 6
                radius: 3
                color: {
                    switch (bubble.notification.urgency) {
                        case NotificationUrgency.Critical: return Theme.error
                        case NotificationUrgency.Low: return Theme.fgMuted
                        default: return Theme.accent
                    }
                }
            }
        }

        Text {
            id: summaryLabel
            Layout.fillWidth: true
            text: bubble.cleanHtml(bubble.notification.summary || "")
            font.family: Theme.ui
            font.pixelSize: 13
            font.weight: Font.Medium
            color: Theme.fg
            wrapMode: Text.Wrap
            maximumLineCount: 1
            elide: Text.ElideRight
        }

        Text {
            id: bodyLabel
            Layout.fillWidth: true
            text: bubble.cleanHtml(bubble.notification.body || "")
            font.family: Theme.ui
            font.pixelSize: 11
            font.weight: Font.Normal
            color: Theme.fgMuted
            wrapMode: Text.Wrap
            maximumLineCount: 5
            elide: Text.ElideRight
        }
    }

    height: layout.implicitHeight + 20

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        onEntered: bubble.hovered = true
        onExited: bubble.hovered = false
        onClicked: dismissGracefully()
    }

    function cleanHtml(text) {
        if (!text) return ""
        var result = text
        result = result.replace(/<br\s*\/?>/gi, "\n")
        result = result.replace(/<\/p>\s*<p>/gi, "\n\n")
        result = result.replace(/<p>/gi, "").replace(/<\/p>/gi, "\n")
        result = result.replace(/<[^>]*>/g, "")
        result = result.replace(/&amp;/g, "&")
        result = result.replace(/&lt;/g, "<")
        result = result.replace(/&gt;/g, ">")
        result = result.replace(/&quot;/g, '"')
        result = result.replace(/&#39;/g, "'")
        result = result.replace(/&nbsp;/g, " ")
        return result
    }

    function dismissGracefully() {
        if (isDismissing) return
        isDismissing = true
        dismissTimer.stop()
        opacity = 0
        dismissed()

        fadeDestroyTimer.start()
    }

    Timer {
        id: fadeDestroyTimer
        interval: 350
        onTriggered: bubble.destroy()
    }
}
