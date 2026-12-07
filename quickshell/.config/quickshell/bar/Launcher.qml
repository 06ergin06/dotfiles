import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Item {
    id: root

    property var items: []
    property string filterText: ""

    readonly property var filteredItems: {
        if (filterText === "")
            return items;
        var lower = filterText.toLowerCase();
        return items.filter(function (item) {
            return item.name.toLowerCase().includes(lower) || item.execString.toLowerCase().includes(lower);
        });
    }

    function reloadItems() {
        var entries = DesktopEntries.applications.values;
        var seenIds = {};
        var seenEntries = {};
        var list = [];

        for (var i = 0; i < entries.length; i++) {
            var entry = entries[i];
            if (!entry || !entry.name || entry.command.length === 0)
                continue;

            // ObjectModel reorder bug in noctalia-qs can yield the same entry twice.
            if (entry.id && seenIds[entry.id])
                continue;

            // Also collapse identical desktop files shipped twice under different ids.
            var key = entry.name + "\n" + entry.execString;
            if (seenEntries[key])
                continue;

            if (entry.id)
                seenIds[entry.id] = true;
            seenEntries[key] = true;
            list.push(entry);
        }

        list.sort(function (a, b) { return a.name.localeCompare(b.name); });
        root.items = list;
    }

    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() { root.reloadItems() }
    }

    Component.onCompleted: root.reloadItems()

    OverlayWindow {
        id: overlay

        Rectangle {
            id: launcherPopup
            width: 520
            height: 560
            radius: Theme.panelRadius
            color: Theme.surface
            border.color: Theme.border
            border.width: 1
            anchors.centerIn: parent

            opacity: overlay.visible ? 1 : 0
            scale: overlay.visible ? 1 : 0.97
            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

            MouseArea {
                anchors.fill: parent
                onClicked: mouse => mouse.accepted = true
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "LAUNCHER"
                        font.family: Theme.dot
                        font.pixelSize: 22
                        color: Theme.fg
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Text {
                        text: (root.filteredItems.length + (root.filteredItems.length === 1 ? " APP" : " APPS")).toUpperCase()
                        font.family: Theme.mono
                        font.pixelSize: 8
                        font.letterSpacing: 1.2
                        color: Theme.fgMuted
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
                }

                TextField {
                    id: searchField
                    Layout.fillWidth: true
                    height: 40
                    topPadding: 10
                    bottomPadding: 10
                    leftPadding: 16
                    rightPadding: 16
                    placeholderText: "Search applications…"
                    color: Theme.fg
                    placeholderTextColor: Theme.fgMuted
                    font.family: Theme.ui
                    font.pixelSize: 13
                    background: Rectangle {
                        radius: Theme.controlRadius
                        color: Theme.surfaceVariant
                        border.color: Theme.border
                        border.width: 1
                    }

                    onTextChanged: {
                        root.filterText = text
                        itemList.currentIndex = 0
                        itemList.contentY = 0
                    }

                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Down) {
                            if (root.filteredItems.length > 0)
                                itemList.currentIndex = Math.min(root.filteredItems.length - 1,
                                    Math.max(0, itemList.currentIndex) + 1)
                            event.accepted = true
                        } else if (event.key === Qt.Key_Up) {
                            itemList.currentIndex = Math.max(0, itemList.currentIndex - 1)
                            event.accepted = true
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            if (itemList.currentIndex >= 0 && itemList.currentIndex < root.filteredItems.length)
                                root.launchItem(root.filteredItems[itemList.currentIndex])
                            event.accepted = true
                        } else if (event.key === Qt.Key_Escape) {
                            overlay.visible = false
                            event.accepted = true
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ListView {
                        id: itemList
                        anchors.fill: parent
                        model: root.filteredItems
                        spacing: 2
                        clip: true
                        currentIndex: 0
                        boundsBehavior: Flickable.StopAtBounds

                        onCurrentIndexChanged: {
                            if (currentIndex >= 0)
                                positionViewAtIndex(currentIndex, ListView.Contain)
                        }

                        Behavior on contentY {
                            enabled: !itemList.dragging
                            NumberAnimation {
                                duration: 220
                                easing.type: Easing.OutCubic
                            }
                        }

                        delegate: Rectangle {
                            id: listRow
                            required property var modelData
                            required property int index

                            readonly property bool selected: index === itemList.currentIndex

                            width: ListView.view.width
                            height: 44
                            color: "transparent"
                            transformOrigin: Item.Center
                            z: selected ? 1 : 0
                            scale: selected ? 1.035 : (rowMouse.containsMouse ? 1.018 : 1.0)

                            Behavior on scale {
                                NumberAnimation {
                                    duration: 300
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 3
                                radius: Theme.cardRadius
                                color: listRow.selected
                                    ? Theme.surfaceHigh
                                    : (rowMouse.containsMouse ? Theme.surfaceVariant : "transparent")
                                border.color: listRow.selected ? Theme.borderAccent : "transparent"
                                border.width: 1

                                Behavior on color {
                                    ColorAnimation { duration: 200 }
                                }
                            }

                            Rectangle {
                                x: 8
                                anchors.verticalCenter: parent.verticalCenter
                                width: 2
                                height: 20
                                radius: 1
                                color: Theme.accent
                                opacity: listRow.selected ? 1 : 0

                                Behavior on opacity {
                                    NumberAnimation { duration: 180 }
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 10
                                anchors.topMargin: 5
                                anchors.bottomMargin: 5
                                spacing: 10

                                Rectangle {
                                    width: 28
                                    height: 28
                                    radius: Theme.controlRadius
                                    color: Theme.surfaceVariant
                                    border.color: listRow.selected ? Theme.borderAccent : Theme.border
                                    border.width: 1

                                    Image {
                                        id: listIcon
                                        anchors.centerIn: parent
                                        width: 18
                                        height: 18
                                        source: modelData.icon !== "" ? Quickshell.iconPath(modelData.icon) : ""
                                        sourceSize.width: 18
                                        sourceSize.height: 18
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        visible: status === Image.Ready
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: ""
                                        font.pixelSize: 13
                                        font.family: Theme.iconFont
                                        color: Theme.fgMuted
                                        visible: modelData.icon === "" || listIcon.status !== Image.Ready
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.name
                                        font.family: Theme.ui
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                        color: Theme.fg
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.execString
                                        font.family: Theme.mono
                                        font.pixelSize: 8
                                        color: Theme.fgMuted
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: itemList.currentIndex = index
                                onClicked: {
                                    itemList.currentIndex = index
                                    root.launchItem(modelData)
                                }
                            }
                        }

                        ScrollBar.vertical: ScrollBar {
                            active: true
                            policy: ScrollBar.AsNeeded
                        }
                    }
                }
            }
        }
    }

    GlobalShortcut {
        name: "quickshell:launcher-toggle"
        description: "Toggle Application Launcher"
        onPressed: root.toggle()
    }

    function toggle() {
        overlay.visible = !overlay.visible;
        if (overlay.visible) {
            searchField.text = "";
            root.filterText = "";
            itemList.currentIndex = 0;
            Qt.callLater(function () { searchField.forceActiveFocus() });
        }
    }

    function launchItem(item) {
        item.execute();
        overlay.visible = false;
    }
}
