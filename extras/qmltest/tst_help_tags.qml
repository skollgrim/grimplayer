import QtQuick
import QtTest
import "../../" as Plugin

// The key reference is cut into the settings card's own topics and filtered by
// a chip row. These guard the two ways that can rot without anyone noticing: a
// group whose tag matches no chip (its keys vanish whenever a topic is picked),
// and a topic left with no rows at all.
//
// It also pins the two deliberate content changes: Alt + Shift + P for Seeker
// only, and the removal of the row that said the views work from each other.
Item {
    id: host
    width: 760
    height: 620

    QtObject {
        id: testTheme
        property color background: "#181825"
        property color foreground: "#cdd6f4"
        property color accent: "#89b4fa"
        property color muted: "#a6adc8"
    }

    Plugin.GrimPlayerHelp {
        id: help
        anchors.fill: parent
        theme: testTheme
        uiScale: 1
    }

    function allRows(sections) {
        var out = []
        for (var s = 0; s < sections.length; s++) {
            var rows = sections[s].rows || []
            for (var r = 0; r < rows.length; r++) out.push(rows[r])
        }
        return out
    }

    TestCase {
        name: "HelpTags"
        when: windowShown

        function init() {
            help.reset()
        }

        function test_the_chips_match_the_settings_topics() {
            compare(help.tags[0].tag, "")
            compare(help.tags[0].name, "All")
            var tags = []
            for (var i = 1; i < help.tags.length; i++) tags.push(help.tags[i].tag)
            // The lyric keys ride with Karaoke view now; there is no Lyrics chip.
            compare(tags.length, 6)
            compare(tags[0], "general")
            compare(tags[2], "cover")
            compare(help.tags[3].name, "Cover")
            compare(tags[tags.length - 1], "karaoke")
            compare(tags.indexOf("lyrics"), -1)
        }

        // Merging the lyric keys into Karaoke view must not drop them from the
        // reference: the line keys still have to be findable under the view they
        // drive.
        function test_karaoke_carries_the_lyric_keys() {
            help.selectTag("karaoke")
            compare(help.visibleSections.length, 1)
            var rows = allRows(help.visibleSections)
            var found = false
            for (var i = 0; i < rows.length; i++) {
                if (rows[i].action.indexOf("timed lyric line") >= 0) found = true
            }
            verify(found, "Karaoke view lost the lyric line keys")
        }

        function test_every_group_has_a_chip_and_a_row() {
            var chips = []
            for (var i = 0; i < help.tags.length; i++) chips.push(help.tags[i].tag)
            for (var s = 0; s < help.sections.length; s++) {
                var sec = help.sections[s]
                verify(chips.indexOf(sec.tag) >= 0, sec.title + " has no chip")
                verify(sec.rows.length > 0, sec.title + " is empty")
                for (var r = 0; r < sec.rows.length; r++) {
                    verify(sec.rows[r].keys !== "", sec.title + " has a row with no keys")
                    verify(sec.rows[r].action !== "", sec.title + " has a row with no action")
                }
            }
        }

        function test_a_topic_filters_to_its_group() {
            help.selectTag("karaoke")
            compare(help.visibleSections.length, 1)
            compare(help.visibleSections[0].tag, "karaoke")
        }

        function test_all_shows_every_group() {
            compare(help.activeTag, "")
            compare(help.visibleSections.length, help.sections.length)
        }

        function test_left_and_right_walk_the_chips_and_wrap() {
            help.stepTag(-1)
            compare(help.activeTag, help.tags[help.tags.length - 1].tag)
            help.stepTag(1)
            compare(help.activeTag, "")
            help.stepTag(1)
            compare(help.activeTag, "general")
        }

        function test_seeker_only_has_a_chord() {
            var rows = allRows(help.sections)
            var found = false
            for (var i = 0; i < rows.length; i++) {
                if (rows[i].keys === "Alt + Shift + P") found = true
            }
            verify(found, "the reference does not list Alt + Shift + P")
        }

        // Every Alt chord the panel handles has to be findable here, or the
        // sheet quietly stops being the place you look up a key.
        function test_every_alt_chord_is_listed() {
            var expected = ["Alt+S", "Alt+T", "Alt+K", "Alt+A", "Alt+C", "Alt+O",
                "Alt+P", "Alt+Shift+P", "Alt+=", "Alt+-", "Alt+Shift++",
                "Alt+Shift+-"]
            var rows = allRows(help.sections)
            for (var e = 0; e < expected.length; e++) {
                var found = false
                for (var i = 0; i < rows.length; i++) {
                    // A row may list sibling chords together ("Alt+= / -"), so
                    // match either the whole cell or a /-separated part.
                    var parts = rows[i].keys.replace(/\s+/g, "").split("/")
                    for (var p = 0; p < parts.length; p++) {
                        if (parts[p].indexOf(expected[e]) === 0) found = true
                    }
                }
                verify(found, expected[e] + " is not in the reference")
            }
        }

        function test_no_cross_view_row_remains() {
            var rows = allRows(help.sections)
            for (var i = 0; i < rows.length; i++) {
                verify(rows[i].action.indexOf("works from the other") < 0,
                    "the cross-view row is back: " + rows[i].action)
            }
        }
    }
}
