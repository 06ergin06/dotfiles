pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    property bool active: false
    property int temperature: 4000

    property int _pendingTemp: 4000
    property bool _daemonRunning: false

    // hyprsunset arka planda çalışan bir daemon; renk sıcaklığını
    // Hyprland'in CTM arayüzü üzerinden uygular (shader derlemesi yok).
    Process {
        id: daemon
        command: ["hyprsunset", "--identity"]
        running: false
        onRunningChanged: root._daemonRunning = running
        onExited: (exitCode, exitStatus) => {
            root._daemonRunning = false
            if (root.active) restartTimer.start()
        }
    }

    Timer {
        id: restartTimer
        interval: 1000
        repeat: false
        onTriggered: {
            if (!daemon.running && root.active) {
                daemon.running = true
                applyAfterStart.start()
            }
        }
    }

    // Başlangıçta yalnızca mevcut bir daemon var mı diye bak.
    // Yoksa başlatma; gece ışığı ilk kez açıldığında başlatılır.
    Process {
        id: findDaemon
        command: ["pgrep", "-x", "hyprsunset"]
        stdout: StdioCollector {
            onStreamFinished: {
                root._daemonRunning = this.text.trim() !== ""
                if (!root.active)
                    return
                if (root._daemonRunning) {
                    root._ipc(["temperature", String(root.temperature)])
                } else {
                    daemon.running = true
                    applyAfterStart.start()
                }
            }
        }
    }

    Timer {
        id: applyAfterStart
        interval: 700
        repeat: false
        onTriggered: if (root.active) root._ipc(["temperature", String(root.temperature)])
    }

    Process {
        id: ipc
        command: ["true"]
    }

    // Sürükleme sırasında her harekette hyprctl süreci açmamak için
    // ~16 güncelleme/sn'ye yumuşak throttle.
    Timer {
        id: tempThrottle
        interval: 60
        repeat: false
        onTriggered: root._applyTemperature(root._pendingTemp)
    }

    function _ipc(args) {
        ipc.command = ["hyprctl", "hyprsunset"].concat(args)
        ipc.running = true
    }

    function _applyTemperature(t) {
        var clamped = Math.max(3000, Math.min(6500, Math.round(t)))
        root.temperature = clamped
        if (root.active)
            root._ipc(["temperature", String(clamped)])
    }

    function setTemperature(t) {
        root._applyTemperature(t)
    }

    function setTemperatureThrottled(t) {
        root._pendingTemp = Math.max(3000, Math.min(6500, Math.round(t)))
        root.temperature = root._pendingTemp
        if (!tempThrottle.running)
            tempThrottle.start()
    }

    function _ensureDaemon() {
        if (daemon.running) {
            root._ipc(["temperature", String(root.temperature)])
        } else if (!findDaemon.running) {
            findDaemon.running = true
        }
    }

    function setEnabled(enabled) {
        root.active = enabled
        if (enabled) {
            root._ensureDaemon()
        } else {
            root._ipc(["identity"])
        }
    }

    function toggle() {
        root.setEnabled(!root.active)
    }

    Component.onCompleted: {
        findDaemon.running = true
    }
}
