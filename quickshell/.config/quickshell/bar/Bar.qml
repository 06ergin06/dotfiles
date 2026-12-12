import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

// ── Bar Penceresi (Glyph-lite) ──────────────────────────────────────────────
Scope {
    id: root
    property alias emojiSelector: emojiHandler
    property alias clipboard: clipHandler
    signal clockClicked()
    property var brightnessItems: []
    property var volumeItems: []

    function refreshBrightness(showOsd) {
        for (var i = 0; i < brightnessItems.length; i++) {
            brightnessItems[i].refreshBrightness(showOsd)
        }
    }

    function refreshVolume() {
        for (var i = 0; i < volumeItems.length; i++) {
            volumeItems[i].refreshVolume()
        }
    }

    function showKbdOsd() {
        for (var i = 0; i < brightnessItems.length; i++)
            brightnessItems[i].showKbdOsd()
    }

    Loader {
        id: emojiLoader
        active: false
        source: "EmojiSelector.qml"
        onLoaded: item.closed.connect(function() {
            Qt.callLater(function() { emojiLoader.active = false })
        })
    }

    Loader {
        id: clipLoader
        active: false
        source: "Clipboard.qml"
        onLoaded: item.closed.connect(function() {
            Qt.callLater(function() { clipLoader.active = false })
        })
    }

    QtObject {
        id: emojiHandler
        function toggle() {
            if (!emojiLoader.active) emojiLoader.active = true
            if (emojiLoader.item) emojiLoader.item.toggle()
        }
    }

    QtObject {
        id: clipHandler
        function toggle() {
            if (!clipLoader.active) clipLoader.active = true
            if (clipLoader.item) clipLoader.item.toggle()
        }
    }

    // Her ekrana bir bar aç
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            anchors {
                top: true
                left: true
                right: true
            }
            exclusiveZone: Theme.barHeight
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            implicitHeight: Theme.barHeight
            color: "transparent"

            Rectangle {
                id: pill
                anchors.fill: parent
                radius: Theme.barRadius
                color: Theme.surface
                border.color: Theme.border
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.barPaddingH
                    anchors.rightMargin: Theme.barPaddingH
                    spacing: 0

                    // ── Sol: mark, workspace'ler, pencere başlığı ────────────
                    RowLayout {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: Theme.itemSpacing

                        Workspaces {}

                        ActiveWindow {
                            id: awItem
                            visible: awItem.labelText !== ""
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    // ── Sağ: sade tray ──────────────────────────────────────
                    RowLayout {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 2

                        PillButton {
                            implicitWidth: netItem.implicitWidth + Theme.pillPaddingH * 2
                            Network { id: netItem; anchors.centerIn: parent; barWindow: win }
                        }
                        PillButton {
                            implicitWidth: btItem.implicitWidth + Theme.pillPaddingH * 2
                            Bluetooth { id: btItem; anchors.centerIn: parent; barWindow: win }
                        }
                        PillButton {
                            implicitWidth: volItem.implicitWidth + Theme.pillPaddingH * 2
                            Volume { id: volItem; anchors.centerIn: parent; barWindow: win; Component.onCompleted: root.volumeItems.push(this) }
                        }
                        PillButton {
                            implicitWidth: brItem.implicitWidth + Theme.pillPaddingH * 2
                            Brightness { id: brItem; anchors.centerIn: parent; barWindow: win; Component.onCompleted: root.brightnessItems.push(this) }
                        }
                        PillButton {
                            implicitWidth: batItem.implicitWidth + Theme.pillPaddingH * 2
                            Battery { id: batItem; anchors.centerIn: parent; barWindow: win }
                        }
                        PillButton {
                            implicitWidth: cafItem.implicitWidth + Theme.pillPaddingH * 2
                            Caffeine { id: cafItem; anchors.centerIn: parent }
                        }
                        PillButton {
                            implicitWidth: notifItem.implicitWidth + Theme.pillPaddingH * 2
                            Notifications { id: notifItem; anchors.centerIn: parent; barWindow: win }
                        }
                        PillButton {
                            implicitWidth: kdeItem.implicitWidth + Theme.pillPaddingH * 2
                            KdeConnect { id: kdeItem; anchors.centerIn: parent; barWindow: win }
                        }
                        PillButton {
                            implicitWidth: powerItem.implicitWidth + Theme.pillPaddingH * 2
                            PowerMenu { id: powerItem; anchors.centerIn: parent; barWindow: win }
                        }
                    }
                }

                // Saat tam merkezde
                Clock {
                    anchors.centerIn: parent
                    z: 1
                    onClicked: root.clockClicked()
                }
            }
        }
    }
}
