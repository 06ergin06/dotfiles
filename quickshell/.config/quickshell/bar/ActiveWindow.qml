import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

// ── Aktif pencere başlığı ────────────────────────────────────────────────────
Item {
    id: root

    implicitWidth: Math.min(label.implicitWidth, 260)
    implicitHeight: label.implicitHeight

    readonly property var win: ToplevelManager.activeToplevel
    readonly property string appId: root.win ? (root.win.appId || "") : ""
    readonly property string title: root.win ? (root.win.title || "") : ""

    readonly property string labelText: {
        if (root.appId !== "" && root.title !== "")
            return root.appId + " · " + root.title
        return root.title || root.appId
    }

    Text {
        id: label
        anchors.centerIn: parent

        text: root.labelText
        elide: Text.ElideRight
        maximumLineCount: 1
        width: Math.min(implicitWidth, 260)

        color: Theme.fgMuted
        font.family: Theme.ui
        font.pixelSize: 10
        font.weight: Font.Medium

        Behavior on opacity {
            NumberAnimation {
                duration: 150
            }
        }
        opacity: root.labelText !== "" ? 1 : 0
    }
}
