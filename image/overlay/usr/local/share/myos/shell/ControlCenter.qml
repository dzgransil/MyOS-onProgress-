import QtQuick
import QtQuick.Layouts

Rectangle {
    id: ccRoot
    width: 760
    height: 560
    color: "#0e2238"
    border.width: 1
    border.color: "#80bae6fd"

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

    Rectangle {
        id: headerBar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 68
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#1d5b8c" }
            GradientStop { position: 1.0; color: "#113252" }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: 22
            spacing: 2

            Text {
                text: "MyOS Control Center"
                color: "#f0f9ff"
                font.family: "DejaVu Sans"
                font.pixelSize: 19
                font.bold: true
            }
            Text {
                text: "Privileged settings over org.myos.System1 (Polkit + JSON Schema + Audit)"
                color: "#bae6fd"
                font.family: "DejaVu Sans"
                font.pixelSize: 11
            }
        }

        Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            width: 84
            height: 30
            radius: 7
            color: closeArea.containsMouse ? "#38bdf8" : "#28ffffff"
            border.width: 1
            border.color: "#66ffffff"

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
                onClicked: if (typeof ccBridge !== "undefined") ccBridge.closeWindow()
            }
        }
    }

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: headerBar.bottom
        anchors.bottom: footerBar.top
        anchors.margins: 20
        spacing: 12

        // Hostname Card
        Rectangle {
            Layout.fillWidth: true
            height: 54
            radius: 8
            color: "#1affffff"
            border.width: 1
            border.color: "#28ffffff"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                spacing: 12

                Text {
                    Layout.preferredWidth: 130
                    text: "Hostname"
                    color: "#7dd3fc"
                    font.family: "DejaVu Sans"
                    font.pixelSize: 13
                    font.bold: true
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 32
                    radius: 6
                    color: "#112233"
                    border.width: 1
                    border.color: hostnameInput.activeFocus ? "#38bdf8" : "#44ffffff"

                    TextInput {
                        id: hostnameInput
                        anchors.fill: parent
                        anchors.margins: 8
                        verticalAlignment: TextInput.AlignVCenter
                        text: typeof ccBridge !== "undefined" ? ccBridge.hostname : "myos"
                        color: "#f8fafc"
                        font.family: "DejaVu Sans"
                        font.pixelSize: 13
                        maximumLength: 63
                    }
                }
            }
        }

        // Timezone Card
        Rectangle {
            Layout.fillWidth: true
            height: 56
            radius: 8
            color: "#1affffff"
            border.width: 1
            border.color: "#28ffffff"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                spacing: 8

                Text {
                    Layout.preferredWidth: 130
                    text: "Timezone"
                    color: "#7dd3fc"
                    font.family: "DejaVu Sans"
                    font.pixelSize: 13
                    font.bold: true
                }

                Repeater {
                    model: ["UTC", "America/New_York", "Europe/London", "Asia/Kolkata"]
                    delegate: Rectangle {
                        height: 30
                        width: tzTxt.implicitWidth + 18
                        radius: 6
                        color: ccRoot.selectedTz === modelData ? "#0284c7" : "#22ffffff"
                        border.width: 1
                        border.color: ccRoot.selectedTz === modelData ? "#7dd3fc" : "#33ffffff"

                        Text {
                            id: tzTxt
                            anchors.centerIn: parent
                            text: modelData
                            color: "#f8fafc"
                            font.family: "DejaVu Sans"
                            font.pixelSize: 11
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: ccRoot.selectedTz = modelData
                        }
                    }
                }
                Item { Layout.fillWidth: true }
            }
        }

        // Power Profile Card
        Rectangle {
            Layout.fillWidth: true
            height: 56
            radius: 8
            color: "#1affffff"
            border.width: 1
            border.color: "#28ffffff"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                spacing: 8

                Text {
                    Layout.preferredWidth: 130
                    text: "Power Profile"
                    color: "#7dd3fc"
                    font.family: "DejaVu Sans"
                    font.pixelSize: 13
                    font.bold: true
                }

                Repeater {
                    model: ["balanced", "performance", "power-saver"]
                    delegate: Rectangle {
                        height: 30
                        width: pwrTxt.implicitWidth + 22
                        radius: 6
                        color: ccRoot.selectedPower === modelData ? "#0284c7" : "#22ffffff"
                        border.width: 1
                        border.color: ccRoot.selectedPower === modelData ? "#7dd3fc" : "#33ffffff"

                        Text {
                            id: pwrTxt
                            anchors.centerIn: parent
                            text: modelData
                            color: "#f8fafc"
                            font.family: "DejaVu Sans"
                            font.pixelSize: 12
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

        // Network + Audit Log Card
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 8
            color: "#1affffff"
            border.width: 1
            border.color: "#28ffffff"

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 6

                Text {
                    text: "Network: " + (typeof ccBridge !== "undefined" ? ccBridge.netSummary : "none")
                    color: "#bae6fd"
                    font.family: "DejaVu Sans"
                    font.pixelSize: 12
                }

                Text {
                    text: "Recent Daemon Audit Log (/var/log/myos-sysd-audit.jsonl):"
                    color: "#7dd3fc"
                    font.family: "DejaVu Sans"
                    font.pixelSize: 12
                    font.bold: true
                }

                Text {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    text: typeof ccBridge !== "undefined" ? ccBridge.auditText : ""
                    color: "#e2e8f0"
                    font.family: "DejaVu Sans"
                    font.pixelSize: 11
                    wrapMode: Text.WrapAnywhere
                }
            }
        }
    }

    Rectangle {
        id: footerBar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 58
        color: "#0b1a2b"

        Text {
            anchors.left: parent.left
            anchors.leftMargin: 20
            anchors.right: refreshBtn.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: typeof ccBridge !== "undefined" ? ccBridge.statusMessage : ""
            color: (typeof ccBridge !== "undefined" && !ccBridge.statusOk) ? "#fca5a5" : "#86efac"
            font.family: "DejaVu Sans"
            font.pixelSize: 12
            elide: Text.ElideRight
        }

        Rectangle {
            id: refreshBtn
            anchors.right: applyBtn.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 88
            height: 34
            radius: 8
            color: refreshArea.containsMouse ? "#33ffffff" : "#22ffffff"
            border.width: 1
            border.color: "#55ffffff"

            Text {
                anchors.centerIn: parent
                text: "Refresh"
                color: "#e0f2fe"
                font.family: "DejaVu Sans"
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
            width: 132
            height: 34
            radius: 8
            color: applyArea.containsMouse ? "#38bdf8" : "#0284c7"
            border.width: 1
            border.color: "#88ffffff"

            Text {
                anchors.centerIn: parent
                text: "Apply Settings"
                color: "#ffffff"
                font.family: "DejaVu Sans"
                font.pixelSize: 12
                font.bold: true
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
