import QtQuick
import QtQuick.Layouts

Rectangle {
    id: ccRoot
    width: 820
    height: 560
    radius: 16
    color: theme.glassSurfaceStrong
    border.width: 1
    border.color: theme.glassRim

    Theme { id: theme }

    property int activeTab: 0
    property string selectedTz: typeof ccBridge !== "undefined" ? ccBridge.timezone : "UTC"
    property string selectedPower: typeof ccBridge !== "undefined" ? ccBridge.powerProfile : "balanced"

    Connections {
        target: typeof ccBridge !== "undefined" ? ccBridge : null
        function onStateChanged() {
            hostnameInput.text = ccBridge.hostname
            ccRoot.selectedTz = ccBridge.timezone
            ccRoot.selectedPower = ccBridge.powerProfile
        }
    }

    // Specular rim top highlight
    Rectangle {
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
        anchors.leftMargin: 16; anchors.rightMargin: 16; height: 1
        color: theme.specularHighlight
    }

    // Stitch Aero Window Titlebar
    Rectangle {
        id: titleBar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 60
        radius: 16
        color: theme.glassSurfaceLow

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 16
            color: theme.glassSurfaceLow
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: theme.outlineVariant
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 20
            anchors.rightMargin: 18
            spacing: 12

            Rectangle {
                width: 32
                height: 32
                radius: 10
                color: theme.primaryContainer
                Text {
                    anchors.centerIn: parent
                    text: "settings"
                    color: theme.textOnPrimaryContainer
                    font.family: theme.fontIcon
                    font.pixelSize: 18
                }
            }

            Column {
                spacing: 1
                Text {
                    text: "Settings"
                    color: theme.textOnSurface
                    font.family: theme.fontDisplay
                    font.pixelSize: 16
                    font.bold: true
                }
                Text {
                    text: "org.myos.System1  \u2022  Polkit + JSON Schema + Audit"
                    color: theme.secondary
                    font.family: theme.fontMono
                    font.pixelSize: 11
                }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                width: 82
                height: 32
                radius: 16
                color: closeArea.containsMouse ? theme.error : theme.errorContainer
                Row {
                    anchors.centerIn: parent
                    spacing: 4
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "close"
                        color: closeArea.containsMouse ? "#690005" : theme.error
                        font.family: theme.fontIcon
                        font.pixelSize: 15
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Close"
                        color: closeArea.containsMouse ? "#690005" : theme.error
                        font.family: theme.fontBody
                        font.pixelSize: 12
                        font.bold: true
                    }
                }
                MouseArea {
                    id: closeArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: if (typeof ccBridge !== "undefined") ccBridge.closeWindow()
                }
            }
        }
    }

    // Split Body: Left Pill Navigation Rail + Right Settings Content
    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: titleBar.bottom
        anchors.bottom: footerBar.top
        spacing: 0

        // Left Navigation Rail
        Rectangle {
            Layout.preferredWidth: 215
            Layout.fillHeight: true
            color: theme.glassSurfaceLow

            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 1
                color: theme.outlineVariant
            }

            ColumnLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 16
                spacing: 6

                Repeater {
                    model: [
                        { idx: 0, icon: "tune", label: "System & Identity" },
                        { idx: 1, icon: "wifi", label: "Network & Audio" },
                        { idx: 2, icon: "security", label: "Security & Audit" },
                        { idx: 3, icon: "blur_on", label: "Appearance & Aero" }
                    ]

                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 38
                        radius: 19
                        color: ccRoot.activeTab === modelData.idx ? theme.primary : (navArea.containsMouse ? theme.surfaceHigh : "transparent")

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 14
                            spacing: 9
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.icon
                                color: ccRoot.activeTab === modelData.idx ? theme.textOnPrimary : theme.textOnSurfaceVariant
                                font.family: theme.fontIcon
                                font.pixelSize: 17
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.label
                                color: ccRoot.activeTab === modelData.idx ? theme.textOnPrimary : theme.textOnSurfaceVariant
                                font.family: theme.fontBody
                                font.pixelSize: 13
                                font.bold: ccRoot.activeTab === modelData.idx
                            }
                        }

                        MouseArea {
                            id: navArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: ccRoot.activeTab = modelData.idx
                        }
                    }
                }
            }
        }

        // Right Content Pane
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Tab 0: System & Identity (Default Active)
            ColumnLayout {
                visible: ccRoot.activeTab === 0
                anchors.fill: parent
                anchors.margins: 22
                spacing: 14

                Column {
                    spacing: 2
                    Text {
                        text: "System & Identity"
                        color: theme.textOnSurface
                        font.family: theme.fontDisplay
                        font.pixelSize: 20
                        font.bold: true
                    }
                    Text {
                        text: "Configure hostname, timezone, and power governor through the privileged Rust daemon."
                        color: theme.textOnSurfaceVariant
                        font.family: theme.fontBody
                        font.pixelSize: 12
                    }
                }

                // Grouped Setting Card
                Rectangle {
                    Layout.fillWidth: true
                    height: 196
                    radius: 20
                    color: theme.glassCard
                    border.width: 1
                    border.color: theme.outlineVariant

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 12

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12
                            Text {
                                Layout.preferredWidth: 115
                                text: "Hostname"
                                color: theme.textOnSurface
                                font.family: theme.fontBody
                                font.pixelSize: 13
                                font.bold: true
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                height: 36
                                radius: 12
                                color: theme.surfaceLowest
                                border.width: 1
                                border.color: hostnameInput.activeFocus ? theme.primary : theme.outlineVariant

                                TextInput {
                                    id: hostnameInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    verticalAlignment: TextInput.AlignVCenter
                                    text: typeof ccBridge !== "undefined" ? ccBridge.hostname : "myos"
                                    color: theme.textOnSurface
                                    font.family: theme.fontMono
                                    font.pixelSize: 13
                                    maximumLength: 63
                                }
                            }
                        }

                        Rectangle { Layout.fillWidth: true; height: 1; color: theme.outlineVariant }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Text {
                                Layout.preferredWidth: 115
                                text: "Timezone"
                                color: theme.textOnSurface
                                font.family: theme.fontBody
                                font.pixelSize: 13
                                font.bold: true
                            }
                            Repeater {
                                model: ["UTC", "America/New_York", "Europe/London", "Asia/Kolkata"]
                                delegate: Rectangle {
                                    height: 30
                                    width: tzTxt.implicitWidth + 18
                                    radius: 15
                                    color: ccRoot.selectedTz === modelData ? theme.primary : theme.surfaceHighest
                                    Text {
                                        id: tzTxt
                                        anchors.centerIn: parent
                                        text: modelData
                                        color: ccRoot.selectedTz === modelData ? theme.textOnPrimary : theme.textOnSurface
                                        font.family: theme.fontBody
                                        font.pixelSize: 11
                                        font.bold: ccRoot.selectedTz === modelData
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: ccRoot.selectedTz = modelData
                                    }
                                }
                            }
                            Item { Layout.fillWidth: true }
                        }

                        Rectangle { Layout.fillWidth: true; height: 1; color: theme.outlineVariant }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Text {
                                Layout.preferredWidth: 115
                                text: "Power profile"
                                color: theme.textOnSurface
                                font.family: theme.fontBody
                                font.pixelSize: 13
                                font.bold: true
                            }
                            Repeater {
                                model: ["balanced", "performance", "power-saver"]
                                delegate: Rectangle {
                                    height: 30
                                    width: pwrTxt.implicitWidth + 20
                                    radius: 15
                                    color: ccRoot.selectedPower === modelData ? theme.primary : theme.surfaceHighest
                                    Text {
                                        id: pwrTxt
                                        anchors.centerIn: parent
                                        text: modelData
                                        color: ccRoot.selectedPower === modelData ? theme.textOnPrimary : theme.textOnSurface
                                        font.family: theme.fontBody
                                        font.pixelSize: 12
                                        font.bold: ccRoot.selectedPower === modelData
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: ccRoot.selectedPower = modelData
                                    }
                                }
                            }
                            Item { Layout.fillWidth: true }
                        }
                    }
                }

                // Compact Live Audit Log Card
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 20
                    color: theme.glassSurfaceLow
                    border.width: 1
                    border.color: theme.outlineVariant

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 6
                        Text {
                            text: "Recent Audit Log (/var/log/myos-sysd-audit.jsonl)"
                            color: theme.secondary
                            font.family: theme.fontBody
                            font.pixelSize: 12
                            font.bold: true
                        }
                        Text {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            text: typeof ccBridge !== "undefined" ? ccBridge.auditText : ""
                            color: theme.textOnSurfaceVariant
                            font.family: theme.fontMono
                            font.pixelSize: 11
                            wrapMode: Text.WrapAnywhere
                        }
                    }
                }
            }

            // Tab 1: Network & Audio
            ColumnLayout {
                visible: ccRoot.activeTab === 1
                anchors.fill: parent
                anchors.margins: 22
                spacing: 14

                Text {
                    text: "Network & Audio"
                    color: theme.textOnSurface
                    font.family: theme.fontDisplay
                    font.pixelSize: 20
                    font.bold: true
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 150
                    radius: 20
                    color: theme.glassCard
                    border.width: 1
                    border.color: theme.outlineVariant
                    Column {
                        anchors.fill: parent; anchors.margins: 18; spacing: 10
                        Text { text: "Interfaces (systemd-networkd)"; color: theme.primary; font.family: theme.fontBody; font.pixelSize: 13; font.bold: true }
                        Text { text: typeof ccBridge !== "undefined" ? ccBridge.netSummary : "none"; color: theme.textOnSurface; font.family: theme.fontMono; font.pixelSize: 13 }
                        Text { text: "Audio Stack: PipeWire + WirePlumber user session"; color: theme.secondary; font.family: theme.fontBody; font.pixelSize: 12 }
                    }
                }
                Item { Layout.fillHeight: true }
            }

            // Tab 2: Security & Audit
            ColumnLayout {
                visible: ccRoot.activeTab === 2
                anchors.fill: parent
                anchors.margins: 22
                spacing: 14

                Text {
                    text: "Security & Audit"
                    color: theme.textOnSurface
                    font.family: theme.fontDisplay
                    font.pixelSize: 20
                    font.bold: true
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 20
                    color: theme.glassCard
                    border.width: 1
                    border.color: theme.outlineVariant
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 18; spacing: 8
                        Text { text: "Polkit Action: org.myos.System1.manage (allow_active=yes, allow_any=auth_admin)"; color: theme.primary; font.family: theme.fontMono; font.pixelSize: 11 }
                        Text { Layout.fillWidth: true; Layout.fillHeight: true; text: typeof ccBridge !== "undefined" ? ccBridge.auditText : ""; color: theme.textOnSurface; font.family: theme.fontMono; font.pixelSize: 11; wrapMode: Text.WrapAnywhere }
                    }
                }
            }

            // Tab 3: Appearance & Aero
            ColumnLayout {
                visible: ccRoot.activeTab === 3
                anchors.fill: parent
                anchors.margins: 22
                spacing: 14

                Text {
                    text: "Appearance & Aero Glass"
                    color: theme.textOnSurface
                    font.family: theme.fontDisplay
                    font.pixelSize: 20
                    font.bold: true
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 150
                    radius: 20
                    color: theme.glassCard
                    border.width: 1
                    border.color: theme.outlineVariant
                    Column {
                        anchors.fill: parent; anchors.margins: 18; spacing: 10
                        Text { text: "OS Build: " + (typeof ccBridge !== "undefined" ? ccBridge.osName : "MyOS"); color: theme.textOnSurface; font.family: theme.fontBody; font.pixelSize: 13; font.bold: true }
                        Text { text: "Theme: Stitch Aero Sapphire + Material You Dark"; color: theme.primary; font.family: theme.fontBody; font.pixelSize: 12 }
                        Text { text: "Compositor: KWin Wayland (XWayland + Gaussian Blur in /etc/xdg/kwinrc)"; color: theme.secondary; font.family: theme.fontMono; font.pixelSize: 11 }
                    }
                }
                Item { Layout.fillHeight: true }
            }
        }
    }

    // Bottom Action Footer (x_rel=730, y_rel=531 for Apply Settings pill)
    Rectangle {
        id: footerBar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 58
        radius: 16
        color: theme.surfaceLowest

        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
            height: 16; color: theme.surfaceLowest
        }
        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
            height: 1; color: theme.outlineVariant
        }

        Text {
            anchors.left: parent.left
            anchors.leftMargin: 20
            anchors.right: refreshBtn.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: typeof ccBridge !== "undefined" ? ccBridge.statusMessage : ""
            color: (typeof ccBridge !== "undefined" && !ccBridge.statusOk) ? theme.error : theme.secondary
            font.family: theme.fontBody
            font.pixelSize: 12
            elide: Text.ElideRight
        }

        Rectangle {
            id: refreshBtn
            anchors.right: applyBtn.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 92
            height: 36
            radius: 18
            color: refreshArea.containsMouse ? theme.surfaceHighest : theme.surfaceHigh
            border.width: 1
            border.color: theme.outlineVariant

            Text {
                anchors.centerIn: parent
                text: "Refresh"
                color: theme.textOnSurface
                font.family: theme.fontBody
                font.pixelSize: 12
            }
            MouseArea {
                id: refreshArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: if (typeof ccBridge !== "undefined") ccBridge.refreshState()
            }
        }

        Rectangle {
            id: applyBtn
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            width: 140
            height: 36
            radius: 18
            color: applyArea.containsMouse ? theme.primaryContainer : theme.primary

            Row {
                anchors.centerIn: parent
                spacing: 6
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "security"
                    color: applyArea.containsMouse ? theme.textOnPrimaryContainer : theme.textOnPrimary
                    font.family: theme.fontIcon
                    font.pixelSize: 15
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Apply Settings"
                    color: applyArea.containsMouse ? theme.textOnPrimaryContainer : theme.textOnPrimary
                    font.family: theme.fontBody
                    font.pixelSize: 12
                    font.bold: true
                }
            }
            MouseArea {
                id: applyArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    if (typeof ccBridge !== "undefined") {
                        ccBridge.applySettings(hostnameInput.text, ccRoot.selectedTz, ccRoot.selectedPower)
                    }
                }
            }
        }
    }
}
