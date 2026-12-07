import QtQuick

Rectangle {
    id: root
    property var popupWindow

    readonly property bool shown: popupWindow ? popupWindow.visible : false

    anchors.fill: parent
    focus: true

    // Açılış: hafif fade + scale + yukarıdan kayma
    opacity: root.shown ? 1 : 0
    scale: root.shown ? 1 : 0.97
    transformOrigin: Item.Top

    transform: Translate {
        y: root.shown ? 0 : -6
        Behavior on y {
            NumberAnimation {
                duration: 160
                easing.type: Easing.OutCubic
            }
        }
    }

    Behavior on opacity {
        NumberAnimation {
            duration: 140
            easing.type: Easing.OutCubic
        }
    }

    Behavior on scale {
        NumberAnimation {
            duration: 170
            easing.type: Easing.OutCubic
        }
    }
    color: Theme.surface
    radius: Theme.panelRadius
    border.color: Theme.border
    border.width: 1

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Escape && root.popupWindow) {
            root.popupWindow.visible = false
            event.accepted = true
        }
    }

    onActiveFocusChanged: {
        if (!activeFocus && root.popupWindow && root.popupWindow.visible)
            root.popupWindow.visible = false
    }
}
