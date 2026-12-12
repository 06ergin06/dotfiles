import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell._Window

Item {
    id: root
    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    property var barWindow: null
    property real brightness: 0
    property int brightnessMax: 100
    property int kbdBacklight: 0
    readonly property int kbdBacklightMax: 3
    property bool nlActive: NightLightService.active
    property int nlTemp: NightLightService.temperature
    property bool _osdPending: false
    property bool _kbdFileReady: false
    property int _kbdLastFile: -1

    // Fn+F7 / asusctl / bar slider fark etmeksizin LED değişimini yakala.
    // sysfs inotify desteklemediği için küçük bir yoklama kullanıyoruz.
    FileView {
        id: kbdFile
        path: "/sys/class/leds/asus::kbd_backlight/brightness"
        onTextChanged: {
            const val = parseInt(kbdFile.text().trim())
            if (isNaN(val) || val === root._kbdLastFile)
                return
            root._kbdLastFile = val
            root.kbdBacklight = val
            if (root._kbdFileReady)
                OsdService.showKeyboard(val / root.kbdBacklightMax)
            root._kbdFileReady = true
        }
    }

    Timer {
        interval: 250
        running: true
        repeat: true
        onTriggered: kbdFile.reload()
    }

    function queueNlTemp(t) { NightLightService.setTemperatureThrottled(t) }

    function refreshBrightness(showOsd) {
        if (showOsd === true)
            root._osdPending = true
        if (brightnessMax > 100)
            brightnessPoll.running = true;
        else
            brightnessMaxPoll.running = true;
    }

    Process {
        id: brightnessMaxPoll
        command: ["brightnessctl", "max"]
        stdout: StdioCollector {
            onStreamFinished: {
                var val = parseInt(this.text.trim());
                if (!isNaN(val) && val > 0)
                    root.brightnessMax = val;
                brightnessPoll.running = true;
            }
        }
    }

    Process {
        id: brightnessPoll
        command: ["brightnessctl", "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                var val = parseInt(this.text.trim());
                if (!isNaN(val))
                    root.brightness = val / root.brightnessMax;

                if (root._osdPending) {
                    root._osdPending = false;
                    OsdService.showBrightness(root.brightness);
                }
            }
        }
    }

    Process {
        id: brightnessSet
        command: ["true"]
    }

    Process {
        id: kbdPoll
        command: ["brightnessctl", "-d", "asus::kbd_backlight", "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                var val = parseInt(this.text.trim());
                if (!isNaN(val))
                    root.kbdBacklight = val;
            }
        }
    }

    Process {
        id: kbdSet
        command: ["true"]
    }

    function nlToggle() { NightLightService.toggle() }

    function setBrightness(v) {
        root.brightness = v;
        OsdService.showBrightness(v);
        brightnessSet.command = ["brightnessctl", "set", String(Math.round(v * brightnessMax))];
        brightnessSet.running = true;
    }

    function setKbdBacklight(v) {
        var level = Math.max(0, Math.min(kbdBacklightMax, Math.round(v)));
        root.kbdBacklight = level;
        kbdSet.command = ["brightnessctl", "-d", "asus::kbd_backlight", "set", String(level)];
        kbdSet.running = true;
    }

    RowLayout {
        id: row
        anchors.fill: parent
        spacing: 4

        Text {
            text: root.nlActive ? "󰖔" : "󰖨"
            font.pixelSize: 15
            font.family: Theme.iconFont
            color: root.nlActive ? Theme.accent : Theme.fg
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            popup.visible ? popup.visible = false : popup.visible = true;
            if (popup.visible) {
                refreshBrightness();
                kbdPoll.running = true;
            }
        }
    }

    Item {
        id: anchorPoint
        x: -20
        y: root.height + 20
        width: root.width
        height: 1
    }

    PopupWindow {
        id: popup
        visible: false
        implicitWidth: Theme.popupWidth
        implicitHeight: Theme.popupHeight
        grabFocus: true

        anchor.window: root.barWindow
        anchor.item: anchorPoint
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Bottom

        color: "transparent"

        PopupContent {
            popupWindow: popup

            Flickable {
                anchors.fill: parent
                anchors.margins: 14
                contentHeight: popupColumn.implicitHeight

                ColumnLayout {
                    id: popupColumn
                    width: parent.width
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            text: "BRIGHTNESS"
                            font.family: Theme.dot
                            font.pixelSize: 22
                            color: Theme.fg
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        Text {
                            text: Math.round(root.brightness * 100) + "%"
                            font.family: Theme.dot
                            font.pixelSize: 14
                            color: Theme.fg
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Theme.border
                    }

                    Text {
                        text: "DISPLAY"
                        font.family: Theme.mono
                        font.pixelSize: 9
                        font.letterSpacing: 1
                        color: Theme.fgMuted
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "󰖨"
                            font.pixelSize: 16
                            font.family: Theme.iconFont
                            color: Theme.fg
                        }

                        SliderBar {
                            Layout.fillWidth: true
                            sliderValue: root.brightness
                            trackColor: Theme.accent
                            onMoved: {
                                root.setBrightness(sliderValue);
                                brightnessPoll.running = true;
                            }
                        }

                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Theme.border
                    }

                    Text {
                        text: "KEYBOARD BACKLIGHT"
                        font.family: Theme.mono
                        font.pixelSize: 9
                        font.letterSpacing: 1
                        color: Theme.fgMuted
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "󰌌"
                            font.pixelSize: 16
                            font.family: Theme.iconFont
                            color: Theme.fg
                        }

                        SliderBar {
                            Layout.fillWidth: true
                            sliderValue: root.kbdBacklight / root.kbdBacklightMax
                            trackColor: Theme.accent
                            onMoved: {
                                var level = Math.round(sliderValue * root.kbdBacklightMax);
                                sliderValue = level / root.kbdBacklightMax;
                                root.setKbdBacklight(level);
                            }
                        }

                        Text {
                            text: Math.round(root.kbdBacklight / root.kbdBacklightMax * 100) + "%"
                            font.family: Theme.dot
                            font.pixelSize: 11
                            color: Theme.fg
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: 30
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Theme.border
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            text: "NIGHT LIGHT"
                            font.family: Theme.mono
                            font.pixelSize: 9
                            font.letterSpacing: 1
                            color: Theme.fgMuted
                        }
                        Item {
                            Layout.fillWidth: true
                        }

                        Rectangle {
                            height: 20
                            width: 36
                            radius: 10
                            color: root.nlActive ? Theme.accent : Theme.surfaceVariant
                            Behavior on color {
                                ColorAnimation {
                                    duration: 150
                                }
                            }

                            Rectangle {
                                width: 16
                                height: 16
                                radius: 8
                                color: root.nlActive ? Theme.accentFg : Theme.fg
                                x: root.nlActive ? parent.width - width - 2 : 2
                                y: 2
                                Behavior on x {
                                    NumberAnimation {
                                        duration: 150
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.nlToggle()
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        visible: root.nlActive

                        Text {
                            text: "\u2600\uFE0F"
                            font.pixelSize: 12
                            color: Theme.fgMuted
                        }

                        SliderBar {
                            Layout.fillWidth: true
                            sliderValue: (root.nlTemp - 3000) / (6500 - 3000)
                            trackColor: Theme.accent
                            onMoved: {
                                var temp = Math.round(3000 + sliderValue * (6500 - 3000));
                                root.queueNlTemp(temp);
                            }
                        }

                        Text {
                            text: "\uD83C\uDF19"
                            font.pixelSize: 12
                            color: Theme.fgMuted
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.nlActive ? root.nlTemp + "K" : ""
                        font.family: Theme.dot
                        font.pixelSize: 11
                        color: Theme.fgMuted
                        visible: root.nlActive
                    }
                }
            }
        }
    }

    Component.onCompleted: brightnessMaxPoll.running = true
}
