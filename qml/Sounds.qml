import QtQuick 2.6
import QtMultimedia 5.6

Item {
    function play(name) {
        var effect = name === "merge" ? merge : name === "win" ? win : name === "no" ? buzz : move
        effect.play()
        return name + " STATUS " + effect.status     // TEMPORARY diagnostics
    }
    SoundEffect { id: move; source: "sounds/move.wav"; volume: 0.6 }
    SoundEffect { id: merge; source: "sounds/merge.wav"; volume: 0.7 }
    SoundEffect { id: win; source: "sounds/win.wav" }
    SoundEffect { id: buzz; source: "sounds/no.wav"; volume: 0.6 }
}
