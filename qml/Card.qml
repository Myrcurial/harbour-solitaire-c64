import QtQuick 2.6
import "js/logic.js" as Logic

// One card. "inverted" is the cursor: C64 reverse video.
Rectangle {
    id: card
    property int value: -1          // -1 shows the back
    property bool inverted: false
    property bool mono: false

    readonly property bool faceUp: value >= 0
    readonly property bool red: faceUp && Logic.isRed(value)
    readonly property color face: mono ? (inverted ? "#021004" : "#33ff66")
                                       : (inverted ? "#000000" : "#ffffff")
    readonly property color ink: mono ? (inverted ? "#33ff66" : "#021004")
                                      : red ? (inverted ? "#ff7777" : "#880000")
                                            : (inverted ? "#ffffff" : "#000000")
    // Monochrome tells red suits apart by drawing them hollow.
    readonly property string image: faceUp
        ? "img/" + Logic.suit(value) + "-" + String(ink).slice(1) + (mono && red ? "-hollow" : "") + ".png" : ""

    width: 64
    height: 90
    color: faceUp ? face : mono ? "#0d4a1c" : "#7869c4"
    border { color: mono ? "#021004" : "#000000"; width: 2 }

    Repeater {
        model: card.faceUp ? 0 : 6
        Rectangle { x: 8; y: 9 + index * 13; width: 48; height: 6; color: card.mono ? "#1c9c40" : "#a5a5ff" }
    }
    Text {
        visible: card.faceUp
        x: 5; y: 6
        text: card.faceUp ? Logic.RANKS[Logic.rank(card.value)] : ""
        color: card.ink
        font.family: pixel.name
        font.pixelSize: 18
        font.letterSpacing: text === "10" ? -4 : 0
        renderType: Text.NativeRendering
    }
    Image { visible: card.faceUp; x: 39; y: 4; width: 21; height: 21; source: card.image; smooth: false }
    Image { visible: card.faceUp; x: 11; y: 41; width: 42; height: 42; source: card.image; smooth: false }
}
