import QtQuick 2.6
import "js/logic.js" as Logic

// The whole game in plain QtQuick. 480x580 is the space above the Callback's
// soft-key bar; the page scales it if the screen differs.
Rectangle {
    id: screen
    width: 480
    height: 580
    color: look.paper
    focus: true

    property var table: ({ s: [], w: [], f: [[], [], [], []], t: [] })
    property var history: []
    property int moves: 0
    property bool auto: true
    property bool muted: false
    property bool phosphor: false
    property bool confirmNew: false
    property bool won: false
    property string arcadeMode: "splash"
    property string returnMode: "splash"
    property bool pauseAttract: false
    property int credits: 0
    property var highScores: []
    property int pendingMoves: 0
    property string initials: "AAA"
    property int initialIndex: 0

    // Cursor: top row slot (0 stock, 1 waste, 3..6 foundations) or a column.
    property bool onTop: false
    property int col: 0
    property int idx: 0
    property var carry: null        // {from, idx, cards} in manual mode
    property string landed: ""      // pile that just received cards
    property int landedCount: 0
    property bool blink: true

    signal save(string json)
    signal scoresSave(string json)
    signal sound(string name)

    readonly property var look: phosphor
        ? { paper: "#031205", ink: "#33ff66", dim: "#1c9c40", cell: "#08240d" }
        : { paper: "#40318d", ink: "#a5a5ff", dim: "#7869c4", cell: "#352879" }

    function pileName() {
        if (!onTop) return "t" + col
        return col === 0 ? "s" : col === 1 ? "w" : "f" + (col - 3)
    }
    function upCount(c) { return table.t.length ? table.t[c].up.length : 0 }
    function bottom(c) { return Math.max(0, upCount(c) - 1) }

    // Vertical positions in a column; long columns close up to stay on screen.
    function cardY(c, i) {
        var column = table.t[c]
        var down = column.down.length
        var step = Math.min(30, Math.floor((402 - 90 - down * 12) / Math.max(1, column.up.length - 1)))
        return 128 + down * 12 + i * step
    }

    function say(name) { if (!muted) sound(name) }

    function persist() {
        save(JSON.stringify({ table: table, history: history, moves: moves, auto: auto,
                              muted: muted, phosphor: phosphor, won: won }))
    }

    function restoreScores(text) {
        try {
            var parsed = JSON.parse(text)
            if (Array.isArray(parsed)) highScores = parsed.slice(0, 10)
        } catch (e) {}
    }

    function qualifies(value) {
        return value > 0 && (highScores.length < 10 || value < highScores[highScores.length - 1].moves)
    }

    function saveHighScore() {
        var entry = { initials: initials, moves: pendingMoves }
        var next = highScores.slice(0)
        next.push(entry)
        next.sort(function (a, b) { return a.moves - b.moves })
        highScores = next.slice(0, 10)
        scoresSave(JSON.stringify(highScores))
        arcadeMode = credits > 0 ? "ready" : "over"
    }

    function beginScoreEntry(value) {
        if (!qualifies(value)) {
            arcadeMode = credits > 0 ? "ready" : "over"
            return
        }
        pendingMoves = value
        initials = "AAA"
        initialIndex = 0
        arcadeMode = "initials"
    }

    function adjustInitial(direction) {
        var code = initials.charCodeAt(initialIndex) + direction
        if (code > 90) code = 65
        if (code < 65) code = 90
        initials = initials.substring(0, initialIndex) + String.fromCharCode(code)
                   + initials.substring(initialIndex + 1)
    }

    function confirmInitial() {
        if (initialIndex < 2) initialIndex++
        else saveHighScore()
    }

    function insertCredit() {
        credits++
        if (arcadeMode !== "playing" && arcadeMode !== "initials") arcadeMode = "ready"
        pauseAttract = false
    }

    function startArcade() {
        if (credits <= 0) return
        credits--
        newGame()
        arcadeMode = "playing"
    }

    function cycleAttract() {
        if (arcadeMode === "splash") arcadeMode = "attract"
        else if (arcadeMode === "attract") arcadeMode = "highscores"
        else arcadeMode = "splash"
    }

    function restore(text) {
        var s = null
        try { s = JSON.parse(text) } catch (e) {}
        if (s) {
            auto = s.auto !== false
            muted = !!s.muted
            phosphor = !!s.phosphor
        }
        if (!s || !s.table || !s.table.t || s.table.t.length !== 7) {
            newGame()
            return
        }
        bounce.stop()
        table = s.table
        history = s.history || []
        moves = s.moves || 0
        won = !!s.won
        carry = null
        confirmNew = false
        onTop = false
        col = 0
        idx = bottom(0)
    }

    function newGame() {
        bounce.stop()
        table = Logic.deal()
        history = []
        moves = 0
        won = confirmNew = false
        carry = null
        landed = ""
        onTop = false
        col = 0
        idx = 0
        persist()
    }

    function commit(next) {
        history = history.slice(-49).concat([table])
        table = next
        moves++
    }

    function moveCards(from, index, to) {
        var count = Logic.held(table, from, index).length
        var next = Logic.move(table, from, index, to)
        if (!next) return false
        commit(next)
        landed = to
        landedCount = count
        landedTimer.restart()
        if (Logic.isWon(next)) {
            won = true
            say("win")
            bounce.start(next.f)
            beginScoreEntry(moves)
        } else {
            say(to.charAt(0) === "f" ? "merge" : "move")
        }
        persist()
        return true
    }

    function select() {
        var name = pileName()
        if (carry) {
            if (name === carry.from) {
                idx = carry.idx
                carry = null
            } else if (moveCards(carry.from, carry.idx, name)) {
                carry = null
                if (!onTop) idx = bottom(col)
            } else {
                say("no")
            }
            return
        }
        if (name === "s") {
            var next = Logic.draw(table)
            if (!next) return say("no")
            commit(next)
            landed = ""
            say("move")
            persist()
            return
        }
        var cards = Logic.held(table, name, idx)
        if (!cards.length) return say("no")
        if (!auto) {
            carry = { from: name, idx: idx, cards: cards }
            landed = ""
            return
        }
        var to = Logic.best(table, name, idx)
        if (to && moveCards(name, idx, to)) {
            if (!onTop) idx = bottom(col)
        } else {
            say("no")
        }
    }

    function steer(direction) {
        var step = direction === "left" ? -1 : 1
        var sideways = direction === "left" || direction === "right"
        if (!onTop) {
            if (sideways) {
                col = (col + step + 7) % 7
                idx = bottom(col)
            } else if (direction === "up") {
                if (!carry && idx > 0) idx--
                else if (!carry || carry.cards.length === 1) {
                    onTop = true
                    // While carrying, go to a foundation; otherwise the pile above.
                    col = carry ? Math.max(col, 3) : col === 2 ? 1 : col
                }
            } else if (!carry && idx < bottom(col)) {
                idx++
            }
        } else if (sideways) {
            var slots = [3, 4, 5, 6]
            if (!carry) slots = [0, 1, 3, 4, 5, 6]
            else if (carry.from === "w") slots = [1, 3, 4, 5, 6]
            col = slots[(slots.indexOf(col) + step + slots.length) % slots.length]
        } else if (direction === "down") {
            onTop = false
            idx = bottom(col)
        }
        blink = true
        blinkTimer.restart()
    }

    function undo() {
        if (carry) {            // first put back what is being carried
            carry = null
            if (!onTop) idx = bottom(col)
            return
        }
        if (!history.length) return
        table = history[history.length - 1]
        history = history.slice(0, -1)
        moves++
        carry = null
        landed = ""
        if (!onTop) idx = bottom(col)
        say("move")
        persist()
    }

    Keys.onPressed: {
        var direction = ""
        var ok = false
        switch (event.key) {
        case Qt.Key_Up: case Qt.Key_5: direction = "up"; break
        case Qt.Key_Down: case Qt.Key_8: direction = "down"; break
        case Qt.Key_Left: case Qt.Key_7: direction = "left"; break
        case Qt.Key_Right: case Qt.Key_9: direction = "right"; break
        case Qt.Key_Select: case Qt.Key_Return: case Qt.Key_Enter: case Qt.Key_0: ok = true; break
        case Qt.Key_1: case Qt.Key_2: case Qt.Key_3: case Qt.Key_Asterisk: case Qt.Key_NumberSign:
        case Qt.Key_4: case Qt.Key_5: case Qt.Key_6: case Qt.Key_7: case Qt.Key_9: break
        default:
            return   // leave Back and everything else to the system
        }
        event.accepted = true
        if (event.isAutoRepeat) return

        if (event.key === Qt.Key_4) {
            if (arcadeMode === "highscores") {
                arcadeMode = returnMode
                pauseAttract = false
                return
            }
            returnMode = arcadeMode
            arcadeMode = "highscores"
            pauseAttract = true
            return
        }
        if (event.key === Qt.Key_6) {
            insertCredit()
            return
        }
        if (arcadeMode === "initials") {
            if (event.key === Qt.Key_7 || event.key === Qt.Key_Left) adjustInitial(-1)
            else if (event.key === Qt.Key_9 || event.key === Qt.Key_Right) adjustInitial(1)
            else if (event.key === Qt.Key_5 || event.key === Qt.Key_Select
                     || event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                     || event.key === Qt.Key_0) confirmInitial()
            return
        }
        if (arcadeMode === "highscores") {
            arcadeMode = returnMode
            pauseAttract = false
            return
        }
        if (arcadeMode === "over") {
            arcadeMode = "splash"
            pauseAttract = false
            return
        }
        if ((arcadeMode === "splash" || arcadeMode === "attract")
                && event.key !== Qt.Key_3 && event.key !== Qt.Key_NumberSign
                && event.key !== Qt.Key_Asterisk) return
        if (arcadeMode === "ready" && (direction || ok)) startArcade()
        if (arcadeMode !== "playing") {
            if (event.key === Qt.Key_3) { phosphor = !phosphor; persist() }
            else if (event.key === Qt.Key_NumberSign) { muted = !muted; persist() }
            else if (event.key === Qt.Key_Asterisk) { auto = !auto; carry = null; persist() }
            return
        }

        if (event.key === Qt.Key_2) {
            if (won || confirmNew) newGame()
            else confirmNew = true
            return
        }
        confirmNew = false
        if (event.key === Qt.Key_3) { phosphor = !phosphor; persist() }
        else if (event.key === Qt.Key_NumberSign) { muted = !muted; persist() }
        else if (event.key === Qt.Key_Asterisk) { auto = !auto; carry = null; persist() }
        else if (won) {
            if (bounce.running) bounce.stop()
            else if (ok) newGame()
        }
        else if (direction) steer(direction)
        else if (ok) select()
        else if (event.key === Qt.Key_1) undo()
    }

    // A tap is the same as moving the cursor there and pressing OK.
    function tap(top, column, index) {
        if (arcadeMode === "ready") startArcade()
        if (arcadeMode !== "playing") return
        if (won) {
            if (bounce.running) bounce.stop()
            else newGame()
            return
        }
        confirmNew = false
        if (carry && !top) index = bottom(column)
        onTop = top
        col = column
        idx = index
        select()
    }

    FontLoader { id: pixel; source: "fonts/PressStart2P-Regular.ttf" }
    Timer {
        id: arcadeTimer
        interval: 2600
        repeat: true
        running: Qt.application.active && screen.arcadeMode !== "ready"
                 && screen.arcadeMode !== "playing" && screen.arcadeMode !== "initials"
                 && screen.arcadeMode !== "over" && !screen.pauseAttract
        onTriggered: screen.cycleAttract()
    }

    Timer { id: blinkTimer; interval: 450; repeat: true; running: Qt.application.active; onTriggered: screen.blink = !screen.blink }
    Timer { id: landedTimer; interval: 700; onTriggered: screen.landed = "" }

    PixelText { x: 8; y: 8; text: "SOLITAIRE"; font.pixelSize: 14 }
    PixelText { anchors.horizontalCenter: parent.horizontalCenter; y: 9; text: screen.auto ? "AUTO" : "MANUAL"; font.pixelSize: 12 }
    PixelText { anchors.right: parent.right; anchors.rightMargin: 8; y: 8; text: "MOVES " + screen.moves; font.pixelSize: 14 }

    // Stock, waste and foundations.
    Repeater {
        model: [0, 1, 3, 4, 5, 6]
        Item {
            id: slot
            readonly property int column: modelData
            readonly property string name: column === 0 ? "s" : column === 1 ? "w" : "f" + (column - 3)
            readonly property var cards: !screen.table.t.length ? [] : column === 0 ? screen.table.s
                : column === 1 ? screen.table.w : screen.table.f[column - 3]
            readonly property bool here: screen.onTop && screen.col === column && !screen.carry && !screen.won
            readonly property bool lifted: screen.carry !== null && screen.carry.from === name
            x: 4 + column * 68
            y: 28
            width: 64
            height: 90

            Rectangle {
                anchors.fill: parent
                color: screen.look.cell
                border { color: screen.look.dim; width: 2 }
                PixelText {
                    anchors.centerIn: parent
                    text: slot.column === 0 ? "<>" : slot.column > 1 ? "A" : ""
                    color: screen.look.dim
                    font.pixelSize: 18
                }
            }
            // The card underneath shows while the top one is being carried.
            Card {
                visible: slot.cards.length > 1 && slot.column > 0
                value: visible ? slot.cards[slot.cards.length - 2] : -1
                mono: screen.phosphor
            }
            Card {
                objectName: "slot" + slot.column
                visible: slot.cards.length > 0
                opacity: slot.lifted ? 0.3 : 1
                value: slot.column > 0 && slot.cards.length ? slot.cards[slot.cards.length - 1] : -1
                mono: screen.phosphor
                inverted: slot.here && screen.blink
            }
            Frame {
                shown: (slot.here && (!slot.cards.length || slot.column === 0 ? screen.blink : true))
                       || screen.landed === slot.name
                mono: screen.phosphor
            }
            MouseArea { anchors.fill: parent; onClicked: screen.tap(true, slot.column, 0) }
        }
    }

    // The seven columns.
    Repeater {
        model: 7
        Item {
            id: column
            readonly property int number: index
            readonly property var cards: screen.table.t.length ? screen.table.t[number] : { down: [], up: [] }
            x: 4 + number * 68

            Frame {
                y: 128
                shown: !column.cards.up.length && ((!screen.onTop && screen.col === column.number
                       && !screen.carry && !screen.won && screen.blink) || screen.landed === "t" + column.number)
                mono: screen.phosphor
            }
            MouseArea { y: 128; width: 64; height: 90; onClicked: screen.tap(false, column.number, 0) }
            Repeater {
                model: column.cards.down.length
                Card { y: 128 + index * 12; mono: screen.phosphor }
            }
            Repeater {
                model: column.cards.up
                Card {
                    id: face
                    readonly property bool here: !screen.onTop && screen.col === column.number && !screen.carry
                                                 && !screen.won && index >= screen.idx
                    objectName: "t" + column.number + "_" + index
                    y: screen.table.t.length && index < column.cards.up.length ? screen.cardY(column.number, index) : 0
                    value: modelData
                    mono: screen.phosphor
                    inverted: here && screen.blink
                    opacity: screen.carry && screen.carry.from === "t" + column.number && index >= screen.carry.idx ? 0.3 : 1
                    Frame {
                        shown: (face.here && index === screen.idx) || (screen.landed === "t" + column.number
                               && index >= column.cards.up.length - screen.landedCount)
                        mono: screen.phosphor
                    }
                    MouseArea { anchors.fill: parent; onClicked: screen.tap(false, column.number, index) }
                }
            }
        }
    }

    // Cards being carried in manual mode hover over the chosen pile.
    Item {
        id: hover
        visible: screen.carry !== null
        x: 4 + screen.col * 68 + 3
        y: {
            if (screen.onTop) return 52
            if (!screen.carry || !screen.table.t.length) return 0
            var n = screen.upCount(screen.col)
            var own = screen.carry.from === "t" + screen.col
            if (own) return screen.cardY(screen.col, screen.carry.idx) + 8
            var below = n ? screen.cardY(screen.col, n - 1) + 34
                          : 128 + screen.table.t[screen.col].down.length * 12 + 8
            return Math.min(below, 530 - 90 - (screen.carry.cards.length - 1) * 24)
        }
        Repeater {
            model: screen.carry ? screen.carry.cards : []
            Card {
                y: index * 24
                value: modelData
                mono: screen.phosphor
                inverted: screen.blink
                Frame { shown: true; mono: screen.phosphor }
            }
        }
    }

    Column {
        x: 8
        y: 536
        spacing: 9
        PixelText {
            objectName: "hint"
            font.pixelSize: 12
            text: {
                if (screen.confirmNew) return "NEW GAME? PRESS 2 AGAIN"
                if (!screen.carry) return "OK/0 PICK  1 UNDO  2 NEW"
                var to = screen.pileName()
                if (to === screen.carry.from) return "OK=PUT BACK"
                return Logic.canDrop(screen.table, screen.carry.cards, to) ? "OK=DROP HERE" : "X CAN'T DROP HERE"
            }
        }
        PixelText {
            font.pixelSize: 12
            text: "* MODE  3 COLOUR  # " + (screen.muted ? "SOUND ON" : "SOUND OFF")
        }
    }

    // CRT scanlines.
    Column {
        anchors.fill: parent
        Repeater {
            model: 145
            Item {
                width: 480; height: 4
                Rectangle { width: parent.width; height: 1; color: "#20000000" }
            }
        }
    }

    Bounce {
        id: bounce
        anchors.fill: parent
        visible: screen.won
        mono: screen.phosphor
    }

    Rectangle {
        anchors.centerIn: parent
        visible: screen.won && !bounce.running
        width: 400; height: 130
        color: screen.look.paper
        border { color: screen.look.ink; width: 4 }
        Column {
            anchors.centerIn: parent
            spacing: 18
            PixelText { anchors.horizontalCenter: parent.horizontalCenter; text: "YOU WIN!"; font.pixelSize: 28 }
            PixelText { anchors.horizontalCenter: parent.horizontalCenter; text: "OK=NEW GAME"; font.pixelSize: 14 }
        }
    }

    Rectangle {
        anchors.fill: parent
        z: 10
        visible: screen.arcadeMode !== "playing"
        color: screen.look.paper
        border.color: screen.look.ink
        border.width: 3

        MouseArea {
            anchors.fill: parent
            onClicked: {
                if (screen.arcadeMode === "ready") screen.startArcade()
                else if (screen.arcadeMode === "highscores") {
                    screen.arcadeMode = screen.returnMode
                    screen.pauseAttract = false
                }
            }
        }

        Column {
            anchors.centerIn: parent
            width: parent.width - 36
            spacing: 22
            PixelText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "C64 SOLITAIRE"
                font.pixelSize: 18
            }
            PixelText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: screen.arcadeMode === "attract" ? ""
                    : screen.arcadeMode === "highscores" ? "TOP 10 - FEWEST MOVES"
                    : screen.arcadeMode === "ready" ? "READY PLAYER 1"
                    : screen.arcadeMode === "initials" ? "NEW LOW SCORE"
                    : screen.arcadeMode === "over" ? "GAME COMPLETE" : "INSERT COIN"
                font.pixelSize: 14
            }
            Item {
                width: parent.width
                height: 190
                visible: screen.arcadeMode === "attract"
                Row {
                    anchors.centerIn: parent
                    spacing: 8
                    Repeater {
                        model: [12, 24, 36, 48]
                        Card {
                            objectName: "attractCard" + index
                            value: modelData
                            mono: screen.phosphor
                        }
                    }
                }
            }
            Column {
                width: parent.width
                visible: screen.arcadeMode === "highscores"
                spacing: 9
                Repeater {
                    model: 10
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 24
                        PixelText { width: 28; text: (index + 1) + "."; font.pixelSize: 12 }
                        PixelText {
                            width: 80
                            text: index < screen.highScores.length ? screen.highScores[index].initials : "---"
                            font.pixelSize: 12
                        }
                        PixelText {
                            width: 110
                            horizontalAlignment: Text.AlignRight
                            text: index < screen.highScores.length ? screen.highScores[index].moves : "-----"
                            font.pixelSize: 12
                        }
                    }
                }
            }
            PixelText {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: screen.arcadeMode === "initials"
                text: screen.initials.substring(0, screen.initialIndex) + "[" +
                      screen.initials.charAt(screen.initialIndex) + "]" +
                      screen.initials.substring(screen.initialIndex + 1) + "   " + screen.pendingMoves + " MOVES"
                font.pixelSize: 14
            }
            PixelText {
                anchors.horizontalCenter: parent.horizontalCenter
                horizontalAlignment: Text.AlignHCenter
                text: screen.arcadeMode === "highscores" ? "4 BACK"
                    : screen.arcadeMode === "initials" ? "7/9 LETTER   5 SELECT"
                    : screen.arcadeMode === "ready" ? "OK OR ANY DIRECTION TO START"
                    : screen.arcadeMode === "over" ? "6 INSERT COIN"
                    : screen.arcadeMode === "attract" ? "4 HIGH SCORES   6 INSERT COIN"
                    : "6 INSERT COIN   4 HIGH SCORES"
                font.pixelSize: 11
            }
            PixelText {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: screen.arcadeMode === "ready"
                text: "CREDITS " + screen.credits
                font.pixelSize: 11
            }
        }
    }
}
