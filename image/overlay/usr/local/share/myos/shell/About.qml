import QtQuick
import QtQuick.Layouts

Rectangle {
    id: aboutRoot
    width: 720
    height: 480
    radius: 16
    color: theme.glassSurfaceStrong
    border.width: 1
    border.color: theme.glassRim

    Theme { id: theme }

    // Titlebar
    Rectangle {
        id: titleBar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 60
        radius: 16
        color: theme.glassSurfaceLow

        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            height: 16; color: theme.glassSurfaceLow
        }
        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            height: 1; color: theme.outlineVariant
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 20
            anchors.rightMargin: 18
            spacing: 12

            Rectangle {
                width: 32; height: 32; radius: 10
                color: theme.secondaryContainer
                Text {
                    anchors.centerIn: parent
                    text: "M"
                    color: theme.textOnSecondary
                    font.family: theme.fontDisplay
                    font.pixelSize: 14
                    font.bold: true
                }
            }

            Column {
                spacing: 1
                Text {
                    text: "System Monitor & Info"
                    color: theme.textOnSurface
                    font.family: theme.fontDisplay
                    font.pixelSize: 16
                    font.bold: true
                }
                Text {
                    text: typeof aboutBridge !== "undefined" ? aboutBridge.kernelInfo : "Linux"
                    color: theme.primary
                    font.family: theme.fontMono
                    font.pixelSize: 11
                }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                width: 78; height: 32; radius: 16
                color: closeArea.containsMouse ? theme.error : theme.errorContainer
                Text {
                    anchors.centerIn: parent
                    text: "Close"
                    color: closeArea.containsMouse ? "#690005" : theme.error
                    font.family: theme.fontBody
                    font.pixelSize: 12
                    font.bold: true
                }
                MouseArea {
                    id: closeArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: if (typeof aboutBridge !== "undefined") aboutBridge.closeWindow()
                }
            }
        }
    }

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: titleBar.bottom
        anchors.bottom: parent.bottom
        anchors.margins: 20
        spacing: 12

        // Top 3 Telemetry Summary Cards (Stitch System Monitor style)
        RowLayout {
            Layout.fillWidth: true
            height: 82
            spacing: 12

            Repeater {
                model: [
                    { label: "MEMORY", val: typeof aboutBridge !== "undefined" ? aboutBridge.memInfo : "unknown", col: theme.primary },
                    { label: "UPTIME", val: typeof aboutBridge !== "undefined" ? aboutBridge.uptimeInfo : "0s", col: theme.secondary },
                    { label: "AUDIO", val: typeof aboutBridge !== "undefined" ? aboutBridge.audioInfo : "PipeWire", col: theme.textOnSurface }
                ]

                delegate: Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 16
                    color: theme.glassCard
                    border.width: 1
                    border.color: theme.outlineVariant

                    Column {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 4
                        Text {
                            text: modelData.label
                            color: theme.textOnSurfaceVariant
                            font.family: theme.fontBody
                            font.pixelSize: 10
                            font.bold: true
                        }
                        Text {
                            width: parent.width
                            text: modelData.val
                            color: modelData.col
                            font.family: theme.fontDisplay
                            font.pixelSize: 13
                            font.bold: true
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }

        // Grouped Details List
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 20
            color: theme.glassCard
            border.width: 1
            border.color: theme.outlineVariant

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 8

                Repeater {
                    model: [
                        { k: "Operating System", v: typeof aboutBridge !== "undefined" ? aboutBridge.osInfo : "MyOS 0.1.0" },
                        { k: "Kernel", v: typeof aboutBridge !== "undefined" ? aboutBridge.kernelInfo : "6.8" },
                        { k: "Display / Compositor", v: typeof aboutBridge !== "undefined" ? aboutBridge.graphicsInfo : "Wayland" },
                        { k: "Network", v: typeof aboutBridge !== "undefined" ? aboutBridge.networkInfo : "none" }
                    ]

                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 46
                        radius: 12
                        color: theme.glassSurfaceLow
                        border.width: 1
                        border.color: theme.outlineVariant

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14

                            Text {
                                Layout.preferredWidth: 165
                                text: modelData.k
                                color: theme.primary
                                font.family: theme.fontBody
                                font.pixelSize: 12
                                font.bold: true
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.v
                                color: theme.textOnSurface
                                font.family: theme.fontMono
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }
    }
}
