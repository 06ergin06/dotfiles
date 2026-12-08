import QtQuick
import Quickshell

Item {
    id: root
    implicitWidth: 20
    implicitHeight: 22

    property bool active: DnDManager.dndEnabled

    Text {
        anchors.centerIn: parent
        text: active ? "󰪑" : "󰂜" // DND açıkken çan-kapalı, kapalıyken normal çan
        font.pixelSize: 15
        font.family: Theme.iconFont
        color: active ? Theme.fg : Theme.fgMuted
    }

    Rectangle {
        visible: root.active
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
        onClicked: DnDManager.dndEnabled = !DnDManager.dndEnabled
    }
}
