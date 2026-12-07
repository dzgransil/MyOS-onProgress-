import QtQuick
import QtQuick.Layouts

Rectangle {
    id: aboutRoot
    width: 680
    height: 440
    color: "#0e2238"
    border.width: 1
    border.color: "#80bae6fd"

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 64
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#1d5b8c" }
            GradientStop { position: 1.0; color: "#113252" }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: 24
            text: "MyOS System Information"
            color: "#f0f9ff"
            font.family: "DejaVu Sans"
            font.pixelSize: 20
            font.bold: true
        }
    }

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: footerBar.top
        anchors.margins: 24
        anchors.topMargin: 82
        spacing: 12

        Repeater {
            model: [
                { k: "Operating System", v: typeof aboutBridge !== "undefined" ? aboutBridge.osInfo : "MyOS 0.1.0" },
                { k: "Kernel", v: typeof aboutBridge !== "undefined" ? aboutBridge.kernelInfo : "6.8" },
                { k: "Memory", v: typeof aboutBridge !== "undefined" ? aboutBridge.memInfo : "unknown" },
                { k: "Uptime", v: typeof aboutBridge !== "undefined" ? aboutBridge.uptimeInfo : "0s" },
                { k: "Display / Compositor", v: typeof aboutBridge !== "undefined" ? aboutBridge.graphicsInfo : "Wayland" },
                { k: "Network", v: typeof aboutBridge !== "undefined" ? aboutBridge.networkInfo : "none" },
                { k: "Audio", v: typeof aboutBridge !== "undefined" ? aboutBridge.audioInfo : "PipeWire" }
            ]

            delegate: Rectangle {
                Layout.fillWidth: true
                height: 36
                radius: 6
                color: "#1effffff"
                border.width: 1
                border.color: "#22ffffff"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12

                    Text {
                        Layout.preferredWidth: 165
                        text: modelData.k
                        color: "#7dd3fc"
                        font.family: "DejaVu Sans"
                        font.pixelSize: 12
                        font.bold: true
                    }

                    Text {
                        Layout.fillWidth: true
                        text: modelData.v
                        color: "#f0f9ff"
                        font.family: "DejaVu Sans"
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    Item {
        id: footerBar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 54

        Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: 24
            anchors.verticalCenter: parent.verticalCenter
            width: 96
            height: 32
            radius: 8
            color: closeArea.containsMouse ? "#38bdf8" : "#0284c7"
            border.width: 1
            border.color: "#88ffffff"

            Text {
                anchors.centerIn: parent
                text: "Close"
                color: "#ffffff"
                font.family: "DejaVu Sans"
                font.pixelSize: 12
                font.bold: true
            }

            MouseArea {
                id: closeArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    if (typeof aboutBridge !== "undefined") {
                        aboutBridge.closeWindow()
                    }
                }
            }
        }
    }
}
