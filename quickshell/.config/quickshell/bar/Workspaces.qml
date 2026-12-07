import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland

// ── Workspace göstergesi ────────────────────────────────────────────────────
Item {
    id: root

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    // Sadece içinde pencere olan workspace'ler gösterilir
    readonly property var visibleWorkspaces: {
        const workspaces = Hyprland.workspaces.values
        const result = []

        for (let i = 0; i < workspaces.length; i++) {
            const workspace = workspaces[i]
            if (workspace.toplevels.values.length > 0)
                result.push(workspace)
        }
        return result
    }

    // Modelin doldurulmasını sağla
    Repeater {
        model: Hyprland.workspaces

        Item {
            required property var modelData
            visible: false
            width: 0
            height: 0
        }
    }

    RowLayout {
        id: row
        anchors.fill: parent
        spacing: 5

        Repeater {
            model: root.visibleWorkspaces

            delegate: Rectangle {
                id: dot
                required property var modelData

                readonly property bool active: modelData.focused

                width: 14
                height: 14
                radius: 7
                scale: dotMouse.containsMouse ? 1.15 : 1

                color: active
                    ? Theme.accent
                    : (dotMouse.containsMouse ? Theme.fg : Theme.fgMuted)

                Behavior on color {
                    ColorAnimation {
                        duration: 150
                    }
                }

                Behavior on scale {
                    NumberAnimation {
                        duration: 120
                    }
                }

                MouseArea {
                    id: dotMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    // Hyprland Lua yapılandırması dispatcher'ı bu biçimde bekliyor
                    onClicked: Hyprland.dispatch(
                        "hl.dsp.focus({ workspace = " + dot.modelData.id + " })")
                }
            }
        }
    }
}
