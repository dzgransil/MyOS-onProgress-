import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    width: 1280
    height: 800
    visible: true

    property bool launcherOpen: false

    // Fallback defaults for standalone qml previews; live shell injects shellBridge.
    readonly property string osLabel: typeof shellBridge !== "undefined" ? shellBridge.osName : "MyOS 0.1.0"
    readonly property string backendLabel: typeof shellBridge !== "undefined" ? shellBridge.backendSummary : "KWin Wayland"
    readonly property string netLabel: typeof shellBridge !== "undefined" ? shellBridge.netSummary : "Net: ready"
    readonly property string audioLabel: typeof shellBridge !== "undefined" ? shellBridge.audioSummary : "Audio: PipeWire"

    function toggleLauncher() {
        launcherOpen = !launcherOpen
        if (typeof shellBridge !== "undefined") {
            shellBridge.notifyLauncher(launcherOpen)
        }
    }

    function launchAndClose(appId) {
        launcherOpen = false
        if (typeof shellBridge !== "undefined") {
            shellBridge.notifyLauncher(false)
            shellBridge.launchApp(appId)
        }
    }

    // Aero-inspired deep slate-blue backdrop gradient
    gradient: Gradient {
        GradientStop { position: 0.0; color: "#0b1d33" }
        GradientStop { position: 0.55; color: "#164870" }
        GradientStop { position: 1.0; color: "#0d2238" }
    }

    // Clicking desktop closes open launcher
    MouseArea {
        anchors.fill: parent
        onClicked: {
            if (root.launcherOpen) {
                root.launcherOpen = false
                if (typeof shellBridge !== "undefined") {
                    shellBridge.notifyLauncher(false)
                }
            }
        }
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
        width: 480
        height: 164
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
            height: 46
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
                text: root.osLabel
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
                text: root.backendLabel
                color: "#7dd3fc"
                font.family: "DejaVu Sans"
                font.pixelSize: 12
            }
        }
    }

    // Aero Glass Start Launcher Popup (x: 12..322, y: H-334..H-58)
    Rectangle {
        id: launcherPopup
        visible: root.launcherOpen
        x: 12
        anchors.bottom: aeroPanel.top
        anchors.bottomMargin: 10
        width: 310
        height: 276
        radius: 12
        color: "#eb0d233a"
        border.width: 1
        border.color: "#99bae6fd"

        // Eat clicks inside popup background so backdrop doesn't dismiss prematurely
        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        // Upper glass sheen
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 1
            height: 42
            radius: 11
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#30ffffff" }
                GradientStop { position: 1.0; color: "#00ffffff" }
            }
        }

        Text {
            x: 16
            y: 14
            text: "Applications"
            color: "#e0f2fe"
            font.family: "DejaVu Sans"
            font.pixelSize: 14
            font.bold: true
        }

        // Item centers: System Info=(167,H-257), Terminal=(167,H-191), Control Center=(167,H-125)
        Column {
            x: 12
            y: 48
            spacing: 8

            Repeater {
                model: [
                    { appId: "myos-about", title: "System Info", sub: "OS, kernel, memory, DRM & audio" },
                    { appId: "foot", title: "Terminal", sub: "Wayland terminal emulator (foot)" },
                    { appId: "myos-control-center", title: "Control Center", sub: "Hostname, timezone, power & audit" }
                ]

                delegate: Rectangle {
                    width: 286
                    height: 58
                    radius: 8
                    color: itemArea.containsMouse ? "#4538bdf8" : "#22ffffff"
                    border.width: 1
                    border.color: itemArea.containsMouse ? "#997dd3fc" : "#35ffffff"

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 14
                        spacing: 3

                        Text {
                            text: modelData.title
                            color: "#f8fafc"
                            font.family: "DejaVu Sans"
                            font.pixelSize: 13
                            font.bold: true
                        }
                        Text {
                            text: modelData.sub
                            color: "#bae6fd"
                            font.family: "DejaVu Sans"
                            font.pixelSize: 11
                        }
                    }

                    MouseArea {
                        id: itemArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: root.launchAndClose(modelData.appId)
                    }
                }
            }
        }

        Text {
            x: 16
            y: 250
            text: "Session: ubuntu  \u2022  KWin Wayland"
            color: "#7dd3fc"
            font.family: "DejaVu Sans"
            font.pixelSize: 11
        }
    }

    // Bottom Aero translucent taskbar panel
    Rectangle {
        id: aeroPanel
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 48
        color: "#d80c1f33"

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
            spacing: 10

            // Aero Start / Launcher pill (center at x=60, y=H-24)
            Rectangle {
                id: startPill
                width: 96
                height: 32
                radius: 16
                gradient: Gradient {
                    GradientStop { position: 0.0; color: (root.launcherOpen || startMouse.containsMouse) ? "#7dd3fc" : "#38bdf8" }
                    GradientStop { position: 1.0; color: (root.launcherOpen || startMouse.containsMouse) ? "#0ea5e9" : "#0284c7" }
                }
                border.width: 1
                border.color: root.launcherOpen ? "#ffffff" : "#b0ffffff"

                Text {
                    anchors.centerIn: parent
                    text: "MyOS"
                    color: "#ffffff"
                    font.family: "DejaVu Sans"
                    font.pixelSize: 13
                    font.bold: true
                }

                MouseArea {
                    id: startMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: root.toggleLauncher()
                }
            }

            // Quick-launch chips (System Info, Terminal, Control Center)
            Repeater {
                model: [
                    { appId: "myos-about", label: "System Info", w: 108 },
                    { appId: "foot", label: "Terminal", w: 88 },
                    { appId: "myos-control-center", label: "Control Center", w: 122 }
                ]

                delegate: Rectangle {
                    width: modelData.w
                    height: 30
                    radius: 6
                    color: quickArea.containsMouse ? "#44ffffff" : "#26ffffff"
                    border.width: 1
                    border.color: "#44ffffff"

                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        color: "#e0f2fe"
                        font.family: "DejaVu Sans"
                        font.pixelSize: 12
                    }

                    MouseArea {
                        id: quickArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: root.launchAndClose(modelData.appId)
                    }
                }
            }

            Item { Layout.fillWidth: true }

            // Live system tray & clock
            Text {
                text: root.netLabel + "  \u2022  " + root.audioLabel
                color: "#bae6fd"
                font.family: "DejaVu Sans"
                font.pixelSize: 12
            }

            Rectangle {
                width: 1
                height: 18
                color: "#44ffffff"
            }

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
            onTriggered: {
                clockText.text = Qt.formatTime(new Date(), "HH:mm") + "  |  Wayland"
                if (typeof shellBridge !== "undefined") {
                    shellBridge.refreshStatus()
                }
            }
        }
    }
}
