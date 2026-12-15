import QtQuick

// Canonical MyOS Stitch Design System tokens (Windows 7 Aero + Material You Dark).
QtObject {
    readonly property string fontDisplay: "Space Grotesk"
    readonly property string fontBody: "Geist"
    readonly property string fontMono: "Geist Mono"
    readonly property string fontIcon: "Material Symbols Outlined"

    // Brand & Semantic Accents
    readonly property color auroraCyan: "#36BEAC"
    readonly property color auroraSky: "#4692EF"
    readonly property color primary: "#A6C8FF"
    readonly property color textOnPrimary: "#00315F"
    readonly property color primaryContainer: "#1B75D0"
    readonly property color textOnPrimaryContainer: "#FDFBFF"
    readonly property color secondary: "#59DBC7"
    readonly property color textOnSecondary: "#003731"
    readonly property color secondaryContainer: "#00A694"
    readonly property color tertiary: "#FFB786"
    readonly property color tertiaryContainer: "#B75B00"
    readonly property color error: "#FFB4AB"
    readonly property color errorContainer: "#93000A"
    readonly property color success: "#59DBC7"

    // Surface Hierarchy
    readonly property color background: "#101319"
    readonly property color surfaceLowest: "#0B0E14"
    readonly property color surfaceLow: "#181C21"
    readonly property color surfaceContainer: "#1D2026"
    readonly property color surfaceHigh: "#272A30"
    readonly property color surfaceHighest: "#32353B"
    readonly property color textOnSurface: "#E0E2EA"
    readonly property color textOnSurfaceVariant: "#C1C6D4"
    readonly property color outlineVariant: "#414752"

    // Glass Overlays & Specular Borders
    readonly property color glassSurface: "#D91D2026"
    readonly property color glassSurfaceStrong: "#EB1D2026"
    readonly property color glassSurfaceLow: "#BF181C21"
    readonly property color glassCard: "#B8272A30"
    readonly property color glassRim: "#99414752"
    readonly property color specularHighlight: "#38FFFFFF"
}
