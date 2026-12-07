pragma Singleton
import QtQuick

// Gelen bildirimlerin geçmişi (bar popup'ı ve transient bubble ortak kullanır)
QtObject {
    id: root

    property var items: []
    property int nextId: 1

    function clean(text) {
        if (!text)
            return ""
        var result = String(text)
        result = result.replace(/<br\s*\/?>/gi, "\n")
        result = result.replace(/<\/p>\s*<p>/gi, "\n\n")
        result = result.replace(/<p>/gi, "").replace(/<\/p>/gi, "\n")
        result = result.replace(/<[^>]*>/g, "")
        result = result.replace(/&amp;/g, "&")
        result = result.replace(/&lt;/g, "<")
        result = result.replace(/&gt;/g, ">")
        result = result.replace(/&quot;/g, '"')
        result = result.replace(/&#39;/g, "'")
        result = result.replace(/&nbsp;/g, " ")
        return result.trim()
    }

    function add(notification) {
        const item = {
            id: root.nextId++,
            appName: root.clean(notification.appName || "Unknown"),
            summary: root.clean(notification.summary || ""),
            body: root.clean(notification.body || ""),
            urgency: notification.urgency,
            time: Date.now()
        }
        root.items = [item].concat(root.items).slice(0, 50)
    }

    function remove(id) {
        root.items = root.items.filter(function (item) {
            return item.id !== id
        })
    }

    function clear() {
        root.items = []
    }
}
