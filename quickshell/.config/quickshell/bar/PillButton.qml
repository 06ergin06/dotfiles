import QtQuick

// Bar ögeleri için görünmez, hover'da hafifçe aydınlanan kapsayıcı
Rectangle {
    id: root

    height: Theme.pillMinHeight
    radius: Theme.pillRadius
    color: hover.hovered ? Qt.rgba(1, 1, 1, 0.06) : "transparent"
    border.width: 0

    Behavior on color {
        ColorAnimation { duration: 120 }
    }

    HoverHandler {
        id: hover
    }
}
