#!/usr/bin/env node
// Guards the wiring between CoverArt's palette property and the panel's
// handler. The pair is easy to break silently: rename or replace the property
// and the Connections handler stops matching, so the colours are never
// claimed, the decision stays on hold forever, and adaptive colouring simply
// does nothing while every unit test still passes.
//   node extras/test-adaptive-wiring.js
"use strict"

const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")

const root = path.join(__dirname, "..")
const cover = fs.readFileSync(path.join(root, "CoverArt.qml"), "utf8")
const player = fs.readFileSync(path.join(root, "GrimPlayer.qml"), "utf8")

let failed = 0
function check(name, fn) {
    try {
        fn()
        console.log("ok   " + name)
    } catch (err) {
        failed++
        console.log("FAIL " + name + "\n     " + err.message)
    }
}

// The property the panel reads, and the notify signal QML generates for it.
check("CoverArt exposes coverColors as a property", () => {
    assert.match(cover, /\bproperty\s+[\w<>]+\s+coverColors\b/,
        "coverColors must be a declared property so it has a change signal")
})

check("the panel listens for coverColorsChanged", () => {
    const block = player.match(/Connections\s*\{[^}]*?target:\s*cover[\s\S]*?\n    \}/)
    assert.ok(block, "a Connections block targeting cover must exist")
    assert.match(block[0], /function\s+onCoverColorsChanged\s*\(/,
        "the handler must match coverColors' generated notify signal")
})

check("the panel does not listen for the old paletteChanged signal", () => {
    // There is no `palette` property on CoverArt; a handler for it never runs.
    assert.doesNotMatch(player, /function\s+onPaletteChanged\s*\(/,
        "onPaletteChanged never fires because CoverArt has no palette property")
})

if (failed > 0) {
    console.log("\n" + failed + " failed")
    process.exit(1)
}
console.log("\nall passed")
