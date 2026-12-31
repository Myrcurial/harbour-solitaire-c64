import QtQuick 2.6
import QtTest 1.2
import "../qml"

// Drives the real screen with key events: ./tests/run.sh
Item {
    width: 480
    height: 580

    GameScreen { id: game }

    TestCase {
        name: "Solitaire"
        when: windowShown

        function card(suit, rank) { return suit * 13 + rank - 1 }   // S H C D
        function col(up, down) { return { up: up || [], down: down || [] } }
        function set(columns, extra) {
            var t = []
            for (var i = 0; i < 7; i++) t.push(columns[i] || col())
            var table = { s: [], w: [], f: [[], [], [], []], t: t }
            for (var k in extra) table[k] = extra[k]
            game.restore(JSON.stringify({ table: table }))
            game.arcadeMode = "playing"
            game.forceActiveFocus()
        }
        function press(keys) { for (var i = 0; i < keys.length; i++) keyClick(keys[i]) }

        function test_cursor_keys_data() {
            return [
                { tag: "dpad", right: Qt.Key_Right, left: Qt.Key_Left, up: Qt.Key_Up, down: Qt.Key_Down },
                { tag: "keypad", right: Qt.Key_9, left: Qt.Key_7, up: Qt.Key_5, down: Qt.Key_8 }
            ]
        }
        function test_cursor_keys(data) {
            set([col([card(0, 5), card(1, 4)]), col([card(2, 9)])])
            keyClick(data.right); compare(game.col, 1)
            keyClick(data.left); compare(game.col, 0); compare(game.idx, 1)
            keyClick(data.up); compare(game.idx, 0)
            keyClick(data.up); verify(game.onTop)
            keyClick(data.down); verify(!game.onTop)
        }

        function test_auto_place_with_ok_and_0_data() {
            return [{ tag: "ok", key: Qt.Key_Select }, { tag: "0", key: Qt.Key_0 }]
        }
        function test_auto_place_with_ok_and_0(data) {
            set([col([card(2, 3)]), col([card(1, 4)])])
            keyClick(data.key)
            compare(game.table.t[1].up, [card(1, 4), card(2, 3)])
            compare(game.moves, 1)
            keyClick(Qt.Key_1)
            compare(game.table.t[0].up, [card(2, 3)])
        }

        function test_manual_carry_and_drop() {
            set([col([card(2, 3)]), col([card(3, 9)]), col([card(1, 4)])])
            press([Qt.Key_Asterisk, Qt.Key_Return])
            verify(game.carry !== null)
            press([Qt.Key_Right, Qt.Key_Return])           // wrong place
            verify(game.carry !== null)
            press([Qt.Key_Right, Qt.Key_Return])
            verify(game.carry === null)
            compare(game.table.t[2].up, [card(1, 4), card(2, 3)])
            press([Qt.Key_Asterisk])
        }

        function test_manual_put_back_and_foundation() {
            set([col([card(0, 1)])])
            press([Qt.Key_Asterisk, Qt.Key_Return, Qt.Key_Return])
            verify(game.carry === null)
            compare(game.moves, 0)
            press([Qt.Key_Return, Qt.Key_Up, Qt.Key_Return])
            compare(game.table.f[0], [card(0, 1)])
            press([Qt.Key_Asterisk])
        }

        function test_stock() {
            set([], { s: [7] })
            press([Qt.Key_Up, Qt.Key_Return])
            compare(game.table.w, [7])
        }

        function test_new_game_needs_two_presses() {
            set([col([card(0, 5)])])
            keyClick(Qt.Key_2)
            compare(game.table.t[6].down.length, 0)
            keyClick(Qt.Key_2)
            compare(game.table.t[6].down.length, 6)
        }

        function test_tap() {
            set([col([card(2, 3)]), col([card(1, 4)])])
            mouseClick(game, 36, 160)
            compare(game.table.t[1].up.length, 2)
        }

        function shot(file) {
            var done = false
            game.grabToImage(function (r) { done = r.saveToFile(file) })
            tryVerify(function () { return done })
        }

        function test_win_bounces_then_offers_new_game() {
            var f = [[], [], [], []]
            for (var s = 0; s < 4; s++)
                for (var r = 1; r <= 13; r++)
                    if (s || r < 13) f[s].push(card(s, r))
            set([col([card(0, 13)])], { f: f })
            keyClick(Qt.Key_Return)
            verify(game.won)
            compare(game.arcadeMode, "initials")
            wait(4000)
            shot("shot-win.png")
            var storedScores = ""
            var scoreCatcher = function (json) { storedScores = json }
            game.scoresSave.connect(scoreCatcher)
            keyClick(Qt.Key_Return)
            keyClick(Qt.Key_Return)
            keyClick(Qt.Key_Return)
            compare(game.highScores.length, 1)
            compare(game.highScores[0].moves, 1)
            compare(JSON.parse(storedScores)[0].moves, 1)
            game.scoresSave.disconnect(scoreCatcher)
            keyClick(Qt.Key_6)
            keyClick(Qt.Key_Return)
            verify(!game.won)
        }

        function test_coin_gate_and_scoreboard_return() {
            game.arcadeMode = "splash"
            var startingMoves = game.moves
            mouseClick(game, 36, 160)
            compare(game.arcadeMode, "splash")
            compare(game.moves, startingMoves)
            keyClick(Qt.Key_Up)
            compare(game.arcadeMode, "splash")
            keyClick(Qt.Key_6)
            compare(game.arcadeMode, "ready")
            mouseClick(game, 36, 160)
            compare(game.arcadeMode, "playing")
            keyClick(Qt.Key_4)
            compare(game.arcadeMode, "highscores")
            keyClick(Qt.Key_4)
            compare(game.arcadeMode, "playing")
        }

        function test_screenshots() {
            var columns = [col([card(0, 13), card(1, 12), card(2, 11)]), col([card(3, 7)], [1]),
                col([card(0, 9), card(1, 8), card(2, 7), card(3, 6), card(0, 5), card(1, 4)], [2, 3]),
                col([card(0, 12), card(3, 11), card(2, 10)], [4, 5, 6]), col([card(2, 3)], [8, 9, 10, 11]),
                col([card(1, 10), card(2, 9), card(3, 8)], [14, 15, 16, 17, 18]), col([card(0, 2)], [19, 20, 21, 22, 23, 24])]
            var extra = { s: [30], w: [card(0, 6)], f: [[card(1, 1), card(1, 2)], [card(2, 1)], [card(3, 1)], []] }
            set(columns, extra)
            press([Qt.Key_Right, Qt.Key_Right, Qt.Key_Right, Qt.Key_Right])
            game.blink = true
            shot("shot-c64.png")
            keyClick(Qt.Key_3)
            game.blink = true
            shot("shot-mono.png")
            press([Qt.Key_Asterisk, Qt.Key_Return, Qt.Key_Left, Qt.Key_Left])
            game.blink = true
            shot("shot-carry.png")
            press([Qt.Key_3, Qt.Key_Asterisk])
            game.arcadeMode = "attract"
            var attractDone = false
            game.grabToImage(function (result) { attractDone = result.saveToFile("shot-attract.png") })
            tryVerify(function () { return attractDone })
            for (var c = 0; c < 4; c++)
                compare(findChild(game, "attractCard" + c).value, [12, 24, 36, 48][c])
        }
    }
}
