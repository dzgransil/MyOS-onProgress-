/* Stitch Aero Slideshow for MyOS Calamares Installer */
import QtQuick 2.0
import calamares.slideshow 1.0

Presentation {
    id: presentation

    Timer {
        id: advanceTimer
        interval: 4500
        running: presentation.activatedInCalamares
        repeat: true
        onTriggered: presentation.goToNextSlide()
    }

    Slide {
        Rectangle {
            anchors.fill: parent
            color: "#111318"

            Rectangle {
                width: 440
                height: 250
                radius: 24
                anchors.centerIn: parent
                color: "#1D2026"
                border.width: 1
                border.color: "#414752"

                Column {
                    anchors.centerIn: parent
                    width: parent.width - 56
                    spacing: 12

                    Image {
                        anchors.horizontalCenter: parent.horizontalCenter
                        source: "myos-logo.png"
                        width: 72
                        height: 72
                        fillMode: Image.PreserveAspectFit
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "MyOS 0.1.0 • Stitch Aero Desktop"
                        color: "#A6C8FF"
                        font.pixelSize: 18
                        font.bold: true
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                        text: "KWin Wayland compositor paired with crisp Qt6 Material You glass surfaces, dynamic app launching, and clean software/GPU rendering."
                        color: "#E0E2EA"
                        font.pixelSize: 13
                    }
                }
            }
        }
    }

    Slide {
        Rectangle {
            anchors.fill: parent
            color: "#111318"

            Rectangle {
                width: 440
                height: 220
                radius: 24
                anchors.centerIn: parent
                color: "#1D2026"
                border.width: 1
                border.color: "#414752"

                Column {
                    anchors.centerIn: parent
                    width: parent.width - 56
                    spacing: 12

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Privileged Security • myos-sysd"
                        color: "#59DBC7"
                        font.pixelSize: 18
                        font.bold: true
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                        text: "Zero-crates Rust system daemon over org.myos.System1 with Polkit authorization, JSON schema validation, and tamper-evident audit logging."
                        color: "#E0E2EA"
                        font.pixelSize: 13
                    }
                }
            }
        }
    }

    Slide {
        Rectangle {
            anchors.fill: parent
            color: "#111318"

            Rectangle {
                width: 440
                height: 220
                radius: 24
                anchors.centerIn: parent
                color: "#1D2026"
                border.width: 1
                border.color: "#414752"

                Column {
                    anchors.centerIn: parent
                    width: parent.width - 56
                    spacing: 12

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Verified Offline Installation"
                        color: "#A6C8FF"
                        font.pixelSize: 18
                        font.bold: true
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                        text: "Installing local rootfs image with GRUB2 UEFI Secure Boot shim support and automatic user session binding."
                        color: "#E0E2EA"
                        font.pixelSize: 13
                    }
                }
            }
        }
    }

    function onActivate() {
        presentation.currentSlide = 0;
    }

    function onLeave() {
    }
}
