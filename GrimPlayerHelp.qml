pragma ComponentBehavior: Bound
// The key reference, modal over the browser.
//
// A plain cheat sheet: what keystroke does what, and -- since the settings card
// and the tag editor are reached from this window rather than the bar -- how to
// reach those two screens and this one. It is read-only, so it takes no caret:
// the panel's key handler closes it on Esc, Q or ?, and scrolls it with j/k,
// PgUp/PgDn, Home/End and Space.
//
// The groups carry the same topic tags as the settings card, in the same order,
// and a chip row filters to one of them. Left/right walks the chips; the panel
// forwards those keys rather than reading them here, so a filtered sheet never
// steals a key from the player behind it.
//
// Clicking the scrim closes it, the way the settings card does.
import QtQuick
import QtQuick.Layouts
import qs.Commons

Item {
    id: root
    // A var alias for the shell's theme font object: qmllint cannot see the
    // tokens inside Style.font, so reading them directly warns on every one.
    readonly property var themeFont: Style.font

    property real uiScale: 1.0

    // The panel's colour tokens, injected, so the reference sits in the same
    // palette as the card and the browser behind it.
    property var theme: null
    readonly property color colBackground: theme ? theme.background : Color.background
    readonly property color colForeground: theme ? theme.foreground : Color.foreground
    readonly property color colMuted: theme ? theme.muted : Color.muted
    readonly property color colAccent: theme ? theme.accent : Color.accent

    signal dismissed()

    // Which topic the sheet is filtered to; the empty tag shows every group.
    // selectTag() is what the chips and the left/right keys call, so a change
    // always rewinds the sheet -- a filter that left the scroll at the old
    // position would open a group halfway down.
    property string activeTag: ""

    readonly property var tags: [
        { tag: "", name: "All" },
        { tag: "general", name: "General" },
        { tag: "nowPlaying", name: "Now playing" },
        { tag: "cover", name: "Cover" },
        { tag: "library", name: "Library view" },
        { tag: "album", name: "Album view" },
        { tag: "karaoke", name: "Karaoke view" }
    ]

    readonly property var visibleSections: root.activeTag === ""
        ? root.sections
        : root.sections.filter(function (s) { return s.tag === root.activeTag })

    // The panel owns the keyboard while this is up, so it asks these rather than
    // the sheet taking focus and reading keys itself. The step is one row, the
    // page is what a viewport shows; both are what the mouse wheel would move.
    readonly property real rowStep: Math.round(30 * uiScale)
    readonly property real pageStep: helpFlick.height

    function scrollBy(dy) {
        var max = Math.max(0, helpFlick.contentHeight - helpFlick.height)
        helpFlick.contentY = Math.max(0, Math.min(max, helpFlick.contentY + dy))
    }

    function scrollToEdge(edge) {
        helpFlick.contentY = edge > 0
            ? Math.max(0, helpFlick.contentHeight - helpFlick.height) : 0
    }

    function selectTag(tag) {
        root.activeTag = tag
        helpFlick.contentY = 0
    }

    // Reopening the sheet starts from the whole reference, top of the list: the
    // filter chosen last time is not a preference, it is a look-up.
    function reset() {
        root.selectTag("")
    }

    // Left/right over the chips, wrapping past All into the last topic.
    function stepTag(delta) {
        var at = 0
        for (var i = 0; i < root.tags.length; i++) {
            if (root.tags[i].tag === root.activeTag) at = i
        }
        at = (at + (delta < 0 ? -1 : 1) + root.tags.length) % root.tags.length
        root.selectTag(root.tags[at].tag)
    }

    // One block per topic, tagged with the same section tag the settings card
    // uses for its tab, so a key is found where its setting lives. The order is
    // the card's order: General first for the keys that work anywhere, then the
    // strip, then each surface. The key itself sits in a fixed column on the
    // left so the actions line up; the text follows.
    readonly property var sections: [
        {
            tag: "general",
            title: "General",
            rows: [
                { keys: "Alt + S", action: "Settings" },
                { keys: "Alt + T", action: "Tag editor — edit the selection's tags and cover" },
                { keys: "?", action: "This key reference" },
                { keys: "Esc", action: "Close a screen" },
                { keys: "Alt + =", action: "Text size up for the view on screen (Shift on Nordic layouts)" },
                { keys: "Alt + -", action: "Text size down for the view on screen" },
                { keys: "j   k", action: "Change row (Keyboard style: Vim)" },
                { keys: "h   l", action: "Change pane (Keyboard style: Vim)" },
                { keys: "g   G", action: "First / last row (Keyboard style: Vim)" },
                { keys: "Shift + h  l", action: "Seek ∓ 5 s (Keyboard style: Vim)" }
            ]
        },
        {
            tag: "nowPlaying",
            title: "Now playing",
            rows: [
                { keys: "Space", action: "Play / pause (adds a word to an active find)" },
                { keys: "Enter", action: "Play the artist, album or track under the caret" },
                { keys: "Ctrl + ← →", action: "Previous / next track" },
                { keys: "Ctrl + ↑ ↓", action: "Volume − / + 5%" },
                { keys: "Ctrl + M", action: "Mute / unmute" },
                { keys: "Ctrl + S", action: "Shuffle: off, album, artist, library" },
                { keys: "Ctrl + R", action: "Repeat: off, album, song" },
                { keys: "Shift + ← →", action: "Seek ∓ 5 s" },
                { keys: "Alb  Art  Lib", action: "Shuffle pool: album, artist, whole library" },
                { keys: "A   S", action: "Repeat: album, song" },
                { keys: "Alt + P", action: "Now playing bar — toggle the footer; karaoke starts without it and toggles for that session only" },
                { keys: "Alt + Shift + P", action: "Seeker style: Only — reduce the bar to one seek bar; saved for next time" }
            ]
        },
        {
            tag: "cover",
            title: "Cover",
            rows: [
                { keys: "Alt + C", action: "Cycle cover: library pane off/on/auto; karaoke beside/background/hidden" },
                { keys: "Alt + Shift + +", action: "Cover size up in the current view (? on Nordic layouts)" },
                { keys: "Alt + Shift + -", action: "Cover size down in the current view (_ on Nordic layouts)" }
            ]
        },
        {
            tag: "library",
            title: "Library view",
            rows: [
                { keys: "↑ ↓", action: "Change row" },
                { keys: "← →", action: "Change pane" },
                { keys: "Enter", action: "Play the artist, album or track under the caret" },
                { keys: "any letter, digit or -", action: "Jump by typing a name, or a track number in the tracks pane (Find style); Space adds a word to the find" },
                { keys: "Click", action: "Select a row" },
                { keys: "Right-click", action: "Open the row's folder, or its file selected" }
            ]
        },
        {
            tag: "album",
            title: "Album view",
            rows: [
                { keys: "Alt + A", action: "Album view — the playing album's titles and cover" },
                { keys: "↑ ↓ / j   k", action: "Change track" },
                { keys: "Enter", action: "Play the track under the caret" },
                { keys: "any letter, digit or -", action: "Jump by typing a track name or number" },
                { keys: "Click", action: "Play the track" },
                { keys: "Esc", action: "Back to the browser" }
            ]
        },
        {
            tag: "karaoke",
            title: "Karaoke view",
            rows: [
                { keys: "Alt + K", action: "Karaoke — toggle the lyrics-only view in the player" },
                { keys: "↑ ↓ / k j", action: "Previous / next timed lyric line" },
                { keys: "← → / h l", action: "Scroll the words up / down" },
                { keys: "PgUp  PgDn", action: "Scroll a page" },
                { keys: "Home  End", action: "Top / bottom" },
                { keys: "Click", action: "Seek to that line" },
                { keys: "Alt + O", action: "Background cover opacity (when the cover is in the background)" },
                { keys: "Alt + P", action: "Now playing bar — off by default in karaoke; toggles for that session only" }
            ]
        }
    ]

    readonly property int keysWidth: Math.round(190 * uiScale)

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.5)
        MouseArea {
            anchors.fill: parent
            onClicked: root.dismissed()
        }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(Math.round(760 * root.uiScale), parent.width - Math.round(32 * root.uiScale))
        height: Math.min(Math.round(620 * root.uiScale), parent.height - Math.round(32 * root.uiScale))
        radius: Math.round(12 * root.uiScale)
        color: root.colBackground
        border.width: 1
        border.color: Util.alpha(root.colForeground, 0.10)

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Math.round(24 * root.uiScale)
            spacing: 0

            Text {
                text: "Keyboard"
                textFormat: Text.PlainText
                color: root.colForeground
                font.pixelSize: Math.round(root.themeFont.body * root.uiScale)
                font.weight: Font.Bold
                font.letterSpacing: 0.6
            }

            // The same pills the settings card uses for its tabs, over the same
            // names: the two screens are read together, so a topic should not be
            // called one thing on the card and another here. All is the default,
            // and a Flow keeps every pill at its natural width when the panel is
            // narrow or the scale is large.
            Flow {
                id: tagFlow
                Layout.fillWidth: true
                Layout.topMargin: Math.round(10 * root.uiScale)
                Layout.preferredHeight: childrenRect.height
                spacing: Math.round(6 * root.uiScale)

                Repeater {
                    model: root.tags

                    delegate: Rectangle {
                        id: chip
                        required property var modelData
                        height: Math.round(26 * root.uiScale)
                        width: chipText.implicitWidth + Math.round(12 * root.uiScale)
                        radius: Math.round(5 * root.uiScale)
                        color: root.activeTag === chip.modelData.tag
                            ? Util.alpha(root.colAccent, 0.18)
                            : (chipMouse.containsMouse
                                ? Util.alpha(root.colForeground, 0.05) : "transparent")
                        border.width: root.activeTag === chip.modelData.tag ? 0 : 1
                        border.color: Util.alpha(root.colForeground, 0.12)

                        MouseArea {
                            id: chipMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectTag(chip.modelData.tag)
                        }

                        Text {
                            id: chipText
                            anchors.centerIn: parent
                            text: chip.modelData.name
                            textFormat: Text.PlainText
                            color: root.activeTag === chip.modelData.tag
                                ? root.colForeground : root.colMuted
                            font.pixelSize: Math.round(root.themeFont.bodySmall * root.uiScale)
                            font.weight: root.activeTag === chip.modelData.tag
                                ? Font.DemiBold : Font.Normal
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: Math.round(10 * root.uiScale)
                Layout.bottomMargin: Math.round(10 * root.uiScale)
                Layout.preferredHeight: 1
                color: Util.alpha(root.colForeground, 0.08)
            }

            Flickable {
                id: helpFlick
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: width
                contentHeight: contentColumn.implicitHeight
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: contentColumn
                    width: parent.width
                    spacing: 0

                    Repeater {
                        model: root.visibleSections

                        delegate: ColumnLayout {
                            id: section
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.topMargin: Math.round(14 * root.uiScale)
                            spacing: Math.round(2 * root.uiScale)

                            Text {
                                Layout.fillWidth: true
                                text: section.modelData.title
                                textFormat: Text.PlainText
                                color: root.colMuted
                                font.pixelSize: Math.round(root.themeFont.bodySmall * root.uiScale)
                                font.weight: Font.Bold
                                font.letterSpacing: 0.8
                                font.capitalization: Font.AllUppercase
                                topPadding: Math.round(2 * root.uiScale)
                                bottomPadding: Math.round(2 * root.uiScale)
                            }

                            Repeater {
                                model: section.modelData.rows

                                delegate: RowLayout {
                                    id: row
                                    required property var modelData
                                    Layout.fillWidth: true
                                    // A long action -- the typeahead line names two
                                    // panes and a find mode -- wraps instead of
                                    // eliding, so the row grows rather than losing
                                    // the half that explains it. 30 remains the
                                    // height of the one-line majority.
                                    Layout.preferredHeight: Math.max(
                                        Math.round(30 * root.uiScale), actionText.implicitHeight)
                                    spacing: Math.round(12 * root.uiScale)

                                    Text {
                                        Layout.preferredWidth: root.keysWidth
                                        text: row.modelData.keys
                                        textFormat: Text.PlainText
                                        color: root.colAccent
                                        font.pixelSize: Math.round(root.themeFont.body * root.uiScale)
                                        font.weight: Font.Bold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        id: actionText
                                        Layout.fillWidth: true
                                        text: row.modelData.action
                                        textFormat: Text.PlainText
                                        color: root.colForeground
                                        font.pixelSize: Math.round(root.themeFont.body * root.uiScale)
                                        wrapMode: Text.WordWrap
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: Math.round(12 * root.uiScale)
                Layout.bottomMargin: Math.round(10 * root.uiScale)
                Layout.preferredHeight: 1
                color: Util.alpha(root.colForeground, 0.08)
            }

            Text {
                text: "← / → topic · j / k scroll · Esc / Q closes"
                textFormat: Text.PlainText
                color: root.colMuted
                font.pixelSize: Math.round(root.themeFont.caption * root.uiScale)
                opacity: 0.8
            }
        }
    }
}
