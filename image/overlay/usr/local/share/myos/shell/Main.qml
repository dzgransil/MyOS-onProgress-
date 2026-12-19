import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    width: 1280
    height: 800
    visible: true
    color: theme.surfaceLowest

    Theme { id: theme }

    property bool launcherOpen: false
    property bool nightLightOn: false
    property string searchQuery: ""

    readonly property string osLabel: typeof shellBridge !== "undefined" ? shellBridge.osName : "MyOS 0.1.0"
    readonly property string kernelLabel: typeof shellBridge !== "undefined" ? shellBridge.kernelVersion : "6.8.0"
    readonly property string userLabel: typeof shellBridge !== "undefined" ? shellBridge.userHost : "ubuntu@myos"
    readonly property string backendLabel: typeof shellBridge !== "undefined" ? shellBridge.backendSummary : "Wayland"
    readonly property string netLabel: typeof shellBridge !== "undefined" ? shellBridge.netSummary : "online"
    readonly property string audioLabel: typeof shellBridge !== "undefined" ? shellBridge.audioSummary : "PipeWire"
    readonly property string memUsedLabel: typeof shellBridge !== "undefined" ? shellBridge.memUsed : "256 MiB"
    readonly property string memTotalLabel: typeof shellBridge !== "undefined" ? shellBridge.memTotal : "of 2048 MiB"
    readonly property string loadLabel: typeof shellBridge !== "undefined" ? shellBridge.loadAvg : "0.12"
    readonly property string uptimeLabel: typeof shellBridge !== "undefined" ? shellBridge.uptimeText : "1m"

    function toggleLauncher() {
        launcherOpen = !launcherOpen
        if (!launcherOpen) {
            searchQuery = ""
        }
        if (typeof shellBridge !== "undefined") {
            shellBridge.notifyLauncher(launcherOpen)
        }
    }

    function launchAndClose(appId) {
        launcherOpen = false
        searchQuery = ""
        if (typeof shellBridge !== "undefined") {
            shellBridge.notifyLauncher(false)
            shellBridge.launchApp(appId)
        }
    }

    // Full-bleed Aero Aurora Canvas Gradient
    gradient: Gradient {
        GradientStop { position: 0.0; color: "#0B0E14" }
        GradientStop { position: 0.45; color: "#101E33" }
        GradientStop { position: 1.0; color: "#0D1A26" }
    }

    // Atmospheric Sapphire & Aurora Glow Orbs
    Rectangle {
        width: parent.width * 0.62
        height: width
        radius: width / 2
        x: -width * 0.15
        y: -height * 0.2
        color: "#281B75D0"
    }
    Rectangle {
        width: parent.width * 0.52
        height: width
        radius: width / 2
        x: parent.width * 0.55
        y: parent.height * 0.18
        color: "#2236BEAC"
    }

    // Optional subtle Night Light warm filter
    Rectangle {
        anchors.fill: parent
        visible: root.nightLightOn
        color: "#18DB7623"
    }

    // Clicking desktop closes open launcher
    MouseArea {
        anchors.fill: parent
        onClicked: {
            if (root.launcherOpen) {
                root.launcherOpen = false
                root.searchQuery = ""
                if (typeof shellBridge !== "undefined") {
                    shellBridge.notifyLauncher(false)
                }
            }
        }
    }

    // Top Floating OS Status Bar Pill
    Rectangle {
        id: topBar
        anchors.top: parent.top
        anchors.topMargin: 16
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 32
        anchors.rightMargin: 32
        height: 44
        radius: 22
        color: theme.glassSurface
        border.width: 1
        border.color: theme.glassRim

        // Top specular rim
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: 18
            anchors.rightMargin: 18
            height: 1
            color: theme.specularHighlight
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: 10

            Rectangle {
                width: 26
                height: 26
                radius: 13
                color: theme.primaryContainer
                Text {
                    anchors.centerIn: parent
                    text: "deployed_code"
                    color: theme.textOnPrimaryContainer
                    font.family: theme.fontIcon
                    font.pixelSize: 16
                }
            }

            Text {
                text: "MyOS"
                color: theme.textOnSurface
                font.family: theme.fontDisplay
                font.pixelSize: 14
                font.bold: true
            }

            Rectangle {
                height: 24
                width: wsTxt.implicitWidth + 18
                radius: 12
                color: theme.surfaceHigh
                border.width: 1
                border.color: theme.outlineVariant
                Text {
                    id: wsTxt
                    anchors.centerIn: parent
                    text: "Workspace 1  \u2022  Wayland"
                    color: theme.secondary
                    font.family: theme.fontMono
                    font.pixelSize: 11
                }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                height: 26
                width: netPillRow.implicitWidth + 18
                radius: 13
                color: theme.surfaceHigh
                border.width: 1
                border.color: theme.outlineVariant
                Row {
                    id: netPillRow
                    anchors.centerIn: parent
                    spacing: 6
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "wifi"
                        color: root.netLabel === "offline" ? theme.tertiary : theme.secondary
                        font.family: theme.fontIcon
                        font.pixelSize: 15
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.netLabel
                        color: theme.textOnSurface
                        font.family: theme.fontBody
                        font.pixelSize: 12
                    }
                }
            }

            Rectangle {
                height: 26
                width: audRow.implicitWidth + 18
                radius: 13
                color: theme.surfaceHigh
                border.width: 1
                border.color: theme.outlineVariant
                Row {
                    id: audRow
                    anchors.centerIn: parent
                    spacing: 5
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "volume_up"
                        color: theme.primary
                        font.family: theme.fontIcon
                        font.pixelSize: 15
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.audioLabel
                        color: theme.primary
                        font.family: theme.fontBody
                        font.pixelSize: 12
                    }
                }
            }

            Text {
                id: clockText
                text: Qt.formatTime(new Date(), "HH:mm")
                color: theme.textOnSurface
                font.family: theme.fontMono
                font.pixelSize: 13
                font.bold: true
            }
        }
    }

    readonly property bool isLiveSession: shellBridge ? shellBridge.liveSession : true

    // Center Workspace: Hero Identity + Right Telemetry/Quick Settings (Stitch Bento Cards)
    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: topBar.bottom
        anchors.bottom: dockBar.top
        anchors.leftMargin: 32
        anchors.rightMargin: 32
        anchors.topMargin: 24
        anchors.bottomMargin: 24
        spacing: 24

        // Left Hero Column (Welcome Card when launcher is closed)
        Item {
            Layout.fillWidth: true
            Layout.minimumWidth: 460
            Layout.fillHeight: true

            Rectangle {
                visible: !root.launcherOpen
                width: Math.min(parent.width - 16, 460)
                height: root.isLiveSession ? 216 : 172
                radius: 28
                anchors.centerIn: parent
                color: theme.glassSurface
                border.width: 1
                border.color: theme.glassRim

                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    anchors.margins: 1; height: 48; radius: 27
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#28FFFFFF" }
                        GradientStop { position: 1.0; color: "#00FFFFFF" }
                    }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 8

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.osLabel
                        color: theme.textOnSurface
                        font.family: theme.fontDisplay
                        font.pixelSize: 28
                        font.bold: true
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.backendLabel + "  \u2022  Aero Glass + Material You"
                        color: theme.primary
                        font.family: theme.fontBody
                        font.pixelSize: 13
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "Kernel " + root.kernelLabel + "  \u2022  org.myos.System1"
                        color: theme.secondary
                        font.family: theme.fontMono
                        font.pixelSize: 12
                    }
                    Rectangle {
                        visible: root.isLiveSession
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 6
                        Layout.preferredWidth: 176
                        Layout.preferredHeight: 36
                        width: 176
                        height: 36
                        radius: 18
                        color: installHeroArea.containsMouse ? "#C3DAFF" : theme.primary

                        Row {
                            anchors.centerIn: parent
                            spacing: 7
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "download"
                                color: theme.textOnPrimary
                                font.family: theme.fontIcon
                                font.pixelSize: 18
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Install MyOS"
                                color: theme.textOnPrimary
                                font.family: theme.fontDisplay
                                font.pixelSize: 13
                                font.bold: true
                            }
                        }
                        MouseArea {
                            id: installHeroArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.launchApp("myos-install")
                        }
                    }
                }
            }
        }

        // Right Column: Quick Settings & Live Linux Telemetry Cards
        ColumnLayout {
            Layout.preferredWidth: 460
            Layout.minimumWidth: 420
            Layout.maximumWidth: 480
            Layout.alignment: Qt.AlignVCenter
            spacing: 16

            // Quick Settings Card
            Rectangle {
                Layout.fillWidth: true
                height: 214
                radius: 28
                color: theme.glassSurface
                border.width: 1
                border.color: theme.glassRim

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Quick settings"
                            color: theme.textOnSurface
                            font.family: theme.fontDisplay
                            font.pixelSize: 16
                            font.bold: true
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: root.kernelLabel
                            color: theme.secondary
                            font.family: theme.fontMono
                            font.pixelSize: 11
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        columns: 2
                        columnSpacing: 10
                        rowSpacing: 10

                        Repeater {
                            model: [
                                { icon: "wifi", title: "Network", sub: root.netLabel, active: root.netLabel !== "offline", action: "cc" },
                                { icon: "volume_up", title: "Audio", sub: root.audioLabel, active: root.audioLabel !== "Standby", action: "none" },
                                { icon: "blur_on", title: "Aero Glass", sub: "Enabled", active: true, action: "none" },
                                { icon: "nightlight", title: "Night Light", sub: root.nightLightOn ? "Warm" : "Off", active: root.nightLightOn, action: "night" }
                            ]

                            delegate: Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 22
                                color: modelData.active ? theme.primary : theme.surfaceHigh
                                border.width: 1
                                border.color: modelData.active ? theme.primary : theme.outlineVariant

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 14
                                    spacing: 10
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.icon
                                        color: modelData.active ? theme.textOnPrimary : theme.primary
                                        font.family: theme.fontIcon
                                        font.pixelSize: 20
                                    }
                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 1
                                        Text {
                                            text: modelData.title
                                            color: modelData.active ? theme.textOnPrimary : theme.textOnSurface
                                            font.family: theme.fontBody
                                            font.pixelSize: 12
                                            font.bold: true
                                        }
                                        Text {
                                            text: modelData.sub
                                            color: modelData.active ? theme.textOnPrimary : theme.textOnSurfaceVariant
                                            font.family: theme.fontBody
                                            font.pixelSize: 11
                                            opacity: 0.85
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        if (modelData.action === "night") root.nightLightOn = !root.nightLightOn
                                        else if (modelData.action === "cc") root.launchAndClose("myos-control-center")
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // System Telemetry Card
            Rectangle {
                Layout.fillWidth: true
                height: 158
                radius: 28
                color: theme.glassSurface
                border.width: 1
                border.color: theme.glassRim

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "System telemetry"
                            color: theme.textOnSurface
                            font.family: theme.fontDisplay
                            font.pixelSize: 16
                            font.bold: true
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: root.osLabel
                            color: theme.secondary
                            font.family: theme.fontMono
                            font.pixelSize: 11
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 10

                        Repeater {
                            model: [
                                { k: "LOAD", v: root.loadLabel, s: "1m avg", col: theme.primary },
                                { k: "RAM", v: root.memUsedLabel, s: root.memTotalLabel, col: theme.secondary },
                                { k: "UPTIME", v: root.uptimeLabel, s: "Wayland", col: theme.textOnSurface }
                            ]

                            delegate: Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 16
                                color: theme.glassCard
                                border.width: 1
                                border.color: theme.outlineVariant

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 3
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: modelData.k
                                        color: theme.textOnSurfaceVariant
                                        font.family: theme.fontBody
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: modelData.v
                                        color: modelData.col
                                        font.family: theme.fontDisplay
                                        font.pixelSize: 17
                                        font.bold: true
                                    }
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: modelData.s
                                        color: theme.textOnSurfaceVariant
                                        font.family: theme.fontMono
                                        font.pixelSize: 10
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Stitch Start Launcher Drawer (x=32..692, y=H-528..H-88)
    Rectangle {
        id: launcherPopup
        visible: root.launcherOpen
        x: 32
        anchors.bottom: dockBar.top
        anchors.bottomMargin: 16
        width: 660
        height: 440
        radius: 28
        color: theme.glassSurfaceStrong
        border.width: 1
        border.color: theme.glassRim

        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        // Specular top highlight
        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
            anchors.leftMargin: 24; anchors.rightMargin: 24; height: 1
            color: theme.specularHighlight
        }

        // Search Bar & User Badge
        RowLayout {
            x: 24
            y: 24
            width: parent.width - 48
            height: 40
            spacing: 12

            Rectangle {
                Layout.fillWidth: true
                height: 40
                radius: 20
                color: theme.surfaceLowest
                border.width: 1
                border.color: searchField.activeFocus ? theme.primary : theme.outlineVariant

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: "search"
                    color: searchField.activeFocus ? theme.primary : theme.textOnSurfaceVariant
                    font.family: theme.fontIcon
                    font.pixelSize: 18
                }

                TextInput {
                    id: searchField
                    anchors.fill: parent
                    anchors.leftMargin: 40
                    anchors.rightMargin: 18
                    verticalAlignment: TextInput.AlignVCenter
                    color: theme.textOnSurface
                    font.family: theme.fontBody
                    font.pixelSize: 13
                    onTextChanged: root.searchQuery = text.toLowerCase()

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        text: "Search apps, settings, or tools..."
                        color: theme.textOnSurfaceVariant
                        font.family: theme.fontBody
                        font.pixelSize: 13
                        visible: !searchField.text
                    }
                }
            }

            Rectangle {
                height: 40
                width: userRow.implicitWidth + 24
                radius: 20
                color: theme.surfaceHigh
                border.width: 1
                border.color: theme.outlineVariant

                Row {
                    id: userRow
                    anchors.centerIn: parent
                    spacing: 8
                    Rectangle {
                        width: 24; height: 24; radius: 12
                        anchors.verticalCenter: parent.verticalCenter
                        color: theme.primaryContainer
                        Text {
                            anchors.centerIn: parent
                            text: "U"
                            color: theme.textOnPrimaryContainer
                            font.family: theme.fontDisplay
                            font.pixelSize: 11
                            font.bold: true
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.userLabel
                        color: theme.textOnSurface
                        font.family: theme.fontMono
                        font.pixelSize: 12
                    }
                }
            }
        }

        Text {
            x: 24
            y: 84
            text: "Pinned apps"
            color: theme.textOnSurface
            font.family: theme.fontDisplay
            font.pixelSize: 14
            font.bold: true
        }

        // Pinned App Grid: tiles (190x96) at x=24, y=114 ->
        // System Info=(151,H-366), Terminal=(353,H-366), Control Center=(151,H-258)
        Grid {
            x: 24
            y: 114
            width: 392
            columns: 2
            columnSpacing: 12
            rowSpacing: 12

            Repeater {
                model: [
                    { appId: "myos-about", title: "System Info", sub: "Hardware & DRM", badge: "monitoring", bg: "#1B75D0", fg: "#FDFBFF" },
                    { appId: "foot", title: "Terminal", sub: "Wayland shell", badge: "terminal", bg: "#0B0E14", fg: "#59DBC7" },
                    { appId: "myos-control-center", title: "Control Center", sub: "Polkit & Settings", badge: "tune", bg: "#00A694", fg: "#00332C" },
                    { appId: "myos-about", title: "Diagnostics", sub: "Kernel & Audio", badge: "memory", bg: "#414752", fg: "#E0E2EA" }
                ]

                delegate: Rectangle {
                    width: 190
                    height: 96
                    radius: 20
                    visible: !root.searchQuery || modelData.title.toLowerCase().indexOf(root.searchQuery) !== -1 || modelData.sub.toLowerCase().indexOf(root.searchQuery) !== -1
                    color: tileArea.containsMouse ? theme.surfaceHighest : theme.glassCard
                    border.width: 1
                    border.color: tileArea.containsMouse ? theme.primary : theme.outlineVariant

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 16
                        spacing: 12

                        Rectangle {
                            width: 44
                            height: 44
                            radius: 14
                            anchors.verticalCenter: parent.verticalCenter
                            color: modelData.bg
                            Text {
                                anchors.centerIn: parent
                                text: modelData.badge
                                color: modelData.fg
                                font.family: theme.fontIcon
                                font.pixelSize: 22
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            Text {
                                text: modelData.title
                                color: theme.textOnSurface
                                font.family: theme.fontBody
                                font.pixelSize: 13
                                font.bold: true
                            }
                            Text {
                                text: modelData.sub
                                color: theme.textOnSurfaceVariant
                                font.family: theme.fontBody
                                font.pixelSize: 11
                            }
                        }
                    }

                    MouseArea {
                        id: tileArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: root.launchAndClose(modelData.appId)
                    }
                }
            }
        }

        // Right Places & Session Rail (Windows 7 Places meets Material You)
        Rectangle {
            x: 432
            y: 84
            width: 204
            height: 332
            radius: 24
            color: theme.glassSurfaceLow
            border.width: 1
            border.color: theme.outlineVariant

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 8

                Text {
                    text: "Places & Actions"
                    color: theme.textOnSurfaceVariant
                    font.family: theme.fontBody
                    font.pixelSize: 11
                    font.bold: true
                }

                Repeater {
                    model: [
                        { label: "Control Center", icon: "settings", appId: "myos-control-center", liveOnly: false },
                        { label: "System Monitor", icon: "monitoring", appId: "myos-about", liveOnly: false },
                        { label: "Open Terminal", icon: "terminal", appId: "foot", liveOnly: false },
                        { label: "Install MyOS", icon: "download", appId: "myos-install", liveOnly: true },
                        { label: "Software Center", icon: "shopping_bag", appId: "myos-software", liveOnly: false }
                    ]

                    delegate: Rectangle {
                        visible: !modelData.liveOnly || root.isLiveSession
                        Layout.fillWidth: true
                        Layout.preferredHeight: visible ? 34 : 0
                        implicitHeight: 34
                        height: visible ? 34 : 0
                        radius: 10
                        color: placeArea.containsMouse ? theme.surfaceHigh : "transparent"

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            spacing: 8
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.icon
                                color: modelData.liveOnly ? theme.primary : theme.textOnSurfaceVariant
                                font.family: theme.fontIcon
                                font.pixelSize: 16
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.label
                                color: modelData.liveOnly ? theme.primary : theme.textOnSurface
                                font.family: theme.fontBody
                                font.pixelSize: 12
                                font.bold: modelData.liveOnly
                            }
                        }
                        MouseArea {
                            id: placeArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.launchAndClose(modelData.appId)
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    height: 1
                    color: theme.outlineVariant
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Rectangle {
                        Layout.fillWidth: true
                        height: 32
                        radius: 16
                        color: theme.surfaceHigh
                        border.width: 1
                        border.color: theme.outlineVariant
                        Text {
                            anchors.centerIn: parent
                            text: "Refresh"
                            color: theme.textOnSurface
                            font.family: theme.fontBody
                            font.pixelSize: 11
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: if (typeof shellBridge !== "undefined") shellBridge.refreshStatus()
                        }
                    }
                    Rectangle {
                        width: 68
                        height: 32
                        radius: 16
                        color: theme.errorContainer
                        Text {
                            anchors.centerIn: parent
                            text: "Close"
                            color: theme.error
                            font.family: theme.fontBody
                            font.pixelSize: 11
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.toggleLauncher()
                        }
                    }
                }
            }
        }
    }

    // Bottom Floating Aero-Glass Pill Dock (width=520, height=56, bottomMargin=16)
    Rectangle {
        id: dockBar
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        anchors.horizontalCenter: parent.horizontalCenter
        width: 520
        height: 56
        radius: 28
        color: theme.glassSurface
        border.width: 1
        border.color: theme.glassRim

        // Top specular rim highlight
        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
            anchors.leftMargin: 22; anchors.rightMargin: 22; height: 1
            color: theme.specularHighlight
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 10

            // Start Pill Button (center at x=(W-520)/2 + 60 = 440, y=H-44 = 756)
            Rectangle {
                id: startPill
                width: 96
                height: 40
                radius: 20
                color: (root.launcherOpen || startMouse.containsMouse) ? theme.primaryContainer : theme.primary
                border.width: 1
                border.color: root.launcherOpen ? theme.textOnPrimaryContainer : theme.primary

                Row {
                    anchors.centerIn: parent
                    spacing: 6
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "deployed_code"
                        color: (root.launcherOpen || startMouse.containsMouse) ? theme.textOnPrimaryContainer : theme.textOnPrimary
                        font.family: theme.fontIcon
                        font.pixelSize: 17
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Start"
                        color: (root.launcherOpen || startMouse.containsMouse) ? theme.textOnPrimaryContainer : theme.textOnPrimary
                        font.family: theme.fontDisplay
                        font.pixelSize: 14
                        font.bold: true
                    }
                }

                MouseArea {
                    id: startMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: root.toggleLauncher()
                }
            }

            // Dock App Pills
            Repeater {
                model: [
                    { appId: "myos-about", label: "System Info", w: 104 },
                    { appId: "foot", label: "Terminal", w: 92 },
                    { appId: "myos-control-center", label: "Settings", w: 92 }
                ]

                delegate: Rectangle {
                    width: modelData.w
                    height: 40
                    radius: 20
                    color: dockArea.containsMouse ? theme.surfaceHighest : theme.surfaceHigh
                    border.width: 1
                    border.color: theme.outlineVariant

                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        color: theme.textOnSurface
                        font.family: theme.fontBody
                        font.pixelSize: 12
                        font.bold: true
                    }

                    MouseArea {
                        id: dockArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: root.launchAndClose(modelData.appId)
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                width: 40
                height: 40
                radius: 20
                color: theme.surfaceHigh
                border.width: 1
                border.color: theme.outlineVariant
                Text {
                    anchors.centerIn: parent
                    text: "desktop_windows"
                    color: theme.secondary
                    font.family: theme.fontIcon
                    font.pixelSize: 18
                }
            }
        }
    }

    Timer {
        interval: 10000
        running: true
        repeat: true
        onTriggered: {
            clockText.text = Qt.formatTime(new Date(), "HH:mm")
            if (typeof shellBridge !== "undefined") {
                shellBridge.refreshStatus()
            }
        }
    }
}
