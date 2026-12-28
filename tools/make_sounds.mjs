// Builds assets/sounds. Impacts are layered from Kenney recordings (CC0) and synthesised thumps, spells and music are synthesised.
// Usage: node tools/make_sounds.mjs <folder with impact/ and rpg/>   (needs ffmpeg)
import { execFileSync } from "node:child_process"
import { mkdirSync, writeFileSync, rmSync } from "node:fs"
import { join, dirname } from "node:path"
import { tmpdir } from "node:os"
import { fileURLToPath } from "node:url"

const R = 44100, TAU = Math.PI * 2, SRC = process.argv[2]
const OUT = join(dirname(fileURLToPath(import.meta.url)), "..", "assets", "sounds")
let seed = 7
const rnd = () => ((seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff) * 2 - 1
const buf = sec => new Float32Array(Math.ceil(sec * R))
const sat = (s, drive) => s.map(v => Math.tanh(v * drive))

function noise(sec, from, to, gain = 1, attack = 0.002, curve = 3, reso = 0.7) {
  const out = buf(sec); let low = 0, band = 0
  for (let i = 0; i < out.length; i++) {
    const k = i / out.length, f = Math.min(0.95, 2 * Math.sin(Math.PI * from * (to / from) ** k / R))
    const high = rnd() - low - reso * band
    band += f * high; low += f * band
    out[i] = low * Math.min(1, i / (attack * R)) * (1 - k) ** curve * gain
  }
  return out
}
/** High-passed noise: cracks, snares, cymbals, blades. */
function hiss(sec, cut, gain = 1, attack = 0.001, curve = 3) {
  const out = buf(sec); let low = 0; const f = 1 - Math.exp(-TAU * cut / R)
  for (let i = 0; i < out.length; i++) {
    const v = rnd(); low += f * (v - low)
    out[i] = (v - low) * Math.min(1, i / (attack * R)) * (1 - i / out.length) ** curve * gain
  }
  return out
}
function tone(sec, from, to, gain = 1, attack = 0.003, curve = 2, parts = [[1, 1]], bend = 1) {
  const out = buf(sec); let p = 0
  for (let i = 0; i < out.length; i++) {
    const k = i / out.length
    p += TAU * from * (to / from) ** (k ** bend) / R
    let v = 0
    for (const [n, a] of parts) v += a * Math.sin(p * n)
    out[i] = v * Math.min(1, i / (attack * R)) * (1 - k) ** curve * gain
  }
  return out
}
function mix(...layers) {
  const parts = layers.map(l => Array.isArray(l) ? [Math.round(l[0] * R), l[1]] : [0, l])
  const out = new Float32Array(Math.max(...parts.map(([d, s]) => d + s.length)))
  for (const [d, s] of parts) for (let i = 0; i < s.length; i++) out[d + i] += s[i]
  return out
}
const scale = (s, g) => s.map(v => v * g)
/** A Kenney recording, resampled by pitch. */
function rec(file, pitch = 1, gain = 1) {
  const raw = execFileSync("ffmpeg", ["-loglevel", "error", "-i", join(SRC, file + ".ogg"), "-ac", "1", "-ar", String(R), "-f", "f32le", "-"], { maxBuffer: 1 << 28 })
  const s = new Float32Array(raw.buffer.slice(raw.byteOffset, raw.byteOffset + (raw.length & ~3)))
  const out = new Float32Array(Math.floor(s.length / pitch))
  let top = 0; for (const v of s) top = Math.max(top, Math.abs(v))
  for (let i = 0; i < out.length; i++) { const x = i * pitch, a = Math.floor(x); out[i] = (s[a] + ((s[a + 1] ?? 0) - s[a]) * (x - a)) / top * gain }
  return out
}
function tail(s, sec, gain) { // short stone-room echo
  const out = mix(s, buf(s.length / R + sec))
  for (const [d, g] of [[0.031, 0.5], [0.047, 0.42], [0.071, 0.34], [0.113, 0.24], [0.167, 0.16], [0.229, 0.1]]) {
    const n = Math.round(d * R); for (let i = 0; i < s.length && i + n < out.length; i++) out[i + n] += s[i] * g * gain
  }
  return out
}
const I = "impact/Audio/impact"
const thump = (g = 1, from = 170, to = 45, sec = 0.22) => tone(sec, from, to, g, 0.001, 2.2, [[1, 1], [2, 0.25]], 0.5)
const BELL = [[1, 1], [2.76, 0.5], [5.4, 0.25], [8.9, 0.1]]
const BRASS = [[1, 1], [2, 0.7], [3, 0.55], [4, 0.35], [5, 0.22], [6, 0.12]]

const SFX = {
  swing1: () => mix(scale(noise(0.2, 700, 3200, 1.6, 0.05, 1.4, 0.35), 1), hiss(0.12, 5000, 0.25, 0.03), [0.05, thump(0.5, 150, 60, 0.12)]),
  swing2: () => mix(noise(0.24, 500, 2300, 1.6, 0.07, 1.4, 0.35), hiss(0.14, 4000, 0.2, 0.04)),
  axe: () => mix(noise(0.3, 260, 1500, 2, 0.1, 1.3, 0.35), [0.09, thump(0.9, 130, 38, 0.3)], [0.1, rec(I + "Metal_heavy_000", 0.8, 0.35)]),
  punch: () => sat(mix(rec(I + "Punch_heavy_001", 1.15, 0.8), thump(0.9, 210, 60, 0.12), hiss(0.04, 3000, 0.4)), 1.8),
  bow: () => mix(rec(I + "Wood_light_002", 1.2, 0.6), tone(0.16, 420, 130, 0.5, 0.001, 3, BRASS), hiss(0.16, 4500, 0.35, 0.01)),
  hit1: () => sat(mix(rec(I + "Punch_medium_002", 1, 0.8), thump(0.8, 190, 55, 0.14), hiss(0.05, 2500, 0.5)), 2),
  hit2: () => sat(mix(rec(I + "Soft_heavy_001", 1.2, 0.8), thump(0.5, 220, 80, 0.09), hiss(0.03, 3500, 0.35)), 2),
  crit: () => sat(mix(rec(I + "Metal_heavy_002", 1.25, 0.6), rec("rpg/knife_slice", 1.1, 0.6), thump(1.1, 240, 45, 0.2), hiss(0.09, 5000, 0.6)), 2),
  bone1: () => sat(mix(rec(I + "Wood_heavy_000", 1.5, 0.8), [0.02, rec(I + "Wood_light_001", 1.3, 0.5)], thump(0.6, 160, 60, 0.12)), 1.6),
  bone2: () => sat(mix(rec(I + "Plank_medium_002", 1.5, 0.8), [0.03, rec(I + "Wood_light_003", 1.1, 0.5)], thump(0.6, 150, 55, 0.12)), 1.6),
  bone3: () => sat(mix(rec(I + "Wood_medium_003", 1.3, 0.8), [0.025, rec(I + "Wood_light_000", 1.5, 0.5)], thump(0.6, 170, 60, 0.12)), 1.6),
  ice: () => tail(mix(rec(I + "Glass_heavy_001", 1, 0.8), rec(I + "Glass_medium_002", 1.4, 0.5), hiss(0.35, 6000, 0.3), thump(0.7, 140, 50)), 0.3, 0.7),
  dash: () => mix(noise(0.26, 400, 3800, 2, 0.05, 1.6, 0.4), [0.02, thump(0.5, 110, 50, 0.16)]),
  slam: () => tail(sat(mix(rec(I + "Plate_heavy_001", 0.6, 0.7), thump(1.6, 120, 28, 0.6), noise(0.5, 1800, 120, 1.2)), 2), 0.35, 0.6),
  quake: () => tail(sat(mix(rec(I + "Mining_001", 0.5, 0.8), thump(1.5, 95, 26, 0.7), noise(0.7, 900, 70, 1.6, 0.002, 2)), 2), 0.35, 0.6),
  bell: () => tail(mix(rec(I + "Bell_heavy_001", 0.45, 1), thump(1.2, 80, 30, 0.9), [0.0, tone(2.2, 73.4, 73.4, 0.4, 0.05, 1.5, BRASS)]), 0.4, 0.7),
  hurt: () => sat(mix(rec(I + "Punch_heavy_002", 0.8, 1), thump(1.2, 130, 35, 0.3), noise(0.2, 1200, 200, 1)), 2),
  block: () => tail(mix(rec(I + "Plate_medium_002", 0.9, 0.9), rec(I + "Metal_heavy_003", 1, 0.4), thump(0.7)), 0.25, 0.6),
  fire: () => sat(mix(noise(0.34, 2400, 320, 2.2, 0.008, 2, 0.5), thump(0.7, 190, 60, 0.18), hiss(0.2, 3000, 0.25, 0.01)), 1.6),
  blast: () => sat(mix(noise(0.32, 2600, 160, 2, 0.001, 2.6), thump(1.2, 170, 42, 0.26), hiss(0.06, 2500, 0.6)), 2.2),
  boom: () => tail(sat(mix(noise(0.8, 2200, 70, 2.4, 0.001, 2.4), thump(1.9, 130, 26, 0.75), hiss(0.1, 2000, 0.8)), 2.4), 0.4, 0.6),
  zap: () => sat(mix(hiss(0.05, 3000, 1.4), [0.03, hiss(0.04, 4000, 0.9)], [0.07, hiss(0.12, 3500, 0.8)], tone(0.2, 1900, 120, 0.6, 0.001, 2.5, BRASS), thump(0.6, 160, 50, 0.16)), 2.4),
  star: () => tail(sat(mix(hiss(0.12, 3000, 1.2), noise(0.6, 3500, 110, 2, 0.001, 2.4), thump(1.7, 150, 30, 0.55), tone(0.4, 1500, 200, 0.35, 0.001, 2, BELL)), 2.2), 0.35, 0.6),
  cast: () => mix(noise(0.36, 500, 4200, 1.3, 0.16, 1.2, 0.3), tone(0.34, 150, 420, 0.35, 0.12, 1.2, BRASS)),
  blink: () => mix(tone(0.26, 240, 1500, 0.4, 0.01, 1.4, BRASS), hiss(0.22, 3500, 0.5, 0.05), [0.12, thump(0.8, 160, 45, 0.2)]),
  ward: () => mix(noise(0.8, 500, 2600, 1.6, 0.15, 1.3, 0.25), tone(0.7, 110, 165, 0.3, 0.1, 1.3, BRASS)),
  rage: () => tail(sat(mix(tone(0.9, 98, 62, 1, 0.03, 1.2, [[1, 1], [1.5, 0.7], [2, 0.8], [3, 0.6], [5, 0.4]]), noise(0.7, 900, 250, 1, 0.05, 1.5), thump(1.2, 120, 35, 0.4)), 2.5), 0.3, 0.5),
  raise: () => tail(mix(tone(0.7, 82, 165, 0.6, 0.15, 1.2, BRASS), noise(0.5, 300, 1500, 1.2, 0.1, 1.5), [0.05, rec(I + "Wood_medium_001", 0.8, 0.5)]), 0.3, 0.5),
  pickup: () => tone(0.08, 740, 1110, 0.4, 0.002, 1.6, [[1, 1], [2, 0.3]]),
  level: () => tail(mix(tone(0.9, 293.7, 293.7, 0.5, 0.002, 2, BRASS), [0.09, tone(0.9, 440, 440, 0.5, 0.002, 2, BRASS)], [0.18, tone(1.2, 587.3, 587.3, 0.6, 0.002, 1.8, BRASS)], thump(1, 130, 45, 0.3)), 0.3, 0.5),
  win: () => tail(mix(...[293.7, 370, 440, 587.3].map((f, i) => [0.17 * i, tone(1.8, f, f, 0.45, 0.004, 1.6, BRASS)]), ...[0, 0.17, 0.34, 0.51].map(t => [t, thump(1.1, 110, 40, 0.35)])), 0.4, 0.5),
  lose: () => tail(mix(...[146.8, 138.6, 110].map((f, i) => [0.4 * i, tone(1.9, f, f * 0.98, 0.5, 0.02, 1.5, BRASS)]), thump(1.4, 80, 28, 0.9)), 0.4, 0.5),
  tap: () => rec(I + "Mining_003", 1.6, 0.4), open: () => rec("rpg/book_flip_1", 1, 0.8), equip: () => mix(rec("rpg/metal_latch", 1, 0.9), thump(0.4, 160, 70, 0.1)), loot: () => rec("rpg/handle_coins", 0.9, 1),
}

// --- music -------------------------------------------------------------------
// D minor. The fight tracks run on war drums, a sawtooth bass ostinato, short strings and low brass.
const hz = n => 440 * 2 ** ((n - 69) / 12)
const cache = new Map()
const once = (key, make) => { if (!cache.has(key)) cache.set(key, make()); return cache.get(key) }
function saw(sec, note, cutFrom, cutTo, gain, attack, curve, detune = 0.004) {
  return once(["saw", sec, note, cutFrom, cutTo, gain, attack, curve].join(), () => {
    const out = buf(sec), f = hz(note); let a = 0, b = 0, c = 0.3, l1 = 0, l2 = 0
    for (let i = 0; i < out.length; i++) {
      const k = i / out.length
      a = (a + f / R) % 1; b = (b + f * (1 + detune) / R) % 1; c = (c + f * (1 - detune) / R) % 1
      const g = 1 - Math.exp(-TAU * cutFrom * (cutTo / cutFrom) ** k / R)
      l1 += g * ((a + b + c) * 2 / 3 - 1 - l1); l2 += g * (l1 - l2)
      out[i] = l2 * Math.min(1, i / (attack * R)) * (1 - k) ** curve * gain
    }
    return out
  })
}
const DRUM = {
  taiko: () => sat(mix(tone(0.55, 105, 44, 1.5, 0.001, 2.4, [[1, 1], [1.6, 0.35], [2.4, 0.15]], 0.4), noise(0.09, 1500, 300, 0.9)), 1.7),
  tom: () => sat(mix(tone(0.32, 170, 82, 1.2, 0.001, 2.6, [[1, 1], [1.6, 0.3]], 0.4), noise(0.05, 2200, 600, 0.7)), 1.5),
  snare: () => sat(mix(hiss(0.17, 1800, 0.9), tone(0.1, 210, 160, 0.8, 0.001, 2)), 1.6),
  tick: () => hiss(0.045, 7000, 0.6), crash: () => hiss(1.8, 4500, 0.55, 0.002, 2.6),
}
function song({ bpm, bars, chords, boss }) {
  const step = 60 / bpm / 4, out = new Float32Array(Math.round(bars * 16 * step * R)), wet = new Float32Array(out.length)
  const put = (at, s, g, send = 0) => {
    const from = Math.round(at * step * R)
    for (let i = 0; i < s.length; i++) { const j = (from + i) % out.length; out[j] += s[i] * g; if (send) wet[j] += s[i] * g * send }
  }
  const drum = (n, at, g, send = 0.15) => put(at, once(n, DRUM[n]), g, send)
  const beat = boss ? "T.tT..T.T.tTs.tt" : "T..t..T.s..t..tt"
  const fill = boss ? "TtTtTtTtsstssTTT" : "T..t..T.s.tts.TT"
  const riff = boss ? [0, 0, 12, 0, 0, 10, 0, 0, 0, 0, 12, 0, 7, 0, 8, 7] : [0, null, 0, 0, null, 0, 12, null, 0, null, 0, 0, null, 10, 7, null]
  for (let b = 0; b < bars; b++) {
    const [root, third, fifth] = chords[b % chords.length], part = Math.floor(b / 4) % 4, at = b * 16
    const line = b % 4 === 3 ? fill : beat
    for (let i = 0; i < 16; i++) {
      const c = line[i], swing = 0.9 + 0.1 * rnd()
      if (c === "T") drum("taiko", at + i, 0.62 * swing)
      if (c === "t") drum("tom", at + i, 0.4 * swing)
      if (c === "s") drum("snare", at + i, 0.42 * swing, 0.3)
      if (part > 0 || boss) drum("tick", at + i, i % 4 === 2 ? 0.2 : 0.1, 0)
      if (riff[i] !== null) put(at + i, saw(step * 1.5, root - 12 + riff[i], boss ? 1900 : 1300, 300, 0.75, 0.003, 1.2), 0.34)
      // Short strings carry the drive from the second part on.
      if (part !== 0 || boss) {
        const n = [root + 12, third + 12, fifth + 12, third + 12][i % 4] + (part === 3 ? 12 : 0)
        put(at + i, saw(step * 1.1, n, 3200, 900, 0.5, 0.004, 1.6), i % 4 === 0 ? 0.17 : 0.11, 0.35)
      }
    }
    if (b % 4 === 0) drum("crash", at, 0.3, 0.3)
    // Low brass holds the harmony; in the loud parts it stabs.
    for (const n of [root, fifth, third + 12]) {
      put(at, saw(step * 15, n, 500, 900, 0.5, 0.12, 0.5), part >= 2 || boss ? 0.13 : 0.08, 0.4)
      if (part >= 2 || boss) for (const i of [0, 6, 12]) put(at + i, saw(step * 2.6, n + 12, 2400, 500, 0.6, 0.006, 1.6), 0.1, 0.4)
    }
    if (part === 2 || part === 3) {
      const tune = [[0, 74, 6], [6, 77, 4], [10, 76, 6], [16, 74, 4], [20, 70, 4], [24, 69, 8], [32, 74, 6], [38, 77, 4], [42, 81, 6], [48, 79, 6], [54, 77, 4], [58, 76, 6]]
      for (const [s, n, len] of tune) if (Math.floor(s / 16) === b % 4) put(at + s % 16, saw(step * len * 1.1, n, 1500, 2600, 0.6, 0.03, 0.7, 0.007), boss ? 0.15 : 0.13, 0.6)
    }
  }
  return room(out, wet)
}
function calm() { // graveyard at rest: menus
  const step = 0.25, bars = 8, out = new Float32Array(Math.round(bars * 16 * step * R)), wet = new Float32Array(out.length)
  const put = (at, s, g, send) => { const from = Math.round(at * step * R); for (let i = 0; i < s.length; i++) { const j = (from + i) % out.length; out[j] += s[i] * g; wet[j] += s[i] * g * send } }
  const chords = [[38, 45, 53], [34, 41, 50], [36, 43, 51], [33, 40, 49]]
  for (let b = 0; b < bars; b++) {
    const c = chords[Math.floor(b / 2)]
    if (b % 2 === 0) for (const n of c) put(b * 16, saw(step * 36, n + 12, 260, 520, 0.6, 2.2, 0.8), 0.16, 0.5)
    put(b * 16, once("taiko", DRUM.taiko), 0.3, 0.6); put(b * 16 + 3, once("taiko", DRUM.taiko), 0.16, 0.6)
    const n = [74, 77, 76, 69, 70, 74, 72, 73][b]
    put(b * 16 + 4, once("bell" + n, () => tone(3.4, hz(n), hz(n), 0.4, 0.003, 3, BELL)), 0.24, 0.7)
    put(b * 16 + 10, once("bell" + (n - 5), () => tone(3, hz(n - 5), hz(n - 5), 0.4, 0.003, 3, BELL)), 0.14, 0.7)
  }
  return room(out, wet)
}
function room(dry, wet) { // four combs that wrap round, so the loop stays seamless
  const n = dry.length, sum = new Float32Array(n)
  for (const [d, g] of [[0.0297, 0.8], [0.0371, 0.78], [0.0411, 0.76], [0.0437, 0.74]]) {
    const len = Math.round(d * R), line = new Float32Array(n); let low = 0
    for (let pass = 0; pass < 2; pass++) for (let i = 0; i < n; i++) { low += 0.45 * (line[(i - len + n) % n] - low); line[i] = wet[i] + low * g }
    for (let i = 0; i < n; i++) sum[i] += line[i] * 0.25
  }
  return dry.map((v, i) => Math.tanh((v + sum[i] * 0.55) * 1.15))
}
const FIGHT = [[38, 41, 45], [38, 41, 45], [34, 38, 41], [36, 40, 43], [38, 41, 45], [31, 34, 38], [34, 38, 41], [33, 37, 40]]
const BOSS = [[38, 41, 45], [38, 41, 45], [39, 43, 46], [37, 40, 44], [38, 41, 45], [34, 38, 41], [31, 34, 38], [33, 37, 40]]
const MUSIC = {
  music_night: calm,
  music_fight: () => song({ bpm: 132, bars: 32, chords: FIGHT, boss: false }),
  music_boss: () => song({ bpm: 152, bars: 32, chords: BOSS, boss: true }),
}

mkdirSync(OUT, { recursive: true })
const report = []
for (const [name, make] of Object.entries({ ...SFX, ...MUSIC })) {
  const s = make(); let top = 0, sum = 0
  for (const v of s) { top = Math.max(top, Math.abs(v)); sum += v * v }
  const goal = name in MUSIC ? 0.8 : 0.92, wav = Buffer.alloc(44 + s.length * 2)
  wav.write("RIFF", 0); wav.writeUInt32LE(36 + s.length * 2, 4); wav.write("WAVEfmt ", 8); wav.writeUInt32LE(16, 16); wav.writeUInt16LE(1, 20); wav.writeUInt16LE(1, 22)
  wav.writeUInt32LE(R, 24); wav.writeUInt32LE(R * 2, 28); wav.writeUInt16LE(2, 32); wav.writeUInt16LE(16, 34); wav.write("data", 36); wav.writeUInt32LE(s.length * 2, 40)
  for (let i = 0; i < s.length; i++) wav.writeInt16LE(Math.round(s[i] / top * goal * 32767), 44 + i * 2)
  const path = join(tmpdir(), "snd_" + name + ".wav")
  writeFileSync(path, wav)
  execFileSync("ffmpeg", ["-y", "-loglevel", "error", "-i", path, "-c:a", "libvorbis", "-q:a", name in MUSIC ? "3" : "4", join(OUT, name + ".ogg")])
  rmSync(path)
  report.push(`${name} ${(s.length / R).toFixed(2)}s rms ${(20 * Math.log10(Math.sqrt(sum / s.length) / top * goal)).toFixed(1)}dB`)
}
console.log(report.join("\n"))
