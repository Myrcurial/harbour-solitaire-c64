.pragma library

// Klondike, draw one. A card is 0..51: rank = c % 13 (0 is the ace),
// suit = c / 13 (spade, heart, club, diamond). Piles are named "s" (stock),
// "w" (waste), "f0".."f3" (foundations) and "t0".."t6" (tableau columns).
var SUITS = ["S", "H", "C", "D"]
var RANKS = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
var SHAPES = {
    H: ["0110110", "1111111", "1111111", "1111111", "0111110", "0011100", "0001000"],
    D: ["0001000", "0011100", "0111110", "1111111", "0111110", "0011100", "0001000"],
    S: ["0001000", "0011100", "0111110", "1111111", "1111111", "0101010", "0011100"],
    C: ["0011100", "0011100", "1101011", "1111111", "1101011", "0001000", "0011100"]
}

function rank(c) { return c % 13 }
function suit(c) { return SUITS[Math.floor(c / 13)] }
function isRed(c) { return Math.floor(c / 13) % 2 === 1 }

function deal() {
    var deck = []
    for (var i = 0; i < 52; i++) deck.push(i)
    for (var j = 51; j > 0; j--) {
        var k = Math.floor(Math.random() * (j + 1))
        var t = deck[j]; deck[j] = deck[k]; deck[k] = t
    }
    var g = { s: [], w: [], f: [[], [], [], []], t: [] }
    for (var col = 0; col < 7; col++)
        g.t.push({ down: deck.splice(0, col), up: deck.splice(0, 1) })
    g.s = deck
    return g
}

function copy(g) { return JSON.parse(JSON.stringify(g)) }

// The face-up cards of a pile.
function pile(g, name) {
    if (name === "w") return g.w
    if (name.charAt(0) === "f") return g.f[+name.charAt(1)]
    if (name.charAt(0) === "t") return g.t[+name.charAt(1)].up
    return []
}

// The cards that would be picked up from position index of a pile.
function held(g, name, index) {
    var cards = pile(g, name)
    if (!cards.length) return []
    return name.charAt(0) === "t" ? cards.slice(index) : cards.slice(-1)
}

function canDrop(g, cards, to) {
    if (!cards.length) return false
    var first = cards[0]
    var target = pile(g, to)
    var top = target.length ? target[target.length - 1] : -1
    if (to.charAt(0) === "f")
        return cards.length === 1 && (top < 0 ? rank(first) === 0
            : suit(first) === suit(top) && rank(first) === rank(top) + 1)
    if (to.charAt(0) !== "t") return false
    if (top < 0) return !g.t[+to.charAt(1)].down.length && rank(first) === 12
    return isRed(first) !== isRed(top) && rank(first) === rank(top) - 1
}

// Returns a new game with the move made, or null if it is not allowed.
function move(g, from, index, to) {
    if (from === to || !canDrop(g, held(g, from, index), to)) return null
    var next = copy(g)
    var source = pile(next, from)
    // Always give splice a count: on Qt 5.6, splice(start) removes nothing.
    var start = from.charAt(0) === "t" ? index : source.length - 1
    var cards = source.splice(start, source.length - start)
    Array.prototype.push.apply(pile(next, to), cards)
    if (from.charAt(0) === "t") {
        var column = next.t[+from.charAt(1)]
        if (!column.up.length && column.down.length) column.up.push(column.down.pop())
    }
    return next
}

// The obvious destination for auto-place, or "".
function best(g, from, index) {
    var cards = held(g, from, index)
    if (!cards.length) return ""
    var i
    if (from.charAt(0) !== "f")
        for (i = 0; i < 4; i++)
            if (canDrop(g, cards, "f" + i)) return "f" + i
    for (i = 0; i < 7; i++)
        if ("t" + i !== from && pile(g, "t" + i).length && canDrop(g, cards, "t" + i)) return "t" + i
    // Moving a king that already sits on an empty space gains nothing.
    if (from.charAt(0) === "t" && index === 0 && !g.t[+from.charAt(1)].down.length) return ""
    for (i = 0; i < 7; i++)
        if ("t" + i !== from && canDrop(g, cards, "t" + i)) return "t" + i
    return ""
}

// Turns a card from the stock, or turns the waste back over.
function draw(g) {
    if (!g.s.length && !g.w.length) return null
    var next = copy(g)
    if (next.s.length) next.w.push(next.s.pop())
    else { next.s = next.w.reverse(); next.w = [] }
    return next
}

function isWon(g) {
    return g.f.reduce(function (n, f) { return n + f.length }, 0) === 52
}
