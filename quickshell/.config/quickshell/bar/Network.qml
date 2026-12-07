import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Networking
import Quickshell._Window

// ── Wi-Fi göstergesi ve ağ menüsü ───────────────────────────────────────────
Item {
    id: root

    implicitWidth: barRow.implicitWidth
    implicitHeight: barRow.implicitHeight

    property var barWindow: null
    property var wifiDevice: null

    // Ağ durum değişikliklerinde listeyi yeniden sırala
    property int revision: 0

    property var pendingNetwork: null
    property string passwordError: ""

    readonly property bool wifiOn: Networking.wifiEnabled
    readonly property bool wifiAvailable: Networking.wifiHardwareEnabled
    readonly property bool connected: root.wifiDevice ? root.wifiDevice.connected : false

    readonly property var connectedNetwork: {
        const list = root.wifiDevice ? root.wifiDevice.networks.values : []
        for (let i = 0; i < list.length; i++) {
            if (list[i].connected)
                return list[i]
        }
        return null
    }

    readonly property color iconColor: {
        if (!root.wifiOn || !root.wifiAvailable) return Theme.fgMuted
        if (root.connected) return Theme.accent
        return Theme.fg
    }

    function refreshDevices() {
        const devices = Networking.devices.values
        for (let i = 0; i < devices.length; i++) {
            if (devices[i].type === DeviceType.Wifi) {
                root.wifiDevice = devices[i]
                return
            }
        }
        root.wifiDevice = null
    }

    // Bağlılar en üstte, sonra kayıtlılar, en altta yeni ağlar
    function networkRank(network) {
        if (network.connected) return 0
        if (network.known) return 1
        return 2
    }

    readonly property var networks: {
        const rev = root.revision // ağ durumu değişince sıralamayı tazele
        const source = root.wifiDevice ? root.wifiDevice.networks.values : []
        const list = []

        for (let i = 0; i < source.length; i++) {
            if (source[i].name && source[i].name.length > 0)
                list.push(source[i])
        }

        list.sort(function (a, b) {
            const rank = root.networkRank(a) - root.networkRank(b)
            if (rank !== 0) return rank
            return a.name.localeCompare(b.name)
        })
        return list
    }

    function isSecured(network) {
        return network
            && network.security !== WifiSecurityType.Open
            && network.security !== WifiSecurityType.Owe
    }

    function needsPsk(network) {
        if (!network) return false
        const type = network.security
        return type === WifiSecurityType.WpaPsk
            || type === WifiSecurityType.Wpa2Psk
            || type === WifiSecurityType.Sae
    }

    function networkStatus(network) {
        if (network.connected) return "Connected"
        if (network.state === ConnectionState.Connecting) return "Connecting…"
        if (network.state === ConnectionState.Disconnecting) return "Disconnecting…"
        if (network.known) return "Saved"
        return root.isSecured(network) ? "Secured" : "Open"
    }

    function actionText(network) {
        if (network.connected) return "Disconnect"
        if (network.stateChanging) return "Working…"
        return "Connect"
    }

    function signalLevel(network) {
        if (!network || network.signalStrength <= 0) return 0
        return Math.max(1, Math.min(4, Math.ceil(network.signalStrength * 4)))
    }

    function requestConnect(network) {
        if (!network || network.stateChanging) return

        if (network.connected) {
            network.disconnect()
            return
        }

        // Kayıtlı ağlarda NetworkManager'ın sakladığı anahtarı dene
        if (network.known || !root.needsPsk(network)) {
            root.pendingNetwork = null
            root.passwordError = ""
            network.connect()
            return
        }

        root.pendingNetwork = network
        root.passwordError = ""
        pskField.text = ""
        pskField.forceActiveFocus()
    }

    function submitPassword() {
        if (!root.pendingNetwork) return
        root.pendingNetwork.connectWithPsk(pskField.text)
    }

    function cancelPassword() {
        root.pendingNetwork = null
        root.passwordError = ""
    }

    Component.onCompleted: refreshDevices()

    Connections {
        target: Networking.devices
        function onValuesChanged() { root.refreshDevices() }
    }

    // Ağ durumu değişince bar ve listeyi tazele
    Repeater {
        model: root.wifiDevice ? root.wifiDevice.networks : null

        Item {
            required property var modelData
            visible: false

            Connections {
                target: modelData
                function onConnectedChanged() { root.revision++ }
                function onKnownChanged() { root.revision++ }
                function onStateChanged() { root.revision++ }
            }
        }
    }

    // ── Bardaki görünüm ─────────────────────────────────────────────────────
    RowLayout {
        id: barRow
        anchors.centerIn: parent
        spacing: 4

        Text {
            text: ""
            font.pixelSize: 14
            font.family: Theme.iconFont
            color: root.iconColor
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: wifiMenu.visible = !wifiMenu.visible
    }

    Item {
        id: anchorPoint
        x: -40
        y: root.height + 20
        width: root.width
        height: 1
    }

    // ── Ağ menüsü ───────────────────────────────────────────────────────────
    PopupWindow {
        id: wifiMenu
        visible: false
        implicitWidth: 340
        implicitHeight: 460
        grabFocus: true

        anchor.window: root.barWindow
        anchor.item: anchorPoint
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Bottom

        color: "transparent"

        onVisibleChanged: {
            if (!visible) {
                if (root.wifiDevice)
                    root.wifiDevice.scannerEnabled = false
                root.pendingNetwork = null
                root.passwordError = ""
            }
        }

        PopupContent {
            popupWindow: wifiMenu

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 8

                // Başlık + açma/kapama düğmesi
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "Wi-Fi"
                        font.family: Theme.ui
                        font.pixelSize: 15
                        font.weight: Font.Medium
                        color: Theme.fg
                    }

                    Text {
                        text: (!root.wifiAvailable
                            ? "Blocked"
                            : (root.wifiOn ? "On" : "Off")).toUpperCase()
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
                        color: root.wifiOn ? Theme.accent : Theme.surfaceVariant
                        border.color: Theme.border
                        border.width: 1
                        opacity: root.wifiAvailable ? 1 : 0.5

                        Behavior on color {
                            ColorAnimation {
                                duration: 150
                            }
                        }

                        Rectangle {
                            width: 16
                            height: 16
                            radius: Theme.controlRadius
                            color: root.wifiOn ? Theme.accentFg : Theme.fg
                            x: root.wifiOn ? toggle.width - width - 3 : 3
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
                            enabled: root.wifiAvailable
                            onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                        }
                    }
                }

                // Tarama çubuğu
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    visible: root.wifiOn

                    Rectangle {
                        width: scanLabel.implicitWidth + 18
                        height: 24
                        radius: Theme.controlRadius
                        color: scanMouse.containsMouse ? Theme.surfaceVariant : Theme.surface
                        border.color: root.wifiDevice && root.wifiDevice.scannerEnabled
                            ? Theme.accent
                            : Theme.border
                        border.width: 1

                        Text {
                            id: scanLabel
                            anchors.centerIn: parent
                            text: root.wifiDevice && root.wifiDevice.scannerEnabled
                                ? "STOP SCAN"
                                : "SCAN"
                            font.family: Theme.mono
                            font.pixelSize: 9
                            font.letterSpacing: 1.2
                            color: root.wifiDevice && root.wifiDevice.scannerEnabled
                                ? Theme.accent
                                : Theme.fg
                        }

                        MouseArea {
                            id: scanMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.wifiDevice && root.wifiOn)
                                    root.wifiDevice.scannerEnabled = !root.wifiDevice.scannerEnabled
                            }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Text {
                        text: (networkList.count + (networkList.count === 1 ? " network" : " networks")).toUpperCase()
                        font.family: Theme.mono
                        font.pixelSize: 8
                        font.letterSpacing: 1.2
                        color: Theme.fgMuted
                    }
                }

                // Şifreli ağlar için parola paneli
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: passwordLayout.implicitHeight + 20
                    radius: Theme.controlRadius
                    color: Theme.surface
                    border.color: Theme.border
                    border.width: 1
                    visible: root.pendingNetwork !== null

                    ColumnLayout {
                        id: passwordLayout
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        Text {
                            Layout.fillWidth: true
                            text: "Connect to " + (root.pendingNetwork ? root.pendingNetwork.name : "")
                            font.family: Theme.ui
                            font.pixelSize: 11
                            color: Theme.fg
                            elide: Text.ElideRight
                        }

                        TextField {
                            id: pskField
                            Layout.fillWidth: true
                            placeholderText: "Password"
                            placeholderTextColor: Theme.fgMuted
                            color: Theme.fg
                            font.pixelSize: 11
                            echoMode: TextInput.Password
                            selectByMouse: true
                            onAccepted: root.submitPassword()
                            background: Rectangle {
                                radius: Theme.controlRadius
                                color: Theme.surfaceVariant
                                border.color: root.passwordError !== "" ? Theme.error : Theme.border
                                border.width: 1
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: root.passwordError
                                font.pixelSize: 10
                                color: Theme.error
                                elide: Text.ElideRight
                                visible: root.passwordError !== ""
                            }

                            Rectangle {
                                width: 58
                                height: 24
                                radius: Theme.controlRadius
                                color: cancelMouse.containsMouse ? Theme.surfaceVariant : Theme.surface
                                border.color: Theme.border
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: "Cancel"
                                    font.family: Theme.ui
                                    font.pixelSize: 10
                                    color: Theme.fg
                                }

                                MouseArea {
                                    id: cancelMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.cancelPassword()
                                }
                            }

                            Rectangle {
                                width: 68
                                height: 24
                                radius: Theme.controlRadius
                                color: connectMouse.containsMouse
                                    ? Qt.darker(Theme.accent, 1.12)
                                    : Theme.accent
                                opacity: pskField.text.length >= 8 ? 1 : 0.5

                                Text {
                                    anchors.centerIn: parent
                                    text: "Connect"
                                    font.family: Theme.ui
                                    font.pixelSize: 10
                                    color: Theme.accentFg
                                }

                                MouseArea {
                                    id: connectMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: pskField.text.length >= 8
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.submitPassword()
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.surface
                    visible: root.wifiOn
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ListView {
                        id: networkList
                        anchors.fill: parent
                        visible: root.wifiOn
                        clip: true
                        model: root.networks
                        spacing: 4

                        delegate: Rectangle {
                            id: networkRow
                            required property var modelData

                            readonly property int level: root.signalLevel(modelData)
                            readonly property bool secured: root.isSecured(modelData)
                            readonly property bool connectedRow: modelData.connected

                            width: ListView.view ? ListView.view.width : 0
                            height: 52
                            radius: Theme.controlRadius
                            color: rowHover.hovered
                                ? Theme.surfaceVariant
                                : (connectedRow ? Theme.surface : "transparent")

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 8

                                Item {
                                    width: 16
                                    height: 14
                                    Layout.alignment: Qt.AlignVCenter

                                    Row {
                                        anchors.left: parent.left
                                        anchors.bottom: parent.bottom
                                        spacing: 2

                                        Repeater {
                                            model: 4

                                            Rectangle {
                                                required property int index
                                                width: 2
                                                height: 3 + index * 3
                                                radius: 1
                                                color: index < networkRow.level
                                                    ? (networkRow.connectedRow ? Theme.accent : Theme.fg)
                                                    : Theme.border
                                            }
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Text {
                                        Layout.fillWidth: true
                                        text: networkRow.modelData.name || "(hidden)"
                                        font.family: Theme.ui
                                        font.pixelSize: 12
                                        font.bold: networkRow.connectedRow
                                        color: Theme.fg
                                        elide: Text.ElideRight
                                    }

                                    RowLayout {
                                        spacing: 4

                                        Text {
                                            visible: networkRow.secured
                                            text: ""
                                            font.pixelSize: 9
                                            font.family: Theme.iconFont
                                            color: Theme.fgMuted
                                        }

                                        Text {
                                            text: root.networkStatus(networkRow.modelData).toUpperCase()
                                            font.family: Theme.mono
                                            font.pixelSize: 8
                                            font.letterSpacing: 1
                                            color: networkRow.connectedRow
                                                ? Theme.accent
                                                : Theme.fgMuted
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.alignment: Qt.AlignVCenter
                                    width: actionLabel.implicitWidth + 16
                                    height: 24
                                    radius: Theme.controlRadius
                                    opacity: networkRow.modelData.stateChanging ? 0.5 : 1
                                    color: networkRow.connectedRow
                                        ? (actionMouse.containsMouse ? Theme.surfaceVariant : Theme.surface)
                                        : (actionMouse.containsMouse
                                            ? Qt.darker(Theme.accent, 1.12)
                                            : Theme.accent)
                                    border.color: networkRow.connectedRow ? Theme.border : "transparent"
                                    border.width: 1

                                    Text {
                                        id: actionLabel
                                        anchors.centerIn: parent
                                        text: root.actionText(networkRow.modelData)
                                        font.family: Theme.ui
                                        font.pixelSize: 10
                                        color: networkRow.connectedRow ? Theme.fg : Theme.accentFg
                                    }

                                    MouseArea {
                                        id: actionMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: !networkRow.modelData.stateChanging
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.requestConnect(networkRow.modelData)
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
                        visible: !root.wifiOn || networkList.count === 0
                        text: {
                            if (!root.wifiAvailable)
                                return "Wi-Fi is blocked by a hardware switch."
                            if (!root.wifiOn)
                                return "Wi-Fi is off.\nUse the switch to turn it on."
                            if (!root.wifiDevice)
                                return "No Wi-Fi adapter found."
                            if (root.wifiDevice.scannerEnabled)
                                return "Searching for networks…"
                            return "No networks found.\nPress \"Scan\" to search."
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

    // Parola denemesi sonucu
    Connections {
        target: root.pendingNetwork
        ignoreUnknownSignals: true

        function onConnectionFailed(reason) {
            if (reason === ConnectionFailReason.NoSecrets
                    || reason === ConnectionFailReason.WifiAuthTimeout)
                root.passwordError = "Wrong password"
            else
                root.passwordError = "Connection failed"
        }

        function onConnectedChanged() {
            if (root.pendingNetwork && root.pendingNetwork.connected) {
                root.pendingNetwork = null
                root.passwordError = ""
            }
        }
    }
}
