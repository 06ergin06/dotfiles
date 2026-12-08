import QtQuick 2.15
import SddmComponents 2.0

// Glyph giriş ekranı - monokrom, sade.
// Palet: #000000 #0E0E0E #1A1A1A #2A2A2A #8C8C8C #F2F2F2, kırmızı #D71921

Rectangle {
    id: root
    width: 1920
    height: 1200
    color: "#000000"

    TextConstants { id: textConstants }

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

    Repeater {
        model: screenModel
        Background {
            x: geometry.x; y: geometry.y
            width: geometry.width; height: geometry.height
            source: config.background
            fillMode: Image.PreserveAspectCrop
            onStatusChanged: {
                if (status == Image.Error && source != config.defaultBackground)
                    source = config.defaultBackground
            }
        }
    }

    // Nokta ızgarasını boğmadan hafif karartma
    Rectangle {
        anchors.fill: parent
        color: "#59000000"
    }

    Clock {
        id: clock
        anchors { top: parent.top; topMargin: 72; horizontalCenter: parent.horizontalCenter }
        color: "#F2F2F2"
        timeFont.family: "Noto Sans Mono"
        timeFont.pixelSize: 76
        timeFont.weight: Font.Light
        dateFont.family: "Noto Sans"
        dateFont.pixelSize: 13
        opacity: 0.95
    }

    Rectangle {
        id: loginCard
        width: 360
        height: childrenRect.height + 52
        radius: 10
        color: "#E60E0E0E"
        border.color: "#2A2A2A"
        border.width: 1
        anchors.centerIn: parent

        Column {
            id: cardColumn
            anchors { left: parent.left; top: parent.top; right: parent.right; margins: 26 }
            spacing: 10

            Rectangle {
                id: avatar
                width: 64; height: 64; radius: 32
                color: "#1A1A1A"
                border.color: "#2A2A2A"
                border.width: 1
                anchors.horizontalCenter: parent.horizontalCenter

                Text {
                    anchors.centerIn: parent
                    text: {
                        var user = userModel.lastUser || "?"
                        return user.charAt(0).toUpperCase()
                    }
                    font.pixelSize: 26
                    font.family: "Noto Sans"
                    font.weight: Font.Medium
                    color: "#F2F2F2"
                }
            }

            Text {
                text: textConstants.welcomeText.arg(sddm.hostName)
                color: "#8C8C8C"
                font.pixelSize: 12
                font.family: "Noto Sans"
                anchors.horizontalCenter: parent.horizontalCenter
            }

            TextBox {
                id: nameInput
                width: parent.width
                height: 42
                radius: 6
                color: "#1A1A1A"
                borderColor: "#2A2A2A"
                focusColor: "#F2F2F2"
                hoverColor: "#8C8C8C"
                textColor: "#F2F2F2"
                font.family: "Noto Sans"
                font.pixelSize: 14
                text: userModel.lastUser

                KeyNavigation.tab: passwordInput
                KeyNavigation.backtab: rebootBtn
            }

            PasswordBox {
                id: passwordInput
                width: parent.width
                height: 42
                radius: 6
                color: "#1A1A1A"
                borderColor: "#2A2A2A"
                focusColor: "#F2F2F2"
                hoverColor: "#8C8C8C"
                textColor: "#F2F2F2"
                font.family: "Noto Sans"
                font.pixelSize: 14
                tooltipBG: "#0E0E0E"

                KeyNavigation.tab: sessionCombo
                KeyNavigation.backtab: nameInput

                Keys.onPressed: function (event) {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        sddm.login(nameInput.text, passwordInput.text, sessionCombo.currentIndex)
                        event.accepted = true
                    }
                }
            }

            Text {
                id: errorText
                width: parent.width
                text: "\u00a0"
                font.pixelSize: 11
                font.family: "Noto Sans"
                color: "#8C8C8C"
                height: 14
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
            }

            Button {
                id: loginBtn
                width: parent.width
                height: 42
                radius: 6
                color: "#F2F2F2"
                activeColor: "#F2F2F2"
                pressedColor: "#8C8C8C"
                textColor: "#000000"
                text: textConstants.login
                font.family: "Noto Sans"
                font.pixelSize: 14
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
                    height: 34
                    radius: 6
                    color: "#0E0E0E"
                    activeColor: "#1A1A1A"
                    pressedColor: "#2A2A2A"
                    textColor: "#8C8C8C"
                    text: "\u23fb  Shutdown"
                    font.family: "Noto Sans"
                    font.pixelSize: 11
                    onClicked: sddm.powerOff()
                    KeyNavigation.tab: rebootBtn
                    KeyNavigation.backtab: loginBtn
                }

                Button {
                    id: rebootBtn
                    width: (parent.width - 8) / 2
                    height: 34
                    radius: 6
                    color: "#0E0E0E"
                    activeColor: "#1A1A1A"
                    pressedColor: "#2A2A2A"
                    textColor: "#8C8C8C"
                    text: "\u21bb  Reboot"
                    font.family: "Noto Sans"
                    font.pixelSize: 11
                    onClicked: sddm.reboot()
                    KeyNavigation.backtab: shutdownBtn
                    KeyNavigation.tab: nameInput
                }
            }
        }
    }

    Row {
        id: bottomBar
        anchors { bottom: parent.bottom; bottomMargin: 24; horizontalCenter: parent.horizontalCenter }
        spacing: 16
        visible: sessionModel.count > 1

        Rectangle {
            height: 30
            width: sessionLabel.width + sessionCombo.width + 24
            radius: 6
            color: "#0E0E0E"
            border.color: "#2A2A2A"
            border.width: 1

            Row {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 6
                spacing: 8

                Text {
                    id: sessionLabel
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Session:"
                    font.family: "Noto Sans"
                    font.pixelSize: 11
                    color: "#8C8C8C"
                }

                ComboBox {
                    id: sessionCombo
                    width: 120
                    height: 22
                    anchors.verticalCenter: parent.verticalCenter
                    font.family: "Noto Sans"
                    font.pixelSize: 11
                    color: "#0E0E0E"
                    borderColor: "#2A2A2A"
                    focusColor: "#F2F2F2"
                    hoverColor: "#8C8C8C"
                    menuColor: "#0E0E0E"
                    textColor: "#F2F2F2"
                    arrowColor: "#8C8C8C"
                    borderWidth: 1
                    model: sessionModel
                    index: sessionModel.lastIndex
                    arrowIcon: "angle-down.png"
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
