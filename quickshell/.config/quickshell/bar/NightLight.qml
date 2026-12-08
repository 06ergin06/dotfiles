import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell._Window

Item {
    id: root
    implicitWidth: 20
    implicitHeight: 20

    property var barWindow: null
    property bool active: NightLightService.active
    property int currentTemp: NightLightService.temperature

    function toggle() { NightLightService.toggle() }
    function setTemp(t) { NightLightService.setTemperature(t) }

    Text {
        anchors.centerIn: parent
        text: active ? "󰖔" : "󰖙"
        font.pixelSize: 18
        font.family: Theme.iconFont
        color: active ? Theme.accent : Theme.fg

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                nlMenu.visible = !nlMenu.visible
            }
        }
    }

    Item {
        id: anchorPoint
        x: -50; y: root.height + 20; width: 1; height: 1
    }

    PopupWindow {
        id: nlMenu
        visible: false
        implicitWidth: Theme.popupWidth
        implicitHeight: Theme.popupHeight
        grabFocus: true

        anchor.window: root.barWindow
        anchor.item: anchorPoint
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Bottom

        color: "transparent"

        PopupContent {
            popupWindow: nlMenu

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "NIGHT LIGHT"
                        font.family: Theme.dot
                        font.pixelSize: 20
                        color: Theme.fg
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Text {
                        text: root.active ? "ON" : "OFF"
                        font.family: Theme.mono
                        font.pixelSize: 8
                        font.letterSpacing: 1.2
                        color: root.active ? Theme.accent : Theme.fgMuted
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
                }

                Text {
                    text: "TEMPERATURE"
                    font.family: Theme.mono
                    font.pixelSize: 9
                    font.letterSpacing: 1
                    color: Theme.fgMuted
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.currentTemp + "K"
                    font.family: Theme.dot
                    font.pixelSize: 30
                    color: Theme.fg
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "󰖨"
                        font.family: Theme.iconFont
                        font.pixelSize: 14
                        color: Theme.fgMuted
                    }

                    SliderBar {
                        Layout.fillWidth: true
                        sliderValue: (root.currentTemp - 3000) / (6500 - 3000)
                        trackColor: Theme.accent
                        onMoved: {
                            const temp = Math.round(3000 + sliderValue * (6500 - 3000))
                            root.setTemp(temp)
                        }
                    }

                    Text {
                        text: "󰖔"
                        font.family: Theme.iconFont
                        font.pixelSize: 14
                        color: Theme.fgMuted
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: [3000, 4000, 5000, 6500]

                        delegate: Rectangle {
                            required property int modelData
                            Layout.fillWidth: true
                            height: 24
                            radius: Theme.controlRadius
                            color: root.currentTemp === modelData ? Theme.accent : Theme.surface
                            border.color: root.currentTemp === modelData ? Theme.accent : Theme.border
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: modelData + "K"
                                font.family: Theme.mono
                                font.pixelSize: 7
                                color: root.currentTemp === modelData ? Theme.accentFg : Theme.fgMuted
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.setTemp(modelData)
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 30
                    radius: Theme.controlRadius
                    color: root.active ? Theme.accent : Theme.surface
                    border.color: root.active ? Theme.accent : Theme.border
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: root.active ? "TURN OFF" : "TURN ON"
                        font.family: Theme.mono
                        font.pixelSize: 8
                        font.letterSpacing: 0.5
                        color: root.active ? Theme.accentFg : Theme.fg
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggle()
                    }
                }

                Item {
                    Layout.fillHeight: true
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "SCREEN TINT · 3000–6500K"
                    font.family: Theme.mono
                    font.pixelSize: 7
                    font.letterSpacing: 1
                    color: Theme.fgFaint
                }
            }
        }
    }
}
