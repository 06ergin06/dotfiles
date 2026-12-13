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
        spacing: 6

        Repeater {
            model: root.visibleWorkspaces

            delegate: Item {
                id: dot
                required property var modelData

                readonly property bool active: modelData.focused

                implicitWidth: active ? 12 : 6
                implicitHeight: 12
                Layout.preferredWidth: implicitWidth
                Layout.preferredHeight: 12

                // Pasif: küçük gri kare
                Rectangle {
                    visible: !dot.active
                    anchors.centerIn: parent
                    width: 6
                    height: 6
                    radius: 1.5
                    color: dotMouse.containsMouse ? Theme.fg : Theme.fgMuted

                    Behavior on color {
                        ColorAnimation {
                            duration: 160
                        }
                    }
                }

                // Aktif: çerçeve + iç kare (seçili glif)
                Rectangle {
                    visible: dot.active
                    anchors.centerIn: parent
                    width: 12
                    height: 12
                    radius: 2
                    color: "transparent"
                    border.color: Theme.fg
                    border.width: 1

                    Rectangle {
                        anchors.centerIn: parent
                        width: 6
                        height: 6
                        radius: 1.5
                        color: Theme.fg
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
