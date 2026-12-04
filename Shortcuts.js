// The plus/minus chords, in one place.
//
// Both text size and cover size ride on the same physical keys, so the two
// handlers -- the window-wide key catcher and the settings card's text editor --
// must agree on which chord means which action. The split is by the character
// the layout produces, not by key code alone:
//
//   US:          '=' (unshifted) -> text,  Shift+'=' ('+') -> cover
//   Norwegian:   Shift+'=' ('=') -> text,  Shift+'+' ('?') -> cover
//   both:        '-' (unshifted) -> text,  Shift+'-' ('_') -> cover
//
// A plain '?' still belongs to the key reference. With Alt held it becomes a
// cover chord only when it arrives on the plus key (Norwegian Shift+plus); the
// US Shift+/ spelling is left alone so it cannot resize the cover by accident.
// The caller owns the Alt check. Kept in a plain JS file so
// extras/test-shortcuts.js can exercise every layout shape without a
// compositor or a live keyboard.

// Qt's key codes are stable across the Qt versions this plugin runs on.
var KeyEqual = 61
var KeyPlus = 43
var KeyMinus = 45
var KeyUnderscore = 95
var KeyQuestion = 63
var KeySlash = 47

// Alt+= raises text size. US produces '=' unshifted; Norwegian needs a
// physical Shift for the same glyph. Norwegian also has an unshifted '+' key,
// which is its '='-shaped step for text. The '?' glyph belongs to cover size.
function isTextSizeUp(shift, key, text) {
    if (text === "?" || (shift && text === "+")) return false
    return key === KeyEqual || key === KeyPlus || text === "+" || text === "="
}

// Alt+- lowers text size. '_' is the cover glyph, and a shifted '-' is the
// cover chord on layouts that report the minus key without the underscore glyph.
function isTextSizeDown(shift, key, text) {
    if (text === "_") return false
    if (shift && key === KeyMinus) return false
    return key === KeyMinus || text === "-"
}

// Alt+Shift++ raises cover size. Read the produced character as well as the key
// code: US reports '+' on KeyEqual, Norwegian reports '?' on KeyQuestion. A
// plain '?' (US Shift+/ gives KeySlash + '?') is the help key, not cover size.
function isCoverSizeUp(shift, key, text) {
    if (!shift || text === "=") return false
    if (key === KeySlash && text === "?") return false
    return text === "+" || text === "?" || key === KeyPlus || key === KeyQuestion
        || key === KeyEqual
}

// Alt+Shift+- lowers cover size. Most layouts report '_' for the shifted key;
// some still report '-' with the Shift modifier, so accept that too.
function isCoverSizeDown(shift, key, text) {
    return text === "_" || key === KeyUnderscore
        || (shift && key === KeyMinus)
}

// Whether a key belongs to any of the four sizing chords. Used by the settings
// card to hand the event over instead of letting its native editor consume it.
function isSizingKey(shift, key, text) {
    return isTextSizeUp(shift, key, text)
        || isTextSizeDown(shift, key, text)
        || isCoverSizeUp(shift, key, text)
        || isCoverSizeDown(shift, key, text)
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        KeyEqual: KeyEqual,
        KeyPlus: KeyPlus,
        KeyMinus: KeyMinus,
        KeyUnderscore: KeyUnderscore,
        KeyQuestion: KeyQuestion,
        KeySlash: KeySlash,
        isTextSizeUp: isTextSizeUp,
        isTextSizeDown: isTextSizeDown,
        isCoverSizeUp: isCoverSizeUp,
        isCoverSizeDown: isCoverSizeDown,
        isSizingKey: isSizingKey
    }
}
