import QtQuick 2.15
import SddmComponents 2.0

// Glyph giriş ekranı
// Tasarım dili: siyah zemin, koyu gri yüzeyler, kırık beyaz metin,
// beyaz vurgu, yuvarlak hatlar, süsleme yok.
// Palet: #000000 #0E0E0E #1A1A1A #2A2A2A #8C8C8C #F2F2F2 / #D71921

Rectangle {
    id: root
    width: 1920
    height: 1200
    color: "#000000"

    // Bar ile aynı tipografi: tema fontları SDDM sürecine gömülü
    FontLoader { source: "fonts/Doto.ttf" }
    FontLoader { source: "fonts/SpaceGrotesk-Regular.otf" }
    FontLoader { source: "fonts/SpaceGrotesk-Medium.otf" }
    FontLoader { source: "fonts/SpaceMono-Regular.ttf" }

    TextConstants { id: textConstants }

    property string timeText: ""
    property string dateText: ""

    function tick() {
        const now = new Date()
        root.timeText = Qt.formatTime(now, "HH:mm")
        root.dateText = Qt.formatDate(now, "ddd d").toUpperCase()
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.tick()
    }

    Connections {
        target: sddm
        onLoginSucceeded: {
            errorText.text = textConstants.loginSucceeded
            errorText.color = "#F2F2F2"
        }
        onLoginFailed: {
            errorText.text = textConstants.loginFailed
            errorText.color = "#D71921"
        }
    }

    Column {
        id: stack
        anchors.centerIn: parent
        spacing: 20

        Column {
            width: 320
            spacing: -2

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.timeText
                font.family: "Doto"
                font.pixelSize: 56
                color: "#F2F2F2"
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.dateText
                font.family: "Space Mono"
                font.pixelSize: 9
                font.letterSpacing: 1.5
                color: "#8C8C8C"
            }
        }

        Rectangle {
            id: card
            width: 320
            height: cardColumn.height + 28
            radius: 12
            color: "#0E0E0E"
            border.color: "#2A2A2A"
            border.width: 1

            Column {
                id: cardColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                spacing: 10

                Item {
                    width: parent.width
                    height: 26

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "LOGIN"
                        font.family: "Doto"
                        font.pixelSize: 22
                        color: "#F2F2F2"
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: sddm.hostName.toUpperCase()
                        font.family: "Space Mono"
                        font.pixelSize: 8
                        font.letterSpacing: 1.2
                        color: "#8C8C8C"
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: "#2A2A2A"
                }

                Item {
                    width: parent.width
                    height: 28

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "SESSION"
                        font.family: "Space Mono"
                        font.pixelSize: 8
                        font.letterSpacing: 1.2
                        color: "#8C8C8C"
                    }

                    ComboBox {
                        id: sessionCombo
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 150
                        height: 26
                        color: "transparent"
                        borderColor: "#0E0E0E"
                        focusColor: "#F2F2F2"
                        hoverColor: "#2A2A2A"
                        menuColor: "#1A1A1A"
                        textColor: "#F2F2F2"
                        arrowColor: "transparent"
                        borderWidth: 1
                        font.family: "Space Grotesk"
                        font.pixelSize: 11
                        model: sessionModel
                        index: sessionModel.lastIndex
                        arrowIcon: "angle-down.png"

                        KeyNavigation.tab: nameInput
                        KeyNavigation.backtab: rebootBtn
                    }
                }

                Column {
                    width: parent.width
                    spacing: 5

                    Text {
                        text: "USERNAME"
                        font.family: "Space Mono"
                        font.pixelSize: 8
                        font.letterSpacing: 1.2
                        color: "#8C8C8C"
                    }

                    TextBox {
                        id: nameInput
                        width: parent.width
                        height: 40
                        radius: 6
                        color: "#1A1A1A"
                        borderColor: "#2A2A2A"
                        focusColor: "#F2F2F2"
                        hoverColor: "#8C8C8C"
                        textColor: "#F2F2F2"
                        font.family: "Space Grotesk"
                        font.pixelSize: 13
                        text: userModel.lastUser

                        KeyNavigation.tab: passwordInput
                        KeyNavigation.backtab: sessionCombo
                    }
                }

                Column {
                    width: parent.width
                    spacing: 5

                    Text {
                        text: "PASSWORD"
                        font.family: "Space Mono"
                        font.pixelSize: 8
                        font.letterSpacing: 1.2
                        color: "#8C8C8C"
                    }

                    PasswordBox {
                        id: passwordInput
                        width: parent.width
                        height: 40
                        radius: 6
                        color: "#1A1A1A"
                        borderColor: "#2A2A2A"
                        focusColor: "#F2F2F2"
                        hoverColor: "#8C8C8C"
                        textColor: "#F2F2F2"
                        font.family: "Space Grotesk"
                        font.pixelSize: 13
                        tooltipBG: "#0E0E0E"

                        KeyNavigation.tab: loginBtn
                        KeyNavigation.backtab: nameInput

                        Keys.onPressed: function (event) {
                            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                sddm.login(nameInput.text, passwordInput.text, sessionCombo.currentIndex)
                                event.accepted = true
                            }
                        }
                    }
                }

                Text {
                    id: errorText
                    width: parent.width
                    text: "\u00a0"
                    height: 12
                    font.family: "Space Mono"
                    font.pixelSize: 9
                    color: "#8C8C8C"
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                }

                Button {
                    id: loginBtn
                    width: parent.width
                    height: 38
                    radius: 6
                    color: "#F2F2F2"
                    activeColor: "#F2F2F2"
                    pressedColor: "#8C8C8C"
                    textColor: "#000000"
                    text: textConstants.login
                    font.family: "Space Grotesk"
                    font.pixelSize: 12
                    font.weight: Font.Medium

                    KeyNavigation.tab: shutdownBtn
                    KeyNavigation.backtab: passwordInput

                    onClicked: sddm.login(nameInput.text, passwordInput.text, sessionCombo.currentIndex)
                }

                Row {
                    width: parent.width
                    spacing: 8

                    Button {
                        id: shutdownBtn
                        width: (parent.width - 8) / 2
                        height: 32
                        radius: 6
                        color: "#1A1A1A"
                        activeColor: "#2A2A2A"
                        pressedColor: "#2A2A2A"
                        textColor: "#8C8C8C"
                        text: "\u23fb  Shutdown"
                        font.family: "Space Grotesk"
                        font.pixelSize: 11
                        onClicked: sddm.powerOff()
                        KeyNavigation.tab: rebootBtn
                        KeyNavigation.backtab: loginBtn
                    }

                    Button {
                        id: rebootBtn
                        width: (parent.width - 8) / 2
                        height: 32
                        radius: 6
                        color: "#1A1A1A"
                        activeColor: "#2A2A2A"
                        pressedColor: "#2A2A2A"
                        textColor: "#8C8C8C"
                        text: "\u21bb  Reboot"
                        font.family: "Space Grotesk"
                        font.pixelSize: 11
                        onClicked: sddm.reboot()
                        KeyNavigation.backtab: shutdownBtn
                        KeyNavigation.tab: sessionCombo
                    }
                }
            }
        }
    }

    Component.onCompleted: {
        if (nameInput.text == "")
            nameInput.focus = true
        else
            passwordInput.focus = true
    }
}
