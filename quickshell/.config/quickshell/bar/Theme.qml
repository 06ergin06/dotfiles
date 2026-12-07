pragma Singleton
import QtQuick

QtObject {
    // Arkaplan katmanları (monokrom / Nothing esintili)
    readonly property color background:    "#000000"
    readonly property color surface:       "#121212"
    readonly property color surfaceVariant: "#1F1F1F"

    // Ön plan (metin)
    readonly property color fg:            "#EDEDED"
    readonly property color fgMuted:       "#8A8A8A"

    // Vurgu (beyaz; vurgu üzerindeki metin siyah)
    readonly property color accent:        "#F2F2F2"
    readonly property color accentFg:      "#000000"

    // Durum renkleri (renk yerine parlaklık ile ayrışır)
    readonly property color error:         "#FFFFFF"
    readonly property color warning:       "#B0B0B0"

    // Kenarlıklar
    readonly property color border:        "#2A2A2A"
    readonly property color borderAccent:  "#3A3A3A"

    // Simge fontu
    readonly property string iconFont:     "MesloLGS Nerd Font"

    // Bar boyutları
    readonly property int barHeight:       36
    readonly property int barRadius:       12
    readonly property int barPaddingH:     10
    readonly property int barPaddingV:     4
    readonly property int itemSpacing:     10

    // Pill / Tray ögeleri
    readonly property int pillRadius:      14
    readonly property int pillPaddingH:    8
    readonly property int pillPaddingV:    4
    readonly property int pillMinHeight:   24
}
