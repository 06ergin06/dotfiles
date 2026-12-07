pragma Singleton
import QtQuick

QtObject {
    // Glyph paleti: siyah zemin, gri katmanlar, kırık beyaz metin, tek kırmızı
    readonly property color background:     "#000000"
    readonly property color surface:        "#0E0E0E"
    readonly property color surfaceVariant: "#1A1A1A"
    readonly property color surfaceHigh:    "#2A2A2A"

    readonly property color fg:             "#F2F2F2"
    readonly property color fgMuted:        "#8C8C8C"
    readonly property color fgFaint:        "#4A4A4A"

    // Vurgu beyaz; kırmızı yalnızca canlı/kritik durumda
    readonly property color accent:         "#F2F2F2"
    readonly property color accentFg:       "#000000"
    readonly property color red:            "#D71921"

    readonly property color error:          red
    readonly property color warning:        "#8C8C8C"

    readonly property color border:         "#2A2A2A"
    readonly property color borderAccent:   "#4A4A4A"

    // Tipografi
    readonly property string dot:           "Doto"
    readonly property string ui:            "Space Grotesk"
    readonly property string mono:          "Space Mono"
    readonly property string iconFont:      "MesloLGS Nerd Font"

    // Hareket
    readonly property int motion:           300
    readonly property var glide:            [0.25, 1, 0.5, 1, 1, 1]

    // Bar ölçüleri (dış pencere = pill + kenar boşluğu)
    readonly property int barHeight:        46
    readonly property int pillHeight:       38
    readonly property int barRadius:        6
    readonly property int barMargin:        4
    readonly property int panelRadius:      12
    readonly property int cardRadius:       8
    readonly property int controlRadius:    6

    // Popup ölçüleri
    readonly property int popupWidth:       320
    readonly property int popupHeight:      320
    readonly property int popupMaxHeight:   440
    readonly property int barPaddingH:      14
    readonly property int barPaddingV:      0
    readonly property int itemSpacing:      12

    // Tray ögeleri
    readonly property int pillRadius:       6
    readonly property int pillPaddingH:     5
    readonly property int pillPaddingV:     3
    readonly property int pillMinHeight:    28
}
