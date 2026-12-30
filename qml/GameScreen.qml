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
    property bool demo: false        // TEMPORARY: bounce preview on key 4

    // Cursor: top row slot (0 stock, 1 waste, 3..6 foundations) or a column.
    property bool onTop: false
    property int col: 0
    property int idx: 0
    property var carry: null        // {from, idx, cards} in manual mode
    property string landed: ""      // pile that just received cards
    property int landedCount: 0
    property bool blink: true
    property string debug: "PRESS ANY KEY"   // TEMPORARY: on-screen diagnostics
    property string outcome: ""
    property string soundInfo: "-"

    signal save(string json)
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
        if (!next) {
            outcome = "REFUSED " + from + ">" + to
            return false
        }
        commit(next)
        outcome = "MOVED " + from + ">" + to
        landed = to
        landedCount = count
        landedTimer.restart()
        if (Logic.isWon(next)) {
            won = true
            say("win")
            bounce.start(next.f)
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
            outcome = "PICKED UP"
            landed = ""
            return
        }
        var to = Logic.best(table, name, idx)
        if (!to) outcome = "NO MOVE FOR " + name
        if (to && moveCards(name, idx, to)) {
            if (!onTop) idx = bottom(col)
        } else {
            say("no")
        }
    }

    // TEMPORARY test aid: the win animation, leaving the real game alone.
    function startDemo() {
        var full = [[], [], [], []]
        for (var c = 0; c < 52; c++) full[Math.floor(c / 13)].push(c)
        demo = true
        confirmNew = false
        bounce.start(full)
        say("win")
    }
    function stopDemo() {
        var playing = demo && bounce.running
        demo = false
        if (playing) bounce.stop()
        return playing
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

    function where() {
        return pileName() + ":" + idx + (carry ? " HOLD " + carry.from : "")
    }

    // TEMPORARY: show what each key press did, including any script error.
    Keys.onPressed: {
        var before = where()
        outcome = ""
        var failure = ""
        try {
            handleKey(event)
        } catch (e) {
            failure = " ERR L" + e.lineNumber + " " + e.message
        }
        debug = "KEY " + event.key.toString(16) + (event.accepted ? "" : " IGNORED")
              + (event.isAutoRepeat ? " REPEAT" : "") + " " + (auto ? "AUTO" : "MAN")
              + "\n" + before + " > " + where() + " " + outcome + failure
    }

    function handleKey(event) {
        var direction = ""
        var ok = false
        switch (event.key) {
        case Qt.Key_Up: case Qt.Key_5: direction = "up"; break
        case Qt.Key_Down: case Qt.Key_8: direction = "down"; break
        case Qt.Key_Left: case Qt.Key_7: direction = "left"; break
        case Qt.Key_Right: case Qt.Key_9: direction = "right"; break
        case Qt.Key_Select: case Qt.Key_Return: case Qt.Key_Enter: case Qt.Key_0: ok = true; break
        case Qt.Key_1: case Qt.Key_2: case Qt.Key_3: case Qt.Key_4: case Qt.Key_Asterisk: case Qt.Key_NumberSign: break
        default:
            return   // leave Back and everything else to the system
        }
        event.accepted = true
        if (event.isAutoRepeat) return
        if (stopDemo()) return
        if (event.key === Qt.Key_4) {   // TEMPORARY: remove before release
            if (!won) startDemo()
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
        if (stopDemo()) return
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
            text: "* MODE  3 COLOUR  # " + (screen.muted ? "SOUND OFF" : "SOUND ON")
        }
    }

    // TEMPORARY diagnostics, remove before release.
    PixelText {
        objectName: "debug"
        x: 8
        y: 476
        width: 464
        wrapMode: Text.WrapAnywhere
        lineHeight: 1.4
        font.pixelSize: 10
        text: screen.debug + "\nSND " + screen.soundInfo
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
        visible: screen.won || (screen.demo && running)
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
}
