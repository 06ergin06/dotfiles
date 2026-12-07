import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris

PanelWindow {
    id: win
    visible: false

    // Screen selection based on focus
    property var activeScreen: {
        const monName = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
        for (let i = 0; i < Quickshell.screens.length; i++) {
            if (Quickshell.screens[i].name === monName)
                return Quickshell.screens[i];
        }
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
    }

    screen: activeScreen

    anchors.left: true

    implicitWidth: 280
    implicitHeight: 340
    color: "transparent"

    // Wayland Layer Shell settings
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.exclusiveZone: 0

    property bool active: false
    property var lastPlayer: null

    function toggle() {
        if (active) {
            active = false;
        } else {
            // Refresh before showing so the overlay never opens with stale
            // metadata/artwork from the last time it was visible.
            win.syncPlayer();
            win.screen = activeScreen;
            win.visible = true;
            active = true;
        }
    }

    // Media properties
    property string playbackStatus: "Offline"
    property string trackTitle: "No media playing"
    property string trackArtist: ""
    property string trackArt: ""
    property int activeArt: 0 // 0 = placeholder, 1 = art1, 2 = art2
    property var player: null

    onTrackArtChanged: {
        if (trackArt === "") {
            activeArt = 0;
            art1.source = "";
            art2.source = "";
            return;
        }

        // Double-buffer cross-fade:
        // Always load into the *inactive* layer so the current art stays
        // visible until the new one is fully decoded.
        if (activeArt === 1) {
            art2.source = "";
            art2.source = trackArt;
        } else {
            art1.source = "";
            art1.source = trackArt;
        }
    }

    function playerHasTrack(p) {
        return p && (p.trackTitle !== "" || p.trackArtUrl !== "");
    }

    // MPRIS art URLs are normally full URLs, but some players hand out a bare
    // absolute path. QML's Image only resolves those reliably as file URLs.
    function normalizeArtUrl(url) {
        url = (url || "").trim();
        if (url === "")
            return "";
        if (url.indexOf("://") === -1 && url.charAt(0) === "/")
            return "file://" + url;
        return url;
    }

    // Pick a player the way playerctl does: follow the active/playing player,
    // otherwise stay on the last one shown. Falling back to the first MPRIS
    // client is what made the overlay jump to a browser tab (no artwork).
    function pickPlayer(list) {
        if (!list || list.length === 0)
            return null;

        // Keep the current player while it is actually playing.
        if (win.player && list.indexOf(win.player) !== -1 && win.player.isPlaying)
            return win.player;

        // First playing player that actually has a track.
        for (var i = 0; i < list.length; i++) {
            if (list[i].isPlaying && playerHasTrack(list[i]))
                return list[i];
        }

        // Any other playing player.
        for (var j = 0; j < list.length; j++) {
            if (list[j].isPlaying)
                return list[j];
        }

        // Nothing is playing: stay on the previously shown player so a pause
        // doesn't swap the overlay over to an unrelated browser tab.
        if (win.lastPlayer && list.indexOf(win.lastPlayer) !== -1 && playerHasTrack(win.lastPlayer))
            return win.lastPlayer;

        // Otherwise prefer a stopped/paused player that has a track, and among
        // those prefer one that actually exposes artwork.
        var withArt = null;
        var withTrack = null;
        for (var k = 0; k < list.length; k++) {
            if (!playerHasTrack(list[k]))
                continue;
            if (!withArt && list[k].trackArtUrl !== "")
                withArt = list[k];
            if (!withTrack)
                withTrack = list[k];
        }
        return withArt || withTrack || list[0];
    }

    function syncPlayer() {
        var list = Mpris.players.values;
        var chosen = pickPlayer(list);
        win.player = chosen;

        if (!chosen) {
            playbackStatus = "Offline";
            trackTitle = "No media playing";
            trackArtist = "";
            trackArt = "";
            return;
        }

        if (chosen.playbackState === MprisPlaybackState.Playing)
            playbackStatus = "Playing";
        else if (chosen.playbackState === MprisPlaybackState.Paused)
            playbackStatus = "Paused";
        else
            playbackStatus = "Stopped";

        var newTitle = chosen.trackTitle !== "" ? chosen.trackTitle : "Unknown Title";
        var newArtist = chosen.trackArtist || "";
        var newArt = normalizeArtUrl(chosen.trackArtUrl);

        // Accept any real artwork URL, even if the title/artist did not change
        // (players can update artwork separately from the text metadata).
        // Only clear the cover when the track actually changed and has no art,
        // so a temporary empty value doesn't flash the placeholder.
        if (newArt !== "") {
            if (newArt !== trackArt)
                trackArt = newArt;
        } else if (newTitle !== trackTitle || newArtist !== trackArtist) {
            trackArt = "";
        }

        // Remember only the player we were actually playing. A paused player
        // that never played should not pin the overlay to a browser tab.
        if (chosen.isPlaying)
            win.lastPlayer = chosen;

        trackTitle = newTitle;
        trackArtist = newArtist;
    }

    Repeater {
        model: Mpris.players
        delegate: Item {
            required property var modelData

            Connections {
                target: modelData
                function onPlaybackStateChanged() { win.syncPlayer() }
                function onIsPlayingChanged() { win.syncPlayer() }
                function onTrackTitleChanged() { win.syncPlayer() }
                function onTrackArtistChanged() { win.syncPlayer() }
                function onTrackArtUrlChanged() { win.syncPlayer() }
            }

            Component.onCompleted: win.syncPlayer()
        }
    }

    Connections {
        target: Mpris.players
        function onValuesChanged() { win.syncPlayer() }
    }

    Rectangle {
        id: card
        width: 260
        height: 320
        radius: Theme.panelRadius
        color: Theme.surface
        border.color: Theme.border
        border.width: 1

        anchors.verticalCenter: parent.verticalCenter
        x: active ? 10 : -width - 20

        Behavior on x {
            NumberAnimation {
                duration: 350
                easing.type: Easing.OutQuint
            }
        }

        onXChanged: {
            if (!active && x <= -width) {
                win.visible = false;
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 14

            // Album Art Container (Centered, Square)
            Rectangle {
                width: 170
                height: 170
                radius: Theme.cardRadius
                color: Theme.surface
                clip: true
                Layout.alignment: Qt.AlignHCenter

                // First image layer for cross-fade
                Image {
                    id: art1
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                    mipmap: true
                    cache: true
                    sourceSize.width: 340
                    sourceSize.height: 340
                    opacity: win.activeArt === 1 ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 300 } }
                    onStatusChanged: {
                        // Only promote art1 when it is the one we just loaded
                        // into (i.e. activeArt was NOT already 1).
                        if (status === Image.Ready && win.activeArt !== 1) {
                            win.activeArt = 1;
                        }
                    }
                }

                // Second image layer for cross-fade
                Image {
                    id: art2
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                    mipmap: true
                    cache: true
                    sourceSize.width: 340
                    sourceSize.height: 340
                    opacity: win.activeArt === 2 ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 300 } }
                    onStatusChanged: {
                        // Only promote art2 when it is the one we just loaded
                        // into (i.e. activeArt was NOT already 2).
                        if (status === Image.Ready && win.activeArt !== 2) {
                            win.activeArt = 2;
                        }
                    }
                }

                // Placeholder icon
                Text {
                    anchors.centerIn: parent
                    text: ""
                    font.pixelSize: 48
                    font.family: Theme.iconFont
                    color: Theme.fgMuted
                    opacity: win.activeArt === 0 ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 300 } }
                }
            }

            // Metadata info (Centered Text)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Layout.alignment: Qt.AlignHCenter

                Text {
                    Layout.fillWidth: true
                    text: win.trackTitle
                    font.family: Theme.ui
                    font.pixelSize: 14
                    font.weight: Font.Medium
                    color: Theme.fg
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: win.trackArtist !== "" ? win.trackArtist : "Unknown Artist"
                    font.family: Theme.ui
                    font.pixelSize: 11
                    color: Theme.fgMuted
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    visible: win.playbackStatus !== "Offline"
                }
            }

            // Playback Controls (Centered Buttons)
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 24

                // Previous Button
                Rectangle {
                    width: 32
                    height: 32
                    radius: 16
                    color: prevMa.containsMouse ? Theme.surfaceVariant : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: ""
                        font.pixelSize: 14
                        font.family: Theme.iconFont
                        color: prevMa.containsMouse ? Theme.accent : Theme.fg
                    }

                    MouseArea {
                        id: prevMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { if (win.player) win.player.previous() }
                    }
                }

                // Play/Pause Button
                Rectangle {
                    width: 36
                    height: 36
                    radius: 18
                    color: Theme.surface

                    Text {
                        anchors.centerIn: parent
                        text: win.playbackStatus === "Playing" ? "" : ""
                        font.pixelSize: 14
                        font.family: Theme.iconFont
                        color: playMa.containsMouse ? Theme.accent : Theme.fg
                    }

                    MouseArea {
                        id: playMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { if (win.player) win.player.togglePlaying() }
                    }
                }

                // Next Button
                Rectangle {
                    width: 32
                    height: 32
                    radius: 16
                    color: nextMa.containsMouse ? Theme.surfaceVariant : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: ""
                        font.pixelSize: 14
                        font.family: Theme.iconFont
                        color: nextMa.containsMouse ? Theme.accent : Theme.fg
                    }

                    MouseArea {
                        id: nextMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { if (win.player) win.player.next() }
                    }
                }
            }
        }
    }

    GlobalShortcut {
        name: "quickshell:mediaplayer-toggle"
        description: "Toggle Media Player Overlay"
        onPressed: win.toggle()
    }
}
