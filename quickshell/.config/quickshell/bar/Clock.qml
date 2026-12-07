import QtQuick
import QtQuick.Layouts
import Quickshell

// ── Saat & Tarih (Glyph) ────────────────────────────────────────────────────
Item {
    id: root

    implicitWidth: col.implicitWidth
    implicitHeight: col.implicitHeight

    property string timeString: ""
    property string dateString: ""

    signal clicked()

    Timer {
        id: clockTimer
        interval: 60000
        running: true
        repeat: false
        triggeredOnStart: true
        onTriggered: {
            const now = new Date()
            root.timeString = Qt.formatTime(now, "HH:mm")
            root.dateString = Qt.formatDate(now, "ddd d").toUpperCase()
            clockTimer.interval = (60 - now.getSeconds()) * 1000 - now.getMilliseconds()
            clockTimer.running = true
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }

    ColumnLayout {
        id: col
        anchors.centerIn: parent
        spacing: -2

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: root.timeString
            font.family: Theme.dot
            font.pixelSize: 20
            color: Theme.fg
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: root.dateString
            font.family: Theme.mono
            font.pixelSize: 7
            font.letterSpacing: 1.2
            color: Theme.fgMuted
        }
    }
}
