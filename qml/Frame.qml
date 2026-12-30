import QtQuick 2.6

// Thick two-tone outline that stands out on light and dark alike.
Rectangle {
    property bool shown: false
    property bool mono: false
    readonly property color tint: mono ? "#c4ffd0" : "#eeee77"
    visible: shown
    width: 70; height: 96
    x: -3
    color: "transparent"
    border { color: "#000000"; width: 6 }
    transform: Translate { y: -3 }
    Rectangle {
        anchors { fill: parent; margins: 1 }
        color: "transparent"
        border { color: parent.tint; width: 3 }
    }
}
