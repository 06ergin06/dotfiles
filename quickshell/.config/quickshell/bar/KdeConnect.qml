import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell._Window

Item {
    id: root

    property var barWindow: null
    property var devices: []
    property string lastError: ""

    // Pil sorgusu yalnızca gerektiğinde (popup açıkken / cihaz listesi değişince) yapılır.
    property bool _wantBattery: false
    property bool _batteryRestart: false
    property bool _refreshAgain: false
    property var _batteryQueue: []
    property string _batteryId: ""

    implicitWidth: 20
    implicitHeight: 22

    readonly property int connectedCount: {
        var count = 0;
        for (var i = 0; i < devices.length; i++) {
            if (devices[i].isReachable)
                count++;
        }
        return count;
    }

    readonly property bool anyConnected: connectedCount > 0
    readonly property bool refreshing: listDevices.running

    readonly property int listContentHeight: {
        var height = 0;
        for (var i = 0; i < devices.length; i++)
            height += devices[i].isReachable ? 76 : 52;
        if (devices.length > 1)
            height += (devices.length - 1) * 4;
        return height;
    }

    // Cihaz sayısına göre popup yüksekliği (çok cihazda 420'de sınırlanır).
    readonly property int popupHeight: Math.max(180, Math.min(420, 91 + listContentHeight))

    // fa-mobile_screen_button (Nerd Font). Bağlantı durumu renkle belirtilir.
    readonly property string deviceGlyph: "\uf10b"

    // ── Cihaz listesi ─────────────────────────────────────────────────────────

    function refreshDevices(withBattery) {
        if (withBattery)
            _wantBattery = true;
        if (listDevices.running) {
            _refreshAgain = true;
            return;
        }
        listDevices.running = true;
    }

    function parseDevices(text) {
        var result = [];
        var lines = text.split('\n');

        for (var i = 0; i < lines.length; i++) {
            var line = lines[i].trim();
            // "- Name: <32 hex id>[ on IP via LAN] (paired[ and reachable])"
            var m = line.match(/^-\s+(.+?):\s+([0-9a-f]{32})(.*?)\(([^)]*)\)\s*$/i);
            if (!m)
                continue;

            var name = m[1].trim();
            var id = m[2].trim();
            var middle = m[3] || "";
            var status = m[4].trim();
            var address = "";
            var addressMatch = middle.match(/on\s+(\S+)\s+via\s+\S+/i);
            if (addressMatch)
                address = addressMatch[1];

            result.push({
                name: name,
                id: id,
                address: address,
                status: status,
                isReachable: /\breachable\b/i.test(status),
                isPaired: /\bpaired\b/i.test(status),
                hasBattery: false,
                battery: -1,
                charging: false
            });
        }

        return result;
    }

    Process {
        id: listDevices
        command: ["kdeconnect-cli", "--list-devices"]

        stdout: StdioCollector {
            id: listOut
        }

        stderr: StdioCollector {
            id: listErr
        }

        onExited: (exitCode, exitStatus) => {
            if (root._refreshAgain) {
                root._refreshAgain = false;
                root.refreshDevices(root._wantBattery);
                return;
            }

            if (exitCode !== 0) {
                root.devices = [];
                root.lastError = listErr.text.trim() !== ""
                    ? listErr.text.trim()
                    : "kdeconnect-cli exited with code " + exitCode;
                root._wantBattery = false;
                return;
            }

            root.lastError = "";
            root.devices = root.parseDevices(listOut.text);

            if (root._wantBattery || kdePopup.visible) {
                root._wantBattery = false;
                root.startBatteryFetch();
            } else {
                root.cancelBatteryFetch();
            }
        }
    }

    // ── Pil bilgisi (yalnızca erişilebilir cihazlar) ─────────────────────────

    function startBatteryFetch() {
        if (batteryProc.running) {
            // Devam eden sorgu bitince güncel listeyle yeniden başla.
            _batteryRestart = true;
            return;
        }

        _batteryRestart = false;
        _batteryQueue = [];
        _batteryId = "";

        for (var i = 0; i < devices.length; i++) {
            if (devices[i].isReachable)
                _batteryQueue.push(devices[i].id);
        }

        nextBattery();
    }

    function cancelBatteryFetch() {
        _batteryQueue = [];
        _batteryId = "";
        _batteryRestart = false;
        if (batteryProc.running)
            batteryProc.running = false;
    }

    function nextBattery() {
        if (_batteryId !== "" || _batteryQueue.length === 0)
            return;

        _batteryId = _batteryQueue.shift();

        batteryProc.command = [
            "busctl", "--user", "call", "org.kde.kdeconnect",
            "/modules/kdeconnect/devices/" + _batteryId + "/battery",
            "org.freedesktop.DBus.Properties", "GetAll", "s",
            "org.kde.kdeconnect.device.battery"
        ];
        batteryProc.running = true;
    }

    function applyBatteryResult(deviceId, text) {
        var hasMatch = text.match(/"hasBattery"\s+b\s+(true|false)/);
        var chargeMatch = text.match(/"charge"\s+i\s+(-?\d+)/);
        var chargingMatch = text.match(/"isCharging"\s+b\s+(true|false)/);

        var hasBattery = hasMatch ? hasMatch[1] === "true" : false;
        var charge = chargeMatch ? parseInt(chargeMatch[1]) : -1;
        if (!hasBattery || charge < 0)
            return;

        var copy = devices.slice();
        for (var i = 0; i < copy.length; i++) {
            if (copy[i].id !== deviceId)
                continue;
            var updated = Object.assign({}, copy[i]);
            updated.hasBattery = true;
            updated.battery = charge;
            updated.charging = chargingMatch ? chargingMatch[1] === "true" : false;
            copy[i] = updated;
            root.devices = copy;
            return;
        }
    }

    Process {
        id: batteryProc
        command: ["true"]

        stdout: StdioCollector {
            id: batteryOut
        }

        stderr: StdioCollector {}

        onExited: (exitCode, exitStatus) => {
            var deviceId = root._batteryId;
            root._batteryId = "";

            if (root._batteryRestart) {
                root._batteryRestart = false;
                root.startBatteryFetch();
                return;
            }

            if (exitCode === 0 && deviceId !== "")
                root.applyBatteryResult(deviceId, batteryOut.text);

            root.nextBattery();
        }
    }

    // ── Eylemler ──────────────────────────────────────────────────────────────

    function ringDevice(deviceId) {
        Quickshell.execDetached(["kdeconnect-cli", "--device", deviceId, "--ring"]);
    }

    function pingDevice(deviceId) {
        Quickshell.execDetached(["kdeconnect-cli", "--device", deviceId, "--ping"]);
    }

    function sendClipboard(deviceId) {
        Quickshell.execDetached(["kdeconnect-cli", "--device", deviceId, "--send-clipboard"]);
    }

    Process {
        id: filePicker
        property string deviceId: ""
        command: ["zenity", "--file-selection", "--title=Select file to send"]

        stdout: StdioCollector {
            id: filePickerOut
        }

        stderr: StdioCollector {}

        onExited: (exitCode, exitStatus) => {
            var path = filePickerOut.text.trim();
            if (exitCode === 0 && path !== "" && filePicker.deviceId !== "")
                Quickshell.execDetached(["kdeconnect-cli", "--device", filePicker.deviceId, "--share", path]);
            filePicker.deviceId = "";
        }
    }

    function sendFile(deviceId) {
        filePicker.deviceId = deviceId;
        filePicker.running = true;
    }

    Process {
        id: mountProc
        property string deviceId: ""
        command: ["true"]

        stdout: StdioCollector {}
        stderr: StdioCollector {}

        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0 || mountProc.deviceId === "")
                return;
            mountPointProc.deviceId = mountProc.deviceId;
            mountPointProc.command = ["kdeconnect-cli", "--device", mountProc.deviceId, "--get-mount-point"];
            mountPointProc.running = true;
        }
    }

    Process {
        id: mountPointProc
        property string deviceId: ""
        command: ["true"]

        stdout: StdioCollector {
            id: mountPointOut
        }

        stderr: StdioCollector {}

        onExited: (exitCode, exitStatus) => {
            var mountPoint = mountPointOut.text.trim();
            if (exitCode === 0 && mountPoint !== "")
                Quickshell.execDetached(["xdg-open", mountPoint]);
        }
    }

    function browseDevice(deviceId) {
        mountProc.deviceId = deviceId;
        mountProc.command = ["kdeconnect-cli", "--device", deviceId, "--mount"];
        mountProc.running = true;
    }

    // ── Canlı güncelleme (polling yok) ────────────────────────────────────────

    Process {
        id: signalMonitor
        command: [
            "dbus-monitor", "--session",
            "type='signal',interface='org.kde.kdeconnect.device'",
            "type='signal',interface='org.kde.kdeconnect.daemon'"
        ]
        running: true

        stdout: SplitParser {
            onRead: data => {
                if (data.indexOf("member=") < 0)
                    return;
                if (data.indexOf("member=reachableChanged") >= 0
                        || data.indexOf("member=nameChanged") >= 0
                        || data.indexOf("member=deviceAdded") >= 0
                        || data.indexOf("member=deviceRemoved") >= 0
                        || data.indexOf("member=deviceListChanged") >= 0
                        || data.indexOf("member=deviceVisibilityChanged") >= 0)
                    refreshDebounce.restart();
            }
        }

        stderr: StdioCollector {}

        onExited: (exitCode, exitStatus) => monitorRestart.restart()
    }

    Timer {
        id: refreshDebounce
        interval: 350
        onTriggered: root.refreshDevices(false)
    }

    Timer {
        id: monitorRestart
        interval: 5000
        onTriggered: signalMonitor.running = true
    }

    Component.onCompleted: refreshDevices(false)

    // ── Bar ikonu ─────────────────────────────────────────────────────────────

    Text {
        anchors.centerIn: parent
        text: root.deviceGlyph
        font.pixelSize: 15
        font.family: Theme.iconFont
        color: root.anyConnected ? Theme.accent : Theme.fgMuted
    }

    Item {
        id: anchorPoint
        x: -160
        y: root.height + 16
        width: root.width
        height: 1
    }

    // ── Popup ─────────────────────────────────────────────────────────────────

    PopupWindow {
        id: kdePopup
        visible: false
        implicitWidth: 360
        implicitHeight: root.popupHeight
        grabFocus: true

        anchor.window: root.barWindow
        anchor.item: anchorPoint
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Bottom

        color: "transparent"

        onVisibleChanged: {
            if (visible)
                root.refreshDevices(true);
        }

        PopupContent {
            popupWindow: kdePopup

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 6

                // Başlık
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: root.deviceGlyph
                        font.pixelSize: 16
                        font.family: Theme.iconFont
                        color: root.anyConnected ? Theme.accent : Theme.fgMuted
                    }
                    Text {
                        text: "KDE Connect"
                        font.family: Theme.ui
                        font.pixelSize: 15
                        font.weight: Font.Medium
                        color: Theme.fg
                        Layout.fillWidth: true
                    }
                    Text {
                        text: root.devices.length === 0
                            ? "No devices"
                            : root.connectedCount + "/" + root.devices.length + " connected"
                        font.family: Theme.mono
                        font.pixelSize: 8
                        color: root.anyConnected ? Theme.accent : Theme.fgMuted
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
                }

                // Cihaz listesi
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Theme.controlRadius
                    color: "transparent"
                    clip: true

                    ListView {
                        id: deviceList
                        anchors.fill: parent
                        anchors.margins: 4
                        model: root.devices
                        spacing: 4
                        clip: true

                        ScrollBar.vertical: ScrollBar {
                            policy: ScrollBar.AsNeeded
                        }

                        delegate: Rectangle {
                            required property var modelData
                            required property int index

                            width: ListView.view.width
                            height: modelData.isReachable ? 76 : 52
                            radius: Theme.controlRadius
                            color: rowMa.containsMouse ? Theme.surfaceVariant : "transparent"

                            MouseArea {
                                id: rowMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.NoButton
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Text {
                                        text: root.deviceGlyph
                                        font.pixelSize: 14
                                        font.family: Theme.iconFont
                                        color: modelData.isReachable ? Theme.accent : Theme.fgMuted
                                    }

                                    Text {
                                        text: modelData.name
                                        font.family: Theme.ui
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                        color: Theme.fg
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    Text {
                                        visible: modelData.hasBattery
                                        text: (modelData.charging ? "\uf0e7 " : "") + modelData.battery + "%"
                                        font.family: Theme.dot
                                        font.pixelSize: 11
                                        color: modelData.charging
                                            ? Theme.accent
                                            : (modelData.battery < 20
                                                ? Theme.error
                                                : (modelData.battery < 40 ? Theme.warning : Theme.fgMuted))
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.isReachable
                                        ? "Connected" + (modelData.address !== "" ? " • " + modelData.address : "")
                                        : (modelData.isPaired ? "Paired • offline" : modelData.status)
                                    font.family: Theme.mono
                                    font.pixelSize: 8
                                    color: modelData.isReachable ? Theme.accent : Theme.fgMuted
                                    elide: Text.ElideRight
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    visible: modelData.isReachable

                                    ActionButton {
                                        glyph: "\uf0a1"
                                        tip: "Ping"
                                        onClicked: root.pingDevice(modelData.id)
                                    }
                                    ActionButton {
                                        glyph: "\uf0c5"
                                        tip: "Send file"
                                        onClicked: root.sendFile(modelData.id)
                                    }
                                    ActionButton {
                                        glyph: "\uf0ea"
                                        tip: "Send clipboard"
                                        onClicked: root.sendClipboard(modelData.id)
                                    }
                                    ActionButton {
                                        glyph: "\uf0f3"
                                        tip: "Ring device"
                                        onClicked: root.ringDevice(modelData.id)
                                    }
                                    ActionButton {
                                        glyph: "\uf07b"
                                        tip: "Browse storage"
                                        onClicked: root.browseDevice(modelData.id)
                                    }

                                    Item {
                                        Layout.fillWidth: true
                                    }
                                }
                            }
                        }
                    }

                    // Boş / hata durumu
                    ColumnLayout {
                        anchors.centerIn: parent
                        width: parent.width - 32
                        spacing: 4
                        visible: root.devices.length === 0

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: root.lastError !== "" ? "KDE Connect unavailable" : "No paired devices"
                            font.family: Theme.ui
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: Theme.fg
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: root.lastError !== ""
                                ? root.lastError
                                : "Pair a device from KDE Connect to get started."
                            font.family: Theme.ui
                            font.pixelSize: 10
                            color: Theme.fgMuted
                            wrapMode: Text.Wrap
                            elide: Text.ElideRight
                            maximumLineCount: 3
                        }
                    }
                }

                // Yenile
                Rectangle {
                    Layout.fillWidth: true
                    height: 30
                    radius: Theme.controlRadius
                    color: refreshMa.containsMouse ? Theme.surfaceHigh : Theme.surface
                    border.color: Theme.border
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: root.refreshing ? "Refreshing…" : "Refresh"
                        font.family: Theme.ui
                        font.pixelSize: 10
                        color: Theme.fg
                    }

                    MouseArea {
                        id: refreshMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.refreshDevices(true)
                    }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: kdePopup.visible = !kdePopup.visible
    }

    // ── Tekrar eden eylem butonu ──────────────────────────────────────────────

    component ActionButton: Rectangle {
        id: button
        property string glyph: ""
        property string tip: ""
        signal clicked()

        implicitWidth: 30
        implicitHeight: 22
        radius: Theme.controlRadius
        color: buttonMa.containsMouse ? Theme.surfaceHigh : Theme.surface

        Text {
            anchors.centerIn: parent
            text: button.glyph
            font.pixelSize: 11
            font.family: Theme.iconFont
            color: Theme.fg
        }

        MouseArea {
            id: buttonMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: button.clicked()
        }

        ToolTip {
            visible: buttonMa.containsMouse && button.tip !== ""
            text: button.tip
            delay: 400
            contentItem: Text {
                text: button.tip
                color: Theme.fg
                font.family: Theme.ui
                font.pixelSize: 10
            }
            background: Rectangle {
                color: Theme.surface
                border.color: Theme.border
                border.width: 1
                radius: 4
            }
        }
    }
}
