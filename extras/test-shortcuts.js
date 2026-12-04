// Key shapes for the four sizing chords, without a keyboard in the loop.
// The values are the Qt key codes the Shortcuts module compares against.
const assert = require('node:assert/strict')
const Shortcuts = require('../Shortcuts.js')

const { KeyEqual, KeyPlus, KeyMinus, KeyUnderscore, KeyQuestion, KeySlash } = Shortcuts

function check(name, fn) {
    try {
        fn()
        console.log("ok   " + name)
    } catch (err) {
        console.error("not ok " + name + "\n" + err.stack)
        process.exitCode = 1
    }
}

check("US: unshifted = and - size the text", () => {
    assert.equal(Shortcuts.isTextSizeUp(false, KeyEqual, "="), true)
    assert.equal(Shortcuts.isTextSizeDown(false, KeyMinus, "-"), true)
    assert.equal(Shortcuts.isCoverSizeUp(false, KeyEqual, "="), false)
    assert.equal(Shortcuts.isCoverSizeDown(false, KeyMinus, "-"), false)
})

check("US: Shift+= and Shift+- size the cover", () => {
    assert.equal(Shortcuts.isCoverSizeUp(true, KeyEqual, "+"), true)
    assert.equal(Shortcuts.isCoverSizeDown(true, KeyMinus, "_"), true)
    assert.equal(Shortcuts.isTextSizeUp(true, KeyEqual, "+"), false,
        "the plus glyph belongs to cover size, not text")
    assert.equal(Shortcuts.isTextSizeDown(true, KeyMinus, "_"), false)
})

check("Norwegian: Shift+= still sizes the text", () => {
    assert.equal(Shortcuts.isTextSizeUp(true, KeyEqual, "="), true)
    assert.equal(Shortcuts.isCoverSizeUp(true, KeyEqual, "="), false)
    assert.equal(Shortcuts.isSizingKey(true, KeyEqual, "="), true)
})

check("Norwegian: the shifted plus and minus keys size the cover", () => {
    assert.equal(Shortcuts.isCoverSizeUp(true, KeyQuestion, "?"), true)
    assert.equal(Shortcuts.isCoverSizeDown(true, KeyUnderscore, "_"), true)
    assert.equal(Shortcuts.isTextSizeUp(true, KeyQuestion, "?"), false)
    assert.equal(Shortcuts.isTextSizeDown(true, KeyUnderscore, "_"), false)
})

check("Norwegian: the bare plus key sizes the text", () => {
    assert.equal(Shortcuts.isTextSizeUp(false, KeyPlus, "+"), true)
    assert.equal(Shortcuts.isCoverSizeUp(false, KeyPlus, "+"), false)
})

check("a layout reporting bare - for Shift+- still sizes the cover", () => {
    assert.equal(Shortcuts.isCoverSizeDown(true, KeyMinus, "-"), true)
    assert.equal(Shortcuts.isTextSizeDown(true, KeyMinus, "-"), false)
})

check("plain ? is not a sizing chord", () => {
    // It opens the help instead; only the Alt+Shift form is a cover key.
    assert.equal(Shortcuts.isCoverSizeUp(false, KeyQuestion, "?"), false)
    assert.equal(Shortcuts.isSizingKey(false, KeyQuestion, "?"), false)
})

check("US Shift+/ is not the cover chord", () => {
    // On US, ? comes from the slash key. Norwegian reaches the same glyph on
    // the plus key (KeyQuestion); only that shape is a cover chord.
    assert.equal(Shortcuts.isCoverSizeUp(true, KeySlash, "?"), false)
    assert.equal(Shortcuts.isSizingKey(true, KeySlash, "?"), false)
})

check("every chord is recognised as a sizing key", () => {
    assert.equal(Shortcuts.isSizingKey(false, KeyEqual, "="), true)
    assert.equal(Shortcuts.isSizingKey(false, KeyPlus, "+"), true)
    assert.equal(Shortcuts.isSizingKey(false, KeyMinus, "-"), true)
    assert.equal(Shortcuts.isSizingKey(true, KeyEqual, "+"), true)
    assert.equal(Shortcuts.isSizingKey(true, KeyMinus, "_"), true)
    assert.equal(Shortcuts.isSizingKey(true, KeyQuestion, "?"), true)
    assert.equal(Shortcuts.isSizingKey(true, KeyUnderscore, "_"), true)
})

if (process.exitCode) console.error("shortcut checks failed")
else console.log("all passed")
