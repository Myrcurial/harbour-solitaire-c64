import QtQuick 2.6
import "js/logic.js" as Logic

// The win celebration: cards leap off the foundations and bounce away,
// leaving trails, as in Windows 3.1. The canvas is never cleared mid-run.
Canvas {
    id: canvas
    property bool mono: false
    property var queue: []      // cards still to launch: {value, x, y}
    property var flying: null
    property var stamps: []     // positions waiting to be painted
    property bool wipe: false
    readonly property bool running: timer.running

    function start(foundations) {
        var list = []
        for (var r = 12; r >= 0; r--)
            for (var f = 0; f < 4; f++)
                list.push({ value: foundations[f][r], x: 208 + f * 68, y: 28 })
        queue = list
        flying = null
        stamps = []
        wipe = true
        requestPaint()
        timer.start()
    }

    function stop() { timer.stop() }

    function step() {
        var c = flying
        if (!c) {
            if (!queue.length) { timer.stop(); return }
            c = queue.shift()
            c.vx = (Math.random() < 0.7 ? -1 : 1) * (2 + Math.random() * 5)
            c.vy = -Math.random() * 8
            flying = c
        }
        c.x += c.vx
        c.y += c.vy
        c.vy += 1.1
        if (c.y > height - 90) {
            c.y = height - 90
            c.vy = -c.vy * 0.82
        }
        stamps.push({ value: c.value, x: Math.round(c.x), y: Math.round(c.y) })
        if (c.x < -64 || c.x > width) flying = null
        requestPaint()
    }

    Timer { id: timer; interval: 20; repeat: true; onTriggered: canvas.step() }

    onPaint: {
        var ctx = getContext("2d")
        if (wipe) {
            ctx.clearRect(0, 0, width, height)
            wipe = false
        }
        while (stamps.length) {
            var s = stamps.shift()
            var red = Logic.isRed(s.value)
            var ink = mono ? "#021004" : red ? "#880000" : "#000000"
            ctx.fillStyle = ink
            ctx.fillRect(s.x, s.y, 64, 90)
            ctx.fillStyle = mono ? "#33ff66" : "#ffffff"
            ctx.fillRect(s.x + 2, s.y + 2, 60, 86)
            ctx.fillStyle = ink
            ctx.font = "18px '" + pixel.name + "'"
            ctx.fillText(Logic.RANKS[Logic.rank(s.value)], s.x + 5, s.y + 24)
            var shape = Logic.SHAPES[Logic.suit(s.value)]
            for (var y = 0; y < 7; y++)
                for (var x = 0; x < 7; x++) {
                    var edge = !(mono && red) || x === 0 || x === 6 || y === 0 || y === 6
                            || shape[y][x - 1] === "0" || shape[y][x + 1] === "0"
                            || shape[y - 1][x] === "0" || shape[y + 1][x] === "0"
                    if (shape[y][x] === "1" && edge)
                        ctx.fillRect(s.x + 11 + x * 6, s.y + 41 + y * 6, 6, 6)
                }
        }
    }
}
