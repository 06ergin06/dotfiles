pragma Singleton
import QtQuick

// Ses ve parlaklık değişimlerinde ortada kısa süre görünen OSD.
// Görsel tarafı bar/Osd.qml.
Item {
    id: root

    property bool shown: false
    property string kind: "volume"
    property real value: 0
    property bool muted: false

    readonly property string label: {
        if (kind === "brightness")
            return "BRIGHTNESS"
        if (kind === "keyboard")
            return "KEYBOARD"
        return muted ? "MUTED" : "VOLUME"
    }

    readonly property string icon: {
        if (kind === "brightness")
            return "󰖨"
        if (kind === "keyboard")
            return ""
        if (muted || value < 0.01)
            return "󰖁"
        if (value < 0.33)
            return "󰕿"
        return "󰕾"
    }

    Timer {
        id: hideTimer
        interval: 1400
        repeat: false
        onTriggered: root.shown = false
    }

    function showVolume(v, isMuted) {
        kind = "volume"
        value = Math.max(0, Math.min(1, v))
        muted = isMuted === true
        _present()
    }

    function showBrightness(v) {
        kind = "brightness"
        value = Math.max(0, Math.min(1, v))
        muted = false
        _present()
    }

    function showKeyboard(v) {
        kind = "keyboard"
        value = Math.max(0, Math.min(1, v))
        muted = false
        _present()
    }

    function _present() {
        shown = true
        hideTimer.restart()
    }
}
