// Regenerates the sound effects and icons: node tools/make-assets.js
const fs = require("fs")
const zlib = require("zlib")
const path = require("path")
const root = path.join(__dirname, "..")

// --- sounds: single SID-like voices, 22.05 kHz mono 16-bit ---
const RATE = 22050
let lfsr = 0x7ffff8
const waves = {
    pulse: p => (p < 0.25 ? 1 : -1),
    triangle: p => 4 * Math.abs(p - 0.5) - 1,
    noise: () => {
        lfsr = ((lfsr << 1) | (((lfsr >> 22) ^ (lfsr >> 17)) & 1)) & 0x7fffff
        return ((lfsr & 0xff) - 128) / 128
    }
}
function note(wave, freq, seconds, level = 0.35) {
    const n = Math.round(RATE * seconds)
    return Array.from({ length: n }, (_, i) => {
        const envelope = Math.min(1, i / 60) * (1 - i / n)
        return waves[wave]((i * freq / RATE) % 1) * envelope * level
    })
}
function wav(name, samples) {
    const b = Buffer.alloc(44 + samples.length * 2)
    b.write("RIFF", 0); b.writeUInt32LE(36 + samples.length * 2, 4); b.write("WAVEfmt ", 8)
    b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22)
    b.writeUInt32LE(RATE, 24); b.writeUInt32LE(RATE * 2, 28); b.writeUInt16LE(2, 32)
    b.writeUInt16LE(16, 34); b.write("data", 36); b.writeUInt32LE(samples.length * 2, 40)
    samples.forEach((s, i) => b.writeInt16LE(Math.round(s * 32767), 44 + i * 2))
    fs.writeFileSync(path.join(root, "qml/sounds", name + ".wav"), b)
}
wav("move", note("pulse", 220, 0.05, 0.2))
wav("merge", [...note("pulse", 523, 0.05), ...note("pulse", 784, 0.09)])

// Win: a fanfare over a crowd roar made from the noise voice.
function crowd(seconds) {
    const n = Math.round(RATE * seconds)
    let held = 0, smooth = 0, deep = 0
    return Array.from({ length: n }, (_, i) => {
        const t = i / RATE
        if (i % 4 === 0) held = waves.noise()          // SID-style stepped noise
        smooth += 0.35 * (held - smooth)
        deep += 0.04 * (held - deep)
        const swell = Math.min(1, t / 0.6) * Math.min(1, (seconds - t) / 1.2)
        const wobble = 0.8 + 0.12 * Math.sin(2 * Math.PI * 5.3 * t) + 0.08 * Math.sin(2 * Math.PI * 1.7 * t)
        return (smooth * 0.35 + deep * 0.9) * swell * wobble
    })
}
const fanfare = [[392, 0.12], [523, 0.12], [659, 0.12], [784, 0.36], [659, 0.12], [784, 0.7],
                 [698, 0.18], [880, 0.18], [1047, 0.9]].flatMap(([f, s]) => note("pulse", f, s, 0.3))
const cheer = crowd(4.5)
const mix = cheer.map((s, i) => s + (fanfare[i] || 0))
const loudest = mix.reduce((m, s) => Math.max(m, Math.abs(s)), 0)
wav("win", mix.map(s => s * 0.95 / loudest))
wav("no", note("pulse", 110, 0.12, 0.3))

// --- PNGs: suit symbols for the cards, and the launcher icon ---
const shapes = new Function(fs.readFileSync(path.join(root, "qml/js/logic.js"), "utf8")
    .replace(".pragma library", "") + "; return SHAPES")()
const table = Array.from({ length: 256 }, (_, n) => {
    for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1
    return n >>> 0
})
function chunk(type, data) {
    const body = Buffer.concat([Buffer.from(type), data])
    let c = 0xffffffff
    for (const byte of body) c = table[(c ^ byte) & 0xff] ^ (c >>> 8)
    const out = Buffer.alloc(body.length + 8)
    out.writeUInt32BE(data.length, 0); body.copy(out, 4)
    out.writeUInt32BE((c ^ 0xffffffff) >>> 0, body.length + 4)
    return out
}
function png(file, size, pixel) { // pixel(x, y) -> [r, g, b, a]
    const raw = Buffer.alloc(size * (size * 4 + 1))
    for (let y = 0; y < size; y++)
        for (let x = 0; x < size; x++) raw.set(pixel(x, y), y * (size * 4 + 1) + 1 + x * 4)
    const header = Buffer.alloc(13)
    header.writeUInt32BE(size, 0); header.writeUInt32BE(size, 4); header[8] = 8; header[9] = 6
    fs.writeFileSync(path.join(root, file), Buffer.concat([
        Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk("IHDR", header),
        chunk("IDAT", zlib.deflateSync(raw)), chunk("IEND", Buffer.alloc(0))]))
}
const rgba = h => [0, 2, 4].map(i => parseInt(h.slice(i, i + 2), 16)).concat(255)
const on = (s, x, y) => (shapes[s][y] || "")[x] === "1"
for (const s of Object.keys(shapes))
    for (const colour of ["000000", "880000", "ffffff", "ff7777", "33ff66", "021004"])
        for (const hollow of [false, true])
            // 21 px: 3 px per dot, so hollow outlines stay crisp
            png(`qml/img/${s}-${colour}${hollow ? "-hollow" : ""}.png`, 21, (x, y) => {
                const c = Math.floor(x / 3), r = Math.floor(y / 3)
                const inside = hollow && on(s, c - 1, r) && on(s, c + 1, r) && on(s, c, r - 1) && on(s, c, r + 1)
                return on(s, c, r) && !inside ? rgba(colour) : [0, 0, 0, 0]
            })
for (const size of [86, 108, 128, 172])
    png(`icons/${size}.png`, size, (x, y) => {
        const u = x * 24 / size, v = y * 24 / size
        if (u < 2 || v < 2 || u >= 22 || v >= 22) return rgba("7869c4")
        if (u >= 5 && u < 19 && v >= 3 && v < 21) {
            const c = Math.floor((u - 6.75) / 1.5), r = Math.floor((v - 6.75) / 1.5)
            return rgba(c >= 0 && c < 7 && r >= 0 && r < 7 && on("S", c, r) ? "000000" : "ffffff")
        }
        return rgba("40318d")
    })
