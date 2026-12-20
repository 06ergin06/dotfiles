import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell._Window

// ── Bluetooth göstergesi ve cihaz menüsü ────────────────────────────────────
Item {
    id: root

    implicitWidth: barRow.implicitWidth
    implicitHeight: barRow.implicitHeight

    property var barWindow: null
    readonly property var adapter: Bluetooth.defaultAdapter

    // Cihazların durum sinyalleri bağlantı bilgisini yeniden hesaplatsın
    property int revision: 0

    // Eşleştirme modu: 120 sn boyunca pairable + discoverable
    property bool pairingActive: false
    property int pairingRemaining: 0

    // Tarama: tek ve kalıcı bir bluetoothctl oturumu üzerinden scan on/off.
    // Böylece StopDiscovery aynı D-Bus istemcisinden gider; sahipsiz kalmaz.
    property bool scanActive: false
    property string _pendingScanCmd: ""

    Process {
        id: scanProc
        command: ["bluetoothctl"]
        stdinEnabled: true
        running: false
        stdout: SplitParser {
            onRead: (line) => {
                if (line.indexOf("Discovery stopped") !== -1
                        || line.indexOf("Failed to stop discovery") !== -1)
                    root.finishScan()
            }
        }
        stderr: SplitParser { onRead: (line) => {} }
        onStarted: {
            if (root._pendingScanCmd !== "") {
                scanProc.write(root._pendingScanCmd)
                root._pendingScanCmd = ""
            }
        }
        onExited: (exitCode, exitStatus) => {
            root._pendingScanCmd = ""
            root.scanActive = false
        }
    }

    Timer {
        id: scanQuitFallback
        interval: 2000
        repeat: false
        onTriggered: {
            if (!root.scanActive && scanProc.running) {
                scanProc.write("quit\n")
                root._pendingScanCmd = ""
            }
        }
    }

    Component.onDestruction: {
        scanQuitFallback.stop()
        if (scanProc.running)
            scanProc.write("scan off\nquit\n")
        root.scanActive = false
    }

    readonly property real headerButtonWidth: Math.max(scanMetrics.width, pairMetrics.width) + 18

    TextMetrics {
        id: scanMetrics
        font.family: Theme.mono
        font.pixelSize: 9
        font.letterSpacing: 1.2
        text: "STOP SCAN"
    }

    TextMetrics {
        id: pairMetrics
        font.family: Theme.mono
        font.pixelSize: 9
        font.letterSpacing: 1.2
        text: "PAIRING"
    }

    Timer {
        id: pairingTimer
        interval: 1000
        repeat: true
        onTriggered: {
            if (!root.pairingActive)
                return
            if (!root.adapter || !root.adapter.enabled) {
                root.stopPairing()
                return
            }
            root.pairingRemaining -= 1
            if (root.pairingRemaining <= 0)
                root.stopPairing()
        }
    }

    function startPairing() {
        if (!root.adapter || !root.adapter.enabled)
            return
        root.adapter.pairableTimeout = 120
        root.adapter.discoverableTimeout = 120
        root.adapter.pairable = true
        root.adapter.discoverable = true
        root.pairingRemaining = 120
        root.pairingActive = true
        pairingTimer.restart()
    }

    function stopPairing() {
        pairingTimer.stop()
        root.pairingActive = false
        root.pairingRemaining = 0
        if (root.adapter && root.adapter.enabled) {
            root.adapter.pairable = false
            root.adapter.discoverable = false
        }
    }

    function togglePairing() {
        if (root.pairingActive)
            root.stopPairing()
        else
            root.startPairing()
    }

    function sendScanCmd(cmd) {
        const data = cmd + "\n"
        if (scanProc.running) {
            scanProc.write(data)
        } else {
            root._pendingScanCmd = data
            scanProc.running = true
        }
    }

    function startScan() {
        if (!root.adapter || !root.adapter.enabled || root.scanActive || scanProc.running)
            return
        root.scanActive = true
        scanQuitFallback.stop()
        root.sendScanCmd("scan on")
    }

    function finishScan() {
        if (root.scanActive || !scanProc.running)
            return
        scanQuitFallback.stop()
        scanProc.write("quit\n")
    }

    function stopScan() {
        if (!root.scanActive)
            return
        root.scanActive = false
        if (scanProc.running) {
            scanProc.write("scan off\n")
            scanQuitFallback.restart()
        }
    }

    function toggleScan() {
        if (root.scanActive)
            root.stopScan()
        else
            root.startScan()
    }

    readonly property var connectedDevice: {
        const rev = root.revision // bağlı cihazlar değişince bağımlılığı tazele
        const devices = Bluetooth.devices.values
        let candidate = null

        for (let i = 0; i < devices.length; i++) {
            const device = devices[i]
            if (!device.connected)
                continue

            // Şarj bilgisi olan cihazı tercih et
            if (device.batteryAvailable)
                return device
            if (!candidate)
                candidate = device
        }
        return candidate
    }

    readonly property bool connected: root.connectedDevice !== null
    readonly property bool hasBattery: root.connectedDevice
        ? (root.connectedDevice.batteryAvailable && root.connectedDevice.battery >= 0)
        : false
    readonly property int batteryPercent: root.hasBattery ? Math.round(root.connectedDevice.battery * 100) : -1

    // Bağlılar en üstte, sonra eşleşmişler, en altta yeni cihazlar
    function deviceRank(device) {
        if (device.connected) return 0
        if (device.paired) return 1
        return 2
    }

    function deviceSortName(device) {
        return (device.name || device.deviceName || device.address || "").toLowerCase()
    }

    readonly property var sortedDevices: {
        const rev = root.revision // cihaz listesi değişince sıralamayı tazele
        const devices = Bluetooth.devices.values.slice()
        devices.sort(function (a, b) {
            const rank = root.deviceRank(a) - root.deviceRank(b)
            if (rank !== 0) return rank
            return root.deviceSortName(a).localeCompare(root.deviceSortName(b))
        })
        return devices
    }

    readonly property string icon: root.adapter && root.adapter.enabled ? "󰂯" : "󰂲"
    readonly property color iconColor: {
        if (!root.adapter || !root.adapter.enabled) return Theme.fgMuted
        if (root.connected) return Theme.accent
        return Theme.fg
    }

    function batteryLevelColor(percent) {
        if (percent <= 20) return Theme.error
        if (percent <= 40) return Theme.warning
        return Theme.fgMuted
    }

    readonly property color batteryColor: root.batteryLevelColor(root.batteryPercent)

    function statusText(device) {
        if (device.connected) return "Connected"
        if (device.pairing) return "Pairing…"
        if (device.state === BluetoothDeviceState.Connecting) return "Connecting…"
        if (device.state === BluetoothDeviceState.Disconnecting) return "Disconnecting…"
        if (device.paired) return "Paired"
        return "Not paired"
    }

    function actionText(device) {
        if (device.connected) return "Disconnect"
        if (device.pairing) return "Cancel"
        if (device.paired) return "Connect"
        return "Pair"
    }

    function deviceIcon(device) {
        const icon = (device.icon || "").toLowerCase()
        if (icon.indexOf("headset") !== -1 || icon.indexOf("headphone") !== -1 || icon.indexOf("audio") !== -1)
            return "󰋋"
        if (icon.indexOf("keyboard") !== -1)
            return "󰌌"
        if (icon.indexOf("mouse") !== -1)
            return "󰍽"
        if (icon.indexOf("phone") !== -1)
            return "󰏲"
        if (icon.indexOf("computer") !== -1 || icon.indexOf("laptop") !== -1)
            return "󰌢"
        if (icon.indexOf("game") !== -1)
            return "󰊗"
        return "󰂯"
    }

    // ── Bardaki görünüm ─────────────────────────────────────────────────────
    RowLayout {
        id: barRow
        anchors.centerIn: parent
        spacing: 3

        Text {
            text: root.icon
            font.pixelSize: 15
            font.family: Theme.iconFont
            color: root.iconColor
        }
    }

    // Cihaz durumu değişince bardaki bilgiyi tazele
    Repeater {
        model: Bluetooth.devices

        Item {
            required property var modelData
            visible: false

            Component.onCompleted: {
                if (modelData.paired && !modelData.trusted)
                    modelData.trusted = true
            }

            Connections {
                target: modelData
                function onConnectedChanged() { root.revision++ }
                function onBatteryAvailableChanged() { root.revision++ }
                function onPairingChanged() { root.revision++ }
                function onPairedChanged() {
                    root.revision++
                    if (modelData.paired && !modelData.trusted)
                        modelData.trusted = true
                }
                function onNameChanged() { root.revision++ }
                function onDeviceNameChanged() { root.revision++ }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            btMenu.visible = !btMenu.visible
        }
    }

    Item {
        id: anchorPoint
        x: -40
        y: root.height + 20
        width: root.width
        height: 1
    }

    // ── Cihaz menüsü ────────────────────────────────────────────────────────
    PopupWindow {
        id: btMenu
        visible: false
        implicitWidth: Theme.popupWidth
        implicitHeight: Theme.popupHeight
        grabFocus: true

        anchor.window: root.barWindow
        anchor.item: anchorPoint
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Bottom

        color: "transparent"

        onVisibleChanged: {
            if (!visible)
                root.stopScan()
            else
                deviceList.contentY = 0
        }

        PopupContent {
            popupWindow: btMenu

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                // Başlık + açma/kapama düğmesi
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "BLUETOOTH"
                        font.family: Theme.dot
                        font.pixelSize: 22
                        color: Theme.fg
                    }

                    Text {
                        text: (!root.adapter ? "No adapter" : (root.adapter.enabled ? "On" : "Off")).toUpperCase()
                        font.family: Theme.mono
                        font.pixelSize: 8
                        font.letterSpacing: 1.2
                        color: Theme.fgMuted
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Rectangle {
                        id: toggle
                        width: 40
                        height: 22
                        radius: 11
                        color: root.adapter && root.adapter.enabled ? Theme.accent : Theme.surfaceVariant
                        border.color: Theme.border
                        border.width: 1
                        opacity: root.adapter ? 1 : 0.5

                        Behavior on color {
                            ColorAnimation {
                                duration: 150
                            }
                        }

                        Rectangle {
                            width: 16
                            height: 16
                            radius: Theme.controlRadius
                            color: root.adapter && root.adapter.enabled ? Theme.accentFg : Theme.fg
                            x: root.adapter && root.adapter.enabled ? toggle.width - width - 3 : 3
                            y: 2
                            Behavior on x {
                                NumberAnimation {
                                    duration: 150
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            enabled: root.adapter !== null
                            onClicked: {
                                if (root.adapter.enabled)
                                    root.stopScan()
                                root.adapter.enabled = !root.adapter.enabled
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
                }

                // Tarama çubuğu
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    visible: root.adapter && root.adapter.enabled

                    Rectangle {
                        width: root.headerButtonWidth
                        height: 24
                        radius: Theme.controlRadius
                        color: scanMouse.containsMouse ? Theme.surfaceVariant : Theme.surface
                        border.color: root.scanActive ? Theme.accent : Theme.border
                        border.width: 1

                        Text {
                            id: scanLabel
                            anchors.centerIn: parent
                            text: root.scanActive ? "STOP SCAN" : "SCAN"
                            font.family: Theme.mono
                            font.pixelSize: 9
                            font.letterSpacing: 1.2
                            color: root.scanActive ? Theme.accent : Theme.fg
                        }

                        MouseArea {
                            id: scanMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleScan()
                        }
                    }

                    Rectangle {
                        width: root.headerButtonWidth
                        height: 24
                        radius: Theme.controlRadius
                        color: pairMouse.containsMouse ? Theme.surfaceVariant : Theme.surface
                        border.color: root.pairingActive ? Theme.accent : Theme.border
                        border.width: 1

                        Text {
                            id: pairLabel
                            anchors.centerIn: parent
                            text: root.pairingActive ? "CANCEL" : "PAIRING"
                            font.family: Theme.mono
                            font.pixelSize: 9
                            font.letterSpacing: 1.2
                            color: root.pairingActive ? Theme.accent : Theme.fg
                        }

                        MouseArea {
                            id: pairMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.togglePairing()
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Text {
                        text: root.pairingActive
                            ? "PAIR " + root.pairingRemaining + "S"
                            : (deviceList.count + (deviceList.count === 1 ? " device" : " devices")).toUpperCase()
                        font.family: Theme.mono
                        font.pixelSize: 8
                        font.letterSpacing: 1.2
                        color: root.pairingActive ? Theme.fg : Theme.fgMuted
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ListView {
                        id: deviceList
                        anchors.fill: parent
                        visible: root.adapter && root.adapter.enabled
                        clip: true
                        model: root.sortedDevices
                        spacing: 4

                        delegate: Rectangle {
                            id: deviceRow
                            required property var modelData

                            readonly property bool hasBattery: modelData.connected
                                && modelData.batteryAvailable
                                && modelData.battery >= 0

                            width: ListView.view ? ListView.view.width : 0
                            height: 54
                            radius: Theme.controlRadius
                            color: rowHover.hovered
                                ? Theme.surfaceVariant
                                : (modelData.connected ? Theme.surface : "transparent")

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 8

                                Text {
                                    text: root.deviceIcon(modelData)
                                    font.pixelSize: 16
                                    font.family: Theme.iconFont
                                    color: modelData.connected ? Theme.accent : Theme.fgMuted
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 3

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.name || modelData.deviceName
                                            || modelData.address || "Unknown device"
                                        font.family: Theme.ui
                                        font.pixelSize: 12
                                        font.bold: modelData.connected
                                        color: Theme.fg
                                        elide: Text.ElideRight
                                    }

                                    RowLayout {
                                        spacing: 4

                                        Text {
                                            text: root.statusText(modelData).toUpperCase()
                                            font.family: Theme.mono
                                            font.pixelSize: 8
                                            font.letterSpacing: 1
                                            color: modelData.connected ? Theme.accent : Theme.fgMuted
                                        }

                                        Rectangle {
                                            visible: deviceRow.hasBattery
                                            width: 34
                                            height: 4
                                            radius: 2
                                            color: Theme.surfaceVariant

                                            Rectangle {
                                                width: parent.width * Math.max(0, Math.min(1, modelData.battery))
                                                height: parent.height
                                                radius: 2
                                                color: root.batteryColor
                                            }
                                        }

                                        Text {
                                            visible: deviceRow.hasBattery
                                            text: Math.round(modelData.battery * 100) + "%"
                                            font.pixelSize: 9
                                            color: Theme.fgMuted
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.alignment: Qt.AlignVCenter
                                    width: actionLabel.implicitWidth + 16
                                    height: 24
                                    radius: Theme.controlRadius
                                    color: modelData.connected
                                        ? (actionMouse.containsMouse ? Theme.surfaceVariant : Theme.surface)
                                        : (actionMouse.containsMouse
                                            ? Qt.darker(Theme.accent, 1.12)
                                            : Theme.accent)
                                    border.color: modelData.connected ? Theme.border : "transparent"
                                    border.width: 1

                                    Text {
                                        id: actionLabel
                                        anchors.centerIn: parent
                                        text: root.actionText(modelData).toUpperCase()
                                        font.family: Theme.mono
                                        font.pixelSize: 8
                                        color: modelData.connected ? Theme.fg : Theme.accentFg
                                    }

                                    MouseArea {
                                        id: actionMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (modelData.connected)
                                                modelData.disconnect()
                                            else if (modelData.pairing)
                                                modelData.cancelPair()
                                            else if (modelData.paired)
                                                modelData.connect()
                                            else
                                                modelData.pair()
                                        }
                                    }
                                }
                            }

                            HoverHandler {
                                id: rowHover
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 20
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        visible: !root.adapter || !root.adapter.enabled || deviceList.count === 0
                        text: {
                            if (!root.adapter)
                                return "No Bluetooth adapter found"
                            if (!root.adapter.enabled)
                                return "Bluetooth is off.\nUse the switch to turn it on."
                            if (root.scanActive)
                                return "Searching for nearby devices…"
                            return "No devices found.\nPress \"Scan\" to search."
                        }
                        font.family: Theme.ui
                        font.pixelSize: 11
                        color: Theme.fgMuted
                        lineHeight: 1.2
                    }
                }
            }
        }
    }
}
