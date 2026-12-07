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
            implicitWidth: 640
            implicitHeight: 560
            radius: Theme.panelRadius
            color: Theme.surface
            border.color: Theme.border
            border.width: 1
            anchors.centerIn: parent

            MouseArea {
                anchors.fill: parent
                onClicked: mouse => mouse.accepted = true
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 6

                TextField {
                    id: searchField
                    Layout.fillWidth: true
                    height: 44
                    topPadding: 10; bottomPadding: 10; leftPadding: 18; rightPadding: 18
                    placeholderText: "Search applications…"
                    color: Theme.fg
                    placeholderTextColor: Theme.fgMuted
                    font.family: Theme.ui
                    font.pixelSize: 14
                    background: Rectangle {
                        radius: Theme.controlRadius; color: Theme.surfaceVariant
                        border.color: Theme.border; border.width: 1
                    }
                    onTextChanged: {
                        root.filterText = text;
                        itemList.currentIndex = 0;
                    }

                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Down) {
                            itemList.currentIndex = 0;
                            itemList.forceActiveFocus();
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            if (itemList.currentIndex >= 0 && itemList.currentIndex < root.filteredItems.length) {
                                root.launchItem(root.filteredItems[itemList.currentIndex]);
                            }
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Escape) {
                            overlay.visible = false;
                            event.accepted = true;
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Theme.controlRadius
                    color: "transparent"

                    ListView {
                        id: itemList
                        anchors.fill: parent
                        anchors.margins: 4
                        model: root.filteredItems
                        spacing: 2
                        focus: true
                        clip: true
                        currentIndex: 0

                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                if (itemList.currentIndex >= 0 && itemList.currentIndex < root.filteredItems.length) {
                                    root.launchItem(root.filteredItems[itemList.currentIndex]);
                                }
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Up) {
                                if (itemList.currentIndex <= 0) {
                                    searchField.forceActiveFocus();
                                } else {
                                    itemList.currentIndex = itemList.currentIndex - 1;
                                }
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Down) {
                                itemList.currentIndex = Math.min(root.filteredItems.length - 1, itemList.currentIndex + 1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Escape) {
                                overlay.visible = false;
                                event.accepted = true;
                            }
                        }

                        delegate: Rectangle {
                            required property var modelData
                            required property int index

                            width: itemList.width
                            height: 46
                            radius: Theme.controlRadius
                            color: {
                                if (index === itemList.currentIndex) return Theme.accent;
                                if (ma.containsMouse) return Theme.surfaceVariant;
                                return "transparent";
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 10

                                Rectangle {
                                    width: 30; height: 30; radius: Theme.controlRadius; color: Theme.surfaceVariant

                                    Image {
                                        id: appIcon
                                        anchors.centerIn: parent
                                        width: 20; height: 20
                                        source: modelData.icon !== "" ? Quickshell.iconPath(modelData.icon) : ""
                                        sourceSize.width: 20; sourceSize.height: 20
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        visible: status === Image.Ready
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: ""
                                        font.pixelSize: 15
                                        font.family: Theme.iconFont
                                        color: Theme.fgMuted
                                        visible: modelData.icon === "" || appIcon.status !== Image.Ready
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: 2

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.name
                                        font.family: Theme.ui
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                        color: index === itemList.currentIndex ? Theme.accentFg : Theme.fg
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.execString
                                        font.family: Theme.mono
                                        font.pixelSize: 9
                                        color: index === itemList.currentIndex ? Theme.accentFg : Theme.fgMuted
                                        elide: Text.ElideRight
                                        visible: root.filterText !== ""
                                    }
                                }
                            }

                            MouseArea {
                                id: ma
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    itemList.currentIndex = index;
                                    root.launchItem(modelData);
                                }
                            }
                        }

                        ScrollBar.vertical: ScrollBar {
                            active: true
                            policy: ScrollBar.AsNeeded
                        }
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: (filteredItems.length + (filteredItems.length === 1 ? " application" : " applications")).toUpperCase()
                    font.family: Theme.mono
                    font.pixelSize: 8
                    font.letterSpacing: 1.2
                    color: Theme.fgMuted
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
            searchField.forceActiveFocus();
        }
    }

    function launchItem(item) {
        item.execute();
        overlay.visible = false;
    }
}
