import QtQuick
import QtQuick.Layouts

Rectangle {
    id: swRoot
    width: 860
    height: 580
    radius: 16
    color: theme.glassSurfaceStrong
    border.width: 1
    border.color: theme.glassRim

    Theme { id: theme }

    property string activeCategory: "All Runtimes"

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
        height: 62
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
                width: 34; height: 34; radius: 10
                color: theme.primaryContainer
                Text {
                    anchors.centerIn: parent
                    text: "shopping_bag"
                    color: theme.textOnPrimaryContainer
                    font.family: theme.fontIcon
                    font.pixelSize: 18
                }
            }

            Column {
                spacing: 1
                Text {
                    text: "Software Center"
                    color: theme.textOnSurface
                    font.family: theme.fontDisplay
                    font.pixelSize: 16
                    font.bold: true
                }
                Text {
                    text: "Flathub \u2022 AppImage \u2022 APT \u2022 XWayland"
                    color: theme.secondary
                    font.family: theme.fontMono
                    font.pixelSize: 11
                }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                width: 220; height: 34; radius: 17
                color: theme.surfaceLowest
                border.width: 1
                border.color: searchBox.activeFocus ? theme.primary : theme.outlineVariant

                Text {
                    anchors.left: parent.left; anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: "search"
                    color: searchBox.activeFocus ? theme.primary : theme.textOnSurfaceVariant
                    font.family: theme.fontIcon
                    font.pixelSize: 16
                }

                TextInput {
                    id: searchBox
                    anchors.fill: parent; anchors.leftMargin: 34; anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    color: theme.textOnSurface
                    font.family: theme.fontBody
                    font.pixelSize: 12
                    onTextChanged: if (typeof softwareBridge !== "undefined") softwareBridge.applyFilter(text, swRoot.activeCategory)

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        text: "Search packages & apps..."
                        color: theme.textOnSurfaceVariant
                        font.family: theme.fontBody
                        font.pixelSize: 12
                        visible: !searchBox.text
                    }
                }
            }

            Rectangle {
                width: 82; height: 34; radius: 17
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
                    onClicked: if (typeof softwareBridge !== "undefined") softwareBridge.closeWindow()
                }
            }
        }
    }

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: titleBar.bottom
        anchors.bottom: footerBar.top
        anchors.margins: 18
        spacing: 12

        // Category filter pills
        Row {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            Layout.maximumHeight: 30
            spacing: 8
            Repeater {
                model: ["All Runtimes", "APT Packages", "Flatpak", "AppImage", "XWayland"]
                delegate: Rectangle {
                    width: catTxt.implicitWidth + 24
                    height: 30
                    radius: 15
                    color: swRoot.activeCategory === modelData ? theme.primary : (catArea.containsMouse ? theme.surfaceHighest : theme.surfaceHigh)
                    border.width: 1
                    border.color: swRoot.activeCategory === modelData ? theme.primary : theme.outlineVariant

                    Text {
                        id: catTxt
                        anchors.centerIn: parent
                        text: modelData
                        color: swRoot.activeCategory === modelData ? theme.textOnPrimary : theme.textOnSurface
                        font.family: theme.fontBody
                        font.pixelSize: 12
                        font.bold: swRoot.activeCategory === modelData
                    }
                    MouseArea {
                        id: catArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            swRoot.activeCategory = modelData
                            if (typeof softwareBridge !== "undefined") {
                                softwareBridge.applyFilter(searchBox.text, modelData)
                            }
                        }
                    }
                }
            }
        }

        // Runtime Compatibility Strip (4 Stitch Bento Cards)
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 74
            Layout.minimumHeight: 74
            Layout.maximumHeight: 74
            spacing: 10

            Repeater {
                model: typeof softwareBridge !== "undefined" ? softwareBridge.compatLayers : []
                delegate: Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 74
                    Layout.maximumHeight: 74
                    radius: 16
                    color: theme.glassCard
                    border.width: 1
                    border.color: modelData.ready ? theme.secondary : theme.outlineVariant

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        spacing: 10

                        Rectangle {
                            width: 34; height: 34; radius: 10
                            anchors.verticalCenter: parent.verticalCenter
                            color: modelData.ready ? "#003731" : theme.surfaceHigh
                            Text {
                                anchors.centerIn: parent
                                text: modelData.icon
                                color: modelData.ready ? theme.secondary : theme.textOnSurfaceVariant
                                font.family: theme.fontIcon
                                font.pixelSize: 18
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 46
                            spacing: 2
                            Text {
                                width: parent.width
                                text: modelData.title
                                color: theme.textOnSurface
                                font.family: theme.fontDisplay
                                font.pixelSize: 12
                                font.bold: true
                                elide: Text.ElideRight
                            }
                            Text {
                                width: parent.width
                                text: modelData.detail
                                color: modelData.ready ? theme.secondary : theme.textOnSurfaceVariant
                                font.family: theme.fontMono
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }

        // Catalog & Installed Packages Grid / List
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 260
            radius: 18
            color: theme.glassSurfaceLow
            border.width: 1
            border.color: theme.outlineVariant
            clip: true

            ListView {
                id: catalogList
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8
                model: typeof softwareBridge !== "undefined" ? softwareBridge.catalogItems : []

                delegate: Rectangle {
                    width: catalogList.width
                    height: 62
                    radius: 14
                    color: rowArea.containsMouse ? theme.surfaceHighest : theme.glassCard
                    border.width: 1
                    border.color: theme.outlineVariant

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 12

                        Rectangle {
                            width: 36; height: 36; radius: 10
                            color: modelData.source === "Flatpak" ? theme.primaryContainer : (modelData.source === "XWayland" ? "#006B5F" : theme.surfaceHigh)
                            Text {
                                anchors.centerIn: parent
                                text: modelData.source === "Flatpak" ? "deployed_code" : (modelData.source === "XWayland" ? "desktop_windows" : (modelData.source === "AppImage" ? "archive" : "code"))
                                color: theme.textOnPrimaryContainer
                                font.family: theme.fontIcon
                                font.pixelSize: 18
                            }
                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                width: parent.width
                                text: modelData.name
                                color: theme.textOnSurface
                                font.family: theme.fontDisplay
                                font.pixelSize: 13
                                font.bold: true
                                elide: Text.ElideRight
                            }
                            Text {
                                width: parent.width
                                text: modelData.summary
                                color: theme.textOnSurfaceVariant
                                font.family: theme.fontBody
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                        }

                        Text {
                            text: modelData.meta
                            color: theme.secondary
                            font.family: theme.fontMono
                            font.pixelSize: 10
                        }

                        Rectangle {
                            width: 86; height: 28; radius: 14
                            color: modelData.actionId === "none" ? theme.surfaceLowest : theme.primary
                            border.width: 1
                            border.color: modelData.actionId === "none" ? theme.outlineVariant : theme.primary

                            Text {
                                anchors.centerIn: parent
                                text: modelData.status
                                color: modelData.actionId === "none" ? theme.secondary : theme.textOnPrimary
                                font.family: theme.fontBody
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }
                    }

                    MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: if (typeof softwareBridge !== "undefined") softwareBridge.triggerAction(modelData.actionId)
                    }
                }
            }
        }
    }

    // Bottom Status Footer
    Rectangle {
        id: footerBar
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        height: 50; radius: 16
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
            anchors.left: parent.left; anchors.leftMargin: 18
            anchors.right: refBtn.left; anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: typeof softwareBridge !== "undefined" ? softwareBridge.statusBanner : ""
            color: theme.secondary
            font.family: theme.fontMono
            font.pixelSize: 11
            elide: Text.ElideRight
        }

        Rectangle {
            id: refBtn
            anchors.right: parent.right; anchors.rightMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            width: 96; height: 32; radius: 16
            color: refArea.containsMouse ? theme.surfaceHighest : theme.surfaceHigh
            border.width: 1; border.color: theme.outlineVariant

            Text {
                anchors.centerIn: parent
                text: "Refresh"
                color: theme.textOnSurface
                font.family: theme.fontBody
                font.pixelSize: 12
            }
            MouseArea {
                id: refArea
                anchors.fill: parent; hoverEnabled: true
                onClicked: if (typeof softwareBridge !== "undefined") softwareBridge.refreshCatalog()
            }
        }
    }
}
