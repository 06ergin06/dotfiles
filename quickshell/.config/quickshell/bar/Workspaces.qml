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
            // Dolu workspace'ler + boş olsa bile üzerinde durulan workspace
            if (workspace.toplevels.values.length > 0 || workspace.focused)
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

                implicitWidth: active ? 26 : 7
                implicitHeight: 7
                Layout.preferredWidth: active ? 26 : 7
                Layout.preferredHeight: 7
                radius: 3.5
                scale: dotMouse.containsMouse ? 1.15 : 1

                color: active
                    ? Theme.fg
                    : (dotMouse.containsMouse ? Theme.fg : Theme.fgMuted)

                Behavior on color {
                    ColorAnimation {
                        duration: 200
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
