import QtQuick
import QtTest
import "../../" as Plugin

// Guards the settings schema itself, now that a row is a key plus a list of
// rungs rather than a pair of closures.
//
// The three things this catches are the ones that fail silently: a key with no
// store property behind it (the row would never read or write anything), an
// option whose type does not match the property (applyStored drops it, so the
// setting looks changeable but never survives a restart), and a section tag that
// matches no section (the row would be in the table and on no tab).
//
// It runs against the real GrimPlayerConfig.qml with the stub FileView, so the
// user's own settings.json is neither read nor written.
TestCase {
    id: test
    name: "SettingsSchema"

    Plugin.GrimPlayerConfig { id: config }

    // Every test starts from the code defaults, which is also the state the
    // captured codeDefaults describe.
    function init() {
        config.reset()
    }

    function entryFor(key) {
        for (var i = 0; i < config.entries.length; i++) {
            if (config.entries[i].key === key) return config.entries[i]
        }
        return null
    }

    function test_every_row_names_a_store_property() {
        var valued = 0
        for (var i = 0; i < config.entries.length; i++) {
            var e = config.entries[i]
            // An action row is fired rather than stored, so it has neither.
            if (config.isAction(e)) continue
            valued++
            verify(config.valueFor(e) !== undefined,
                "no stored value behind the row " + e.key)
            verify(config.codeDefaults[e.key] !== undefined,
                "no captured default for the row " + e.key)
        }
        // The store may hold values with no row (the repeat and shuffle modes),
        // but never the other way round: a resolved default per value row, and
        // no entry left without one.
        compare(Object.keys(config.codeDefaults).length, valued)
    }

    function test_action_rows_fire_without_holding_a_value() {
        var e = entryFor("rescanLibrary")
        verify(e !== null, "the rescan action should exist")
        verify(config.isAction(e), "rescan should be an action row")
        verify(config.valueFor(e) === undefined, "an action holds no stored value")
        verify(config.codeDefaults.rescanLibrary === undefined,
            "an action has no captured default")

        var fired = ""
        var firedKey = ""
        config.actionTriggered.connect(function (action, entry) {
            fired = action
            firedKey = entry.key
        })
        config.assign(e, "anything")
        config.triggerAction(e)
        compare(fired, "rescanLibrary")
        compare(firedKey, "rescanLibrary")
        // A value row must stay a value row: it does not fire the action signal.
        fired = ""
        config.triggerAction(entryFor("musicDir"))
        compare(fired, "")
    }

    function test_keys_are_unique() {
        var seen = {}
        for (var i = 0; i < config.entries.length; i++) {
            var key = config.entries[i].key
            verify(!seen[key], "the row " + key + " appears twice")
            seen[key] = true
        }
    }

    function test_every_row_offers_options_or_is_free_text() {
        for (var i = 0; i < config.entries.length; i++) {
            var e = config.entries[i]
            verify((e.options && e.options.length > 0)
                    || config.isText(e) || config.isAction(e),
                e.key + " has no options and is not a text or action row")
            verify(e.label && e.label.length > 0, e.key + " has no label")
            verify(e.hint && e.hint.length > 0, e.key + " has no hint")
        }
    }

    // applyStored accepts a stored value only when its type matches the current
    // one, so an option of the wrong type would make that row forget itself on
    // the next start.
    function test_option_types_match_their_property() {
        for (var i = 0; i < config.entries.length; i++) {
            var e = config.entries[i]
            if (config.isText(e) || config.isAction(e) || config.isMulti(e)) continue
            var current = config.valueFor(e)
            for (var o = 0; o < e.options.length; o++) {
                compare(typeof e.options[o], typeof current,
                    e.key + " offers " + JSON.stringify(e.options[o])
                        + " against a " + typeof current)
            }
        }
    }

    // A file the card wrote must always be able to load back, which is only true
    // while the resting value is one of the rungs on offer.
    function test_every_default_is_an_offered_option() {
        for (var i = 0; i < config.entries.length; i++) {
            var e = config.entries[i]
            if (config.isAction(e)) continue
            var value = config.codeDefaults[e.key]
            if (config.isText(e)) {
                compare(typeof value, "string", e.key + " does not rest at a string")
                compare(value.charAt(0), "/", e.key + " does not rest at an absolute path")
                continue
            }
            if (config.isMulti(e)) {
                verify(Array.isArray(value), e.key + " does not rest at a set")
                for (var m = 0; m < value.length; m++)
                    verify(e.options.indexOf(value[m]) >= 0,
                        e.key + " rests at " + value[m]
                            + ", which it does not offer")
                continue
            }
            verify(e.options.indexOf(value) >= 0,
                e.key + " rests at " + value
                    + ", which it does not offer")
        }
    }

    function test_every_row_lands_in_a_tab() {
        var tags = []
        for (var s = 0; s < config.sections.length; s++) tags.push(config.sections[s].tag)
        for (var i = 0; i < config.entries.length; i++) {
            var e = config.entries[i]
            verify(tags.indexOf(e.section) >= 0,
                e.key + " names the section " + e.section + ", which matches no section")
        }
    }

    // The tabs promise a home for every setting. Pin both the order and the
    // rows whose place is easiest to drift: the folder and keys in General, the
    // strip in Now playing, the browser in Library view, the info text in
    // Album view. The words all share the Karaoke view tab now, the behaviour
    // included, so there is no separate Lyrics tab to fall between.
    function test_tabs_group_settings_by_subject() {
        var order = ["general", "nowPlaying", "cover",
            "library", "album", "karaoke"]
        var names = ["General", "Now playing", "Cover", "Library view",
            "Album view", "Karaoke view"]
        compare(config.sections.length, order.length)
        for (var s = 0; s < order.length; s++) {
            compare(config.sections[s].tag, order[s])
            compare(config.sections[s].name, names[s])
        }

        var homes = {
            musicDir: "general", keyboardStyle: "general", findPlace: "general",
            findScale: "general", uiScale: "general", settingsOpacity: "general",
            adaptiveColors: "general", fetchCovers: "general", lyricsDownloads: "general",
            wrapAround: "general", playingMarker: "library",
            fontSubtitle: "library", albumYears: "library",
            seekThickness: "nowPlaying", stripTopGap: "nowPlaying",
            showNowPlayingBar: "nowPlaying",
            stripLayout: "nowPlaying",
            stripFlag: "nowPlaying",
            stripArtistEmphasis: "nowPlaying",
            stripTitleEmphasis: "nowPlaying",
            iconSize: "nowPlaying", fontTitle: "nowPlaying",
            fontBody: "nowPlaying", stripSeparator: "nowPlaying", seekerStyle: "nowPlaying",
            progressInline: "nowPlaying", fontTime: "nowPlaying",
            coverRoundness: "cover",
            coverGlow: "cover",
            coverBandMode: "library", coverBandAlign: "library",
            coverPadding: "library", coverScale: "library",
            coverBandMinPct: "library",
            albumCoverScale: "album", karaokeCoverScale: "karaoke",
            fontCaption: "album",
            albumInfoParts: "album",
            albumInfoPosition: "album",
            albumInfoSize: "album",
            albumFont: "album", albumTrackSpacing: "album",
            albumLyrics: "album", trackAlign: "album",
            karaokeFollow: "karaoke", karaokeFont: "karaoke", karaokeAlign: "karaoke",
            karaokeLyricsMargin: "karaoke",
            lyricsSpacing: "karaoke", lyricsDim: "karaoke",
            lyricsResume: "karaoke",
            lyricsClickSeek: "karaoke",
            karaokeInfoParts: "karaoke",
            karaokeInfoPosition: "karaoke",
            karaokeInfoSize: "karaoke", karaokeBackgroundScale: "karaoke"
        }
        for (var key in homes) {
            var e = entryFor(key)
            verify(e !== null, "the row " + key + " is missing")
            compare(e.section, homes[key], key + " drifted out of its tab")
        }
    }

    // Karaoke's words keep one vertical margin, applied to the top and bottom
    // together. It starts flush so the words reach the strip the way album
    // view's titles do, and it stays on rungs the card offers.
    function test_karaoke_lyric_margin() {
        var margin = entryFor("karaokeLyricsMargin")
        verify(margin !== null, "karaoke should have a vertical margin row")
        compare(config.codeDefaults.karaokeLyricsMargin, 0)
        compare(config.karaokeLyricsMargin, 0)
        compare(margin.options.indexOf(0) >= 0, true)
        compare(margin.options.indexOf(40) >= 0, true)
        config.applyStored({ karaokeLyricsMargin: 16 })
        compare(config.karaokeLyricsMargin, 16)
        config.applyStored({ karaokeLyricsMargin: -8 })
        compare(config.karaokeLyricsMargin, 16, "an unoffered margin should be ignored")
    }

    // The manual sync offset is gone: synced lyrics still honour an LRC offset
    // tag in the file, but there is no card row or stored choice for shifting
    // the clock by hand.
    function test_sync_offset_row_is_gone() {
        compare(entryFor("lyricsOffset"), null)
        verify(config.codeDefaults.lyricsOffset === undefined,
            "the sync offset should have no captured default")
    }

    // The card used to be opaque with no way to soften it over the panel. It
    // still starts that way, and a stored percentage has to survive validation.
    function test_settings_opacity_starts_opaque_and_round_trips() {
        var e = entryFor("settingsOpacity")
        compare(e.label, "Settings opacity")
        compare(config.codeDefaults.settingsOpacity, 1.0)
        compare(config.settingsOpacity, 1.0)
        config.applyStored({ settingsOpacity: 0.7 })
        compare(config.settingsOpacity, 0.7)
        config.applyStored({ settingsOpacity: "nope" })
        compare(config.settingsOpacity, 0.7, "an invalid value should be ignored")
    }

    // The footer starts on, but can be hidden from the card or Alt+P. Its stored
    // choice must survive, and a value the switch does not offer is ignored.
    function test_now_playing_bar_starts_on_and_round_trips() {
        var e = entryFor("showNowPlayingBar")
        compare(e.label, "Now playing bar")
        compare(config.codeDefaults.showNowPlayingBar, true)
        compare(config.showNowPlayingBar, true)
        config.applyStored({ showNowPlayingBar: false })
        compare(config.showNowPlayingBar, false)
        config.applyStored({ showNowPlayingBar: "nope" })
        compare(config.showNowPlayingBar, false, "an invalid value should be ignored")
    }

    // The strip starts with the title above the artist. A stored one-line choice
    // must survive, and a value the row does not offer is ignored.
    function test_strip_layout_starts_stacked_and_round_trips() {
        var e = entryFor("stripLayout")
        compare(e.label, "Track line")
        compare(config.codeDefaults.stripLayout, "stacked")
        compare(config.stripLayout, "stacked")
        compare(config.optionText(e, "single"), "Artist – Title")
        config.applyStored({ stripLayout: "single" })
        compare(config.stripLayout, "single")
        config.applyStored({ stripLayout: "sideways" })
        compare(config.stripLayout, "single", "an invalid value should be ignored")
    }

    // The strip shows the release's country flag by default. It can be hidden
    // without changing the track, and a stored value the switch does not offer
    // is ignored.
    function test_strip_flag_starts_on_and_round_trips() {
        var e = entryFor("stripFlag")
        compare(e.label, "Country flag")
        compare(config.codeDefaults.stripFlag, true)
        compare(config.stripFlag, true)
        config.applyStored({ stripFlag: false })
        compare(config.stripFlag, false)
        config.applyStored({ stripFlag: "nope" })
        compare(config.stripFlag, false, "an invalid value should be ignored")
    }

    // The one-line track name starts with both halves in the foreground voice.
    // Each row can be muted by itself, and the old Bold names migrate across.
    function test_strip_emphasis_rows_start_on_and_switch_separately() {
        var artist = entryFor("stripArtistEmphasis")
        var title = entryFor("stripTitleEmphasis")
        compare(artist.label, "Artist emphasis")
        compare(title.label, "Title emphasis")
        compare(config.codeDefaults.stripArtistEmphasis, true)
        compare(config.codeDefaults.stripTitleEmphasis, true)
        compare(config.stripArtistEmphasis, true)
        compare(config.stripTitleEmphasis, true)
        config.applyStored({ stripArtistEmphasis: false })
        compare(config.stripArtistEmphasis, false)
        compare(config.stripTitleEmphasis, true, "artist ink should not move the title")
        config.applyStored({ stripTitleEmphasis: false })
        compare(config.stripArtistEmphasis, false)
        compare(config.stripTitleEmphasis, false)
        config.applyStored({ stripArtistEmphasis: "nope" })
        compare(config.stripArtistEmphasis, false, "an invalid value should be ignored")
        config.applyStored({ stripArtistBold: true, stripTitleBold: true })
        compare(config.stripArtistEmphasis, true, "the old artist switch should migrate")
        compare(config.stripTitleEmphasis, true, "the old title switch should migrate")
    }

    // The strip rule shares the pane rules' width but has its own switch, so it
    // starts on for an immediate edge and survives a file written by the card.
    function test_strip_separator_starts_on_and_round_trips() {
        var e = entryFor("stripSeparator")
        compare(e.label, "Strip separator")
        compare(config.codeDefaults.stripSeparator, true)
        compare(config.stripSeparator, true)
        config.applyStored({ stripSeparator: false })
        compare(config.stripSeparator, false)
        config.applyStored({ stripSeparator: "nope" })
        compare(config.stripSeparator, false, "an invalid value should be ignored")
    }

    // Progress inline shares the separator's treatment: it starts on, can be
    // switched off, and ignores a stored value the row does not offer.
    function test_progress_inline_starts_on_and_round_trips() {
        var key = "progressInline"
        compare(config.codeDefaults[key], true, key + " does not start on")
        compare(config.valueFor(entryFor(key)), true, key + " is not on")
        var off = {}
        off[key] = false
        config.applyStored(off)
        compare(config.valueFor(entryFor(key)), false, key + " did not switch off")
        var bad = {}
        bad[key] = "nope"
        config.applyStored(bad)
        compare(config.valueFor(entryFor(key)), false,
            key + " accepted a value it does not offer")
    }

    // The strip's type is three independent sizes. All three are theme
    // offsets; the clock sits directly after Artist size rather than among the
    // progress rows.
    function test_strip_type_rows_are_named_and_grouped() {
        compare(entryFor("fontTitle").label, "Track size")
        compare(entryFor("fontBody").label, "Artist size")
        compare(entryFor("fontTime").label, "Time size")
        var keys = config.arranged().map(function (e) { return e.key })
        compare(keys.indexOf("fontTime"), keys.indexOf("fontBody") + 1,
            "Time size should follow Artist size")
    }

    // The clock offset starts at the theme's small body, moves up and down the
    // same rungs as the other type rows, and ignores a value it does not offer.
    function test_time_size_is_a_theme_offset_that_round_trips() {
        var key = "fontTime"
        compare(config.codeDefaults[key], 0, key + " does not start at the theme")
        compare(config.valueFor(entryFor(key)), 0, key + " is not at the theme")
        config.applyStored({ fontTime: 2 })
        compare(config.valueFor(entryFor(key)), 2, key + " did not move")
        config.applyStored({ fontTime: "nope" })
        compare(config.valueFor(entryFor(key)), 2,
            key + " accepted a value it does not offer")
    }

    // A file from before the clock was an offset keeps the look it chose: Small
    // stays at the theme's small body, Regular lands one pixel above it. An
    // explicit offset always wins over the retired switch.
    function test_the_old_time_switch_migrates_to_an_offset() {
        config.reset()
        config.applyStored({ quietTime: true })
        compare(config.fontTime, 0)
        config.reset()
        config.applyStored({ quietTime: false })
        compare(config.fontTime, 1)
        config.reset()
        config.applyStored({ quietTime: false, fontTime: 3 })
        compare(config.fontTime, 3)
    }

    // With the seek as the edge there is no in-strip bar to stack, so the row
    // reads On and stops taking edits. The stored choice survives underneath.
    function test_inline_progress_is_held_on_by_the_seeker_edge() {
        var e = entryFor("progressInline")
        config.applyStored({ progressInline: false, stripSeekEdge: true })
        verify(!config.isActive(e), "inline progress should be disabled with the edge")
        compare(config.valueFor(e), true, "the row should read on")
        compare(config.progressInline, true, "the strip should use inline geometry")
        config.applyStored({ stripSeekEdge: false })
        verify(config.isActive(e))
        compare(config.valueFor(e), false, "the stored choice should come back")
    }

    // The one-line track layout always keeps its combined Artist - Title pair
    // above the seeker, so inline progress has nowhere to sit and stands down.
    // The stored choice survives for when the stacked layout comes back.
    function test_inline_progress_stands_down_for_the_one_line_layout() {
        var e = entryFor("progressInline")
        config.applyStored({ stripLayout: "single", progressInline: false })
        verify(!config.isActive(e), "the one-line layout always stacks its seeker")
        compare(config.valueFor(e), false, "the stored choice survives")
        config.applyStored({ stripLayout: "stacked" })
        verify(config.isActive(e), "the stacked layout takes inline progress")
        compare(config.valueFor(e), false, "the choice comes back with the stacked layout")
    }

    // One row expresses the three seeker styles over the two stored switches.
    // It rests on Bar, and choosing Edge or Only writes the same booleans the
    // key and an older file use.
    function test_seeker_style_starts_as_bar_and_round_trips() {
        var e = entryFor("seekerStyle")
        compare(e.label, "Seeker style")
        compare(config.codeDefaults.seekerStyle, "bar")
        compare(config.valueFor(e), "bar")
        compare(config.stripSeekEdge, false)
        compare(config.stripSeekerOnly, false)
        config.assign(e, "edge")
        compare(config.valueFor(e), "edge")
        compare(config.stripSeekEdge, true)
        compare(config.stripSeekerOnly, false)
        config.assign(e, "only")
        compare(config.valueFor(e), "only")
        compare(config.stripSeekerOnly, true)
        compare(config.stripSeekEdge, true, "Only keeps the edge choice underneath")
        config.assign(e, "bar")
        compare(config.valueFor(e), "bar")
        compare(config.stripSeekEdge, false)
        compare(config.stripSeekerOnly, false)
        config.applyStored({ seekerStyle: "nope" })
        compare(config.valueFor(e), "bar", "a stray derived value is ignored")
    }

    // Files written before the row was combined still carry the switches. They
    // load as booleans, so an existing Edge or Only choice survives the change.
    function test_seeker_style_old_switches_still_load() {
        config.reset()
        config.applyStored({ stripSeekEdge: true, stripSeekerOnly: false })
        compare(config.valueFor(entryFor("seekerStyle")), "edge")
        config.applyStored({ stripSeekerOnly: true })
        compare(config.valueFor(entryFor("seekerStyle")), "only")
        config.applyStored({ stripSeekerOnly: false })
        compare(config.valueFor(entryFor("seekerStyle")), "edge",
            "the edge choice is still underneath Only")
        config.applyStored({ stripSeekEdge: "nope" })
        compare(config.valueFor(entryFor("seekerStyle")), "edge",
            "an invalid boolean is ignored")
    }

    // Only stands the separator and top pad down without touching their stored
    // choices. The height row is a sibling of the style, not a child of Only,
    // and stays editable in every style.
    function test_seeker_style_only_suppresses_strip_details() {
        config.reset()
        var e = entryFor("seekerStyle")
        config.applyStored({ stripSeekerOnly: true, stripSeparator: true,
            stripTopGap: 10, stripSeekEdge: true })
        compare(config.valueFor(e), "only")
        compare(config.stripSeparator, true, "the separator choice is kept")
        compare(config.stripTopGap, 10, "the top gap choice is kept")
        compare(config.stripSeekEdge, true, "the edge choice is independent")
        var height = entryFor("seekThickness")
        verify(config.isActive(height), "the seeker height stays editable")
        verify(height.orderAfter === undefined,
            "the height is a sibling, not a child of a style")
        var rows = config.sectionLists.nowPlaying
        verify(rows.indexOf(entryFor("seekerStyle"))
            < rows.indexOf(entryFor("progressInline")), "progress follows style")
        verify(rows.indexOf(entryFor("progressInline"))
            < rows.indexOf(height), "height follows progress")
        verify(!config.isActive(entryFor("stripSeparator")),
            "the separator has nothing to draw under Only")
        verify(!config.isActive(entryFor("stripTopGap")),
            "the top gap would leave an empty band")
        config.applyStored({ stripSeekerOnly: false })
        verify(config.isActive(entryFor("stripSeparator")))
        verify(config.isActive(entryFor("stripTopGap")))
    }

    // The Alt+Shift+P helper flips Only while remembering the style beneath it,
    // so toggling off returns to Edge or Bar rather than always to Bar.
    function test_toggle_seeker_only_restores_the_previous_style() {
        config.reset()
        config.applyStored({ stripSeekEdge: true })
        var e = config.toggleSeekerOnly()
        compare(config.valueFor(e), "only")
        e = config.toggleSeekerOnly()
        compare(config.valueFor(e), "edge")
        config.applyStored({ stripSeekEdge: false })
        config.toggleSeekerOnly()
        e = config.toggleSeekerOnly()
        compare(config.valueFor(e), "bar")
    }

    // Only owns the whole band, so it neither forces nor follows the in-strip
    // clock arrangement; the stored choice comes back unchanged.
    function test_seeker_only_leaves_inline_progress_alone() {
        config.reset()
        config.applyStored({ stripSeekerOnly: true, progressInline: false })
        var e = entryFor("progressInline")
        verify(config.isActive(e), "inline progress is not part of the pure mode")
        compare(config.valueFor(e), false, "the stored choice survives")
        compare(config.progressInline, false)
    }

    // The pane dividers are always drawn, so line width always has something to
    // size -- even when the heading rules and the strip hairline are both off.
    function test_line_width_is_always_live() {
        var e = entryFor("borderWidth")
        config.applyStored({ paneHeadings: false, stripSeparator: false,
            stripSeekEdge: false, stripSeekerOnly: false })
        verify(config.isActive(e), "the pane dividers always use the width")
        config.applyStored({ stripSeekEdge: true })
        verify(config.isActive(e))
        config.applyStored({ stripSeekerOnly: true })
        verify(config.isActive(e))
    }

    function test_reset_restores_the_captured_defaults() {
        for (var i = 0; i < config.entries.length; i++) {
            var e = config.entries[i]
            if (config.isAction(e)) continue
            if (config.isText(e)) {
                config.assign(e, "/tmp/somewhere-else")
                continue
            }
            var moved = e.options[(e.options.indexOf(config.valueFor(e)) + 1) % e.options.length]
            config.assign(e, moved)
        }
        config.reset()
        for (var j = 0; j < config.entries.length; j++) {
            var row = config.entries[j]
            if (config.isAction(row)) continue
            compare(config.valueFor(row), config.codeDefaults[row.key],
                row.key + " did not come back to its default")
        }
    }

    function test_cycle_steps_and_wraps() {
        var e = entryFor("seekThickness")
        // resting at 9 in [3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25]
        config.cycle(e, 1)
        compare(config.seekThickness, 11)
        config.cycle(e, -1)
        compare(config.seekThickness, 9)
        // From the first rung, a step back lands on the new 25px ceiling.
        compare(e.options[e.options.length - 1], 25)
        config.assign(e, 3)
        config.cycle(e, -1)
        compare(config.seekThickness, 25)
    }

    function test_step_clamped_stops_at_both_ends() {
        var e = entryFor("karaokeFont")
        // The shared word size runs -8..8; nudging past an end must hold, not
        // wrap to the opposite end and make the text look as if it collapsed.
        config.assign(e, 8)
        config.stepClamped(e, 1)
        compare(config.karaokeFont, 8)
        config.stepClamped(e, -1)
        compare(config.karaokeFont, 7)
        config.assign(e, -8)
        config.stepClamped(e, -1)
        compare(config.karaokeFont, -8)
        config.stepClamped(e, 1)
        compare(config.karaokeFont, -7)
    }

    function test_strip_top_gap_starts_tight_and_survives_a_save() {
        var e = entryFor("stripTopGap")
        verify(e !== null, "the strip top gap row should exist")
        compare(config.stripTopGap, 2)
        compare(config.codeDefaults.stripTopGap, 2)
        compare(e.options[0], 0)
        compare(e.options[e.options.length - 1], 24)
        config.assign(e, 20)
        compare(config.stripTopGap, 20)
        config.reset()
        config.applyStored({ stripTopGap: 20 })
        compare(config.stripTopGap, 20)
    }

    // A hand-edited or older file can hold a value the row does not offer. The
    // first step must land on a real option, whichever way it went: the bare
    // arithmetic wraps -1 past the end and would land second-to-last.
    function test_a_stale_value_steps_to_the_first_option() {
        var e = entryFor("seekThickness")
        config.assign(e, 4)
        config.cycle(e, -1)
        compare(config.seekThickness, 3)
        config.assign(e, 4)
        config.cycle(e, 1)
        compare(config.seekThickness, 3)
    }

    function test_an_inactive_row_refuses_to_change() {
        var mode = entryFor("coverBandMode")
        var align = entryFor("coverBandAlign")
        config.assign(mode, "off")
        verify(!config.isActive(align), "the position row should wait on the mode")
        var before = config.valueFor(align)
        config.cycle(align, 1)
        compare(config.valueFor(align), before)
        // Kept rather than discarded: switching the parent back on restores it.
        config.assign(mode, "auto")
        compare(config.valueFor(align), before)
        verify(config.isActive(align))
    }

    // Up/down must step over a greyed dependent in both directions, and once its
    // parent is back on, the dependent is the very next row down.
    function test_row_movement_skips_greyed_rows() {
        var mode = entryFor("coverBandMode")
        var align = entryFor("coverBandAlign")
        var tab = config.tabOf(config.visibleEntries.indexOf(align))
        var row = config.rowOf(config.visibleEntries.indexOf(align))
        config.assign(mode, "off")
        var next = config.activeIndexNear(tab, row, 1)
        var prev = config.activeIndexNear(tab, row, -1)
        verify(next >= 0 && config.isActive(config.visibleEntries[next]))
        verify(prev >= 0 && config.isActive(config.visibleEntries[prev]))
        config.assign(mode, "auto")
        compare(config.activeIndexNear(tab,
            config.rowOf(config.visibleEntries.indexOf(mode)), 1),
            config.visibleEntries.indexOf(align))
    }

    // A tab's remembered row can go grey while the caret is away. Crossing back
    // must land on the next live row, never on the greyed one that refuses keys.
    function test_crossing_tabs_skips_inactive_rows() {
        var mode = entryFor("coverBandMode")
        var align = entryFor("coverBandAlign")
        var tab = config.tabOf(config.visibleEntries.indexOf(align))
        var row = config.rowOf(config.visibleEntries.indexOf(align))
        config.assign(mode, "off")
        verify(!config.isActive(align))
        var target = config.activeIndexAt(tab, row)
        verify(target >= 0, "the library tab should still have a live row")
        verify(config.isActive(config.visibleEntries[target]),
            "the caret landed on a greyed row")
        config.assign(mode, "auto")
        compare(config.activeIndexAt(tab, row), config.visibleEntries.indexOf(align))
    }

    // The one row that moves a second property, and the reason assign() has an
    // override: pinning the placement picks the cover size that suits it.
    function test_pinning_the_cover_moves_the_cover_size() {
        var mode = entryFor("coverBandMode")
        config.assign(mode, "on")
        compare(config.coverScale, 100)
        config.assign(mode, "off")
        compare(config.coverScale, 30)
        config.assign(mode, "auto")
    }

    // The size keys pin auto to the placement on screen before stepping. Going
    // through pinCoverBand() matters because the exposed mode property is
    // read-only; writing it from the panel silently aborted the key.
    function test_pinning_for_a_size_key_uses_the_visible_placement() {
        config.assign(entryFor("coverBandMode"), "auto")
        config.pinCoverBand(true)
        compare(config.coverBandMode, "on")
        compare(config.coverScale, 100)
        config.stepClamped(entryFor("coverScale"), -1)
        compare(config.coverScale, 90, "the key steps from the pinned size")
        config.assign(entryFor("coverBandMode"), "auto")
        config.pinCoverBand(false)
        compare(config.coverBandMode, "off")
        compare(config.coverScale, 30)
    }

    // The size keys reach the cover in either pinned placement. Auto still owns
    // the size until a key pins the mode, so the row itself is greyed there.
    function test_the_library_cover_size_is_editable_in_both_pinned_placements() {
        var mode = entryFor("coverBandMode")
        var size = entryFor("coverScale")
        config.assign(mode, "auto")
        verify(!config.isActive(size))
        config.assign(mode, "on")
        verify(config.isActive(size))
        config.assign(mode, "off")
        verify(config.isActive(size))
    }

    function test_a_stored_file_is_validated_on_load() {
        // Unknown keys are ignored, a wrong type is dropped, and a value outside
        // the row's rungs is dropped rather than clamped.
        config.applyStored({
            seekThickness: 7,
            rowSpacing: "huge",
            coverBandMode: "elsewhere",
            noSuchSetting: 1
        })
        compare(config.seekThickness, 7)
        compare(config.rowSpacing, config.codeDefaults.rowSpacing)
        compare(config.coverBandMode, config.codeDefaults.coverBandMode)
    }

    // The old album-alignment key seeded the new track-alignment key, so a file
    // written before the split keeps the title alignment it chose. An explicit
    // trackAlign always wins over a stale albumAlign.
    function test_the_old_album_alignment_migrates_to_track_alignment() {
        config.reset()
        compare(config.trackAlign, config.codeDefaults.trackAlign)
        config.applyStored({ albumAlign: "left" })
        compare(config.trackAlign, "left")
        config.reset()
        config.applyStored({ albumAlign: "left", trackAlign: "center" })
        compare(config.trackAlign, "center")
    }

    // Album view's heading details are one multi-select set now: one row, one
    // segment per piece, any number of them lit. The heading still offers only
    // what the record has, and size and position keep waiting on at least one
    // piece, tucked beneath the details they dress. The retired per-piece
    // switches and the old style row are gone.
    function test_album_details_are_one_multi_select_row() {
        var details = entryFor("albumInfoParts")
        verify(details !== null, "the details row is missing")
        compare(details.label, "Heading details")
        compare(details.section, "album")
        compare(details.options, ["artist", "title", "year", "duration"])
        compare(config.isMulti(details), true)
        compare(config.isChoice(details), false,
            "a multi row holds several options, not one")
        compare(details.format("artist"), "Artist")
        compare(details.format("title"), "Album")
        compare(details.format("year"), "Year")
        compare(details.format("duration"), "Length")
        verify(details.hint.indexOf("lit") >= 0,
            "the hint should say a lit word is a shown detail")

        verify(entryFor("albumInfo") === null, "the combined cycle should be gone")
        var retired = ["albumInfoArtist", "albumInfoTitle", "albumInfoYear",
            "albumInfoDuration", "albumDetailStyle"]
        for (var r = 0; r < retired.length; r++)
            verify(entryFor(retired[r]) === null,
                retired[r] + " should be folded into the set")

        compare(config.codeDefaults.albumInfoParts,
            ["artist", "title", "year", "duration"])
        compare(config.albumInfoArtist, true)
        compare(config.albumInfoTitle, true)
        compare(config.albumInfoYear, true)
        compare(config.albumInfoDuration, true)
        compare(config.albumInfoVisible, true)
        compare(config.codeDefaults.albumInfoSize, 12)

        // Each light is independent, and the stored set stays in the row's own
        // order however the toggles arrive.
        config.reset()
        config.togglePart(details, "year")
        compare(config.albumInfoParts, ["artist", "title", "duration"])
        compare(config.albumInfoYear, false)
        config.togglePart(details, "year")
        compare(config.albumInfoParts, ["artist", "title", "year", "duration"])
        compare(config.albumInfoYear, true)
        config.togglePart(details, "artist")
        compare(config.albumInfoParts, ["title", "year", "duration"])
        compare(config.albumInfoArtist, false)
        config.togglePart(details, "artist")
        compare(config.albumInfoParts, ["artist", "title", "year", "duration"])

        // A hand-edited file cannot smuggle in an unknown member or repeat one.
        config.applyStored({ albumInfoParts: ["year", "bogus", "year", "artist"] })
        compare(config.albumInfoParts, ["artist", "year"])

        verify(entryFor("albumInfoStyle") === null,
            "the retired combined style row must not be offered")
        verify(entryFor("albumInfoPlace") === null,
            "the retired placement row must not be resurrected")
        verify(entryFor("albumInfoAlign") === null,
            "alignment should be gone: the caption follows the titles")

        // The heading can be pinned above the titles instead of riding with them.
        // The row is a named choice, so applyStored must accept its values and
        // drop anything else rather than storing a mode the panel cannot draw.
        var position = entryFor("albumInfoPosition")
        verify(position !== null, "albumInfoPosition is missing")
        compare(position.section, "album")
        compare(position.label, "Heading position")
        compare(position.options, ["titles", "top"])
        compare(position.after, "albumInfoParts",
            "position is a child of the details it places")
        verify(position.dependsOn !== undefined, "the row only matters while details show")
        compare(position.format("titles"), "Above titles")
        compare(position.format("top"), "Top")
        var headingRows = config.sectionLists.album
        verify(headingRows.indexOf(details) < headingRows.indexOf(position),
            "the details should be offered before their position")
        compare(config.codeDefaults.albumInfoPosition, "titles")
        config.applyStored({ albumInfoPosition: "top" })
        compare(config.albumInfoPosition, "top")
        config.reset()
        config.applyStored({ albumInfoPosition: "bottom" })
        compare(config.albumInfoPosition, "titles")
        var size = entryFor("albumInfoSize")
        verify(size !== null, "the heading size row should exist")
        compare(size.label, "Heading size")
        compare(size.after, "albumInfoParts",
            "size is a child of the details it sizes")
        compare(size.options[0], 6)
        verify(size.options.indexOf(12) >= 0, "12px should be offered")
        verify(size.options.indexOf(7) < 0, "the ramp stays on even pixels")
        verify(config.isActive(size), "size is live while details are shown")
        verify(headingRows.indexOf(position) < headingRows.indexOf(size),
            "position should sit before size")
        verify(size.hint.indexOf("heading") >= 0,
            "the size row should name album view's heading")
        verify(size.hint.indexOf("karaoke") < 0,
            "karaoke's heading has its own size row")

        config.reset()
        config.assign(details, [])
        verify(!config.albumInfoVisible, "no lit detail means no caption")
        verify(!config.isActive(position), "position waits for a visible detail")
        verify(!config.isActive(size), "size waits for a visible detail")
        config.reset()
        compare(config.albumInfoParts, ["artist", "title", "year", "duration"])

        var info = entryFor("fontCaption")
        compare(info.label, "Up next text")
        compare(info.after, "upNextCover", "the row belongs under Up next cover")
        var albumRows = config.sectionLists.album
        verify(albumRows.indexOf(entryFor("upNextCover"))
            < albumRows.indexOf(info), "the text row follows its parent")
        verify(albumRows.indexOf(info)
            < albumRows.indexOf(entryFor("upNextCoverSize")),
            "the text row sits above the cover's size")
        verify(info.options[info.options.length - 1] >= 16,
            "Up next text should still reach +16")
        compare(config.codeDefaults.fontCaption, 4)
    }

    // The old caption switch, the album-details cycle and the per-piece switches
    // that followed it all fold into the one set. An explicit piece wins however
    // it arrives in the file.
    function test_the_old_album_details_migrate_to_one_set() {
        function details() {
            return [config.albumInfoTitle, config.albumInfoArtist,
                config.albumInfoYear, config.albumInfoDuration]
        }

        config.reset()
        config.applyStored({ albumCaption: true })
        compare(details()[0], true)
        compare(details()[1], true)
        compare(details()[2], true)
        compare(details()[3], true)

        config.reset()
        config.applyStored({ albumCaption: false })
        compare(details()[0], false)
        compare(details()[1], false)
        compare(details()[2], false)
        compare(details()[3], false)

        config.reset()
        config.applyStored({ albumInfo: "off" })
        compare(details()[0], false)
        compare(details()[1], false)
        compare(details()[2], false)
        compare(details()[3], false)

        config.reset()
        config.applyStored({ albumInfo: "title" })
        compare(details()[0], true, "title named the record")
        compare(details()[1], false)
        compare(details()[2], false)
        compare(details()[3], false)

        config.reset()
        config.applyStored({ albumInfo: "artist" })
        compare(details()[0], false)
        compare(details()[1], true, "artist put the artist on the line")
        compare(details()[2], false)
        compare(details()[3], false)

        config.reset()
        config.applyStored({ albumInfo: "both" })
        compare(details()[0], true)
        compare(details()[1], true)
        compare(details()[2], false)
        compare(details()[3], false)

        config.reset()
        config.applyStored({ albumInfo: "full" })
        compare(details()[0], true)
        compare(details()[1], true)
        compare(details()[2], true)
        compare(details()[3], true)

        config.reset()
        config.applyStored({ albumInfo: "off", albumInfoYear: true })
        compare(details()[0], false)
        compare(details()[2], true, "an explicit switch wins")
        config.applyStored({ albumInfo: "bogus", albumInfoDuration: true })
        compare(details()[3], true, "a stale cycle is ignored")
    }

    // Size used to be tied to the row now called Up next text, which also sizes
    // the status line. The detail size split away from it while the old style's
    // lift was still folded in. Version 3 changed that size from an offset to
    // pixels, so older numbers are converted against the theme's 12px small text
    // before the row sees them. The style itself is gone: both headers are
    // labels now, whatever an old file chose.
    function test_album_detail_size_split_from_info_text() {
        config.reset()
        compare(config.fontCaption, config.codeDefaults.fontCaption)
        compare(config.albumInfoSize, config.codeDefaults.albumInfoSize)

        config.reset()
        config.applyStored({ fontCaption: 2 })
        compare(config.fontCaption, 2)
        compare(config.albumInfoSize, 14, "an old offset carries over in pixels")

        config.reset()
        config.applyStored({ albumInfoStyle: "quiet" })
        compare(config.fontCaption, 4, "a file with no offset keeps the new resting size")
        config.reset()
        config.applyStored({ albumInfoStyle: "heading" })
        compare(config.fontCaption, 8, "the old lift sits on the +4 resting size")
        compare(config.albumInfoSize, 16, "heading's old lift becomes 16px")
        config.reset()
        config.applyStored({ albumInfoStyle: "heading", fontCaption: 6 })
        compare(config.fontCaption, 10)
        compare(config.albumInfoSize, 22)
        config.reset()
        config.applyStored({ albumInfoStyle: "heading", fontCaption: 16 })
        compare(config.fontCaption, 16, "the old lift stays inside the range")
        compare(config.albumInfoSize, 28)
        config.reset()
        config.applyStored({ albumInfoSize: 6 })
        compare(config.albumInfoSize, 18, "an explicit old offset carries over")

        // A file written by this version keeps its pixel number as it is.
        config.reset()
        config.applyStored({ version: 3, albumInfoSize: 8,
            albumDetailStyle: "muted", fontCaption: 3 })
        compare(config.albumInfoSize, 8)
        compare(config.fontCaption, 3, "Up next text is independent again")
        config.applyStored({ version: 3, albumInfoSize: 6 })
        compare(config.albumInfoSize, 6, "the 6px floor is accepted")
        config.applyStored({ version: 3, albumInfoSize: 7 })
        compare(config.albumInfoSize, 6, "a value off the rungs is ignored")
        config.applyStored({ version: 3, albumInfoSize: "nope" })
        compare(config.albumInfoSize, 6, "an invalid size is ignored")

        // The retired style key must not be mistaken for Up next text: saving a
        // style the old card offered leaves the shared offset exactly where it
        // was.
        config.reset()
        config.applyStored({ version: 3, fontCaption: 6, albumDetailStyle: "heading" })
        compare(config.fontCaption, 6)
        compare(config.albumDetailStyle, undefined,
            "the style is gone rather than stored and ignored")
    }

    // Album view and karaoke used to override the global radius with a switch
    // each. They now share the one Cover rounding row.
    function test_album_and_karaoke_share_the_cover_rounding() {
        compare(entryFor("albumCoverRound"), null,
            "album view should no longer override the shared radius")
        compare(entryFor("karaokeCoverRound"), null,
            "karaoke should no longer override the shared radius")
        compare(entryFor("coverRoundness").section, "cover")
        compare(config.coverRoundness, config.codeDefaults.coverRoundness)
    }

    // The cover choices start from the smallest and least assertive end, so
    // the first nudge in either direction is the gentlest one. Cover glow is a
    // separate visual switch from the ring: off is a flat frame, and the default
    // keeps the new grounded look.
    function test_cover_option_orders_and_cover_glow() {
        var decode = entryFor("coverDecodeSize")
        var align = entryFor("coverBandAlign")
        var glow = entryFor("coverGlow")
        verify(decode !== null, "the cover decode size row should exist")
        verify(align !== null, "the cover position row should exist")
        verify(glow !== null, "the cover glow row should exist")
        compare(decode.options[0], "medium")
        compare(decode.options[decode.options.length - 1], "full")
        compare(align.options[0], "bottom")
        compare(align.options[align.options.length - 1], "top")
        compare(config.codeDefaults.coverGlow, true)
        compare(config.coverGlow, true)
        config.assign(glow, false)
        compare(config.coverGlow, false)
        config.applyStored({ coverGlow: true })
        compare(config.coverGlow, true)
    }

    // The library keeps its cover arrangement under Library view; the two larger
    // framed covers now carry their own size rows in their own tabs.
    function test_large_covers_have_their_own_size_rows() {
        verify(entryFor("albumCoverScale") !== null,
            "album view should size its own cover")
        verify(entryFor("karaokeCoverScale") !== null,
            "karaoke should size its own side cover")
        compare(config.albumCoverScale, 100)
        compare(config.karaokeCoverScale, 100)
        var album = entryFor("albumCoverScale")
        var karaoke = entryFor("karaokeCoverScale")
        compare(album.label, "Cover size")
        compare(karaoke.label, "Cover size")
        compare(album.options[0], 50)
        compare(karaoke.options[0], 50)
        compare(album.options[album.options.length - 1], 150)
        compare(karaoke.options[karaoke.options.length - 1], 110)
        compare(entryFor("coverScale").section, "library",
            "the library cover size stays under Library view")
        compare(entryFor("coverPadding").section, "library",
            "the library cover padding stays under Library view")
        compare(entryFor("coverBandMode").section, "library",
            "the library cover pane stays under Library view")
        compare(entryFor("coverRoundness").section, "cover",
            "the cover radius is shared by every view, so it stays under Cover")
    }

    // Corner rounding was a switch; it is a radius now. Square stays square,
    // round keeps the old 10px look, and an explicit radius still wins.
    function test_the_old_round_corners_switch_migrates_to_a_radius() {
        var e = entryFor("coverRoundness")
        verify(e !== null, "the cover rounding row should exist")
        compare(e.options[0], 0)
        compare(e.options[e.options.length - 1], 24)
        config.reset()
        compare(config.coverRoundness, config.codeDefaults.coverRoundness)
        config.applyStored({ coverRounded: false })
        compare(config.coverRoundness, 0)
        config.reset()
        config.applyStored({ coverRounded: true })
        compare(config.coverRoundness, 10)
        config.reset()
        config.applyStored({ coverRounded: false, coverRoundness: 16 })
        compare(config.coverRoundness, 16)
    }

    // The playing tint lost its switch; the row that remains only picks the
    // accent bar. A file written before the split keeps its choice of sides.
    function test_the_playing_marker_migrates_and_the_tint_is_always_on() {
        var e = entryFor("playingMarker")
        verify(e !== null, "the playing marker row should exist")
        verify(entryFor("playingHighlight") === null, "the tint switch should be gone")
        compare(e.label, "Playing marker")
        config.reset()
        compare(config.playingMarker, "left", "the default marks the left edge")
        config.applyStored({ playingMarkerSides: "both" })
        compare(config.playingMarker, "both")
        config.reset()
        config.applyStored({ playingMarkerSides: "left", playingMarker: "right" })
        compare(config.playingMarker, "right", "an explicit new key wins")
    }

    // Vim keys and type-to-find were two switches over the same letter keys, so
    // a stored file is folded into one choice. Vim wins when both were on; with
    // both off the letters stay inert. An explicit new key always wins.
    function test_keyboard_style_migrates_from_the_two_switches() {
        var e = entryFor("keyboardStyle")
        verify(e !== null, "the keyboard style row should exist")
        verify(entryFor("vimKeys") === null, "the vim switch should be gone")
        verify(entryFor("typeaheadSearch") === null, "the find switch should be gone")
        compare(e.options[0], "find")
        config.reset()
        config.applyStored({ vimKeys: true, typeaheadSearch: true })
        compare(config.keyboardStyle, "vim")
        config.reset()
        config.applyStored({ vimKeys: false, typeaheadSearch: false })
        compare(config.keyboardStyle, "off")
        config.reset()
        config.applyStored({ vimKeys: true, typeaheadSearch: false })
        compare(config.keyboardStyle, "vim")
        config.reset()
        config.applyStored({ vimKeys: false, typeaheadSearch: true })
        compare(config.keyboardStyle, "find")
        config.reset()
        config.applyStored({ keyboardStyle: "off", vimKeys: true })
        compare(config.keyboardStyle, "off", "an explicit new key wins")
    }

    // The notice position and size moved with their setting's rename. The old
    // corner placement folds into the bottom band, which replaced it.
    function test_notice_settings_migrate_with_their_names() {
        var place = entryFor("findPlace")
        var scale = entryFor("findScale")
        verify(place !== null && scale !== null, "the renamed notice rows should exist")
        compare(place.label, "Notice position")
        compare(scale.label, "Notice size")
        verify(place.after === undefined, "notice position must not be an indented child")
        compare(place.orderAfter, "keyboardStyle")
        verify(config.sectionLists.general.indexOf(place)
            < config.sectionLists.general.indexOf(scale),
            "notice position should lead find size")
        config.reset()
        config.applyStored({ typeaheadPlace: "center", typeaheadScale: 9 })
        compare(config.findPlace, "center")
        compare(config.findScale, 9)
        compare(config.textOf(scale), "+3 px", "size is measured from the resting look")
        config.reset()
        config.applyStored({ typeaheadPlace: "corner", typeaheadScale: 3,
                             findPlace: "bottom", findScale: 4 })
        compare(config.findPlace, "bottom", "an explicit new key wins")
        compare(config.findScale, 4, "an explicit new key wins")
    }

    // Both notice rows are shared by the letters, the transport reply and the
    // error line, so neither waits on the keyboard style any more.
    function test_notice_rows_stay_live_in_every_keyboard_style() {
        var style = entryFor("keyboardStyle")
        var place = entryFor("findPlace")
        var scale = entryFor("findScale")
        var styles = ["find", "vim", "off"]
        for (var i = 0; i < styles.length; i++) {
            config.assign(style, styles[i])
            verify(config.isActive(place), "notice position should stay live in " + styles[i])
            verify(config.isActive(scale), "notice size should stay live in " + styles[i])
        }
    }

    // One highlight choice now serves both word surfaces: karaoke and the
    // lyrics beside album view's titles. Following is only a value of it.
    function test_one_highlight_choice_drives_both_word_surfaces() {
        var k = entryFor("karaokeFollow")
        compare(k.section, "karaoke")
        compare(k.label, "Highlight")
        compare(k.options[0], "follow")
        verify(config.textOf(k).indexOf("Highlight") === 0,
            "the value should read as a kind of highlight")
        verify(entryFor("lyricsFollow") === null,
            "the retired reading view should not leave its own highlight row")

        // It opens marking the line as before, and a stored value survives
        // validation. An invalid value is ignored rather than silently turning
        // either surface's highlight off.
        compare(config.codeDefaults.karaokeFollow, "follow")
        config.applyStored({ karaokeFollow: "off" })
        compare(config.karaokeFollow, "off")
        config.applyStored({ karaokeFollow: "highlight" })
        compare(config.karaokeFollow, "highlight")
        config.applyStored({ karaokeFollow: "bogus" })
        compare(config.karaokeFollow, "highlight")
    }

    // The heading's pieces are one multi-select set now, so the artist and title
    // start lit and the album and length can join without adding three more
    // rows. The old karaoke cycle and the retired reading switches and cycle are
    // migration-only inputs when the new set is absent; an explicit switch, from
    // either surface, wins over a stale combined value however the two arrive.
    function test_track_header_is_one_multi_select_row() {
        var header = entryFor("karaokeInfoParts")
        verify(header !== null, "the karaoke heading row is missing")
        compare(header.label, "Heading details")
        compare(header.options, ["artist", "title", "album", "duration"])
        compare(config.isMulti(header), true)
        compare(config.isChoice(header), false,
            "a multi row holds several options, not one")
        compare(header.format("artist"), "Artist")
        compare(header.format("title"), "Title")
        compare(header.format("album"), "Album")
        compare(header.format("duration"), "Length")
        verify(entryFor("lyricsInfo") === null, "the reading cycle should be gone")
        verify(entryFor("karaokeInfo") === null, "the karaoke cycle should be gone")
        verify(entryFor("lyricsInfoTitle") === null, "the reading switches should be gone")
        verify(entryFor("lyricsInfoArtist") === null, "the reading switches should be gone")
        verify(entryFor("lyricsInfoAlbum") === null, "the reading switches should be gone")
        var retired = ["karaokeInfoArtist", "karaokeInfoTitle", "karaokeInfoAlbum",
            "karaokeInfoDuration"]
        for (var r = 0; r < retired.length; r++)
            verify(entryFor(retired[r]) === null,
                retired[r] + " should be folded into the set")
        // The heading row leads the tab; the word settings below it are not its
        // children, so none of them should read as an indented subcategory.
        verify(config.visibleEntries.indexOf(header)
            < config.visibleEntries.indexOf(entryFor("karaokeFollow")),
            "the heading should lead its tab")
        var plain = ["karaokeFollow", "karaokeFont", "karaokeAlign"]
        for (var p = 0; p < plain.length; p++)
            verify(entryFor(plain[p]).after === undefined, plain[p] + " must not indent")

        compare(config.codeDefaults.karaokeInfoParts, ["artist", "title"])
        compare(config.karaokeInfoArtist, true)
        compare(config.karaokeInfoTitle, true)
        compare(config.karaokeInfoAlbum, false)
        compare(config.karaokeInfoDuration, false,
            "a track's length is opt-in, unlike the release details")
        compare(config.karaokeInfoVisible, true)

        // Each light is independent and the set keeps the row's order.
        config.reset()
        config.togglePart(header, "album")
        compare(config.karaokeInfoParts, ["artist", "title", "album"])
        compare(config.karaokeInfoAlbum, true)
        config.togglePart(header, "title")
        compare(config.karaokeInfoParts, ["artist", "album"])
        compare(config.karaokeInfoTitle, false)
        config.togglePart(header, "title")
        compare(config.karaokeInfoParts, ["artist", "title", "album"])
        config.applyStored({ karaokeInfoParts: ["duration", "bagel", "artist"] })
        compare(config.karaokeInfoParts, ["artist", "duration"])

        config.reset()
        config.applyStored({ lyricsInfo: "off" })
        compare(config.karaokeInfoTitle, false, "the old reading choice still migrates")
        compare(config.karaokeInfoArtist, false)
        compare(config.karaokeInfoAlbum, false, "the reading cycle never had an album line")

        config.reset()
        config.applyStored({ lyricsInfo: "both" })
        compare(config.karaokeInfoTitle, true)
        compare(config.karaokeInfoArtist, true)
        compare(config.karaokeInfoAlbum, false)

        config.reset()
        config.applyStored({ lyricsInfo: "all" })
        compare(config.karaokeInfoAlbum, false, "an unknown old value is ignored")

        config.reset()
        config.applyStored({ lyricsInfo: "off", karaokeInfo: "all" })
        compare(config.karaokeInfoTitle, true, "the karaoke cycle wins over the fallback")
        compare(config.karaokeInfoArtist, true)
        compare(config.karaokeInfoAlbum, true)

        config.reset()
        config.applyStored({ karaokeInfoAlbum: true, karaokeInfo: "off" })
        compare(config.karaokeInfoTitle, false)
        compare(config.karaokeInfoArtist, false)
        compare(config.karaokeInfoAlbum, true, "an explicit switch wins")
        config.applyStored({ karaokeInfo: "bogus" })
        compare(config.karaokeInfoAlbum, true, "a stale cycle is ignored")

        // Track length never belonged to either old cycle, so an explicit
        // switch survives them however the values arrive.
        config.reset()
        config.applyStored({ karaokeInfoDuration: true, karaokeInfo: "off" })
        compare(config.karaokeInfoDuration, true, "an explicit length switch wins")
        config.applyStored({ karaokeInfo: "all" })
        compare(config.karaokeInfoDuration, true, "the old cycle never owned length")

        config.reset()
        config.applyStored({ karaokeInfoTitle: false, lyricsInfo: "both" })
        compare(config.karaokeInfoTitle, false, "an explicit switch beats the fallback")
        compare(config.karaokeInfoArtist, true, "the fallback still fills unset switches")

        config.reset()
        config.applyStored({ lyricsInfoTitle: false, lyricsInfoArtist: false,
            lyricsInfoAlbum: true })
        compare(config.karaokeInfoTitle, false, "the old reading switches still migrate")
        compare(config.karaokeInfoArtist, false)
        compare(config.karaokeInfoAlbum, true)

        config.reset()
        config.applyStored({ lyricsInfoTitle: false, karaokeInfoTitle: true })
        compare(config.karaokeInfoTitle, true, "a karaoke switch wins over the old one")

        config.reset()
        config.applyStored({ lyricsInfoTitle: false, karaokeInfoTitle: true,
            karaokeInfo: "all" })
        compare(config.karaokeInfoTitle, true, "the explicit switch survives a stale cycle")

        config.reset()
        config.applyStored({ lyricsInfoTitle: false, karaokeInfo: "all" })
        compare(config.karaokeInfoTitle, false, "an old switch beats a stale cycle")
        compare(config.karaokeInfoAlbum, true, "the stale cycle still fills unset switches")
    }

    // Karaoke's heading can ride with the words or hold still at the top, the
    // same two places album view's heading offers. The row waits on at least one
    // visible detail, and an unknown value falls back to the block.
    function test_karaoke_header_can_pin_to_the_top() {
        var header = entryFor("karaokeInfoParts")
        var position = entryFor("karaokeInfoPosition")
        verify(position !== null, "karaokeInfoPosition is missing")
        compare(position.section, "karaoke")
        compare(position.label, "Heading position")
        compare(position.options, ["lyrics", "top"])
        compare(position.after, "karaokeInfoParts",
            "position is a child of the details it places")
        verify(position.dependsOn !== undefined, "the row only matters while details show")
        compare(position.format("lyrics"), "Above lyrics")
        compare(position.format("top"), "Top")
        var headingRows = config.sectionLists.karaoke
        verify(headingRows.indexOf(header) < headingRows.indexOf(position),
            "the details should be offered before their position")
        verify(headingRows.indexOf(position)
            < headingRows.indexOf(entryFor("karaokeInfoSize")),
            "position should sit before size")

        compare(config.codeDefaults.karaokeInfoPosition, "lyrics")
        compare(config.karaokeInfoPosition, "lyrics")
        verify(config.isActive(position), "position is live while a detail shows")
        config.applyStored({ karaokeInfoPosition: "top" })
        compare(config.karaokeInfoPosition, "top")
        config.applyStored({ karaokeInfoPosition: "bottom" })
        compare(config.karaokeInfoPosition, "top",
            "an unknown placement leaves the held one alone")

        config.reset()
        config.applyStored({ karaokeInfoPosition: "top" })
        compare(config.karaokeInfoPosition, "top")
        verify(config.isActive(position))
        config.reset()
        config.applyStored({ karaokeInfoParts: [] })
        verify(!config.isActive(position), "position waits for a visible detail")
    }

    // Karaoke's heading used to take album view's detail size. It now has its own
    // numeric row, greyed with the switches it sizes, and an old file inherits the
    // size its heading already had until the new slider is moved.
    function test_karaoke_header_has_its_own_size() {
        var e = entryFor("karaokeInfoSize")
        verify(e !== null, "the heading size slider is missing")
        compare(e.label, "Heading size")
        compare(e.section, "karaoke")
        compare(e.after, "karaokeInfoParts",
            "size is a child of the details it sizes")
        compare(e.options[0], 6)
        verify(e.options.indexOf(12) >= 0, "12px should be offered")
        verify(e.options.indexOf(7) < 0, "the ramp stays on even pixels")
        compare(config.codeDefaults.karaokeInfoSize, 12)
        compare(config.karaokeInfoSize, 12)
        verify(config.isActive(e), "the slider follows the visible header")

        config.reset()
        config.applyStored({ version: 4, karaokeInfoSize: 20 })
        compare(config.karaokeInfoSize, 20)
        config.applyStored({ version: 4, karaokeInfoSize: 7 })
        compare(config.karaokeInfoSize, 20, "a value off the rungs is ignored")
        config.applyStored({ version: 4, karaokeInfoSize: "nope" })
        compare(config.karaokeInfoSize, 20, "an invalid size is ignored")

        config.reset()
        config.applyStored({ version: 3, albumInfoSize: 20 })
        compare(config.karaokeInfoSize, 20, "an old header keeps the album size")
        config.reset()
        config.applyStored({ version: 3, albumInfoSize: 20, karaokeInfoSize: 14 })
        compare(config.karaokeInfoSize, 14, "an explicit slider value wins")

        config.reset()
        config.applyStored({ version: 4, karaokeInfoTitle: false,
            karaokeInfoArtist: false, karaokeInfoAlbum: false,
            karaokeInfoDuration: false })
        verify(!config.isActive(e), "the size waits for a visible detail")
    }

    // The background wash had been sharing the side cover's size. It now has a
    // row of its own, greyed unless that placement is showing, and a file that
    // only knows the old size starts with the wash it already had.
    function test_karaoke_background_has_its_own_cover_size() {
        var e = entryFor("karaokeBackgroundScale")
        compare(e.section, "karaoke")
        compare(e.label, "Background cover size")
        compare(config.codeDefaults.karaokeBackgroundScale, 100)
        verify(!config.isActive(e), "the size waits for the background cover")

        config.applyStored({ karaokeCover: "background" })
        verify(config.isActive(e))
        config.applyStored({ karaokeBackgroundScale: 30 })
        compare(config.karaokeBackgroundScale, 30)
        config.applyStored({ karaokeBackgroundScale: "nope" })
        compare(config.karaokeBackgroundScale, 30, "an invalid value is ignored")

        config.reset()
        config.applyStored({ stageCoverScale: 40, karaokeBackgroundScale: 60 })
        compare(config.karaokeBackgroundScale, 60, "an explicit new size wins")
        config.reset()
        config.applyStored({ stageCoverScale: 40 })
        compare(config.karaokeBackgroundScale, 40, "an old file keeps its wash size")
        compare(config.albumCoverScale, 50, "a smaller old size lifts to the new floor")
        compare(config.karaokeCoverScale, 50, "karaoke lifts with it")
        config.reset()
        config.applyStored({ stageCoverScale: 40, albumCoverScale: 70 })
        compare(config.albumCoverScale, 70, "an explicit album size wins")
        compare(config.karaokeCoverScale, 50, "karaoke still takes the old size")
    }

    // The one word size reaches below the theme now. It is the size karaoke
    // multiplies for a distant read, and the plain size beside album view's
    // titles; a file that only knows the retired reading size seeds it.
    function test_word_size_can_shrink_below_the_theme() {
        var e = entryFor("karaokeFont")
        compare(e.section, "karaoke")
        compare(e.label, "Lyrics size")
        compare(e.options[0], -8)
        compare(e.options[e.options.length - 1], 8)
        verify(e.options.indexOf(-1) >= 0 && e.options.indexOf(0) >= 0,
            "the ladder should cross zero without a gap")
        verify(entryFor("lyricsFont") === null, "the reading size row should be gone")
        compare(config.codeDefaults.karaokeFont, 2)

        config.applyStored({ karaokeFont: -4 })
        compare(config.karaokeFont, -4)
        config.applyStored({ karaokeFont: -50 })
        compare(config.karaokeFont, -4, "an unoffered size is ignored")

        config.reset()
        config.applyStored({ lyricsFont: 5 })
        compare(config.karaokeFont, 5, "an old reading size seeds the shared size")
        config.reset()
        config.applyStored({ lyricsFont: 5, karaokeFont: -3 })
        compare(config.karaokeFont, -3, "an explicit shared size wins")
    }

    // One alignment lines up the words in karaoke and beside album view's
    // titles; the titles themselves keep their own setting.
    function test_words_share_one_alignment() {
        var e = entryFor("karaokeAlign")
        compare(e.section, "karaoke")
        compare(config.codeDefaults.karaokeAlign, "center")
        verify(e.options.indexOf("left") >= 0 && e.options.indexOf("center") >= 0)
    }

    // The music folder is the one free-text row. Its value survives a load only
    // when it can be a real root: absolute, with ~ expanded and a trailing slash
    // dropped; a relative path is refused so it cannot point the tag editor at a
    // folder that is not the library.
    function test_the_music_folder_is_free_text_and_validated() {
        var e = entryFor("musicDir")
        verify(config.isText(e), "the music folder should be a text row")
        verify(!config.isSlider(e), "the music folder is not a slider")

        config.applyStored({ musicDir: "/srv/music/" })
        compare(config.musicDir, "/srv/music")

        config.applyStored({ musicDir: "relative/music" })
        compare(config.musicDir, "/srv/music", "a relative path must not replace a good one")

        config.applyStored({ musicDir: 42 })
        compare(config.musicDir, "/srv/music", "a non-string must not replace a good one")
    }

    function test_editing_a_text_row_appends_and_commits_only_on_accept() {
        var e = entryFor("musicDir")
        config.assign(e, "/srv/music")
        config.beginTextEdit(e)
        compare(config.textEditDraft, "/srv/music", "editing starts at the old value")
        config.textKeyStroke("x")
        compare(config.textEditDraft, "/srv/musicx", "typing appends")
        config.textBackspace()
        compare(config.textEditDraft, "/srv/music")
        config.textClear()
        compare(config.textEditDraft, "", "Ctrl+A clears for a fresh path")
        config.textKeyStroke("/")
        config.textKeyStroke("l")
        config.textKeyStroke("i")
        config.textKeyStroke("b")
        compare(config.displayText(e), "/lib")
        compare(config.musicDir, "/srv/music", "the store waits for acceptance")
        config.endTextEdit(false)
        compare(config.musicDir, "/srv/music", "Esc leaves the stored value alone")
        compare(config.displayText(e), "/srv/music")

        config.beginTextEdit(e)
        config.textKeyStroke("~")
        compare(config.textEditDraft, "/srv/music~", "tilde is a typed character")
        config.textClear()
        config.textKeyStroke("/")
        config.textKeyStroke("n")
        config.textKeyStroke("e")
        config.textKeyStroke("w")
        config.endTextEdit(true)
        compare(config.musicDir, "/new")
    }

    function test_text_caret_walks_and_edits_at_its_position() {
        var e = entryFor("musicDir")
        config.assign(e, "/srv/music")
        config.beginTextEdit(e)
        compare(config.textEditCaret, 10, "editing starts at the end")

        config.textMoveCaret(-4)
        compare(config.textEditCaret, 6)
        config.textKeyStroke("X")
        compare(config.textEditDraft, "/srv/mXusic", "typing goes at the caret")
        compare(config.textEditCaret, 7)

        config.textBackspace()
        compare(config.textEditDraft, "/srv/music", "Backspace takes the character before it")
        compare(config.textEditCaret, 6)

        config.textDelete()
        compare(config.textEditDraft, "/srv/msic", "Delete takes the character at it")
        compare(config.textEditCaret, 6, "Delete does not move the caret")

        config.textMoveCaret(-100)
        compare(config.textEditCaret, 0, "the caret stops at the start")
        config.textMoveCaret(100)
        compare(config.textEditCaret, 9, "the caret stops at the end")
        config.textCaretToEdge(-1)
        compare(config.textEditCaret, 0)
        config.textCaretToEdge(1)
        compare(config.textEditCaret, 9)

        config.textClear()
        compare(config.textEditDraft, "")
        compare(config.textEditCaret, 0, "clearing resets the caret")
        config.endTextEdit(false)
        compare(config.textEditCaret, 0, "leaving the editor resets the caret")
    }

    // MPD reports its own music_directory, which is the folder every path it
    // serves is relative to -- a better default than the XDG guess. It may only
    // stand in while nothing has ever been saved; after that the setting wins.
    function test_the_mpd_hint_is_adopted_once() {
        config.reset()
        compare(config.musicDirSaved, false, "a fresh config should not be saved yet")
        compare(config.adoptMusicDir("/srv/from-mpd"), true)
        compare(config.musicDir, "/srv/from-mpd")
        compare(config.musicDirSaved, true)
        // A later hint must not move a library that is now an explicit setting.
        compare(config.adoptMusicDir("/elsewhere"), false)
        compare(config.musicDir, "/srv/from-mpd")
    }

    function test_the_mpd_hint_is_validated() {
        config.reset()
        compare(config.adoptMusicDir("relative/music"), false)
        compare(config.musicDir, config.codeDefaults.musicDir)
        compare(config.musicDirSaved, false, "a refused hint settles nothing")
    }

    function test_a_stored_folder_beats_the_mpd_hint() {
        config.reset()
        config.applyStored({ musicDir: "/mine" })
        compare(config.musicDirSaved, true)
        compare(config.adoptMusicDir("/srv/from-mpd"), false)
        compare(config.musicDir, "/mine")
    }

    function test_resetting_the_folder_lets_the_hint_back_in() {
        config.applyStored({ musicDir: "/mine" })
        config.resetEntry(entryFor("musicDir"))
        compare(config.musicDir, config.codeDefaults.musicDir)
        compare(config.musicDirSaved, false)
        compare(config.adoptMusicDir("/srv/from-mpd"), true)
        compare(config.musicDir, "/srv/from-mpd")
    }

    // The card draws a named choice as one segment per option. That needs a
    // short, named set: not a numeric ladder (the slider is its scale), not the
    // free-text folder, and not a button.
    function test_choice_rows_are_short_and_named() {
        compare(config.isChoice(entryFor("wrapAround")), true)
        compare(config.isChoice(entryFor("keyboardStyle")), true)
        compare(config.isChoice(entryFor("uiScale")), false)
        compare(config.isChoice(entryFor("musicDir")), false)

        var action = null
        for (var i = 0; i < config.entries.length; i++) {
            if (config.isAction(config.entries[i])) {
                action = config.entries[i]
                break
            }
        }
        verify(action !== null, "the card should still have an action row")
        compare(config.isChoice(action), false)

        for (var j = 0; j < config.entries.length; j++) {
            var e = config.entries[j]
            if (!config.isChoice(e)) continue
            verify(e.options.length >= 2 && e.options.length <= 4,
                e.key + " has too many options for one row of segments")
        }
    }

    // A switch always reads off, on from left to right: the resting, quieter
    // state sits first, so a nudge to the right is the one that enables it.
    function test_switches_put_off_before_on() {
        for (var i = 0; i < config.entries.length; i++) {
            var e = config.entries[i]
            if (!config.isChoice(e) || typeof e.options[0] !== "boolean") continue
            compare(e.options[0], false, e.key + " should start with off")
            compare(e.options[e.options.length - 1], true,
                e.key + " should end with on")
        }
    }

    // Karaoke's cover choices run from least visible to most: hidden, beside,
    // then the background wash.
    function test_karaoke_cover_choices_run_hidden_to_background() {
        var e = entryFor("karaokeCover")
        verify(e !== null, "the karaoke cover row should exist")
        compare(e.options[0], "hide")
        compare(e.options[1], "side")
        compare(e.options[2], "background")
        compare(config.optionText(e, "hide"), "Hidden")
        compare(config.optionText(e, "side"), "Beside")
        compare(config.optionText(e, "background"), "Background")
    }

    // Segments print the same words the single value did, including a row's own
    // format and the on/off spelling switches use.
    function test_option_text_names_each_option() {
        compare(config.optionText(entryFor("wrapAround"), true), "on")
        compare(config.optionText(entryFor("wrapAround"), false), "off")
        compare(config.optionText(entryFor("fontTime"), 0), "theme")
        compare(config.optionText(entryFor("fontTime"), 2), "+2 px")
        compare(config.optionText(entryFor("keyboardStyle"), "vim"), "Vim")
        compare(config.optionText(entryFor("trackAlign"), "left"), "Left")
        // textOf still names the held value through the same helper.
        compare(config.textOf(entryFor("keyboardStyle")), "Find")
    }
}
