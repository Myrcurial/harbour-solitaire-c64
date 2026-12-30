// node tests/logic.test.js
const assert = require("assert")
const fs = require("fs")
const path = require("path")
const source = fs.readFileSync(path.join(__dirname, "../qml/js/logic.js"), "utf8").replace(".pragma library", "")
// The phone's Qt 5.6 follows the old rule: splice(start) with no count removes
// nothing. Newer engines hide that, so refuse the short form here.
const splice = Array.prototype.splice
Array.prototype.splice = function (...args) {
    assert.ok(args.length >= 2, "splice() needs a delete count on Qt 5.6")
    return splice.apply(this, args)
}
const L = new Function(source + "; return { deal, move, best, draw, canDrop, isWon }")()
const card = name => "SHCD".indexOf(name.slice(-1)) * 13
    + ["A","2","3","4","5","6","7","8","9","10","J","Q","K"].indexOf(name.slice(0, -1))
const col = (up, down = []) => ({ up: up.map(card), down: down.map(card) })
const game = (cols, extra = {}) => Object.assign({ s: [], w: [], f: [[], [], [], []],
    t: [0, 1, 2, 3, 4, 5, 6].map(i => cols[i] || col([])) }, extra)

const d = L.deal()
const all = [...d.s, ...d.t.flatMap(c => [...c.down, ...c.up])]
assert.strictEqual(new Set(all).size, 52)
assert.deepStrictEqual(d.t.map(c => c.down.length), [0, 1, 2, 3, 4, 5, 6])

let g = game([col(["4H"]), col(["3C"], ["9D"])])
assert.strictEqual(L.best(g, "t1", 0), "t0")
let n = L.move(g, "t1", 0, "t0")
assert.deepStrictEqual(n.t[0].up, [card("4H"), card("3C")])
assert.deepStrictEqual(n.t[1].up, [card("9D")])      // turned over
assert.strictEqual(g.t[1].up[0], card("3C"))         // original untouched
assert.strictEqual(L.move(g, "t0", 0, "t1"), null)

g = game([col(["AS"]), col(["2H"])])
assert.strictEqual(L.best(g, "t0", 0), "f0")         // foundation first
assert.strictEqual(L.best(game([col(["KS"])]), "t0", 0), "")            // pointless king move
assert.strictEqual(L.best(game([col(["KS"], ["2D"])]), "t0", 0), "t1")  // uncovers a card
assert.ok(!L.canDrop(game([col(["5S"])]), [card("4C")], "t0"))          // same colour
assert.ok(!L.canDrop(game([]), [card("5S")], "t0"))                     // only kings on gaps

g = game([], { s: [1, 2] })
n = L.draw(L.draw(g))
assert.deepStrictEqual([n.s, n.w], [[], [2, 1]])
assert.deepStrictEqual(L.draw(n).s, [1, 2])
assert.strictEqual(L.draw(game([])), null)

const full = s => Array.from({ length: 13 }, (_, i) => s * 13 + i)
assert.ok(L.isWon(game([], { f: [0, 1, 2, 3].map(full) })))
console.log("logic: all checks passed")
