import QtQuick 2.6
import Sailfish.Silica 1.0
import Nemo.Configuration 1.0
import ".."

Page {
    id: page
    allowedOrientations: Orientation.Portrait

    ConfigurationValue {
        id: stored
        key: "/apps/harbour-solitaire-c64/state"
        defaultValue: ""
    }

    // Loaded separately so the game still runs if audio is unavailable.
    Loader {
        id: sounds
        source: "../Sounds.qml"
    }

    Rectangle {
        anchors.fill: parent
        color: game.color
    }

    GameScreen {
        id: game
        anchors.centerIn: parent
        scale: Math.min(page.width / width, page.height / height)
        onSave: stored.value = json
        // TEMPORARY: report what happened to each sound.
        onSound: game.soundInfo = sounds.item ? sounds.item.play(name)
                                              : name + " NOT LOADED " + sounds.status
        Component.onCompleted: {
            restore(stored.value)
            forceActiveFocus()
        }
    }

    // Keep the keys pointed at the game after switching apps.
    onStatusChanged: if (status === PageStatus.Active) game.forceActiveFocus()
    Connections {
        target: Qt.application
        onActiveChanged: if (Qt.application.active) game.forceActiveFocus()
    }
}
