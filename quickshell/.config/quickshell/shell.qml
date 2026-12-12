import QtQuick
import Quickshell
import Quickshell.Io
import "bar"
import "notifications"

ShellRoot {
    // Glyph tasarım dili için gömülü fontlar (OFL)
    FontLoader { id: dotoFont; source: "fonts/Doto.ttf" }
    FontLoader { id: groteskFont; source: "fonts/SpaceGrotesk-Regular.otf" }
    FontLoader { id: groteskMediumFont; source: "fonts/SpaceGrotesk-Medium.otf" }
    FontLoader { id: groteskSemiBoldFont; source: "fonts/SpaceGrotesk-SemiBold.otf" }
    FontLoader { id: monoFont; source: "fonts/SpaceMono-Regular.ttf" }
    FontLoader { id: monoBoldFont; source: "fonts/SpaceMono-Bold.ttf" }

    Bar {
        id: bar
        onClockClicked: media.toggle()
    }

    Osd {}

    NotificationRoot {}

    Launcher {
        id: launcher
    }

    MediaPlayer {
        id: media
    }

    IpcHandler {
        target: "quickshell"
        enabled: true

        function toggleEmoji() {
            bar.emojiSelector.toggle()
        }

        function toggleClipboard() {
            bar.clipboard.toggle()
        }

        function toggleLauncher() {
            launcher.toggle()
        }

        function toggleMediaPlayer() {
            media.toggle()
        }

        function refreshBrightness() {
            bar.refreshBrightness(true)
        }

        function refreshVolume() {
            bar.refreshVolume()
        }

        function showKbdOsd() {
            bar.showKbdOsd()
        }
    }
}
