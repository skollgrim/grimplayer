import QtQuick
import QtTest
import "../../" as Plugin

// The music folder is edited in a real TextInput so the caret, selection,
// paste and the tilde key all come from Qt rather than a hand-written keymap.
// What is worth pinning here is that the input is wired to the shared draft:
// typing and pasting change the draft, and changes made through the panel's
// fallback keymap change the text and caret the native editor shows.
TestCase {
    id: test
    name: "SettingsEditor"

    Plugin.GrimPlayerConfig { id: config }

    Plugin.GrimPlayerSettings {
        id: card
        width: 700
        height: 700
        config: config
        // The card normally gets its palette from the panel. Giving the test a
        // small one of its own keeps the colour bindings from warning about a
        // missing shell singleton.
        theme: QtObject {
            property color background: "#181825"
            property color foreground: "#cdd6f4"
            property color muted: "#a6adc8"
            property color accent: "#89b4fa"
            property color selectedFill: "#282738"
        }
    }

    function entryFor(key) {
        var list = config.entries
        for (var i = 0; i < list.length; i++)
            if (list[i].key === key) return list[i]
        return null
    }

    function flatIndexFor(key) {
        for (var i = 0; i < config.visibleEntries.length; i++)
            if (config.visibleEntries[i].key === key) return i
        return -1
    }

    function init() {
        config.reset()
        card.index = 0
        card.editMode = false
    }

    function test_text_row_shows_a_native_editor() {
        var e = entryFor("musicDir")
        verify(e !== null)

        config.beginTextEdit(e)
        card.editMode = true

        var input = findChild(card, "draftInput")
        verify(input !== null, "the card has no text input")
        // qmltestrunner has no window, so an item's effective `visible` stays
        // false even when every binding says the editor is live. editorActive
        // is the binding itself, which is what this test can check.
        tryCompare(input, "editorActive", true)
        verify(input.cursorVisible, "the caret should be visible")
        verify(input.selectByMouse, "the path should be selectable")
        compare(input.text, config.textEditDraft)
        compare(input.cursorPosition, config.textEditCaret)
        compare(input.parent.objectName, "valueText")

        // Assigning text is what typing and pasting do to a TextInput. Mirroring
        // the draft back must not drag the caret to where it was before the
        // keystroke: Qt has already advanced it to the end of the new text.
        input.text = config.textEditDraft + "/x"
        compare(input.cursorPosition, input.text.length)
        compare(config.textEditCaret, input.text.length)

        // A tilde is an ordinary character there, not a key the panel must map.
        input.text = "/home/grim/~/Music"
        compare(config.textEditDraft, "/home/grim/~/Music")

        // The native caret is mirrored into the shared draft index, so the
        // fallback keymap would keep editing wherever the pointer put it.
        input.cursorPosition = 5
        compare(config.textEditCaret, 5)

        // Ctrl+A clears through the config; the input must show the empty draft
        // rather than keeping the text it had before the clear.
        config.textClear()
        compare(input.text, "")

        // The other direction: a keystroke that reached the panel's fallback
        // handler has to appear in the editor too.
        config.textKeyStroke("~/Music")
        compare(input.text, "~/Music")
        compare(input.cursorPosition, "~/Music".length)

        config.textMoveCaret(-2)
        compare(input.cursorPosition, "~/Music".length - 2)

        card.editMode = false
        tryCompare(input, "editorActive", false)
    }

    function test_clicking_a_slider_closes_the_old_text_draft_first() {
        var textEntry = entryFor("musicDir")
        var sliderEntry = entryFor("uiScale")
        verify(textEntry !== null && sliderEntry !== null)

        config.beginTextEdit(textEntry)
        card.editMode = true
        compare(config.textEditKey, "musicDir")

        var calls = []
        card.indexRequested.connect(function (i) { calls.push(["index", i]) })
        card.editModeRequested.connect(function (on) { calls.push(["edit", on]) })

        var track = findChild(card, "sliderTrack-uiScale")
        verify(track !== null, "the uiScale row has no slider track")
        track.pick(0)

        // caretAt() requests the new row and leaves edit mode in one step, so
        // the panel's edit-mode handler commits the draft while `textEditKey`
        // still names the row that was being typed into.
        verify(calls.length >= 2, "the slider did not ask the panel to move")
        compare(calls[0][0], "index")
        verify(typeof calls[0][1] === "number", "no caret index was requested")
        compare(calls[1][0], "edit")
        compare(calls[1][1], false)

        card.editMode = false
    }

    // Every numeric row shares one slider. Its knob has to sit on a different
    // pixel for every rung, including the first two and last two: clamping a
    // 12px knob to the track ends used to park 6px and 8px (or 26px and 28px)
    // on the same spot even while the value changed. A click at the knob's
    // centre must pick the rung the knob is showing.
    function test_every_slider_rung_has_its_own_handle_position() {
        var checked = 0
        for (var s = 0; s < config.entries.length; s++) {
            var e = config.entries[s]
            if (!config.isSlider(e)) continue
            var idx = flatIndexFor(e.key)
            verify(idx >= 0, e.key + " is not a visible row")
            card.index = idx
            card.editMode = true
            wait(50)

            var track = findChild(card, "sliderTrack-" + e.key)
            var knob = findChild(card, "sliderHandle-" + e.key)
            var fill = findChild(card, "sliderFill-" + e.key)
            verify(track !== null, e.key + " has no slider track")
            verify(knob !== null, e.key + " has no slider handle")
            verify(fill !== null, e.key + " has no slider fill")
            var travel = knob.parent.width - knob.width
            verify(travel > 0, e.key + " has no room for the knob to travel")

            var previous = -1
            for (var i = 0; i < e.options.length; i++) {
                config.assign(e, e.options[i])
                wait(0)
                var centre = knob.x + knob.width / 2
                var expected = knob.width / 2
                    + travel * i / (e.options.length - 1)
                verify(knob.x > previous,
                    e.key + " rung " + i + " did not move the handle")
                verify(Math.abs(centre - expected) < 0.5,
                    e.key + " rung " + i + " is off its step")
                verify(Math.abs(fill.width - centre) < 0.5,
                    e.key + " rung " + i + " fill does not end at the handle")
                previous = knob.x
                if (config.isActive(e)) {
                    track.pick(centre)
                    compare(config.valueFor(e), e.options[i],
                        e.key + " centre click picked the wrong rung")
                }
            }
            checked++
        }
        verify(checked > 10, "only " + checked + " sliders were checked")
    }

    // A named choice is drawn in full: one segment per option. Picking one
    // moves the caret through the panel's path and assigns the value, the way a
    // click does. That is the point of showing them -- choosing stops being a
    // cycle through words you cannot see.
    function test_choice_row_shows_every_option() {
        var idx = flatIndexFor("keyboardStyle")
        verify(idx >= 0, "keyboardStyle should be in the visible list")
        card.index = idx
        wait(50)
        compare(card.categoryIndex, config.tabOf(idx))

        var e = entryFor("keyboardStyle")
        for (var i = 0; i < e.options.length; i++) {
            verify(findChild(card, "choiceSegment-keyboardStyle-" + i) !== null,
                "option " + i + " has no segment")
        }

        var calls = []
        card.indexRequested.connect(function (i) { calls.push(i) })
        compare(config.keyboardStyle, "find")
        var vim = findChild(card, "choiceSegment-keyboardStyle-1")
        verify(vim !== null)
        vim.pick()
        compare(config.keyboardStyle, "vim")
        verify(calls.length >= 1, "picking should move the caret to the row")
        compare(calls[0], idx)
    }

    // A multi-select row reuses the same track of segments, but every lit piece
    // is filled rather than one held choice: the four caption details are all
    // visible at once and each can be turned off without touching the rest.
    function test_multi_row_lights_every_chosen_option() {
        config.reset()
        var idx = flatIndexFor("albumInfoParts")
        verify(idx >= 0, "albumInfoParts should be in the visible list")
        card.index = idx
        card.editMode = false
        wait(50)

        var segs = []
        for (var i = 0; i < 4; i++) {
            var area = findChild(card, "choiceSegment-albumInfoParts-" + i)
            verify(area !== null, "option " + i + " has no segment")
            segs.push(area.parent)
        }
        // The resting set lights all four; the value text repeats none of them.
        for (var j = 0; j < segs.length; j++)
            compare(segs[j].on, true, "segment " + j + " should start lit")
        var track = findChild(card, "choiceTrack-albumInfoParts")
        verify(track !== null, "the row has no segment track")
        var value = findChild(track.parent, "valueText")
        verify(value !== null, "the row has no single value text")
        compare(value.visible, false,
            "a multi row spells its options out instead of printing one word")

        var year = findChild(card, "choiceSegment-albumInfoParts-2")
        year.pick()
        compare(config.albumInfoParts, ["artist", "title", "duration"])
        compare(segs[2].on, false, "picking a lit piece should darken it")
        wait(0)
        compare(segs[2].on, false)

        year.pick()
        compare(config.albumInfoParts, ["artist", "title", "year", "duration"])
        compare(segs[2].on, true)
    }

    // The panel's fallback keymap moves an attention cursor across the segments
    // and toggles the one it lands on, keeping edit mode open for further lights.
    function test_multi_row_keyboard_walks_and_toggles_segments() {
        config.reset()
        config.togglePart(entryFor("albumInfoParts"), "artist")
        compare(config.albumInfoParts, ["title", "year", "duration"])
        card.index = flatIndexFor("albumInfoParts")
        card.editMode = true
        card.partIndex = 0
        wait(50)

        compare(card.partIndex, 0)
        card.movePart(1)
        compare(card.partIndex, 1)
        card.movePart(2)
        compare(card.partIndex, 3, "the cursor stops on the last segment")
        card.movePart(1)
        compare(card.partIndex, 3)

        // Segment 3 is Length, which is lit; Enter turns it off and leaves the
        // caret where it is so another light can be changed without reopening.
        card.togglePart()
        compare(config.albumInfoParts, ["title", "year"])
        compare(card.editMode, true)
        compare(card.partIndex, 3)

        card.movePart(-1)
        card.togglePart()
        compare(config.albumInfoParts, ["title"])
        compare(card.editMode, true)
    }

    // Switches are choices too: both states are on screen, off first and on last
    // rather than one word that hides its alternative.
    function test_a_switch_draws_both_states() {
        var idx = flatIndexFor("wrapAround")
        verify(idx >= 0)
        card.index = idx
        wait(50)

        verify(findChild(card, "choiceSegment-wrapAround-0") !== null)
        var off = findChild(card, "choiceSegment-wrapAround-0")
        verify(off !== null)
        var on = findChild(card, "choiceSegment-wrapAround-1")
        verify(on !== null)
        off.pick()
        compare(config.wrapAround, false)
        on.pick()
        compare(config.wrapAround, true)
    }

    function test_native_editor_forwards_only_command_keys() {
        var forwarded = []
        card.keyForwarded.connect(function (event) { forwarded.push(event.key) })

        var up = { key: Qt.Key_Up, modifiers: 0, text: "", accepted: false }
        verify(card.forwardKey(up), "Up should leave the text editor")
        verify(up.accepted, "a forwarded key must not also reach the TextInput")

        var altK = { key: Qt.Key_K, modifiers: Qt.AltModifier, text: "k", accepted: false }
        verify(card.forwardKey(altK), "Alt+K should leave the text editor")
        verify(altK.accepted, "an Alt chord must not insert its character")

        var altL = { key: Qt.Key_L, modifiers: Qt.AltModifier, text: "l", accepted: false }
        verify(!card.forwardKey(altL), "a retired Alt chord should stay in the text editor")
        verify(!altL.accepted, "a key the panel ignores must not be swallowed")

        var ctrlUp = { key: Qt.Key_Up, modifiers: Qt.ControlModifier, text: "", accepted: false }
        verify(card.forwardKey(ctrlUp), "Ctrl+Up should keep its transport meaning")

        var letter = { key: Qt.Key_A, modifiers: 0, text: "a", accepted: false }
        verify(!card.forwardKey(letter), "typing must stay in the TextInput")
        verify(!letter.accepted)

        var paste = { key: Qt.Key_V, modifiers: Qt.ControlModifier, text: "", accepted: false }
        verify(!card.forwardKey(paste), "native Ctrl+V must remain native")

        compare(forwarded.length, 3)
        compare(forwarded[0], Qt.Key_Up)
        compare(forwarded[1], Qt.Key_K)
        compare(forwarded[2], Qt.Key_Up)
    }
}
