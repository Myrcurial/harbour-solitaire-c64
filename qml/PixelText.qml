import QtQuick 2.6

// C64 text: the pixel font, never smoothed. Colour follows the current look.
Text {
    FontLoader { id: pixel; source: "fonts/PressStart2P-Regular.ttf" }
    color: screen.look.ink
    font.family: pixel.name
    renderType: Text.NativeRendering
}
