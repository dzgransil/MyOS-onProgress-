import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    width: 1024
    height: 768
    visible: true

    // Aero-inspired deep slate-blue backdrop gradient
    gradient: Gradient {
        GradientStop { position: 0.0; color: "#0b1d33" }
        GradientStop { position: 0.55; color: "#164870" }
        GradientStop { position: 1.0; color: "#0d2238" }
    }

    // Subtle translucent glass glow arcs
    Rectangle {
        width: parent.width * 0.72
        height: parent.height * 0.72
        radius: width / 2
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -40
        color: "#2238bdf8"
        border.width: 1
        border.color: "#28ffffff"
    }

    // Centered Aero status glass card
    Rectangle {
        id: welcomeCard
        width: 440
        height: 150
        radius: 14
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -24
        color: "#aa10263b"
        border.width: 1
        border.color: "#80ffffff"

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 1
            height: 44
            radius: 13
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#38ffffff" }
                GradientStop { position: 1.0; color: "#00ffffff" }
            }
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 8

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "MyOS 0.1.0"
                color: "#f0f9ff"
                font.family: "DejaVu Sans"
                font.pixelSize: 28
                font.bold: true
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "Wayland Desktop Session  \u2022  KWin + Qt6/QML"
                color: "#bae6fd"
                font.family: "DejaVu Sans"
                font.pixelSize: 14
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "Aero Glass Shell Vertical Slice"
                color: "#7dd3fc"
                font.family: "DejaVu Sans"
                font.pixelSize: 12
            }
        }
    }

    // Bottom Aero translucent taskbar panel
    Rectangle {
        id: aeroPanel
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 48
        color: "#d40c1f33"

        // Top specular glass border
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 1
            color: "#99ffffff"
        }

        // Upper glass sheen
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: 1
            height: 20
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#2effffff" }
                GradientStop { position: 1.0; color: "#00ffffff" }
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 16
            spacing: 12

            // Aero Start / Launcher pill
            Rectangle {
                width: 96
                height: 32
                radius: 16
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#38bdf8" }
                    GradientStop { position: 1.0; color: "#0284c7" }
                }
                border.width: 1
                border.color: "#b0ffffff"

                Text {
                    anchors.centerIn: parent
                    text: "MyOS"
                    color: "#ffffff"
                    font.family: "DejaVu Sans"
                    font.pixelSize: 13
                    font.bold: true
                }
            }

            // Active session indicator
            Rectangle {
                width: 190
                height: 30
                radius: 6
                color: "#33ffffff"
                border.width: 1
                border.color: "#44ffffff"

                Text {
                    anchors.centerIn: parent
                    text: "Desktop Session Active"
                    color: "#e0f2fe"
                    font.family: "DejaVu Sans"
                    font.pixelSize: 12
                }
            }

            Item { Layout.fillWidth: true }

            // System tray & clock
            Text {
                id: clockText
                text: Qt.formatTime(new Date(), "HH:mm") + "  |  Wayland"
                color: "#e0f2fe"
                font.family: "DejaVu Sans"
                font.pixelSize: 13
            }
        }

        Timer {
            interval: 15000
            running: true
            repeat: true
            onTriggered: clockText.text = Qt.formatTime(new Date(), "HH:mm") + "  |  Wayland"
        }
    }
}
