import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell._Window
import Quickshell.Services.Pipewire

Item {
    id: root
    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    property var barWindow: null
    property real sinkVolume: 0
    property bool sinkMuted: false
    property real sourceVolume: 0
    property bool sourceMuted: false
    property var sinkList: []
    property var sourceList: []
    property string sinkDefaultName: ""
    property string sourceDefaultName: ""
    property bool _osdPending: false
    property bool _osdArmed: false

    readonly property string icon: {
        if (sinkMuted || sinkVolume < 0.01) return "󰖁"
        if (sinkVolume < 0.33) return "󰕿"
        return "󰕾"
    }

    Timer {
        interval: 5000
        running: volMenu.visible
        repeat: true
        onTriggered: {
            sinkPoll.running = true
            srcPoll.running = true
            statusPoll.running = true
        }
    }

    function refreshVolume() {
        sinkPoll.running = true
        srcPoll.running = true
    }
    function refreshStatus() { statusPoll.running = true }

    // Pipewire bildirimleriyle arayüzü canlı tut; dış "refresh" script'ine gerek kalmaz.
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource].filter(Boolean)
    }

    Connections {
        target: Pipewire
        function onDefaultAudioSinkChanged() { root.refreshVolume(); root.refreshStatus() }
        function onDefaultAudioSourceChanged() { root.refreshVolume(); root.refreshStatus() }
    }

    Connections {
        target: (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio) || null
        function onVolumesChanged() { root._osdPending = true; root.refreshVolume() }
        function onMutedChanged() { root._osdPending = true; root.refreshVolume() }
    }

    Connections {
        target: (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio) || null
        function onVolumesChanged() { root.refreshVolume() }
        function onMutedChanged() { root.refreshVolume() }
    }

    function pollDevice(proc, volProp, mutedProp, sliderRef) {
        return {
            proc: proc,
            onFinished: function(text) {
                var match = text.match(/Volume:\s*([\d.]+)/)
                if (match) {
                    root[volProp] = parseFloat(match[1])
                    if (!sliderRef.dragging) sliderRef.sliderValue = root[volProp]
                }
                root[mutedProp] = text.includes("MUTED")
            }
        }
    }

    Process {
        id: sinkPoll
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
        stdout: StdioCollector {
            onStreamFinished: {
                var match = this.text.match(/Volume:\s*([\d.]+)/)
                if (match) {
                    root.sinkVolume = parseFloat(match[1])
                    if (!volSlider.dragging) volSlider.sliderValue = root.sinkVolume
                }
                root.sinkMuted = this.text.includes("MUTED")

                if (root._osdPending) {
                    root._osdPending = false
                    if (root._osdArmed)
                        OsdService.showVolume(root.sinkVolume, root.sinkMuted)
                }
                root._osdArmed = true
            }
        }
    }

    Process {
        id: srcPoll
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SOURCE@"]
        stdout: StdioCollector {
            onStreamFinished: {
                var match = this.text.match(/Volume:\s*([\d.]+)/)
                if (match) {
                    root.sourceVolume = parseFloat(match[1])
                    if (!micSlider.dragging) micSlider.sliderValue = root.sourceVolume
                }
                root.sourceMuted = this.text.includes("MUTED")
            }
        }
    }

    Process { id: sinkSetVol; command: ["true"] }
    Process { id: sinkSetMute; command: ["true"] }
    Process { id: srcSetVol; command: ["true"] }
    Process { id: srcSetMute; command: ["true"] }
    Process {
        id: setDefaultSink
        command: ["true"]
        onExited: { statusPoll.running = true; sinkPoll.running = true }
    }
    Process {
        id: setDefaultSource
        command: ["true"]
        onExited: { statusPoll.running = true; srcPoll.running = true }
    }

    Process {
        id: statusPoll
        command: ["wpctl", "status"]
        stdout: StdioCollector { onStreamFinished: root.parseDevices(this.text) }
    }

    Component.onCompleted: { sinkPoll.running = true; srcPoll.running = true }

    function setSinkVolume(v) {
        sinkVolume = v
        sinkSetVol.command = ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", v.toFixed(2)]
        sinkSetVol.running = true
    }

    function toggleSinkMute() {
        sinkMuted = !sinkMuted
        sinkSetMute.command = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", sinkMuted ? "1" : "0"]
        sinkSetMute.running = true
    }

    function setSourceVolume(v) {
        sourceVolume = v
        srcSetVol.command = ["wpctl", "set-volume", "@DEFAULT_AUDIO_SOURCE@", v.toFixed(2)]
        srcSetVol.running = true
    }

    function toggleSourceMute() {
        sourceMuted = !sourceMuted
        srcSetMute.command = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", sourceMuted ? "1" : "0"]
        srcSetMute.running = true
    }

    function parseDevices(text) {
        var lines = text.split('\n')
        var sinks = [], sources = [], section = "", media = ""
        root.sinkDefaultName = ""
        root.sourceDefaultName = ""
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i]
            var trimmed = line.trim()
            if (trimmed === "Audio") { media = "audio"; section = ""; continue }
            if (trimmed === "Video" || trimmed === "Settings") { media = ""; section = ""; continue }
            if (media !== "audio") continue
            if (line.indexOf('├─ Sinks:') >= 0) { section = "sinks"; continue }
            if (line.indexOf('├─ Sources:') >= 0) { section = "sources"; continue }
            if (line.indexOf('├─ Filters:') >= 0) { section = "filters"; continue }
            if (line.match(/^\s*[├└]─/)) { section = ""; continue }
            if (section === "") continue

            var match = line.match(/│\s+(\*)?\s*(\d+)\.\s+(.+)/)
            if (!match) continue
            var rawName = match[3].trim()
            var displayName = rawName.replace(/\s*\[.*/, '').trim()
            var id = parseInt(match[2])
            var isDefault = match[1] === '*'

            if (section === "sinks") {
                sinks.push({ id: id, name: displayName, isDefault: isDefault })
                if (isDefault) root.sinkDefaultName = displayName
            } else if (section === "sources") {
                sources.push({ id: id, name: displayName, isDefault: isDefault })
                if (isDefault) root.sourceDefaultName = displayName
            } else if (section === "filters") {
                var isSource = rawName.indexOf('Audio/Source') >= 0
                if (isSource) {
                    var cleanName = displayName
                        .replace(/[0-9A-F]{2}:[0-9A-F]{2}:[0-9A-F]{2}:[0-9A-F]{2}:[0-9A-F]{2}:[0-9A-F]{2}/, '')
                        .replace(/^[._]+/, '')
                    if (cleanName.indexOf('bluez') === 0) cleanName = "Bluetooth Headset"
                    var sourceName = cleanName + " (Mic)"
                    sources.push({ id: id, name: sourceName, isDefault: isDefault })
                    if (isDefault) root.sourceDefaultName = sourceName
                }
            }
        }
        root.sinkList = sinks
        root.sourceList = sources
    }

    RowLayout {
        id: row
        anchors.fill: parent
        spacing: 4
        Text {
            text: root.icon
            font.pixelSize: 15
            font.family: Theme.iconFont
            color: sinkMuted ? Theme.fgMuted : Theme.fg
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            volMenu.visible ? volMenu.visible = false : volMenu.visible = true
            if (volMenu.visible) {
                refreshVolume()
                refreshStatus()
            }
        }
        onWheel: event => {
            var delta = event.angleDelta.y > 0 ? 0.05 : -0.05
            root.setSinkVolume(Math.max(0, Math.min(1, sinkVolume + delta)))
        }
    }

    Item {
        id: anchorPoint
        x: -40; y: root.height + 20; width: root.width; height: 1
    }

    PopupWindow {
        id: volMenu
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
            popupWindow: volMenu

            Flickable {
                anchors.fill: parent
                anchors.margins: 14
                contentHeight: contentColumn.height
                clip: true

                ColumnLayout {
                    id: contentColumn
                    width: parent.width
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            text: "SOUND"
                            font.family: Theme.dot
                            font.pixelSize: 22
                            color: Theme.fg
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        Text {
                            text: root.sinkMuted ? "MUTED" : "ON"
                            font.family: Theme.mono
                            font.pixelSize: 8
                            font.letterSpacing: 1.2
                            color: root.sinkMuted ? Theme.fgMuted : Theme.accent
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Theme.border
                    }

                    Text {
                        text: "OUTPUT"
                        font.family: Theme.mono
                        font.pixelSize: 9
                        font.letterSpacing: 1
                        color: Theme.fgMuted
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: root.icon
                            font.pixelSize: 18
                            font.family: Theme.iconFont
                            color: root.sinkMuted ? Theme.fgMuted : Theme.fg
                            Layout.preferredWidth: 22
                            horizontalAlignment: Text.AlignHCenter
                        }

                        SliderBar {
                            id: volSlider
                            Layout.fillWidth: true
                            sliderValue: root.sinkVolume
                            trackColor: root.sinkMuted ? Theme.fgMuted : Theme.accent
                            onMoved: root.setSinkVolume(sliderValue)
                        }

                        Text {
                            text: Math.round(root.sinkVolume * 100) + "%"
                            font.family: Theme.dot
                            font.pixelSize: 11
                            color: root.sinkMuted ? Theme.fgMuted : Theme.fg
                            Layout.preferredWidth: 32
                            horizontalAlignment: Text.AlignRight
                        }

                        Rectangle {
                            width: 54
                            height: 24
                            radius: Theme.controlRadius
                            color: root.sinkMuted ? Theme.surfaceHigh : Theme.surface
                            border.color: Theme.border
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: root.sinkMuted ? "UNMUTE" : "MUTE"
                                font.family: Theme.mono
                                font.pixelSize: 8
                                font.letterSpacing: 0.5
                                color: root.sinkMuted ? Theme.fgMuted : Theme.fg
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleSinkMute()
                            }
                        }
                    }

                    Repeater {
                        model: root.sinkList

                        delegate: Rectangle {
                            required property var modelData
                            width: parent.width
                            height: 34
                            radius: Theme.controlRadius
                            color: rowHover.hovered || modelData.isDefault
                                ? Theme.surfaceVariant
                                : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 8

                                Text {
                                    text: "󰕾"
                                    font.family: Theme.iconFont
                                    font.pixelSize: 12
                                    color: modelData.isDefault ? Theme.fg : Theme.fgMuted
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.name
                                    font.family: Theme.ui
                                    font.pixelSize: 11
                                    color: Theme.fg
                                    elide: Text.ElideRight
                                }

                                Text {
                                    visible: modelData.isDefault
                                    text: "󰄬"
                                    font.family: Theme.iconFont
                                    font.pixelSize: 11
                                    color: Theme.fgMuted
                                }

                                Rectangle {
                                    visible: !modelData.isDefault
                                    width: 42
                                    height: 22
                                    radius: Theme.controlRadius
                                    color: sinkUseMouse.containsMouse ? Theme.surfaceHigh : Theme.surface
                                    border.color: Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "USE"
                                        font.family: Theme.mono
                                        font.pixelSize: 8
                                        color: Theme.fg
                                    }

                                    MouseArea {
                                        id: sinkUseMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            setDefaultSink.command = ["wpctl", "set-default", String(modelData.id)]
                                            setDefaultSink.running = true
                                        }
                                    }
                                }
                            }

                            HoverHandler {
                                id: rowHover
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Theme.border
                    }

                    Text {
                        text: "INPUT"
                        font.family: Theme.mono
                        font.pixelSize: 9
                        font.letterSpacing: 1
                        color: Theme.fgMuted
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "󰍬"
                            font.pixelSize: 16
                            font.family: Theme.iconFont
                            color: root.sourceMuted ? Theme.fgMuted : Theme.fg
                        }

                        SliderBar {
                            id: micSlider
                            Layout.fillWidth: true
                            sliderValue: root.sourceVolume
                            trackColor: root.sourceMuted ? Theme.fgMuted : Theme.accent
                            onMoved: root.setSourceVolume(sliderValue)
                        }

                        Text {
                            text: Math.round(root.sourceVolume * 100) + "%"
                            font.family: Theme.dot
                            font.pixelSize: 11
                            color: root.sourceMuted ? Theme.fgMuted : Theme.fg
                            Layout.preferredWidth: 32
                            horizontalAlignment: Text.AlignRight
                        }

                        Rectangle {
                            width: 54
                            height: 24
                            radius: Theme.controlRadius
                            color: root.sourceMuted ? Theme.surfaceHigh : Theme.surface
                            border.color: Theme.border
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: root.sourceMuted ? "UNMUTE" : "MUTE"
                                font.family: Theme.mono
                                font.pixelSize: 8
                                font.letterSpacing: 0.5
                                color: root.sourceMuted ? Theme.fgMuted : Theme.fg
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleSourceMute()
                            }
                        }
                    }

                    Repeater {
                        model: root.sourceList

                        delegate: Rectangle {
                            required property var modelData
                            width: parent.width
                            height: 34
                            radius: Theme.controlRadius
                            color: rowHover.hovered || modelData.isDefault
                                ? Theme.surfaceVariant
                                : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 8

                                Text {
                                    text: "󰍬"
                                    font.family: Theme.iconFont
                                    font.pixelSize: 11
                                    color: modelData.isDefault ? Theme.fg : Theme.fgMuted
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.name
                                    font.family: Theme.ui
                                    font.pixelSize: 11
                                    color: Theme.fg
                                    elide: Text.ElideRight
                                }

                                Text {
                                    visible: modelData.isDefault
                                    text: "󰄬"
                                    font.family: Theme.iconFont
                                    font.pixelSize: 11
                                    color: Theme.fgMuted
                                }

                                Rectangle {
                                    visible: !modelData.isDefault
                                    width: 42
                                    height: 22
                                    radius: Theme.controlRadius
                                    color: sourceUseMouse.containsMouse ? Theme.surfaceHigh : Theme.surface
                                    border.color: Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "USE"
                                        font.family: Theme.mono
                                        font.pixelSize: 8
                                        color: Theme.fg
                                    }

                                    MouseArea {
                                        id: sourceUseMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            setDefaultSource.command = ["wpctl", "set-default", String(modelData.id)]
                                            setDefaultSource.running = true
                                        }
                                    }
                                }
                            }

                            HoverHandler {
                                id: rowHover
                            }
                        }
                    }
                }
            }
        }
    }
}
