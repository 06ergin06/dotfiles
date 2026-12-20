import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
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

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    color: "transparent"

    // Wayland Layer Shell settings
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.exclusiveZone: 0

    property bool active: false
    property var lastPlayer: null

    function close() {
        if (!active)
            return;
        active = false;
        artRetryTimer.stop();
        win.visible = false;
    }

    function toggle() {
        if (active) {
            close();
        } else {
            // Refresh before showing so the overlay never opens with stale
            // metadata/artwork from the last time it was visible.
            win.syncPlayer();
            win.screen = activeScreen;
            win.visible = true;
            active = true;
            win.ensureArt(true);
        }
    }

    // Media properties
    property string playbackStatus: "Offline"
    property string trackTitle: "No media playing"
    property string trackArtist: ""
    property string trackArt: ""
    property string trackKey: ""
    property int activeArt: 0 // 0 = placeholder, 1 = art1, 2 = art2
    property string activeArtUrl: ""
    property string pendingArtUrl: ""
    property int pendingArtLayer: 0
    property int artRetries: 0
    property var player: null
    property real currentPosition: 0

    function toSeconds(value) {
        if (!value || value <= 0) return 0
        return value > 100000 ? value / 1000000 : value
    }

    function fmtTime(value) {
        const seconds = Math.max(0, Math.floor(win.toSeconds(value)))
        const minutes = Math.floor(seconds / 60)
        return minutes + ":" + String(seconds % 60).padStart(2, "0")
    }

    readonly property real progress: {
        const p = win.player
        const total = p ? win.toSeconds(p.length) : 0
        if (total <= 0) return 0
        return Math.max(0, Math.min(1, win.currentPosition / total))
    }

    Timer {
        interval: 1000
        repeat: true
        running: win.visible && win.player && win.playbackStatus === "Playing"
        onTriggered: if (win.player) win.currentPosition = win.toSeconds(win.player.position)
    }

    Timer {
        id: artRetryTimer
        interval: 400
        repeat: false
        onTriggered: {
            if (!win.visible || win.trackArt === "" || win.pendingArtUrl !== win.trackArt)
                return;
            if (win.pendingArtLayer === 1) {
                art1.source = "";
                art1.source = win.trackArt;
            } else if (win.pendingArtLayer === 2) {
                art2.source = "";
                art2.source = win.trackArt;
            }
        }
    }

    function clearArt() {
        artRetryTimer.stop();
        pendingArtLayer = 0;
        pendingArtUrl = "";
        activeArtUrl = "";
        artRetries = 0;
        activeArt = 0;
        art1.source = "";
        art2.source = "";
    }

    // Double-buffer cross-fade: load into the *inactive* layer so the current
    // art stays visible until the new one is fully decoded. Loading is skipped
    // while the popup is hidden; ensureArt() starts it when the popup opens.
    function requestArtLoad() {
        artRetryTimer.stop();
        if (trackArt === "" || !win.visible) {
            pendingArtLayer = 0;
            pendingArtUrl = "";
            return;
        }
        var target = activeArt === 1 ? 2 : 1;
        pendingArtLayer = target;
        pendingArtUrl = trackArt;
        if (target === 1) {
            art1.source = "";
            art1.source = trackArt;
        } else {
            art2.source = "";
            art2.source = trackArt;
        }
    }

    function ensureArt(force) {
        if (trackArt === "")
            return;
        if (activeArt !== 0 && activeArtUrl === trackArt)
            return;
        if (!force && pendingArtUrl === trackArt && pendingArtLayer !== 0) {
            var st = pendingArtLayer === 1 ? art1.status : art2.status;
            if (st === Image.Ready || st === Image.Loading)
                return;
        }
        artRetries = 0;
        requestArtLoad();
    }

    function handleArtStatus(layer, status, src) {
        if (pendingArtLayer !== layer || trackArt === "")
            return;
        if (pendingArtUrl !== trackArt || String(src) !== pendingArtUrl)
            return;
        if (status === Image.Ready) {
            activeArt = layer;
            activeArtUrl = trackArt;
            pendingArtLayer = 0;
            pendingArtUrl = "";
            artRetries = 0;
            artRetryTimer.stop();
        } else if (status === Image.Error) {
            if (artRetries < 2) {
                artRetries++;
                artRetryTimer.restart();
            } else {
                // Never leave the previous track's cover up when the new one
                // fails to load; fall back to the placeholder instead.
                clearArt();
            }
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
            trackKey = "";
            if (trackArt !== "")
                trackArt = "";
            clearArt();
            currentPosition = 0;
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
        var newAlbum = chosen.trackAlbum || "";
        var md = chosen.metadata || ({});
        var newSrcUrl = md["xesam:url"] ? String(md["xesam:url"]) : "";
        var newTrackId = md["mpris:trackid"] !== undefined && md["mpris:trackid"] !== null
            ? String(md["mpris:trackid"]) : "";
        var newTrackKey = [newTitle, newArtist, newAlbum, newSrcUrl, newTrackId].join("\u001f");
        var trackChanged = newTrackKey !== trackKey;
        var newArt = normalizeArtUrl(chosen.trackArtUrl);
        var artChanged = newArt !== trackArt;

        if (newArt !== "") {
            if (artChanged) {
                trackArt = newArt;
                artRetries = 0;
                requestArtLoad();
            } else if (trackChanged && win.visible) {
                // Same cover URL (e.g. same album) or a previous load failed.
                ensureArt(false);
            }
        } else if (artChanged || trackChanged) {
            if (trackArt !== "")
                trackArt = "";
            clearArt();
        }

        // Remember only the player we were actually playing. A paused player
        // that never played should not pin the overlay to a browser tab.
        if (chosen.isPlaying)
            win.lastPlayer = chosen;

        trackTitle = newTitle;
        trackArtist = newArtist;
        trackKey = newTrackKey;
        currentPosition = toSeconds(chosen.position);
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
                function onMetadataChanged() { win.syncPlayer() }
                function onTrackChanged() { win.syncPlayer() }
            }

            Component.onCompleted: win.syncPlayer()
        }
    }

    Connections {
        target: Mpris.players
        function onValuesChanged() { win.syncPlayer() }
    }

    // Boş alana tıklanınca kapat (diğer popup'lar gibi)
    MouseArea {
        anchors.fill: parent
        onClicked: win.close()
    }

    Rectangle {
        id: card
        width: Theme.popupWidth
        height: 476
        x: Math.max(0, ((win.screen ? win.screen.width : 1920) - width) / 2)
        y: 8
        radius: Theme.panelRadius
        color: Theme.surface
        border.color: Theme.border
        border.width: 1

        opacity: win.active ? 1 : 0
        scale: win.active ? 1 : 0.97
        transformOrigin: Item.Top
        Behavior on opacity {
            NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
        }

        // Kart içine yapılan tıklamalar backdrop'a düşüp popup'ı kapatmasın
        MouseArea {
            anchors.fill: parent
            onClicked: mouse => mouse.accepted = true
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 7

            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: "NOW PLAYING"
                    font.family: Theme.dot
                    font.pixelSize: 22
                    color: Theme.fg
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: win.playbackStatus.toUpperCase()
                    font.family: Theme.mono
                    font.pixelSize: 8
                    font.letterSpacing: 1.2
                    color: win.playbackStatus === "Playing" ? Theme.accent : Theme.fgMuted
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.border
            }

            Item {
                id: artArea
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 240
                implicitHeight: 240

                // Plak
                Item {
                    id: record
                    anchors.centerIn: parent
                    width: 224
                    height: 224

                    // Plağın altına hafif gölge
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width + 8
                        height: parent.height + 8
                        radius: width / 2
                        color: "#000000"
                        opacity: 0.55
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            blurEnabled: true
                            blur: 0.65
                        }
                    }

                    // Dönen kısım: oluklar + ortadaki kapak etiketi
                    Item {
                        id: recordSpin
                        anchors.fill: parent

                        RotationAnimator {
                            target: recordSpin
                            from: 0
                            to: 360
                            duration: 9000
                            loops: Animation.Infinite
                            running: win.visible && win.active
                        }

                        Canvas {
                            id: vinyl
                            anchors.fill: parent
                            antialiasing: true
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.reset();
                                var d = Math.min(width, height);
                                var cx = width / 2;
                                var cy = height / 2;
                                var r = d / 2;

                                // Gövde: merkeze yakın hafif aydınlık, kenara doğru koyulaşan vinil
                                var base = ctx.createRadialGradient(cx, cy, r * 0.08, cx, cy, r);
                                base.addColorStop(0.0, "#262626");
                                base.addColorStop(0.42, "#181818");
                                base.addColorStop(0.86, "#111111");
                                base.addColorStop(1.0, "#1d1d1d");
                                ctx.fillStyle = base;
                                ctx.beginPath();
                                ctx.arc(cx, cy, r, 0, Math.PI * 2);
                                ctx.fill();

                                // Etiketin dışından kenara doğru ince oluk halkaları
                                var labelR = r * (148 / 224);
                                var startR = labelR + 2;
                                var endR = r - 2.5;
                                var step = 2.0;
                                var idx = 0;
                                for (var rr = startR; rr <= endR; rr += step, idx++) {
                                    ctx.beginPath();
                                    ctx.arc(cx, cy, rr, 0, Math.PI * 2);
                                    if (idx % 3 === 0)
                                        ctx.strokeStyle = "rgba(255,255,255,0.035)";
                                    else if (idx % 3 === 1)
                                        ctx.strokeStyle = "rgba(0,0,0,0.55)";
                                    else
                                        ctx.strokeStyle = "rgba(255,255,255,0.012)";
                                    ctx.lineWidth = 0.9;
                                    ctx.stroke();
                                }

                                // Parça aralarındaki hafif daha kalın bantlar
                                ctx.beginPath();
                                ctx.arc(cx, cy, r * 0.79, 0, Math.PI * 2);
                                ctx.strokeStyle = "rgba(0,0,0,0.55)";
                                ctx.lineWidth = 2.0;
                                ctx.stroke();
                                ctx.beginPath();
                                ctx.arc(cx, cy, r * 0.805, 0, Math.PI * 2);
                                ctx.strokeStyle = "rgba(255,255,255,0.06)";
                                ctx.lineWidth = 0.9;
                                ctx.stroke();

                                ctx.beginPath();
                                ctx.arc(cx, cy, r * 0.90, 0, Math.PI * 2);
                                ctx.strokeStyle = "rgba(0,0,0,0.5)";
                                ctx.lineWidth = 1.6;
                                ctx.stroke();
                                ctx.beginPath();
                                ctx.arc(cx, cy, r * 0.912, 0, Math.PI * 2);
                                ctx.strokeStyle = "rgba(255,255,255,0.05)";
                                ctx.lineWidth = 0.8;
                                ctx.stroke();

                                // Dönüşü belli eden hafif asimetrik çizik/ışık yayları
                                function arc(rr, a0, a1, col, lw) {
                                    ctx.beginPath();
                                    ctx.arc(cx, cy, rr, a0, a1);
                                    ctx.strokeStyle = col;
                                    ctx.lineWidth = lw;
                                    ctx.lineCap = "round";
                                    ctx.stroke();
                                }
                                arc(r * 0.72, -2.55, -2.18, "rgba(255,255,255,0.10)", 1.4);
                                arc(r * 0.81, 0.55, 0.98, "rgba(255,255,255,0.08)", 1.2);
                                arc(r * 0.93, 2.05, 2.32, "rgba(255,255,255,0.06)", 1.0);
                                arc(r * 0.85, 2.25, 2.62, "rgba(255,255,255,0.045)", 1.7);
                            }
                        }

                        // Ortadaki dairesel albüm kapağı etiketi
                        Item {
                            id: label
                            anchors.centerIn: parent
                            width: 148
                            height: 148

                            Rectangle {
                                id: labelMask
                                anchors.fill: parent
                                radius: width / 2
                                color: "white"
                                visible: false
                                layer.enabled: true
                            }

                            // Etiket zemini
                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: Theme.surfaceVariant
                            }

                            Text {
                                anchors.centerIn: parent
                                text: ""
                                font.pixelSize: 40
                                font.family: Theme.iconFont
                                color: Theme.fgMuted
                                opacity: win.activeArt === 0 ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 300 } }
                            }

                            // Dairesel maskeyi doğrudan her Image'ın kendi
                            // katmanına uygula; böylece kaynak değişince maske
                            // ve efekt yeniden çizilir (eski kapak takılı kalmaz).
                            Image {
                                id: art1
                                anchors.fill: parent
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                smooth: true
                                mipmap: true
                                cache: true
                                sourceSize.width: 320
                                sourceSize.height: 320
                                opacity: win.activeArt === 1 ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 300 } }
                                layer.enabled: true
                                layer.smooth: true
                                layer.effect: MultiEffect {
                                    maskEnabled: true
                                    maskSource: labelMask
                                    maskThresholdMin: 0.5
                                    maskSpreadAtMin: 1.0
                                }
                                onStatusChanged: win.handleArtStatus(1, status, source)
                            }

                            Image {
                                id: art2
                                anchors.fill: parent
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                smooth: true
                                mipmap: true
                                cache: true
                                sourceSize.width: 320
                                sourceSize.height: 320
                                opacity: win.activeArt === 2 ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 300 } }
                                layer.enabled: true
                                layer.smooth: true
                                layer.effect: MultiEffect {
                                    maskEnabled: true
                                    maskSource: labelMask
                                    maskThresholdMin: 0.5
                                    maskSpreadAtMin: 1.0
                                }
                                onStatusChanged: win.handleArtStatus(2, status, source)
                            }

                            // Etiket kenarı
                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: "transparent"
                                border.width: 1
                                border.color: "#3A3A3A"
                            }

                            // Orta göbek deliği
                            Rectangle {
                                anchors.centerIn: parent
                                width: 7
                                height: 7
                                radius: 3.5
                                color: "#090909"
                                border.width: 1
                                border.color: "#3F3F3F"
                            }
                        }
                    }

                    // Sabit ışık yansıması (plakla birlikte dönmez, etiketi kaplamaz)
                    Canvas {
                        id: sheen
                        anchors.fill: parent
                        antialiasing: true
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.reset();
                            var d = Math.min(width, height);
                            var cx = width / 2;
                            var cy = height / 2;
                            var r = d / 2;
                            var labelR = r * (148 / 224);

                            ctx.save();
                            ctx.beginPath();
                            ctx.arc(cx, cy, r, 0, Math.PI * 2);
                            ctx.clip();

                            var g = ctx.createLinearGradient(cx - r * 0.85, cy - r * 0.85, cx + r * 0.85, cy + r * 0.85);
                            g.addColorStop(0.00, "rgba(255,255,255,0.19)");
                            g.addColorStop(0.10, "rgba(255,255,255,0.075)");
                            g.addColorStop(0.26, "rgba(255,255,255,0.015)");
                            g.addColorStop(0.52, "rgba(255,255,255,0)");
                            g.addColorStop(0.74, "rgba(255,255,255,0)");
                            g.addColorStop(0.88, "rgba(255,255,255,0.045)");
                            g.addColorStop(0.96, "rgba(255,255,255,0.095)");
                            g.addColorStop(1.00, "rgba(255,255,255,0.15)");
                            ctx.fillStyle = g;
                            ctx.fillRect(0, 0, d, d);

                            // Ortadaki etiketi açıkta bırak
                            ctx.globalCompositeOperation = "destination-out";
                            ctx.beginPath();
                            ctx.arc(cx, cy, labelR, 0, Math.PI * 2);
                            ctx.fill();
                            ctx.globalCompositeOperation = "source-over";

                            // İnce dış kenar parlaması (ışık yönüne göre)
                            ctx.beginPath();
                            ctx.arc(cx, cy, r - 1.3, Math.PI * 0.85, Math.PI * 1.65);
                            ctx.strokeStyle = "rgba(255,255,255,0.20)";
                            ctx.lineWidth = 1.6;
                            ctx.lineCap = "round";
                            ctx.stroke();
                            ctx.beginPath();
                            ctx.arc(cx, cy, r - 1.3, Math.PI * 0.05, Math.PI * 0.65);
                            ctx.strokeStyle = "rgba(255,255,255,0.08)";
                            ctx.lineWidth = 1.2;
                            ctx.stroke();
                            ctx.restore();
                        }
                    }

                    // Dış kenar çizgisi
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: "transparent"
                        border.width: 1
                        border.color: "#303030"
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Layout.alignment: Qt.AlignHCenter

                Text {
                    Layout.fillWidth: true
                    text: win.trackTitle
                    font.family: Theme.ui
                    font.pixelSize: 15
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

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                visible: win.player && win.player.positionSupported && win.player.lengthSupported

                Rectangle {
                    Layout.fillWidth: true
                    height: 4
                    radius: 2
                    color: Theme.surfaceVariant

                    Rectangle {
                        width: parent.width * win.progress
                        height: parent.height
                        radius: 2
                        color: Theme.accent
                    }
                }

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: win.fmtTime(win.currentPosition)
                        font.family: Theme.mono
                        font.pixelSize: 7
                        color: Theme.fgMuted
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: win.fmtTime(win.player ? win.player.length : 0)
                        font.family: Theme.mono
                        font.pixelSize: 7
                        color: Theme.fgMuted
                    }
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 22

                Rectangle {
                    width: 34
                    height: 34
                    radius: 17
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

                Rectangle {
                    width: 40
                    height: 40
                    radius: 20
                    color: playMa.containsMouse ? Theme.surfaceHigh : Theme.surfaceVariant

                    Text {
                        anchors.centerIn: parent
                        text: win.playbackStatus === "Playing" ? "" : ""
                        font.pixelSize: 15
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

                Rectangle {
                    width: 34
                    height: 34
                    radius: 17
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

            Item { Layout.fillHeight: true }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: win.player && win.player.identity ? win.player.identity.toUpperCase() : ""
                font.family: Theme.mono
                font.pixelSize: 7
                font.letterSpacing: 1
                color: Theme.fgFaint
                visible: text !== ""
            }
        }
    }

    GlobalShortcut {
        name: "quickshell:mediaplayer-toggle"
        description: "Toggle Media Player Overlay"
        onPressed: win.toggle()
    }
}
