import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Item {
    id: root

    property var items: []
    property string filterText: ""
    property string lastError: ""

    // Görsel önizlemeleri: id -> dosya yolu ("failed" ise çözülemedi).
    property var thumbCache: ({})
    property var thumbQueue: []
    property bool thumbBusy: false

    readonly property string imageGlyph: "\uf03e"
    readonly property string trashGlyph: "\uf1f8"

    readonly property var filteredItems: {
        if (filterText === "")
            return items;
        var lower = filterText.toLowerCase();
        return items.filter(function (item) {
            return item.searchText.indexOf(lower) >= 0;
        });
    }

    function refresh() {
        if (!listProcess.running)
            listProcess.running = true;
    }

    function mimeForFormat(fmt) {
        switch (fmt) {
        case "png": return "image/png";
        case "jpg":
        case "jpeg": return "image/jpeg";
        case "gif": return "image/gif";
        case "webp": return "image/webp";
        case "bmp": return "image/bmp";
        case "tif":
        case "tiff": return "image/tiff";
        case "svg": return "image/svg+xml";
        case "avif": return "image/avif";
        default: return "application/octet-stream";
        }
    }

    function parseEntries(text) {
        var result = [];
        var lines = text.split("\n");

        for (var i = 0; i < lines.length; i++) {
            var line = lines[i];
            if (line.trim() === "")
                continue;

            // Satır biçimi: "<id>\t<önizleme>"
            var m = line.match(/^(\d+)\t([\s\S]*)$/);
            if (!m)
                continue;

            var raw = m[2];
            var item = {
                id: parseInt(m[1]),
                raw: raw,
                isImage: false,
                mime: "",
                label: "",
                meta: "",
                searchText: ""
            };

            // cliphist ikili girdileri "[[ binary data 118 KiB png 1392x363 ]]" diye yazar.
            var bin = raw.match(/^\[\[\s*binary data\s+(.*?)\s*\]\]$/);
            if (bin) {
                var info = bin[1];
                var fmtMatch = info.match(/\b(png|jpe?g|gif|webp|bmp|tiff?|svg|avif)\b/i);
                var dimMatch = info.match(/(\d+)\s*x\s*(\d+)/);

                if (fmtMatch) {
                    var fmt = fmtMatch[1].toLowerCase();
                    item.isImage = true;
                    item.mime = mimeForFormat(fmt);
                    item.label = "Image" + (dimMatch ? " • " + dimMatch[1] + "×" + dimMatch[2] : "");

                    var cut = info.toLowerCase().indexOf(fmt);
                    var size = cut > 0 ? info.substring(0, cut).trim() : "";
                    item.meta = fmt + (size !== "" ? " • " + size : "");
                } else {
                    item.label = "Binary data";
                    item.meta = info;
                }
            } else {
                item.label = raw.replace(/\s+/g, " ").trim();
            }

            item.searchText = (item.label + " " + item.meta + " " + raw).toLowerCase();
            result.push(item);
        }

        return result;
    }

    // ── Görsel önizlemeleri (tek tek, yalnızca görünen satırlar için) ─────────

    function requestThumb(id) {
        if (thumbCache[String(id)] !== undefined)
            return;
        if (thumbQueue.indexOf(id) >= 0)
            return;
        thumbQueue.push(id);
        nextThumb();
    }

    function nextThumb() {
        if (thumbBusy || thumbQueue.length === 0)
            return;

        var id = thumbQueue.shift();
        thumbBusy = true;

        // Aynı satır yeniden oluşturulsa bile ikinci bir decode başlamasın.
        var pending = Object.assign({}, thumbCache);
        pending[String(id)] = "pending";
        thumbCache = pending;

        thumbProc.itemId = id;
        thumbProc.command = ["sh", "-c",
            "mkdir -p /tmp/qs-cliphist && cliphist decode " + id + " > /tmp/qs-cliphist/" + id + ".png"];
        thumbProc.running = true;
    }

    function storeThumb(id, ok) {
        var key = String(id);
        var cache = Object.assign({}, thumbCache);
        cache[key] = ok ? "/tmp/qs-cliphist/" + key + ".png" : "failed";
        thumbCache = cache;
    }

    function thumbSource(id) {
        var path = thumbCache[String(id)];
        if (path === undefined || path === "failed" || path === "pending")
            return "";
        return "file://" + path;
    }

    // ── Eylemler ──────────────────────────────────────────────────────────────

    function copyItem(item) {
        if (!item)
            return;
        if (item.isImage)
            Quickshell.execDetached(["sh", "-c", "cliphist decode " + item.id + " | wl-copy --type " + item.mime]);
        else
            Quickshell.execDetached(["sh", "-c", "cliphist decode " + item.id + " | wl-copy"]);
        overlay.visible = false;
    }

    function deleteItem(id) {
        Quickshell.execDetached(["sh", "-c", "echo " + id + " | cliphist delete"]);
        Quickshell.execDetached(["rm", "-f", "/tmp/qs-cliphist/" + id + ".png"]);
        var cache = Object.assign({}, thumbCache);
        delete cache[String(id)];
        thumbCache = cache;
        refreshAfterDelete.restart();
    }

    function clearAll() {
        Quickshell.execDetached(["cliphist", "wipe"]);
        Quickshell.execDetached(["rm", "-rf", "/tmp/qs-cliphist"]);
        items = [];
        thumbCache = ({});
        thumbQueue = [];
        overlay.visible = false;
    }

    Timer {
        id: refreshAfterDelete
        interval: 200
        onTriggered: root.refresh()
    }

    Process {
        id: listProcess
        command: ["cliphist", "list"]

        stdout: StdioCollector {
            onStreamFinished: {
                root.items = root.parseEntries(text);
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                root.lastError = text.trim();
            }
        }
    }

    Process {
        id: thumbProc
        property int itemId: -1
        command: ["true"]

        stdout: StdioCollector {}
        stderr: StdioCollector {}

        onExited: (exitCode, exitStatus) => {
            var id = thumbProc.itemId;
            thumbProc.itemId = -1;
            if (id >= 0)
                root.storeThumb(id, exitCode === 0);
            root.thumbBusy = false;
            root.nextThumb();
        }
    }

    OverlayWindow {
        id: overlay

        Rectangle {
            id: clipPopup
            implicitWidth: 380
            implicitHeight: 480
            radius: Theme.panelRadius
            color: Theme.background
            anchors.centerIn: parent

            MouseArea {
                anchors.fill: parent
                onClicked: mouse => mouse.accepted = true
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    TextField {
                        id: searchField
                        Layout.fillWidth: true
                        height: 34
                        topPadding: 8; bottomPadding: 8; leftPadding: 14; rightPadding: 14
                        placeholderText: "Search clipboard…"
                        color: Theme.fg
                        placeholderTextColor: Theme.fgMuted
                        font.family: Theme.ui
                        font.pixelSize: 12
                        background: Rectangle {
                            radius: Theme.controlRadius
                            color: Theme.surface
                            border.color: Theme.border
                            border.width: 1
                        }
                        onTextChanged: root.filterText = text

                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Down) {
                                if (root.filteredItems.length > 0) {
                                    itemList.currentIndex = 0;
                                    itemList.forceActiveFocus();
                                }
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                if (root.filteredItems.length > 0)
                                    root.copyItem(root.filteredItems[Math.max(0, itemList.currentIndex)]);
                                event.accepted = true;
                            }
                        }
                    }

                    Rectangle {
                        height: 34; width: 60; radius: Theme.controlRadius
                        color: clearMa.containsMouse ? Theme.surfaceHigh : Theme.surface
                        border.color: Theme.border
                        border.width: 1
                        visible: root.items.length > 0

                        Text {
                            anchors.centerIn: parent
                            text: "Clear"
                            font.family: Theme.ui
                            font.pixelSize: 10
                            color: clearMa.containsMouse ? Theme.red : Theme.fgMuted
                        }

                        MouseArea {
                            id: clearMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.clearAll()
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 6
                    color: Theme.surface
                    clip: true

                    ListView {
                        id: itemList
                        anchors.fill: parent
                        anchors.margins: 4
                        model: root.filteredItems
                        spacing: 2
                        focus: true
                        clip: true
                        currentIndex: 0

                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                if (itemList.currentIndex >= 0 && itemList.currentIndex < root.filteredItems.length)
                                    root.copyItem(root.filteredItems[itemList.currentIndex]);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Delete) {
                                if (itemList.currentIndex >= 0 && itemList.currentIndex < root.filteredItems.length)
                                    root.deleteItem(root.filteredItems[itemList.currentIndex].id);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Up) {
                                if (itemList.currentIndex <= 0) {
                                    itemList.currentIndex = 0;
                                    searchField.forceActiveFocus();
                                } else {
                                    itemList.currentIndex--;
                                }
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Down) {
                                if (root.filteredItems.length > 0)
                                    itemList.currentIndex = Math.min(root.filteredItems.length - 1, itemList.currentIndex + 1);
                                event.accepted = true;
                            }
                        }

                        delegate: Rectangle {
                            required property var modelData
                            required property int index

                            width: itemList.width - 8
                            height: modelData.isImage ? 54 : 38
                            radius: 6
                            color: index === itemList.currentIndex
                                ? Theme.accent
                                : (rowMa.containsMouse ? Theme.surfaceVariant : "transparent")

                            Component.onCompleted: {
                                if (modelData.isImage)
                                    root.requestThumb(modelData.id);
                            }
                            onModelDataChanged: {
                                if (modelData && modelData.isImage)
                                    root.requestThumb(modelData.id);
                            }

                            MouseArea {
                                id: rowMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    itemList.currentIndex = index;
                                    root.copyItem(modelData);
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 8

                                Rectangle {
                                    visible: modelData.isImage
                                    implicitWidth: 42
                                    implicitHeight: 42
                                    radius: 4
                                    color: Theme.background
                                    clip: true

                                    Image {
                                        id: thumb
                                        anchors.fill: parent
                                        source: root.thumbSource(modelData.id)
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        cache: true
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: thumb.status !== Image.Ready
                                        text: root.imageGlyph
                                        font.pixelSize: 15
                                        color: Theme.fgMuted
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: 1

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.label
                                        font.family: Theme.ui
                                        font.pixelSize: 11
                                        color: index === itemList.currentIndex ? Theme.accentFg : Theme.fg
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        visible: modelData.meta !== ""
                                        text: modelData.meta
                                        font.family: Theme.mono
                                        font.pixelSize: 8
                                        color: index === itemList.currentIndex ? Theme.accentFg : Theme.fgMuted
                                        opacity: 0.85
                                        elide: Text.ElideRight
                                    }
                                }

                                Rectangle {
                                    implicitWidth: 22
                                    implicitHeight: 22
                                    radius: 4
                                    color: Theme.background
                                    visible: index === itemList.currentIndex || rowMa.containsMouse || trashMa.containsMouse

                                    Text {
                                        anchors.centerIn: parent
                                        text: root.trashGlyph
                                        font.pixelSize: 10
                                        font.family: Theme.iconFont
                                        color: trashMa.containsMouse ? Theme.red : Theme.fgMuted
                                    }

                                    MouseArea {
                                        id: trashMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.deleteItem(modelData.id)
                                    }
                                }
                            }
                        }

                        ScrollBar.vertical: ScrollBar {
                            policy: ScrollBar.AsNeeded
                        }
                    }

                    // Boş / hata durumu
                    ColumnLayout {
                        anchors.centerIn: parent
                        width: parent.width - 32
                        spacing: 4
                        visible: root.filteredItems.length === 0

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: root.lastError !== "" ? "Clipboard unavailable"
                                : (root.items.length === 0 ? "Clipboard is empty" : "No matches")
                            font.family: Theme.ui
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: Theme.fg
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: root.lastError !== "" ? root.lastError
                                : (root.items.length === 0 ? "Copy something to see it here." : "Try a different search.")
                            font.family: Theme.ui
                            font.pixelSize: 10
                            color: Theme.fgMuted
                            wrapMode: Text.Wrap
                            maximumLineCount: 3
                        }
                    }
                }
            }
        }
    }

    Component.onCompleted: refresh()

    function toggle() {
        overlay.visible = !overlay.visible;
        if (overlay.visible) {
            searchField.text = "";
            root.filterText = "";
            itemList.currentIndex = 0;
            refresh();
            searchField.forceActiveFocus();
        }
    }
}
