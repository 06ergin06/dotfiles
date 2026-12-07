import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland

// ── Workspace göstergesi ────────────────────────────────────────────────────
Item {
    id: root

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    // 1-10 arası sabit noktalar + kullanılan ek workspace ID'leri
    readonly property var workspaceIds: {
        const ids = []
        for (let i = 1; i <= 10; i++)
            ids.push(i)

        const workspaces = Hyprland.workspaces.values
        for (let i = 0; i < workspaces.length; i++) {
            const id = workspaces[i].id
            if (id > 0 && ids.indexOf(id) === -1)
                ids.push(id)
        }

        ids.sort(function (a, b) { return a - b })
        return ids
    }

    function workspaceFor(id) {
        const workspaces = Hyprland.workspaces.values
        for (let i = 0; i < workspaces.length; i++) {
            if (workspaces[i].id === id)
                return workspaces[i]
        }
        return null
    }

    // Modelin doldurulmasını sağla; boş workspace'ler için sabit noktalar kullanılır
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
        spacing: 4

        Repeater {
            model: root.workspaceIds

            delegate: Rectangle {
                id: dot
                required property int modelData

                readonly property var workspace: root.workspaceFor(modelData)
                readonly property bool active: workspace !== null && workspace.focused
                readonly property bool occupied: workspace !== null
                    && workspace.toplevels.values.length > 0

                width: 18
                height: 18
                radius: 9
                scale: dotMouse.containsMouse ? 1.12 : 1

                color: active
                    ? Theme.accent
                    : (occupied ? Theme.borderAccent : "transparent")
                border.width: active ? 0 : 1
                border.color: active
                    ? Theme.accent
                    : (dotMouse.containsMouse
                        ? Theme.fgMuted
                        : (occupied ? Theme.borderAccent : Theme.border))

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

                Text {
                    anchors.centerIn: parent
                    text: dot.modelData
                    font.pixelSize: 9
                    font.bold: dot.active
                    color: dot.active
                        ? Theme.accentFg
                        : (dot.occupied ? Theme.fg : Theme.fgMuted)
                }

                MouseArea {
                    id: dotMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (dot.workspace)
                            dot.workspace.activate()
                        else
                            Hyprland.dispatch("workspace " + dot.modelData)
                    }
                }
            }
        }
    }
}
