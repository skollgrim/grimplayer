pragma ComponentBehavior: Bound
// Persisted preferences for GrimPlayer.
//
// shell.json decides how the panel is wired into the shell -- which service it
// talks to, whether it stays loaded -- but the things a person is likely to
// change while listening belong to the player itself: how thick the seeker
// draws, whether the lists stop or wrap at their ends.
//
// The values live in a JSON file under the shell state directory, written by
// hand rather than through PersistentProperties. PersistentProperties buffers
// writes and only flushes on its own schedule, so every shell restart -- and
// every plugin reload, which the shell does whenever a file here changes --
// dropped the buffer and came back at the code defaults. Loading and saving
// explicitly means a setting survives a restart the moment it is changed, and
// the code defaults below stay the fallback for a first run.
import QtQuick
import Quickshell
import Quickshell.Io
import "Paths.js" as Paths

Item {
    id: root

    // Scalars rather than one packed object: a typed property is what
    // round-trips through JSON cleanly, and the row table below only ever
    // reaches them through get/set closures.
    QtObject {
        id: store

        // The root MPD reports every file path relative to: mpd.conf's
        // music_directory. On a machine that has never saved a folder, the panel
        // adopts the value MPD reports over its own `config` command (see
        // GrimPlayer.adoptMusicDir); until then -- and for a remote or older MPD
        // that refuses that command -- it starts at $XDG_MUSIC_DIR, or ~/Music.
        // Every local path in the plugin follows it: tag saves, embedded
        // covers, sidecar lyrics and the folder shortcut. A value that is not
        // an absolute path is refused on load, leaving the default in place
        // rather than pointing every file operation at a path that cannot be
        // right.
        property string musicDir:
            Paths.musicDir(Quickshell.env("XDG_MUSIC_DIR"), Quickshell.env("HOME"))

        // Down on the last row goes to the top and up on the first goes to the
        // bottom. On by default, because a list that stops dead at both ends
        // reads like a scrollbar that ran out of document.
        property bool wrapAround: true

        // Logical pixels. The bar is centred in a slot the thickness itself sets
        // (see SeekBar), so a thick bar pushes the row taller rather than
        // spilling over the elapsed time above it. 9 is where the useful
        // settings start, and the rungs above it are for anyone who wants the
        // bar to read as a deliberate band under the now-playing strip.
        property int seekThickness: 9

        // Air above the now-playing title, in logical pixels. The strip grows by
        // this much and its content row is inset by the same amount, so raising
        // it adds breathing room without moving the title or the transport. The
        // small default keeps the strip tight on a laptop panel.
        property int stripTopGap: 2

        // Draw the now-playing footer at all. Alt+P flips the same setting; with
        // it off the panes and album view reclaim the strip's height.
        property bool showNowPlayingBar: true

        // How the track names itself. "stacked" keeps the title above its artist;
        // "single" joins them on one line as Artist - Title, giving the strip back
        // the row the second line used to take.
        property string stripLayout: "stacked"

        // Whether the artist line opens with the release's country flag. On by
        // default; off leaves the line starting at the name.
        property bool stripFlag: true

        // The two halves of the track name can take the foreground ink on their
        // own. This is emphasis, not weight: both always draw at normal weight,
        // and the switch only decides whether a half matches the title's brighter
        // voice or stays muted. Both start on, so the line reads as one name.
        property bool stripArtistEmphasis: true
        property bool stripTitleEmphasis: true

        // Year prefix on the albums pane, from the tracks' Date tags.
        property bool albumYears: true

        // Which edges of the playing row carry the accent bar: "none", "left",
        // "right" or "both". The tint is always on -- this only decides where
        // the bars sit, so "none" keeps the tint and drops the bars. The left
        // edge is the default: it marks the row in the margin before the labels
        // and leaves the duration on the right unobstructed.
        property string playingMarker: "left"
        property string coverDecodeSize: "medium"

        // Recolour the whole panel from the playing album's cover, instead
        // of following the shell theme. Off is the theme-following look.
        property bool adaptiveColors: false

        // Look up a cover from the stores (iTunes, then Deezer) for an album with
        // no sidecar and no embedded picture, and cache it for display. Off keeps
        // the player entirely offline and such albums on the placeholder.
        property bool fetchCovers: true

        // What the letter keys do in the lists: "find" jumps to a matching row
        // as it is typed, "vim" uses j/k/h/l/g/G, and "off" leaves letters
        // inert. The arrow keys navigate in every mode.
        property string keyboardStyle: "find"

        // Height of one list row in logical pixels. The gap between rows is
        // derived from this (an eighth of the row), so one control sets the whole
        // row rhythm -- a separate gap slider only ever fought the row height.
        property int rowSpacing: 28

        // Where the transient readouts sit: typed letters, the Ctrl transport reply
        // and MPD's error banner all share this home. Both places centre on the
        // tracks pane (yielding left when a floating cover is in the way):
        // "bottom" puts them in the band just above the now-playing strip, and
        // "center" floats them in the middle of the list area, where the eye already
        // is when the lists are long enough that a band readout is easy to miss.
        // The old key is kept so an existing file's choice survives the rename to
        // "Notice position"; a named choice leaves room for a third place.
        property string findPlace: "bottom"

        // One size for every transient notice: typed letters, the transport
        // reply and MPD's error line. It is an offset from each notice's own
        // resting size, so the default keeps the panel's current look and moving
        // the one knob moves all three together. The original "find" name stays
        // as the stored key; the settings row is now called "Notice size".
        property int findScale: 6

        // A faint line between rows. Off is the cleaner, flatter look.
        property bool rowSeparators: false

        // The heading bar atop each pane: the pane's name over an underline rule.
        // Off, the heading and its rule are dropped and the list starts at the
        // very top of the pane.
        property bool paneHeadings: false

        // Line width: the vertical rules between the panes, the underline beneath
        // each pane heading, and the two rules on the now-playing strip. One
        // setting for them all, so lines that meet the eye together carry the same
        // weight -- a divider and a heading underline that disagreed would read as
        // two different sorts of line. The cover's ring is deliberately not
        // one of them: it has its own width (coverBorderWidth) so the cover's frame
        // and the pane rules never drag each other along. The pane dividers are
        // always drawn, so this width always has something to size.
        property int borderWidth: 1

        // A quiet hairline along the strip's top edge, in the pane rule colour and
        // width. Off leaves the colour step in GrimTheme.strip as the only
        // boundary, which is how the strip looked before the rule. The hairline
        // stands down while the seeker itself is the edge.
        property bool stripSeparator: true

        // The bolder boundary: the seek bar runs the full width of the strip's
        // top edge, with the track details and controls beneath it. The strip
        // grows by the bar's slot and the row is inset by the same amount, so
        // the transport does not get pushed around when this is switched on.
        property bool stripSeekEdge: false

        // Reduce the footer to nothing but a thin, square seek bar that fills the
        // strip edge to edge. It takes precedence over the separator, top pad and
        // seeker-edge styling without changing any of those stored choices.
        property bool stripSeekerOnly: false

        // How the strip's progress reads. On, elapsed, seek and total share one
        // row and the strip gives back the space the old clock line took; off
        // restores the stacked seek and `elapsed / total` line.
        property bool progressInline: true

        // The card's single Seeker style row, derived from the two stored
        // switches above. It is never persisted: existing files keep their
        // booleans, and Alt+Shift+P writes through the same row. Choosing Only
        // leaves the edge choice underneath alone, so toggling it off returns
        // to Edge or Bar.
        readonly property string seekerStyle: stripSeekerOnly ? "only"
            : (stripSeekEdge ? "edge" : "bar")

        // The clock is a detail beside the track, not a second artist line, so
        // it is an offset from the theme's small body rather than from the body
        // the artist uses. Zero keeps the resting look; the rungs either side
        // let the clock be nudged without borrowing the artist's size again.
        property int fontTime: 0

        property bool coverBorder: false
        property bool coverGlow: true
        property bool coverPlaceholder: true
        property int coverBorderWidth: 1

        // The small preview of the album that follows the playing one, shown in
        // album view above the now-playing bar. Off leaves that corner empty; the
        // size is a share of the default tile, so the preview can be nudged
        // without changing the panel's general UI scale.
        property bool upNextCover: true
        property int upNextCoverSize: 150

        // Which details make up album view's heading: one multi-select set, so
        // the artist, album, year and running time are offered in a single row
        // and each can be lit or dark on its own. The order here is the order
        // the segments are drawn in, and the heading still leads with the artist
        // whenever it is shown.
        property var albumInfoParts: ["artist", "title", "year", "duration"]
        // Where those details sit. "titles" keeps them directly above the
        // centred titles as one block, so they ride with the album's length.
        // "top" pins them to the top of the column at the reading margin, where
        // they hold still while the album changes and line up with the cover's
        // frame; a short album then centres below them instead of moving them.
        property string albumInfoPosition: "titles"
        // Absolute pixel size of the album heading, with a 6px floor, independent
        // of Up next text, which belongs to the Up next label and MPD status
        // line. The heading always follows the titles' alignment, and its label
        // weight is fixed: size is the only appearance knob left.
        property int albumInfoSize: 12

        // Album view's track list has its own type size and rhythm: the large
        // centred titles are read at a glance while the record plays, so the
        // browser's "Rows" no longer changes them. Both are offsets from the
        // current look -- zero keeps today's type and gap exactly as they are.
        property int albumFont: 0
        property int albumTrackSpacing: 0

        // Where album view's titles sit. "center" is the surface's own look;
        // "left" lines them up with the column margin. The words beside them have
        // their own alignment under Karaoke view, so the two columns can be lined
        // up independently.
        property string trackAlign: "center"

        // The playing track's lyrics beside the album's titles, sharing album
        // view with the compact track column. Off leaves the surface to the
        // record alone.
        property bool albumLyrics: false

        // How the tracks pane writes each number before its title. "dot" is
        // "01. Title" and "dash" is "01 - Title"; both are zero-padded to two
        // digits so a column of tracks lines up.
        property string trackNumberFormat: "dot"

        // Draw the track numbers in the muted ink, the same grey as the
        // durations, so the titles lead and the numbers read as quiet indexes.
        property bool trackNumberMuted: false

        // Corner radius of the cover, in logical pixels. Zero draws a plain
        // square, corner to corner; the border ring follows the same radius.
        // One value dresses the library's floating cover, album view and
        // karaoke's side cover; the library's full pane and karaoke's background
        // wash stay square.
        property int coverRoundness: 20

        // Which repeat mode the panel is in: 0 off, 1 repeat album, 2 repeat song.
        // Stored here rather than read back from MPD because album repeat is a loop
        // this player performs itself: MPD's repeat is a plain boolean over the
        // whole queue and its flag stays off in album mode, so the stored mode is
        // the only place the real answer lives.
        property int repeatMode: 0

        // Which shuffle scope is in force: 0 off, 1 the playing album, 2 the
        // artist, 3 the whole library. MPD's random flag says only that something
        // is shuffled, never what the pool is, so the scope lives here for the same
        // reason the repeat mode does.
        property int shuffleMode: 0

        // Cover sizing, as a percentage of the pane region -- everything above
        // the now-playing strip. A share rather than a pixel count, so 100% fills
        // that region from the very top of the player to the strip at any window
        // size, and a smaller value scales with the window instead of meaning one
        // thing on a laptop and another on a large screen. Drives both placements:
        // the floating corner cover and the cover pane. The stored value is used
        // when the cover pane is pinned on or off; under "auto" the window picks
        // the placement and the panel derives the share to match, so the card hides
        // this slider there. Pinning still moves it between 100% (pane, where the
        // cover is the point) and 30% (floating, where it is a corner accent), so
        // toggling the pane lands on a sensible size without a second slider to
        // visit.
        property int coverScale: 30

        // The covers album view and karaoke size for themselves, as a share of
        // the room each layout can give them: 100 leaves the natural fit alone,
        // smaller values hold the cover back. The library/browser cover keeps its
        // own size under Library view (coverScale); these two live with their views.
        property int albumCoverScale: 100
        property int karaokeCoverScale: 100

        // How long a cover takes to fade in when the album changes, in
        // milliseconds. Zero swaps instantly. The previous cover stays on screen
        // until the new one is ready either way, so even zero is flicker-free --
        // this only decides whether the swap is visibly animated.
        property int coverTransition: 400

        // Where the cover sits: pinned in its own pane on the right ("on"),
        // pinned as the small floating corner cover ("off"), or left to "auto",
        // which shows the pane on a window with room for it beside the three
        // lists and falls back to the floating cover when the window is small.
        property string coverBandMode: "auto"

        // The smallest the panel may get, as a share of the usable width of the
        // screen it is on, and still keep the cover pane. At or above that share
        // the pane shows; smaller than it the cover folds into the floating corner
        // cover. A share of the screen rather than a pixel count, so the same
        // tiled half makes the same call on a small laptop and a large desktop
        // instead of the figure meaning one thing on one panel and another on the
        // next. The usable width is the screen less the compositor's own frame
        // (see the panel), which is what a maximised window actually measures, so
        // 100% means "fills the screen" rather than a figure nothing can reach.
        // 100% is the strictest end -- only a window filling the whole screen
        // keeps the pane -- and each step down admits smaller windows.
        property int coverBandMinPct: 100

        // Where the cover sits vertically inside the cover pane: "top",
        // "middle" or "bottom". Only meaningful while cover band is active.
        property string coverBandAlign: "middle"

        // Keep a margin between the cover and the library pane edges. Off runs the
        // browser cover flush; on restores the inset on all four sides. Album view
        // keeps the same right margin as karaoke either way. Only meaningful while
        // cover band is active.
        property bool coverPadding: false

        // Interface sizing. uiScale is a single multiplier over every derived size --
        // rows, gap, fonts, icons and covers -- so one slider rescales the
        // whole player rather than only the lists.
        // The range runs 50% to 150%: far enough down to matter on a 4K screen,
        // far enough up to matter on a laptop.
        property real uiScale: 1.0

        // How solid the settings card is over the panel. One keeps the opaque
        // card it has always had; lower values let the dimmed player show through.
        property real settingsOpacity: 1.0

        // Icons
        property int iconSize: 16

        // Font sizes are offsets from the active Omarchy theme, not absolutes.
        // Zero means "whatever the theme says", so switching theme still
        // restyles the panel and these only nudge it from there. Storing an
        // absolute here fought the theme on every theme switch.
        property int fontTitle: 0
        property int fontSubtitle: 0
        property int fontBody: 2
        property int fontBodySmall: 4
        // The Up next label and the MPD status line read a little larger than the
        // theme's caption. Four pixels up is the resting look; it is still an
        // offset, so a theme change restyles the two lines with everything else.
        property int fontCaption: 4

        // ---- lyrics ----
        //
        // The lyric surfaces are set apart from the lists: they have their own
        // size offsets, line spacing and measure rather than borrowing the pane
        // rows' values. Every default here reproduces the views as they looked
        // before these settings existed.
        //
        // Marking the current line is the point. karaokeFollow governs both
        // word surfaces that remain: karaoke itself and the words that share
        // album view. "follow" scrolls to the line, "highlight" marks it in
        // place and "off" marks nothing.
        property string karaokeFollow: "follow"
        // Gap between lyric lines, in logical pixels. Shared by karaoke and the
        // words beside album view's titles.
        property int lyricsSpacing: 8
        // How far the non-current lines fade: "subtle", "medium" or "strong".
        // Shared by both surfaces.
        property string lyricsDim: "medium"

        // ---- karaoke view ----
        //
        // Karaoke's size is an offset from the theme body so it can grow for a
        // room read from across the room or shrink below the theme when the
        // words should stay quiet. Album view's companion words borrow this
        // offset without the across-the-room boost. It starts at the old lyrics
        // default so the view opens as it did before the setting existed.
        property int karaokeFont: 2
        // Where the words sit. Centre is where karaoke opened; left lines them
        // up with the margin beside the cover. Album view's words use it too,
        // independently of that view's own title alignment.
        property string karaokeAlign: "center"
        // The words' frame in karaoke: how far they are held from the pane's top
        // edge and from the now-playing strip below, in logical pixels scaled
        // with the interface like the strip's own top gap. One value moves both
        // ends together, keeping the frame symmetric. Zero runs the words flush
        // top and bottom, letting them reach the strip the way album view's
        // titles do; it does not touch the words beside album view's titles.
        property int karaokeLyricsMargin: 0
        // Which details are written above karaoke's scrolling words: one
        // multi-select set, so the artist and track title start lit and the
        // album and track's own length can join on their own. The header sits
        // outside the scroll, so the details stay put while the words move.
        property var karaokeInfoParts: ["artist", "title"]
        // Where those details sit. "lyrics" keeps the heading directly above the
        // first line as one centred block, so it moves with the length of the
        // song. "top" pins it to the top of the words' frame at the vertical
        // margin, where it holds still while the words scroll beneath it; a
        // short set then starts at the top instead of carrying the heading down.
        property string karaokeInfoPosition: "lyrics"
        // Pixel size of the heading above the karaoke words, and above the lyrics
        // sharing album view. It starts where album view's heading starts, but a
        // slider lets the two headings be sized apart when one surface needs it.
        property int karaokeInfoSize: 12
        // Where karaoke puts the cover: "side" sets it to the right of the
        // lyrics and shifts the text left, "background" lays a sized wash over
        // the view at low opacity behind the text, and "hide" leaves the lyrics
        // centred on their own. A separate choice from the side pane: the two
        // layouts are different enough that hiding one should not silently hide
        // the other.
        property string karaokeCover: "side"
        // How strongly the background cover shows through. Only read in the
        // "background" mode; a side cover is drawn at full strength.
        property real karaokeCoverOpacity: 0.2
        // How much of the karaoke view the background cover fills. Separate from
        // the side cover's size: a wash can be pulled in without shrinking the
        // square cover beside the words. 100 is the full-window wash.
        property int karaokeBackgroundScale: 100

        // ---- shared lyric behaviour ----
        //
        // These apply to the words wherever they are drawn: karaoke, and album
        // view when it shares the playing track's lyrics.
        // How long a manual scroll suspends following before the view returns
        // to the playing line. Zero never resumes: the reader keeps the view
        // where they put it until the track changes or the view is reopened.
        property int lyricsResume: 5000
        // Ask lrclib when a track has nothing on disk. Off keeps the player
        // offline and local-only, the same promise Fetch covers makes.
        property bool lyricsDownloads: true
        // Clicking a timed lyric line seeks to it. Off makes the text inert,
        // for anyone who would rather not seek by accident.
        property bool lyricsClickSeek: true
    }

    // ---- persistence ----
    //
    // The file is the record of what the user chose; the properties above are
    // only the fallback for a machine that has never opened the settings card.
    // Every write goes through saveSoon() so a slider drag is one file write
    // rather than one per pixel.

    readonly property string stateDir:
        Paths.stateDir(Quickshell.env("XDG_STATE_HOME"), Quickshell.env("HOME"))
    readonly property string statePath: stateDir + "/settings.json"

    // Quickshell.Io cannot make a directory, so the mkdir below has to run before
    // the first write. Writes are blocked until it reports back rather than
    // raced against it: on a first run the save would otherwise land in a
    // directory that does not exist yet and be lost silently.
    property bool stateDirReady: false

    // What reset() restores: the store's own initialisers, captured before the
    // stored file is applied. Keeping them here rather than in every entry means
    // a row cannot drift from the state it is meant to restore -- the property
    // declaration at the top of this file is the only place a default is written
    // down -- and adding an option still needs nothing else.
    property var codeDefaults: ({})

    // Whether the current music folder came from the stored file or from a
    // choice made in the card. False on a machine that has never saved one,
    // which is the only state in which the service may adopt MPD's own
    // music_directory over the XDG default. Not persisted: a file that carries a
    // musicDir is itself the record that one was chosen.
    property bool musicDirSaved: false

    FileView {
        id: stateFile
        path: root.statePath
        // The shell edits this file only through us, so watching it would just
        // bounce our own writes back at us.
        watchChanges: false
        printErrors: false
        // Blocking is what makes the synchronous read in Component.onCompleted
        // below actually see anything. Without it FileView loads on a later tick,
        // text() is still empty when the panes have already bound to the
        // defaults, and every stored setting silently loses to its default.
        blockLoading: true
        blockWrites: !root.stateDirReady
        // Write to a temporary file and rename it into place. The obvious way to
        // write this -- `cat >` from a shell -- truncates first and writes second,
        // so two saves close together, or a shell restart mid-write, could leave
        // half a file behind. applyStored() would then meet unparseable JSON and
        // quietly reset every setting to its default, which reads as "the panel
        // forgot everything" rather than as the corruption it was. atomicWrites
        // means a reader only ever sees a whole file.
        atomicWrites: true
    }

    // `mkdir -p` in argv form, so no shell is involved: nothing to quote, and no
    // JSON anywhere near a command line. It is idempotent, so running it on every
    // start costs nothing once the directory exists. This is the only subprocess
    // left in the plugin, and it makes a directory rather than doing any of the
    // panel's work.
    Process {
        id: mkdirProc
        running: true
        command: ["mkdir", "-p", root.stateDir]
        onExited: {
            root.stateDirReady = true
        }
    }

    // Coalesces bursts of changes -- a slider drag, or reset() walking every
    // entry -- into a single write once the user stops moving.
    Timer {
        id: saveTimer
        interval: 400
        repeat: false
        onTriggered: root.saveNow()
    }

    function saveSoon() {
        saveTimer.restart()
    }

    function saveNow() {
        var out = {}
        // Only real properties, not the id or the functions hanging off it.
        var keys = ["musicDir", "wrapAround", "seekThickness", "stripTopGap", "showNowPlayingBar", "stripLayout", "stripFlag", "stripArtistEmphasis", "stripTitleEmphasis", "albumYears",
                    "playingMarker", "adaptiveColors", "fetchCovers",
                    "keyboardStyle", "rowSpacing", "findPlace",
                    "findScale", "rowSeparators",
                    "paneHeadings", "borderWidth", "stripSeparator",
                    "stripSeekEdge", "stripSeekerOnly", "progressInline", "coverBorder", "coverGlow", "coverPlaceholder",
                    "coverBorderWidth", "coverRoundness",
                    "upNextCover", "upNextCoverSize",
                    "albumInfoParts",
                    "albumInfoPosition", "albumInfoSize",
                    "albumFont", "albumTrackSpacing",
                    "trackAlign", "albumLyrics",
                    "repeatMode", "shuffleMode", "coverScale",
                    "albumCoverScale", "karaokeCoverScale",
                    "trackNumberFormat", "trackNumberMuted",
                    "coverTransition", "coverBandMode", "coverBandAlign", "coverPadding",
                    "coverBandMinPct",
                    "uiScale", "settingsOpacity", "iconSize",
                    "fontTitle", "fontSubtitle", "fontBody", "fontTime", "fontBodySmall",
                    "fontCaption", "coverDecodeSize",
                    "karaokeAlign", "karaokeFollow",
                    "karaokeLyricsMargin",
                    "lyricsDim", "lyricsResume", "lyricsSpacing",
                    "karaokeFont", "karaokeInfoParts", "karaokeInfoPosition",
                    "karaokeInfoSize", "karaokeCover",
                    "karaokeCoverOpacity", "karaokeBackgroundScale",
                    "lyricsClickSeek", "lyricsDownloads"]
        for (var i = 0; i < keys.length; i++) {
            var k = keys[i]
            if (store[k] !== undefined) out[k] = store[k]
        }
        // The schema this file was written under. Bumped only when the meaning of
        // a stored value changes rather than the value itself, so a load can tell
        // an old file from a new one. The first renumbered the repeat modes; the
        // second changed album details' size from a theme offset to pixels; the
        // third gave karaoke's header its own size.
        out.version = 4
        var body = JSON.stringify(out, null, 2)
        // The same FileView that reads the file writes it back, so there is one
        // code path for persistence rather than a native read beside a shell
        // write. atomicWrites on the FileView is what makes this safe to call on
        // every change.
        stateFile.setText(body)
    }

    // The settings-row entry behind a stored key, or null. repeatMode has no row
    // (the repeat button writes it), so it is handled by range below.
    function entryFor(key) {
        for (var i = 0; i < entries.length; i++) {
            if (entries[i].key === key) return entries[i]
        }
        return null
    }

    // Album detail size was an offset from the theme's 12px small text; it is a
    // pixel size now. Older files keep their look by adding the old offset to
    // that base, snapped to the even rungs the row offers. An unreadable value
    // is left alone so the option check below can keep the resting size.
    function detailPixelSize(offset) {
        var n = Number(offset)
        if (!isFinite(n)) return NaN
        var px = Math.round(12 + n)
        return Math.max(6, Math.min(28, Math.round(px / 2) * 2))
    }

    // Applies a stored object over the defaults. Unknown keys are ignored and a
    // value that is not one this version offers -- the wrong type, or a number
    // or name outside the entry's options -- is dropped, so a hand-edited,
    // restored or older file degrades to "that one setting is at its default"
    // rather than taking the panel down with it. The type check alone was not
    // enough: a stored uiScale of 0 is a number, and it collapsed the settings
    // card and the now-playing strip to nothing with no way back from inside
    // the panel.
    function applyStored(obj) {
        if (!obj || typeof obj !== "object") return
        // The strip's two switches were briefly called Bold artist and Bold
        // title. Their names now say what the switch really does -- choose the
        // brighter ink or the muted one -- so an existing choice moves across
        // rather than being forgotten under the old keys.
        if (obj.stripArtistEmphasis === undefined
                && typeof obj.stripArtistBold === "boolean")
            obj.stripArtistEmphasis = obj.stripArtistBold
        if (obj.stripTitleEmphasis === undefined
                && typeof obj.stripTitleBold === "boolean")
            obj.stripTitleEmphasis = obj.stripTitleBold
        // A file written before the cover gained modes stored the band as a
        // boolean. Keep that choice: true means the band and false means off,
        // rather than letting the value fail the type check and fall back to the
        // default.
        if (obj && typeof obj.coverBand === "boolean" && obj.coverBandMode === undefined) {
            obj.coverBandMode = obj.coverBand ? "on" : "off"
        }
        // Corner rounding was a toggle; it is a radius now. A file that chose
        // square keeps square, and one that chose round keeps the old 10px look.
        // An explicit radius always wins over the old switch.
        if (obj.coverRoundness === undefined && obj.coverRounded !== undefined)
            obj.coverRoundness = obj.coverRounded ? 10 : 0
        // The clock was a Small/Regular switch; it is a theme offset now. True
        // keeps the resting small size, false keeps the old Regular look one
        // pixel up on the default theme. An explicit fontTime always wins.
        if (obj.fontTime === undefined && typeof obj.quietTime === "boolean")
            obj.fontTime = obj.quietTime ? 0 : 1
        // The playing row's tint used to be a switch; it is always on now. A
        // file that chose where the accent bar sits keeps that choice.
        if (obj.playingMarker === undefined && obj.playingMarkerSides !== undefined)
            obj.playingMarker = obj.playingMarkerSides
        // Vim keys and type-to-find were two switches over the same letter keys,
        // so they are one choice now. Vim wins when both were on; with both off
        // the letters stay inert. An explicit keyboardStyle always wins.
        if (obj.keyboardStyle === undefined
                && (obj.vimKeys !== undefined || obj.typeaheadSearch !== undefined)) {
            if (obj.vimKeys === true) obj.keyboardStyle = "vim"
            else if (obj.typeaheadSearch === false) obj.keyboardStyle = "off"
            else obj.keyboardStyle = "find"
        }
        // The find readout moved with the setting's rename. Its old second home
        // was the artists pane's corner, which no longer exists: keep the band
        // placement rather than falling back to the default by accident.
        if (obj.findPlace === undefined && obj.typeaheadPlace !== undefined)
            obj.findPlace = obj.typeaheadPlace === "corner" ? "bottom" : obj.typeaheadPlace
        if (obj.findScale === undefined && obj.typeaheadScale !== undefined)
            obj.findScale = obj.typeaheadScale
        // Alignment used to be one setting for the album's titles and the words
        // sharing the surface. It is now split: trackAlign for the titles, and
        // karaokeAlign for the words wherever they appear. A file with the old
        // key keeps the title alignment it chose; the words keep the alignment
        // they had under karaoke view, which is now the one setting they share.
        if (obj.trackAlign === undefined && obj.albumAlign !== undefined) {
            obj.trackAlign = obj.albumAlign
        }
        // The album caption used to be a plain switch. A file that chose it keeps
        // the same surface: on keeps every detail, off shows none of them.
        if (obj.albumInfo === undefined && obj.albumCaption !== undefined) {
            obj.albumInfo = obj.albumCaption ? "full" : "off"
        }
        // The single album-details cycle and the per-piece switches that followed
        // it are now one multi-select set. Fold whatever the file carries into
        // that set when the new key is absent; an explicit set always wins.
        // "title" named the record, "artist" put the artist in its place, "both"
        // added the artist beneath the record, and "full" added the year and
        // running time.
        if (obj.albumInfoParts === undefined) {
            var albumWants = {
                artist: obj.albumInfoArtist,
                title: obj.albumInfoTitle,
                year: obj.albumInfoYear,
                duration: obj.albumInfoDuration
            }
            var oldAlbumInfo = obj.albumInfo
            var hasAlbumLegacy = albumWants.artist !== undefined
                || albumWants.title !== undefined
                || albumWants.year !== undefined
                || albumWants.duration !== undefined
            if (oldAlbumInfo === "off" || oldAlbumInfo === "title"
                    || oldAlbumInfo === "artist" || oldAlbumInfo === "both"
                    || oldAlbumInfo === "full") {
                hasAlbumLegacy = true
                if (albumWants.title === undefined)
                    albumWants.title = oldAlbumInfo !== "off" && oldAlbumInfo !== "artist"
                if (albumWants.artist === undefined)
                    albumWants.artist = oldAlbumInfo === "artist"
                        || oldAlbumInfo === "both" || oldAlbumInfo === "full"
                if (albumWants.year === undefined)
                    albumWants.year = oldAlbumInfo === "full"
                if (albumWants.duration === undefined)
                    albumWants.duration = oldAlbumInfo === "full"
            }
            // A file with nothing old to fold leaves the set alone, so a later
            // applyStored that carries only an unrelated retired key cannot reset
            // a set the player already holds.
            if (hasAlbumLegacy) {
                var albumOptions = ["artist", "title", "year", "duration"]
                var albumParts = []
                for (var ap = 0; ap < albumOptions.length; ap++) {
                    var albumPart = albumOptions[ap]
                    var albumShow = albumWants[albumPart]
                    if (albumShow === undefined)
                        albumShow = (store.albumInfoParts || []).indexOf(albumPart) !== -1
                    if (albumShow === true) albumParts.push(albumPart)
                }
                obj.albumInfoParts = albumParts
            }
        }
        // Caption style and caption size were two rows over the same line before
        // Up next text took over, and that row also sizes the MPD status line.
        // Fold the old style's size lift into that shared offset so those two
        // lines keep their look. The caption's own style is gone -- both headers
        // are drawn as labels now -- but the old style still says how large the
        // details used to be. The old key is read only here; it is never written
        // back. A file with no offset starts from the row's new +4 resting size.
        var oldCaptionStyle = obj.albumInfoStyle
        var oldStyleLift = oldCaptionStyle === "heading" ? 4
            : oldCaptionStyle === "label" ? 1 : 0
        var oldInfoOffset = Number(obj.fontCaption)
        var oldInfoReadable = isFinite(oldInfoOffset)
        if (oldStyleLift !== 0) {
            var captionBase = oldInfoReadable ? oldInfoOffset : codeDefaults.fontCaption
            obj.fontCaption = Math.max(-4,
                Math.min(16, captionBase + oldStyleLift))
        }
        // Version 3 changed the detail size from an offset to a pixel size. An
        // older file's stored number, or its Up next text offset where there was
        // no detail row yet, is converted before the row's options are checked.
        // The detail conversion starts from the old zero offset, not the row's
        // new +4 resting size, so an old heading still lands at 16px.
        var legacyDetailSize = Number(obj.version || 0) < 3
        var legacyDetailOffset = (oldInfoReadable ? oldInfoOffset : 0) + oldStyleLift
        var rawDetailSize = legacyDetailSize
            ? (obj.albumInfoSize !== undefined ? obj.albumInfoSize : legacyDetailOffset)
            : (obj.albumInfoSize !== undefined ? obj.albumInfoSize : 12)
        var infoBase = Number(rawDetailSize)
        var infoFinite = isFinite(infoBase)
        if (!infoFinite) infoBase = legacyDetailSize ? 0 : 12
        if (legacyDetailSize && infoFinite) obj.albumInfoSize = detailPixelSize(infoBase)
        // Version 4 gave karaoke's header its own size. A file from before the
        // split has no key, so seed it from the album caption size the header was
        // already using. An explicit new value always wins.
        if (obj.karaokeInfoSize === undefined && Number(obj.version || 0) < 4
                && typeof obj.albumInfoSize === "number") {
            obj.karaokeInfoSize = obj.albumInfoSize
        }
        // Karaoke used to share the old reading view's size. A file written
        // before the split has no karaokeFont, so seed it from that size: the
        // karaoke text keeps the size it had. A file that has neither keeps the
        // default. The old key is never written back.
        if (obj.karaokeFont === undefined && obj.lyricsFont !== undefined) {
            obj.karaokeFont = obj.lyricsFont
        }
        // The karaoke cover was a plain switch before it gained placements. A
        // stored true keeps the cover on the new default side; false keeps it
        // hidden rather than letting the old value fail the type check and
        // silently turn the cover back on.
        if (typeof obj.karaokeCover === "boolean") {
            obj.karaokeCover = obj.karaokeCover ? "side" : "hide"
        }
        // The header above the words used to have its own switches on each
        // surface; those are one multi-select set now. The reading view is gone,
        // so its switches seed the set where no karaoke switch was stored. Those
        // switches in turn outrank the older combined choices, which fold in
        // only when no explicit switch survives: "off" shows nothing,
        // "title"/"track" only the name, "both" the name and artist, and "all"
        // the album as well. Every old key is a load-time input only; none of
        // them is written back.
        if (obj.karaokeInfoParts === undefined) {
            var karaokeWants = {
                artist: obj.karaokeInfoArtist,
                title: obj.karaokeInfoTitle,
                album: obj.karaokeInfoAlbum,
                duration: obj.karaokeInfoDuration
            }
            if (karaokeWants.title === undefined && typeof obj.lyricsInfoTitle === "boolean")
                karaokeWants.title = obj.lyricsInfoTitle
            if (karaokeWants.artist === undefined && typeof obj.lyricsInfoArtist === "boolean")
                karaokeWants.artist = obj.lyricsInfoArtist
            if (karaokeWants.album === undefined && typeof obj.lyricsInfoAlbum === "boolean")
                karaokeWants.album = obj.lyricsInfoAlbum

            var oldKaraokeInfo = obj.karaokeInfo
            var hasKaraokeLegacy = karaokeWants.artist !== undefined
                || karaokeWants.title !== undefined
                || karaokeWants.album !== undefined
                || karaokeWants.duration !== undefined
                || obj.lyricsInfoTitle !== undefined
                || obj.lyricsInfoArtist !== undefined
                || obj.lyricsInfoAlbum !== undefined
            var oldHeaderInfo = null
            if (oldKaraokeInfo === "off" || oldKaraokeInfo === "track"
                    || oldKaraokeInfo === "both" || oldKaraokeInfo === "all") {
                oldHeaderInfo = oldKaraokeInfo
            } else if (obj.lyricsInfo === "off" || obj.lyricsInfo === "title"
                       || obj.lyricsInfo === "both") {
                oldHeaderInfo = obj.lyricsInfo
            }
            if (oldHeaderInfo !== null) {
                hasKaraokeLegacy = true
                if (karaokeWants.title === undefined)
                    karaokeWants.title = oldHeaderInfo !== "off"
                if (karaokeWants.artist === undefined)
                    karaokeWants.artist = oldHeaderInfo === "both" || oldHeaderInfo === "all"
                if (karaokeWants.album === undefined)
                    karaokeWants.album = oldHeaderInfo === "all"
            }
            // Only rebuild the set when the file actually carries something old.
            // A later applyStored with just an unrecognised retired key must not
            // throw away the set the player already holds.
            if (hasKaraokeLegacy) {
                var karaokeOptions = ["artist", "title", "album", "duration"]
                var karaokeParts = []
                for (var kp = 0; kp < karaokeOptions.length; kp++) {
                    var karaokePart = karaokeOptions[kp]
                    var karaokeShow = karaokeWants[karaokePart]
                    if (karaokeShow === undefined)
                        karaokeShow = (store.karaokeInfoParts || []).indexOf(karaokePart) !== -1
                    if (karaokeShow === true) karaokeParts.push(karaokePart)
                }
                obj.karaokeInfoParts = karaokeParts
            }
        }
        // Album view and karaoke's side cover used to share one size. Seed both
        // view rows from the old key so an existing file keeps the size it had;
        // an explicit new key always wins. The background wash was seeded from
        // the same old value when it gained its own row.
        if (obj.stageCoverScale !== undefined) {
            // The old row reached 10%; the new one starts at 50, so lift a
            // smaller saved value into the first rung rather than losing it.
            var oldStage = Number(obj.stageCoverScale)
            if (isFinite(oldStage)) {
                if (obj.albumCoverScale === undefined)
                    obj.albumCoverScale = Math.max(50, Math.min(150, oldStage))
                if (obj.karaokeCoverScale === undefined)
                    obj.karaokeCoverScale = Math.max(50, Math.min(110, oldStage))
            }
            if (obj.karaokeBackgroundScale === undefined)
                obj.karaokeBackgroundScale = obj.stageCoverScale
        }
        for (var k in obj) {
            if (store[k] === undefined) continue
            var v = obj[k]
            var current = store[k]
            var entry = root.entryFor(k)
            if (entry) {
                // The Seeker style row is derived from two stored switches, so
                // it has no property of its own in the file. Its writer is the
                // row itself; a stray value in a hand-edited file is ignored.
                if (entry.derived) continue
                // A free-text row has no rungs to check against. Its own
                // normaliser decides: an absolute path (with ~ expanded and a
                // trailing slash dropped) is accepted, anything else leaves the
                // default in place.
                if (entry.kind === "text") {
                    if (typeof v === "string") {
                        var clean = entry.normalize ? entry.normalize(v) : v
                        if (clean !== "" && clean !== undefined) {
                            store[k] = clean
                            // A folder in the file is a folder that was chosen, or
                            // one an earlier run adopted and wrote down. Either way
                            // the MPD hint must not move it again.
                            if (k === "musicDir") root.musicDirSaved = true
                        }
                    }
                    continue
                }
                // A multi-select row stores an array of the options that are on.
                // Unknown or repeated members are dropped and the rest are put
                // back into the row's own order, so a hand-edited file cannot
                // make the same set print or save two ways.
                if (isMulti(entry)) {
                    if (Array.isArray(v)) {
                        var offeredParts = entry.options || []
                        var cleanParts = []
                        for (var mp = 0; mp < offeredParts.length; mp++) {
                            if (v.indexOf(offeredParts[mp]) !== -1)
                                cleanParts.push(offeredParts[mp])
                        }
                        store[k] = cleanParts
                    }
                    continue
                }
                var offered = entry.options || []
                var accepted = false
                for (var i = 0; i < offered.length; i++) {
                    if (offered[i] === v && typeof offered[i] === typeof current) {
                        accepted = true
                        break
                    }
                }
                if (accepted) store[k] = v
                continue
            }
            // No settings row: the repeat and shuffle modes, whose values are
            // checked by range, and the two switches behind Seeker style. Files
            // written before that row was combined still carry the switches, so
            // keeping them boolean preserves an existing choice.
            if ((k === "stripSeekEdge" || k === "stripSeekerOnly")
                    && typeof v === "boolean") {
                store[k] = v
                continue
            }
            if (k === "repeatMode" && typeof v === "number")
                store[k] = Math.max(0, Math.min(2, Math.round(v)))
            else if (k === "shuffleMode" && typeof v === "number")
                store[k] = Math.max(0, Math.min(3, Math.round(v)))
        }
    }

    // Takes MPD's own music_directory as the root, once, when no folder has ever
    // been saved. After this the value is an ordinary explicit setting: the card
    // shows what the player uses, a later edit is not overwritten by the hint on
    // the next start, and a library the user chose is never silently moved.
    // Returns whether the store actually changed, so tests can tell adoption
    // from a no-op. A hint that is not a usable absolute path is ignored.
    function adoptMusicDir(value) {
        if (root.musicDirSaved) return false
        var clean = Paths.musicRoot(value, Quickshell.env("HOME"))
        if (clean === "") return false
        // A hint that agrees with the default still settles the question: the
        // derived value was right, so there is nothing to write and nothing to
        // keep asking MPD about.
        root.musicDirSaved = true
        if (clean === store.musicDir) return false
        store.musicDir = clean
        saveSoon()
        return true
    }

    Component.onCompleted: {
        // Capture the defaults while the store still holds them: this runs before
        // applyStored() touches a single one, and never again.
        for (var d = 0; d < entries.length; d++) {
            // An action row holds no value, so it has no default to capture.
            if (root.isAction(entries[d])) continue
            codeDefaults[entries[d].key] = store[entries[d].key]
        }
        // Read synchronously: the panel mounts at shell startup and the panes
        // bind to these values on their first evaluation, so an async load would
        // show one frame at the defaults and then jump.
        var raw = stateFile.text()
        if (raw && raw.length > 0) {
            try {
                var parsed = JSON.parse(raw)
                // The repeat modes were renumbered once: a file written before that
                // stored 1 for repeat song and 2 for repeat album, where the panel
                // now numbers them the other way (1 album, 2 song). A file with no
                // schema version predates the change, so its two non-zero modes are
                // swapped before anything reads them; without this a stored repeat
                // song would come back as repeat album. Writes from here on carry
                // version 2 and take the values as they are.
                if (parsed && typeof parsed === "object"
                        && Number(parsed.version || 0) < 2) {
                    if (parsed.repeatMode === 1) parsed.repeatMode = 2
                    else if (parsed.repeatMode === 2) parsed.repeatMode = 1
                }
                applyStored(parsed)
            } catch (e) {
                // Malformed file: keep the defaults rather than failing to start.
            }
        }
    }

    readonly property string musicDir: store.musicDir
    readonly property bool wrapAround: store.wrapAround
    readonly property int seekThickness: store.seekThickness
    readonly property int stripTopGap: store.stripTopGap
    readonly property bool showNowPlayingBar: store.showNowPlayingBar
    readonly property string stripLayout: store.stripLayout
    readonly property bool stripFlag: store.stripFlag
    readonly property bool stripArtistEmphasis: store.stripArtistEmphasis
    readonly property bool stripTitleEmphasis: store.stripTitleEmphasis
    readonly property bool albumYears: store.albumYears
    readonly property string playingMarker: store.playingMarker
    readonly property string coverDecodeSize: store.coverDecodeSize
    readonly property bool adaptiveColors: store.adaptiveColors
    readonly property bool fetchCovers: store.fetchCovers
    readonly property string keyboardStyle: store.keyboardStyle
    readonly property int rowSpacing: store.rowSpacing
    readonly property string findPlace: store.findPlace
    readonly property int findScale: store.findScale
    readonly property bool rowSeparators: store.rowSeparators
    readonly property bool paneHeadings: store.paneHeadings
    readonly property int borderWidth: store.borderWidth
    readonly property bool stripSeparator: store.stripSeparator
    readonly property bool stripSeekEdge: store.stripSeekEdge
    readonly property bool stripSeekerOnly: store.stripSeekerOnly
    // With the seeker as the edge the stacked arrangement has no bar to stack,
    // so the strip always uses the inline geometry. The stored choice is left
    // alone; it comes back when the edge is switched off.
    readonly property bool progressInline: store.stripSeekEdge || store.progressInline
    readonly property int fontTime: store.fontTime
    readonly property bool coverBorder: store.coverBorder
    readonly property bool coverGlow: store.coverGlow
    readonly property bool coverPlaceholder: store.coverPlaceholder
    readonly property int coverBorderWidth: store.coverBorderWidth
    readonly property bool upNextCover: store.upNextCover
    readonly property int upNextCoverSize: store.upNextCoverSize
    // The heading's pieces are one stored set; these booleans are the views the
    // drawing code reads, so adding or removing a piece only touches the set.
    readonly property var albumInfoParts: store.albumInfoParts
    readonly property bool albumInfoTitle: store.albumInfoParts.indexOf("title") !== -1
    readonly property bool albumInfoArtist: store.albumInfoParts.indexOf("artist") !== -1
    readonly property bool albumInfoYear: store.albumInfoParts.indexOf("year") !== -1
    readonly property bool albumInfoDuration: store.albumInfoParts.indexOf("duration") !== -1
    readonly property string albumInfoPosition: store.albumInfoPosition
    readonly property int albumInfoSize: store.albumInfoSize
    readonly property bool albumInfoVisible: store.albumInfoParts.length > 0
    readonly property int albumFont: store.albumFont
    readonly property int albumTrackSpacing: store.albumTrackSpacing
    readonly property string trackAlign: store.trackAlign
    readonly property bool albumLyrics: store.albumLyrics
    readonly property string trackNumberFormat: store.trackNumberFormat
    readonly property bool trackNumberMuted: store.trackNumberMuted
    readonly property int coverRoundness: store.coverRoundness
    readonly property int repeatMode: store.repeatMode
    readonly property int shuffleMode: store.shuffleMode

    // Written by the repeat-mode logic rather than by the settings card, hence
    // a setter instead of an exposed entry.
    function setRepeatMode(value) {
        store.repeatMode = value
        saveSoon()
    }

    // Same, for the shuffle scope.
    function setShuffleMode(value) {
        store.shuffleMode = value
        saveSoon()
    }
    readonly property int coverScale: store.coverScale
    readonly property int albumCoverScale: store.albumCoverScale
    readonly property int karaokeCoverScale: store.karaokeCoverScale
    readonly property int karaokeBackgroundScale: store.karaokeBackgroundScale
    readonly property int coverTransition: store.coverTransition
    readonly property string coverBandMode: store.coverBandMode
    readonly property string coverBandAlign: store.coverBandAlign
    readonly property bool coverPadding: store.coverPadding
    readonly property int coverBandMinPct: store.coverBandMinPct
    readonly property real uiScale: store.uiScale
    readonly property real settingsOpacity: store.settingsOpacity
    readonly property int iconSize: store.iconSize
    readonly property int fontTitle: store.fontTitle
    readonly property int fontSubtitle: store.fontSubtitle
    readonly property int fontBody: store.fontBody
    readonly property int fontBodySmall: store.fontBodySmall
    readonly property int fontCaption: store.fontCaption
    readonly property string lyricsDim: store.lyricsDim
    readonly property int lyricsResume: store.lyricsResume
    readonly property int lyricsSpacing: store.lyricsSpacing
    readonly property int karaokeFont: store.karaokeFont
    readonly property string karaokeAlign: store.karaokeAlign
    readonly property int karaokeLyricsMargin: store.karaokeLyricsMargin
    readonly property string karaokeFollow: store.karaokeFollow
    // Karaoke's header pieces are one stored set; these booleans are the views
    // the header code reads, so a piece can join or leave without touching it.
    readonly property var karaokeInfoParts: store.karaokeInfoParts
    readonly property bool karaokeInfoTitle: store.karaokeInfoParts.indexOf("title") !== -1
    readonly property bool karaokeInfoArtist: store.karaokeInfoParts.indexOf("artist") !== -1
    readonly property bool karaokeInfoAlbum: store.karaokeInfoParts.indexOf("album") !== -1
    readonly property bool karaokeInfoDuration: store.karaokeInfoParts.indexOf("duration") !== -1
    readonly property string karaokeInfoPosition: store.karaokeInfoPosition
    readonly property int karaokeInfoSize: store.karaokeInfoSize
    readonly property bool karaokeInfoVisible: store.karaokeInfoParts.length > 0
    readonly property string karaokeCover: store.karaokeCover
    readonly property real karaokeCoverOpacity: store.karaokeCoverOpacity
    readonly property bool lyricsClickSeek: store.lyricsClickSeek
    readonly property bool lyricsDownloads: store.lyricsDownloads

    function boolText(value) {
        return value ? "on" : "off"
    }

    // Bare words like "bottom" read better with a capital on a settings row.
    function titleText(value) {
        var s = String(value)
        return s.charAt(0).toUpperCase() + s.slice(1)
    }

    // Font sizes are theme offsets, so the useful thing to print is the size the
    // theme resolves to, not the delta -- a theme at 12px and an offset of +2
    // land on the same 14px and should read the same. Zero says "theme", which is
    // the value people keep coming back to and should be obvious at a glance.
    function deltaText(value) {
        if (value === 0) return "theme"
        return (value > 0 ? "+" : "") + value + " px"
    }

    // Notice size is measured from the resting look, not from the theme: six is
    // where all three notices sit today, so that value reads "Default" and the
    // steps either side read as bigger or smaller than that.
    function noticeSizeText(value) {
        var delta = value - 6
        if (delta === 0) return "Default"
        return (delta > 0 ? "+" : "") + delta + " px"
    }

    // The rows the settings card offers, in the order each tab shows them.
    // An entry is a name, a place and a set of rungs: the value itself is the
    // store property the key names, reached through valueFor() and assign(). The
    // defaults live with the store at the top of the file; an entry names only
    // the rungs a value may take.
    //
    // A row prints itself without a `format` wherever the obvious reading is the
    // right one -- on/off for a switch, a capitalised word for a named choice, a
    // bare number -- and spells one out only for a unit, a percentage or a
    // phrasing that says more than the option does.
    //
    // Which tab an entry lands in follows from a single `section` tag, and
    // table order is the order each section shows its rows. Sections are cut by
    // topic -- what part of the player the setting is about -- and not by the
    // kind of control it is, so a slider and a switch sit side by side wherever
    // the subject they share says they should. Sorting by shape instead would
    // put a list setting next to a font size and leave every new entry needing
    // to be told which tab it "was".
    //
    // An entry with `dependsOn` is greyed and non-navigable until its predicate
    // is true, rather than being hidden. Keeping the row in place means a hunt
    // for a setting always finds it. A dependent also names the row it waits on
    // in `after`, and the card sits it directly beneath that row, so the row
    // above a greyed setting is why it is greyed. Its value is kept either way,
    // so switching the parent back on restores it exactly as it was, and reset()
    // still restores it too.
    readonly property var entries: [
        // ---- General ----
        // Player-wide choices: where the library lives, what the letter keys do,
        // whether lists stop or wrap at their ends, how the settings card sits over
        // the panel, and what the player brings
        // in from outside -- colours sampled from the playing sleeve and metadata
        // fetched when a file has none on disk. They stay out of the view tabs
        // because they change the instrument rather than one surface on it.
        {
            key: "musicDir",
            section: "general",
            label: "Music folder",
            // A free-text row rather than a list of rungs: the library can live
            // anywhere, so there is nothing finite to offer. The card gives it
            // an editing mode of its own (see the panel's key handler).
            kind: "text",
            hint: "The folder MPD plays from; it must match MPD's music_directory. Absolute, or start with ~ for your home folder",
            normalize: function (v) { return Paths.musicRoot(v, Quickshell.env("HOME")) }
        },
        {
            key: "rescanLibrary",
            section: "general",
            label: "Rescan library",
            kind: "action",
            action: "rescanLibrary",
            buttonText: "Rescan",
            hint: "Ask MPD to scan the music folder for new, changed or removed files",
            orderAfter: "musicDir"
        },
        {
            key: "keyboardStyle",
            section: "general",
            label: "Keyboard style",
            hint: "What the letter keys do: jump to a matching row, move with j/k/h/l/g/G, or leave letters inert. Arrows navigate in every mode",
            options: ["find", "vim", "off"],
            format: function (v) {
                return v === "find" ? "Find" : (v === "vim" ? "Vim" : "Off")
            }
        },
        {
            key: "wrapAround",
            section: "general",
            label: "Wrap lists",
            hint: "Down on the last row goes to the top, up on the first goes to the last; applies to album view's track list too",
            options: [false, true]
        },
        {
            key: "findPlace",
            section: "general",
            label: "Notice position",
            hint: "Where typed letters, transport replies and MPD errors appear: above the now-playing strip or centred in the tracks pane",
            options: ["bottom", "center"],
            // Next to the keyboard style it used to belong to, but not one of
            // its greyed-out children: notices still land somewhere in every
            // style. orderAfter places the row; only `after` indents it.
            orderAfter: "keyboardStyle"
        },
        {
            key: "findScale",
            section: "general",
            label: "Notice size",
            hint: "Text size of typed letters, transport replies and MPD errors, together",
            // One knob for every transient notice. The resting size sits in the
            // middle of the range so it can grow or shrink without changing what
            // the find letters, the transport reply and the error line mean.
            options: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
            orderAfter: "findPlace",
            format: root.noticeSizeText
        },
        {
            key: "uiScale",
            section: "general",
            label: "UI scale",
            hint: "Scales rows, spacing, fonts, icons and covers together",
            options: [0.5, 0.6, 0.7, 0.8, 0.9, 1.0, 1.1, 1.2, 1.3, 1.4, 1.5],
            format: function (v) { return (v * 100).toFixed(0) + "%" }
        },
        {
            key: "settingsOpacity",
            section: "general",
            label: "Settings opacity",
            hint: "How solid the settings card is; lower values let the player show through",
            options: [0.6, 0.7, 0.8, 0.9, 1.0],
            format: function (v) { return Math.round(v * 100) + "%" }
        },
        {
            key: "adaptiveColors",
            section: "general",
            label: "Adaptive colours",
            hint: "Follow the current album cover instead of the shell theme",
            options: [false, true],
        },
        {
            key: "fetchCovers",
            section: "general",
            label: "Fetch covers",
            hint: "Look a cover up on iTunes or Deezer when an album has none, and cache it",
            options: [false, true],
        },
        {
            key: "lyricsDownloads",
            section: "general",
            label: "Fetch lyrics",
            hint: "Ask lrclib when a track has no lyrics on disk, for both views; off keeps the player local-only",
            options: [false, true],
        },

        // ---- Library ----
        // Everything tied to the three-pane browser: the rules and focus between
        // the lists, and how the playing row is marked. Album years writes the
        // albums pane's label, so it belongs here too. List wrapping is general:
        // the same up/down keys drive album view's tracks, so it lives there.
        {
            key: "playingMarker",
            section: "library",
            label: "Playing marker",
            hint: "Which edges of the playing row carry the accent bar; the tint is always on",
            options: ["none", "left", "right", "both"]
        },
        {
            key: "rowSpacing",
            section: "library",
            label: "Row height",
            hint: "Height of each list row; the gap between rows follows it",
            options: [24, 28, 32, 36, 40],
            format: function (v) { return v + " px" }
        },
        {
            key: "rowSeparators",
            section: "library",
            label: "Row lines",
            hint: "Draw a faint line between rows in each pane",
            options: [false, true],
        },
        {
            key: "fontSubtitle",
            section: "library",
            label: "Rows",
            hint: "Artist and album rows in the browser, as an offset from the theme; album view has its own type size",
            options: [-4, -3, -2, -1, 0, 1, 2, 3, 4],
            format: root.deltaText
        },
        {
            key: "paneHeadings",
            section: "library",
            label: "Headings",
            hint: "Show the pane name over a rule at the top; off starts the lists at the very top",
            options: [false, true],
        },
        {
            key: "fontBodySmall",
            section: "library",
            label: "Heading size",
            hint: "The pane name over each pane's rule, as an offset from the theme",
            // The heading is drawn as part of the pane's header, so its size only
            // has anything to size while paneHeadings is on. It sits directly
            // under that switch, greyed while the switch is off, so the row above
            // is why it is greyed.
            //
            // The range runs from the theme's own size up to eight steps above it,
            // so the resting +4 sits dead centre: a step either way is available
            // without the knob starting at one end, and the floor is "theme" rather
            // than a size below it, since a heading smaller than the theme's own
            // small text has nothing to be smaller than.
            options: [0, 1, 2, 3, 4, 5, 6, 7, 8],
            dependsOn: function () { return store.paneHeadings },
            after: "paneHeadings",
            format: root.deltaText
        },
        {
            key: "borderWidth",
            section: "library",
            label: "Line width",
            hint: "Thickness of the pane dividers, heading underlines and the strip separator",
            // One width for the pane rules, heading underlines and the strip's
            // hairline. The pane dividers are always on, so this row always has
            // something to size.
            options: [1, 2, 3, 4],
            format: function (v) { return v + " px" }
        },
        {
            key: "trackNumberFormat",
            section: "library",
            label: "Number format",
            hint: "How the tracks pane writes each number before its title; numbers are padded to two digits",
            options: ["dot", "dash"],
            format: function (v) { return v === "dash" ? "01 - Title" : "01. Title" }
        },
        {
            key: "trackNumberMuted",
            section: "library",
            label: "Quiet numbers",
            hint: "Draw track numbers in the muted ink, like the durations, so the titles lead",
            options: [false, true],
        },

        // Album years labels the albums pane, so it closes the Library block.
        {
            key: "albumYears",
            section: "library",
            label: "Album years",
            hint: "Prefix each album with its release year, read from the Date tag",
            options: [false, true]
        },

        // The library's cover arrangement closes the tab: whether it gets its
        // own pane, where that pane sits, its padding and the floating cover's
        // size. Album view and karaoke size their framed covers under their own
        // tabs, so these rows are the browser's alone.
        //
        // The mode row leads, with its dependents grouped under it: the card
        // sits each one directly beneath the row it waits on, so the mode reads
        // as the head of its own little block.
        {
            key: "coverBandMode",
            section: "library",
            label: "Cover pane",
            hint: "Give the cover its own pane on the right, or let it follow window size",
            options: ["off", "on", "auto"],
            set: function (v) {
                store.coverBandMode = v
                // Pinning the placement moves the cover size to match it: the
                // pane wants to be full, the floating cover small. Auto reads the
                // size from the window instead, so it leaves the stored value
                // alone rather than writing a number auto will ignore.
                //
                // No save here: every caller of set already persists (cycle for a
                // keypress, reset for the reset key, the slider's own pick), so a
                // save in here would only restart the same debounce. The write it
                // does is a second property on the same store, which the caller's
                // save then covers along with this one.
                if (v === "on") store.coverScale = 100
                else if (v === "off") store.coverScale = 30
            }
        },
        {
            key: "coverBandAlign",
            section: "library",
            label: "Cover position",
            hint: "Where the cover sits vertically in its pane",
            options: ["bottom", "middle", "top"],
            dependsOn: function () { return store.coverBandMode !== "off" },
            after: "coverBandMode"
        },
        {
            key: "coverPadding",
            section: "library",
            label: "Cover padding",
            hint: "Margin between the cover and the library pane edges; off runs it flush",
            options: [false, true],
            dependsOn: function () { return store.coverBandMode !== "off" },
            after: "coverBandMode"
        },
        {
            key: "coverScale",
            section: "library",
            label: "Cover size",
            hint: "Height of the cover as a share of the space above the now-playing bar; 100% fills it top to bottom",
            // Even ten-step rungs, low to high, so a nudge moves the cover the
            // same amount wherever the knob is.
            options: [10, 20, 30, 40, 50, 60, 70, 80, 90, 100],
            // The floating placement's resting size; the pane's 100% is applied by
            // the cover-pane toggle above. This is what reset() lands on. Both
            // pinned placements offer the slider: a pane can be smaller than full
            // height just as a floating cover can grow. Under "auto" the window
            // picks the size that goes with its chosen placement, but the
            // cover-size keys can still pin it (the key handler does that) so the
            // row stays usable when the mode is not auto.
            dependsOn: function () { return store.coverBandMode !== "auto" },
            after: "coverBandMode",
            format: function (v) { return v + "%" }
        },
        {
            key: "coverBandMinPct",
            section: "library",
            label: "Pane above",
            hint: "Show the pane while the window is at least this share of the screen's width; smaller than that the cover floats instead",
            // The size floor the panel measures the window against, as a share of
            // the screen it is on. 100% keeps the pane only while the window fills
            // the screen; lower it to admit smaller windows. Five-step rungs so a
            // nudge is visible without walking a long ramp.
            options: [50, 55, 60, 65, 70, 75, 80, 85, 90, 95, 100],
            dependsOn: function () { return store.coverBandMode === "auto" },
            after: "coverBandMode",
            format: function (v) { return v + "%" }
        },
        // ---- Now playing ----
        // The bar that stays on screen in every view: how its top edge is drawn,
        // how its progress and clock read, how tall its seeker is, and how big
        // its icons and title read. Notice placement and size live under General.
        {
            key: "showNowPlayingBar",
            section: "nowPlaying",
            label: "Now playing bar",
            hint: "Show the title, seek bar and transport footer; Alt+P toggles it. Karaoke starts without it and toggles its own session state",
            options: [false, true]
        },
        {
            key: "stripLayout",
            section: "nowPlaying",
            label: "Track line",
            hint: "Stacked puts the title above the artist; Artist – Title joins them on one line and shortens the strip. Only stands it down with the rest of the footer",
            options: ["stacked", "single"],
            format: function (v) { return v === "single" ? "Artist – Title" : "Stacked" },
            dependsOn: function () { return !store.stripSeekerOnly }
        },
        {
            key: "stripArtistEmphasis",
            section: "nowPlaying",
            label: "Artist emphasis",
            hint: "Draw the artist in the title's brighter foreground ink; off leaves it muted. Both halves keep normal weight",
            options: [false, true],
            orderAfter: "stripLayout",
            dependsOn: function () { return !store.stripSeekerOnly }
        },
        {
            key: "stripTitleEmphasis",
            section: "nowPlaying",
            label: "Title emphasis",
            hint: "Draw the title in the brighter foreground ink; off mutes it. Both halves keep normal weight",
            options: [false, true],
            orderAfter: "stripLayout",
            dependsOn: function () { return !store.stripSeekerOnly }
        },
        {
            key: "stripFlag",
            section: "nowPlaying",
            label: "Country flag",
            hint: "Open the artist line with the release's country flag; off starts the line at the artist",
            options: [false, true],
            orderAfter: "stripLayout",
            dependsOn: function () { return !store.stripSeekerOnly }
        },
        {
            key: "stripSeparator",
            section: "nowPlaying",
            label: "Strip separator",
            hint: "Draw a quiet hairline above the now-playing strip in the pane rule colour; Only stands it down without forgetting it",
            options: [false, true],
            dependsOn: function () { return !store.stripSeekerOnly }
        },
        {
            key: "seekerStyle",
            section: "nowPlaying",
            label: "Seeker style",
            hint: "Where the seek bar sits: in the track line, as the strip's top edge, or filling the whole strip; Alt+Shift+P toggles Only",
            options: ["bar", "edge", "only"],
            // One row over the two stored switches, so an existing file and the
            // Alt+Shift+P toggle keep working. Choosing Only leaves the edge
            // choice underneath alone, so toggling it off returns to Edge or Bar.
            get: function () {
                return store.stripSeekerOnly ? "only"
                    : (store.stripSeekEdge ? "edge" : "bar")
            },
            set: function (v) {
                store.stripSeekerOnly = v === "only"
                if (v !== "only") store.stripSeekEdge = v === "edge"
            },
            derived: true,
            orderAfter: "stripSeparator"
        },
        {
            key: "progressInline",
            section: "nowPlaying",
            label: "Inline progress",
            hint: "Put the seeker, elapsed and total on the artist's line in the stacked track layout and trim the strip to fit; the one-line layout always keeps its seeker below. Held on for Edge, ignored in Only",
            options: [false, true],
            // The stored value survives, but the card reads On and refuses edits
            // while the seeker is the edge: there is no in-strip bar to stack.
            // The one-line track layout always puts its seeker below the
            // combined Artist - Title row, so this row stands down there too
            // rather than offering a choice that has nowhere to land. Only owns
            // the whole band and ignores this choice, but the stored value stays
            // editable for when the bar returns.
            get: function () { return root.progressInline },
            set: function (v) { if (!store.stripSeekEdge) store.progressInline = v },
            dependsOn: function () {
                return !store.stripSeekEdge && store.stripLayout !== "single"
            }
        },
        {
            key: "seekThickness",
            section: "nowPlaying",
            label: "Seeker height",
            hint: "How thick the seek bar is drawn; Bar, Edge and Only all use this height",
            // Rungs up to 25: the bar is a thin strip by default, and 9 is the
            // bottom of the useful range rather than its top. Five rungs above
            // the old 15px ceiling give Only a genuinely tall band too. The
            // bar's slot and the strip both grow with it (see SeekBar and
            // LayoutMath.stripHeight), so a thicker bar takes more room rather
            // than crowding the title. The row is a sibling of Seeker style,
            // because the same rung sizes all three arrangements.
            options: [3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25],
            format: function (v) { return v + " px" }
        },
        {
            key: "stripTopGap",
            section: "nowPlaying",
            label: "Strip top gap",
            hint: "Air above the now-playing title. The strip grows by the same amount, so the title and transport stay put; Only ignores it and keeps the choice",
            // Zero restores the old flush title; 2 is the tight default. The
            // wider rungs above it are for a panel read from further away.
            options: [0, 2, 4, 6, 8, 10, 12, 16, 20, 24],
            dependsOn: function () { return !store.stripSeekerOnly },
            format: function (v) { return v + " px" }
        },
        {
            key: "iconSize",
            section: "nowPlaying",
            label: "Icon size",
            hint: "Transport and UI icons",
            options: [12, 14, 16, 18, 20],
            format: function (v) { return v + " px" }
        },
        {
            key: "fontTitle",
            section: "nowPlaying",
            label: "Track size",
            hint: "Track title in the strip, as an offset from the theme",
            options: [-4, -3, -2, -1, 0, 1, 2, 3, 4],
            format: root.deltaText
        },
        {
            key: "fontBody",
            section: "nowPlaying",
            label: "Artist size",
            hint: "Artist line in the strip, as an offset from the theme",
            options: [-4, -3, -2, -1, 0, 1, 2, 3, 4],
            format: root.deltaText
        },
        {
            key: "fontTime",
            section: "nowPlaying",
            label: "Time size",
            hint: "Elapsed and total time in the strip, as an offset from the theme's small body",
            options: [-4, -3, -2, -1, 0, 1, 2, 3, 4],
            // The clock is type, not a seeker detail: it sits beside Artist size
            // rather than among the progress and seeker rows it used to follow.
            orderAfter: "fontBody",
            format: root.deltaText
        },
        // ---- Cover ----
        //
        // Every entry in this section carries section: "cover". That is what
        // the card gathers into its own Cover tab: how the cover looks wherever
        // it is drawn. Where it comes from, and whether it colours the panel,
        // are player-wide choices and live under General.
        {
            key: "coverBorder",
            section: "cover",
            label: "Cover border",
            hint: "Ring around the cover, separate from the pane rules",
            options: [false, true],
        },
        {
            key: "coverBorderWidth",
            section: "cover",
            label: "Cover border width",
            hint: "Thickness of the ring around the cover",
            options: [1, 2, 3, 4, 6, 8],
            dependsOn: function () { return store.coverBorder },
            after: "coverBorder",
            format: function (v) { return v + " px" }
        },
        {
            key: "coverRoundness",
            section: "cover",
            label: "Cover rounding",
            hint: "Corner radius for the floating library cover, album view and karaoke; the library cover pane and karaoke background stay square",
            options: [0, 2, 4, 6, 8, 10, 12, 16, 20, 24],
            format: function (v) { return v === 0 ? "square" : v + " px" }
        },
        {
            key: "coverGlow",
            section: "cover",
            label: "Cover glow",
            hint: "Soft shadow and a tint from the cover around the album view and karaoke cover; off leaves it flat",
            options: [false, true],
        },
        {
            key: "coverTransition",
            section: "cover",
            label: "Cover fade",
            hint: "Fade the new album cover in over the old one; instant is a plain swap",
            options: [0, 100, 200, 300, 400, 500, 600],
            format: function (v) { return v === 0 ? "instant" : v + " ms" }
        },
        {
            key: "coverPlaceholder",
            section: "cover",
            label: "Placeholder cover",
            hint: "Show a CD when the album has no cover, or leave the space empty",
            options: [false, true],
        },
        {
            key: "coverDecodeSize",
            section: "cover",
            label: "Cover decode size",
            hint: "Maximum resolution to decode embedded covers at",
            options: ["medium", "large", "full"],
        },
        // ---- Album view ----
        //
        // The now-playing surface's own choices: which heading says what and how
        // it reads, where the titles and the lyrics sharing them sit, whether
        // those lyrics share it, and the preview of the album that follows.
        // They are not browser panes or a second lyric view, so they get a tab of
        // their own rather than sitting among the list and cover settings.
        {
            key: "albumInfoParts",
            section: "album",
            label: "Heading details",
            hint: "Choose what the heading above the tracks says: the artist, the album name, its release year and its total running time. Every lit word is shown; click one to turn it on or off",
            options: ["artist", "title", "year", "duration"],
            multiple: true,
            format: function (v) {
                return v === "artist" ? "Artist"
                    : v === "title" ? "Album"
                    : v === "year" ? "Year" : "Length"
            }
        },
        {
            key: "albumInfoPosition",
            section: "album",
            label: "Heading position",
            hint: "Keep the heading above the centred titles, or pin it to the top of the column so it holds still while the album changes; at full cover size it sits level with the cover's top edge",
            options: ["titles", "top"],
            dependsOn: function () { return root.albumInfoVisible },
            after: "albumInfoParts",
            format: function (v) { return v === "top" ? "Top" : "Above titles" }
        },
        {
            key: "albumInfoSize",
            section: "album",
            label: "Heading size",
            hint: "Album view's heading in pixels, from 6px up; independent of the Up next label and MPD status line",
            // An absolute ramp, so 12px is the resting size and nothing can fall
            // below the 6px floor. The heading is drawn as a label now, so
            // growing the type no longer changes how heavily it is drawn.
            options: [6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28],
            dependsOn: function () { return root.albumInfoVisible },
            after: "albumInfoParts",
            format: function (v) { return v + " px" }
        },
        {
            key: "trackAlign",
            section: "album",
            label: "Track alignment",
            hint: "In album view, align the titles left or centre them; the words have their own alignment under Lyrics",
            options: ["left", "center"],
        },
        {
            key: "albumFont",
            section: "album",
            label: "Track title size",
            hint: "Album view's track titles, as an offset from the theme; Alt+= / Alt+- changes this while album view is showing",
            options: [-4, -3, -2, -1, 0, 1, 2, 3, 4],
            format: root.deltaText
        },
        {
            key: "albumTrackSpacing",
            section: "album",
            label: "Track spacing",
            hint: "Extra space between album-view titles, in logical pixels; zero keeps the gap sized from the title font",
            options: [0, 2, 4, 6, 8, 10, 12],
            format: function (v) { return v + " px" }
        },
        {
            key: "albumLyrics",
            section: "album",
            label: "Lyrics beside tracks",
            hint: "Share album view with the playing track's lyrics; the cover keeps its own pane. The words' size, alignment, heading and highlight come from Karaoke view, their spacing, dimming and resume from Lyrics",
            options: [false, true],
        },
        {
            key: "upNextCover",
            section: "album",
            label: "Up next cover",
            hint: "Preview the next album's cover in the corner above the now-playing bar",
            options: [false, true],
        },
        {
            key: "fontCaption",
            section: "album",
            label: "Up next text",
            hint: "Size of the Up next label and the MPD status line, as an offset from the theme; +4 px is the resting size",
            options: [-4, -3, -2, -1, 0, 1, 2, 3, 4, 5, 6, 8, 10, 12, 14, 16],
            after: "upNextCover",
            format: root.deltaText
        },
        {
            key: "upNextCoverSize",
            section: "album",
            label: "Up next cover size",
            hint: "Size of that preview beside the now-playing bar; 100% is the smallest tile, 150% the default and 200% the largest",
            options: [100, 125, 150, 175, 200],
            dependsOn: function () { return store.upNextCover },
            after: "upNextCover",
            format: function (v) { return v + "%" }
        },
        {
            key: "albumCoverScale",
            section: "album",
            label: "Cover size",
            hint: "Size of the cover in album view, as a share of its natural fit; 100% is that fit, 50% the smallest, and larger values grow into the room the titles can spare",
            options: [50, 60, 70, 80, 90, 100, 110, 120, 130, 140, 150],
            format: function (v) { return v + "%" }
        },

        // ---- Karaoke view ----
        //
        // The words' own surface: text sized to be read from a distance, its own
        // highlight and alignment, a symmetric frame with one vertical margin,
        // and a cover that can share the view, sit behind it or stay away. The
        // same size, alignment, heading and highlight dress the words that share
        // album view, and the shared behaviour -- spacing, dimming, resume and
        // click-to-seek -- lives here too, so every lyric choice is on one tab.
        // The heading comes first, so its details, position and size read as
        // one group: the details lead the tab and the other two indent beneath
        // them, greyed until a detail is lit. The words' own choices follow.
        {
            key: "karaokeInfoParts",
            section: "karaoke",
            label: "Heading details",
            hint: "Choose what the heading above the karaoke words says: the artist, the track title, its album and its length. Every lit word is shown; click one to turn it on or off",
            options: ["artist", "title", "album", "duration"],
            multiple: true,
            format: function (v) {
                return v === "artist" ? "Artist"
                    : v === "title" ? "Title"
                    : v === "album" ? "Album" : "Length"
            }
        },
        {
            key: "karaokeInfoPosition",
            section: "karaoke",
            label: "Heading position",
            hint: "Keep the heading directly above the karaoke words as one centred block, or pin it to the top of the pane so it holds still while the words scroll beneath it",
            options: ["lyrics", "top"],
            dependsOn: function () { return root.karaokeInfoVisible },
            after: "karaokeInfoParts",
            format: function (v) { return v === "top" ? "Top" : "Above lyrics" }
        },
        {
            key: "karaokeInfoSize",
            section: "karaoke",
            label: "Heading size",
            hint: "Pixel size of the heading above the karaoke words and above the lyrics sharing album view, from 6px up; starts at 12px and is separate from the word size",
            // The same even ramp as album view's heading, so the two headings
            // can be matched exactly or sized apart without losing their floor.
            options: [6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28],
            dependsOn: function () { return root.karaokeInfoVisible },
            after: "karaokeInfoParts",
            format: function (v) { return v + " px" }
        },
        {
            key: "karaokeFollow",
            section: "karaoke",
            label: "Highlight",
            hint: "Mark the current line in karaoke and beside album view's titles; highlight and follow also scrolls to it, highlight only leaves the text where it is, and off marks nothing",
            options: ["follow", "highlight", "off"],
            format: function (v) {
                return v === "follow" ? "Highlight + follow"
                    : v === "highlight" ? "Highlight only" : "Off"
            }
        },
        {
            key: "karaokeFont",
            section: "karaoke",
            label: "Lyrics size",
            hint: "Word size as an offset from the theme, shared by karaoke and album view's companion words; negative values shrink them, and 0 keeps the theme",
            options: [-8, -7, -6, -5, -4, -3, -2, -1, 0, 1, 2, 3, 4, 5, 6, 7, 8],
            format: root.deltaText
        },
        {
            key: "karaokeAlign",
            section: "karaoke",
            label: "Alignment",
            hint: "Align the words left or centre them, in karaoke and beside album view's titles; those titles keep their own alignment",
            options: ["left", "center"],
        },
        {
            key: "karaokeLyricsMargin",
            section: "karaoke",
            label: "Vertical margin",
            hint: "Air above the heading and below the last line together, in logical pixels scaled with the interface; zero runs the words flush top and bottom, the way album view's titles reach the strip",
            options: [0, 8, 16, 24, 32, 40, 48, 56, 64, 80],
            format: function (v) { return v + " px" }
        },
        {
            key: "lyricsSpacing",
            section: "karaoke",
            label: "Line spacing",
            hint: "Gap between lyric lines in both views: tight, normal or airy",
            options: [4, 8, 12],
            format: function (v) { return v === 4 ? "Tight" : v === 8 ? "Normal" : "Airy" }
        },
        {
            key: "lyricsDim",
            section: "karaoke",
            label: "Dim other lines",
            hint: "How far the lines around a marked one fade back in both views",
            options: ["subtle", "medium", "strong"],
        },
        {
            key: "lyricsResume",
            section: "karaoke",
            label: "Resume after scroll",
            hint: "How long either view waits after a manual scroll before returning to the playing line",
            options: [5000, 15000, 0],
            format: function (v) { return v === 0 ? "Never" : (v / 1000) + " s" }
        },
        {
            key: "lyricsClickSeek",
            section: "karaoke",
            label: "Click to seek",
            hint: "Click a timed line in either view to jump to that point in the track",
            options: [false, true],
        },
        {
            key: "karaokeCover",
            section: "karaoke",
            label: "Cover",
            hint: "Put the album cover beside the lyrics, behind them at low opacity, or away entirely",
            options: ["hide", "side", "background"],
            format: function (v) {
                return v === "side" ? "Beside" : v === "background" ? "Background" : "Hidden"
            }
        },
        {
            key: "karaokeCoverScale",
            section: "karaoke",
            label: "Cover size",
            hint: "Size of karaoke's framed cover beside the words, as a share of its natural fit; 100% is that fit, 50% the smallest, and 110% the largest the words can spare",
            options: [50, 60, 70, 80, 90, 100, 110],
            dependsOn: function () { return store.karaokeCover === "side" },
            after: "karaokeCover",
            format: function (v) { return v + "%" }
        },
        {
            key: "karaokeBackgroundScale",
            section: "karaoke",
            label: "Background cover size",
            hint: "How much of the karaoke view the background cover fills; 100% covers it, smaller sizes stay centred",
            options: [10, 20, 30, 40, 50, 60, 70, 80, 90, 100],
            dependsOn: function () { return store.karaokeCover === "background" },
            after: "karaokeCover",
            format: function (v) { return v + "%" }
        },
        {
            key: "karaokeCoverOpacity",
            section: "karaoke",
            label: "Cover opacity",
            hint: "How strongly the background cover shows through behind the lyrics",
            options: [0.1, 0.2, 0.3, 0.4],
            dependsOn: function () { return store.karaokeCover === "background" },
            after: "karaokeCover",
            format: function (v) { return Math.round(v * 100) + "%" }
        },
    ]

    // The stored value behind a row. Entries name a key rather than carrying a
    // pair of closures: store is a plain typed QtObject and both saveNow() and
    // applyStored() already reach it dynamically, so a per-entry getter would be
    // a second way to say the same thing. An entry may still override either
    // side, which is how coverBandMode also moves the cover size when it is
    // pinned.
    function valueFor(entry) {
        return entry.get ? entry.get() : store[entry.key]
    }

    function assign(entry, value) {
        // An action is fired, not stored: it has no property behind the row.
        if (isAction(entry)) return
        if (entry.set) entry.set(value)
        else store[entry.key] = value
        // Any value the settings machinery writes is a choice, so the music
        // folder stops following MPD's hint. resetEntry() and reset() undo this
        // deliberately when they restore the derived default.
        if (entry.key === "musicDir") root.musicDirSaved = true
    }

    // Turn one member of a multi-select row on or off. The stored set stays in
    // the row's option order, so two paths that arrive at the same choice save
    // and print the same array, and removing a member never leaves it twice.
    function togglePart(entry, value) {
        if (!entry || !isMulti(entry) || !isActive(entry)) return
        var options = entry.options || []
        if (options.indexOf(value) === -1) return
        var current = valueFor(entry) || []
        var wanted = current.indexOf(value) === -1
        var next = []
        for (var i = 0; i < options.length; i++) {
            var opt = options[i]
            if (opt === value) {
                if (wanted) next.push(opt)
            } else if (current.indexOf(opt) !== -1) {
                next.push(opt)
            }
        }
        assign(entry, next)
        saveSoon()
    }

    // How one option of a row reads. An entry only spells `format` out when the
    // answer is not the obvious one: switches read on/off, a named choice reads
    // as a capitalised word, and a number prints bare unless it has a unit.
    function optionText(entry, value) {
        if (entry.format) return entry.format(value)
        var first = entry.options && entry.options[0]
        if (typeof first === "boolean") return root.boolText(value)
        if (typeof first === "string") return root.titleText(value)
        return String(value)
    }

    // How a row prints the value it currently holds. A multi-select row joins
    // its lit members, which is what a hint or a readout needs if it ever asks.
    function textOf(entry) {
        if (isMulti(entry)) {
            var vals = valueFor(entry) || []
            var words = []
            for (var i = 0; i < vals.length; i++)
                words.push(optionText(entry, vals[i]))
            return words.join(", ")
        }
        return optionText(entry, valueFor(entry))
    }

    // A slider is anything numeric; everything else is a switch or a named
    // choice. The card and the panel's key handler both ask this rather than
    // repeating the shape test, so "numeric" has one definition.
    function isSlider(entry) {
        var o = entry ? entry.options : null
        return !!(o && o.length > 0 && typeof o[0] === "number")
    }

    // A row that holds one of a short, named set of choices -- a switch, or a
    // named enum like Alignment. The card draws every option at once so
    // choosing is picking rather than cycling blind. Numeric rungs keep the
    // slider, whose track is already the scale, and text or action rows are not
    // a choice at all.
    function isChoice(entry) {
        var o = entry ? entry.options : null
        return !!(o && o.length > 0 && !isSlider(entry)
            && !isMulti(entry) && !isText(entry) && !isAction(entry))
    }

    // A row that holds several of its options at once. Each segment is a switch:
    // the set stores the lit values in the row's own order, and the card lets a
    // click or the keyboard turn one on or off without disturbing the rest.
    function isMulti(entry) {
        return !!(entry && entry.multiple === true)
    }

    // A free-text row, of which the music folder is currently the only one. It
    // has no rungs, so it is neither a switch nor a slider; the card and the
    // key handler ask this instead of testing for an empty options list.
    function isText(entry) {
        return !!(entry && entry.kind === "text")
    }

    // An action row runs something once when activated instead of holding a
    // value. The card renders it as a button; the config only declares it and
    // reports when the user fired it.
    function isAction(entry) {
        return !!(entry && entry.kind === "action")
    }

    signal actionTriggered(string action, var entry)

    function triggerAction(entry) {
        if (!isAction(entry)) return
        root.actionTriggered(String(entry.action || entry.key || ""), entry)
    }

    // ---- free-text editing ----
    //
    // A text row edits a draft and writes it only once the edit is accepted.
    // Writing on every keystroke would feed the service half-typed paths
    // ("/home/g") and do file work against them. The draft lives here so the
    // card, the panel's keys and saveSoon() all read one place.
    property string textEditKey: ""
    property string textEditDraft: ""
    // Index in the draft where the next keystroke lands. The native editor
    // mirrors its caret here, so the panel's fallback keymap edits at the same
    // place instead of guessing which character Backspace will take.
    property int textEditCaret: 0

    function beginTextEdit(entry) {
        if (!isText(entry)) return
        textEditKey = entry.key
        // Start at the end: most edits append or trim a tail. The arrow keys
        // walk back into the path when the change is somewhere in the middle.
        textEditDraft = String(valueFor(entry))
        textEditCaret = textEditDraft.length
    }

    // What the row draws: the draft while it is being edited, the stored value
    // otherwise. Action rows show their button label instead of a stored value.
    function displayText(entry) {
        if (isAction(entry)) return String(entry.buttonText || "Run")
        if (isText(entry) && textEditKey === entry.key) return textEditDraft
        return textOf(entry)
    }

    function textKeyStroke(text) {
        if (textEditKey === "") return
        var s = String(text)
        if (s === "") return
        textEditDraft = textEditDraft.substring(0, textEditCaret) + s
            + textEditDraft.substring(textEditCaret)
        textEditCaret += s.length
    }

    function textBackspace() {
        if (textEditKey === "" || textEditCaret === 0) return
        textEditDraft = textEditDraft.substring(0, textEditCaret - 1)
            + textEditDraft.substring(textEditCaret)
        textEditCaret--
    }

    function textDelete() {
        if (textEditKey === "" || textEditCaret >= textEditDraft.length) return
        textEditDraft = textEditDraft.substring(0, textEditCaret)
            + textEditDraft.substring(textEditCaret + 1)
    }

    function textMoveCaret(delta) {
        if (textEditKey === "") return
        textEditCaret = Math.max(0,
            Math.min(textEditDraft.length, textEditCaret + delta))
    }

    function textCaretToEdge(edge) {
        if (textEditKey === "") return
        textEditCaret = edge < 0 ? 0 : textEditDraft.length
    }

    function textClear() {
        if (textEditKey === "") return
        textEditDraft = ""
        textEditCaret = 0
    }

    // Accepts or discards the draft. `commit` is false for Esc, which leaves the
    // stored value untouched. Even a committed value has to pass the row's
    // normaliser: a relative path is dropped rather than saved, so a typo cannot
    // point the tag editor at a folder that is not the library.
    function endTextEdit(commit) {
        if (textEditKey === "") return
        var entry = entryFor(textEditKey)
        if (commit && entry) {
            var clean = entry.normalize ? entry.normalize(textEditDraft) : textEditDraft
            if (clean !== "" && clean !== undefined) {
                assign(entry, clean)
                saveSoon()
            }
        }
        textEditKey = ""
        textEditDraft = ""
        textEditCaret = 0
    }

    // Whether a dependent setting's parent is satisfied. Every entry is in the
    // card either way; this is what the row is greyed and made non-navigable on
    // while it is false.
    function isActive(entry) {
        return !entry || !entry.dependsOn || entry.dependsOn()
    }

    // Every entry the card draws, in table order. A dependent whose parent is off
    // stays in the list, greyed under the row it waits on, so a hunt for a setting
    // always finds it and the indent is the explanation. It is not navigable and
    // not editable in that state (see isActive, which the panel's movement and
    // the card's clicks both check), but its stored value is untouched and
    // reset() still restores it.
    readonly property var visibleEntries: entries

    // The sections the card draws, in tab order, each a name and the tag its
    // entries carry. A section is one topic -- the player-wide choices, the
    // now-playing strip, the cover, the three-pane library browser, album
    // view and the words' own karaoke surface, which also carries the behaviour
    // both word surfaces share -- rather than one kind of control, so a slider
    // and a switch sit together wherever their subject says they should.
    readonly property var sections: [
        { tag: "general", name: "General" },
        { tag: "nowPlaying", name: "Now playing" },
        { tag: "cover", name: "Cover" },
        { tag: "library", name: "Library view" },
        { tag: "album", name: "Album view" },
        { tag: "karaoke", name: "Karaoke view" }
    ]

    // Each row carries its entry, that entry's index into the table, and whether
    // the entry is currently active. The index is the caret's currency: an object
    // identity does not survive the trip through a Repeater's model -- the
    // delegate's modelData hands back a copy, so comparing references never
    // matched and nothing ever read as selected -- while a plain integer does.
    //
    // The index is looked up in visibleEntries rather than taken from the row's
    // position in `list`: arranged() moves a dependent under its parent, so a
    // tab's order is not the table's order, and the caret indexes the table.
    function indexed(list) {
        var out = []
        for (var i = 0; i < list.length; i++)
            out.push({
                entry: list[i],
                index: visibleEntries.indexOf(list[i]),
                active: isActive(list[i])
            })
        return out
    }

    // The table order, arranged so every entry that names a parent sits directly
    // under it. `after` marks a dependent child; `orderAfter` only pulls a row
    // beside its parent without the indent, for settings that belong there but
    // are not switched off with it. An entry naming neither keeps its table
    // position. The arrangement is done here rather than left to the table's
    // written order so that this is a property of the list the card draws, not
    // a thing a later edit to the table can quietly break -- and so a parent's
    // children keep their own order among themselves.
    //
    // Each parent is walked once, emitting the parent and then everything that
    // names it, in table order. Entries are only emitted once, so a table written
    // in any order comes out the same way. Children are indexed by parent key
    // to avoid re-scanning the whole list per parent.
    function arranged() {
        var out = []
        var used = {}
        var childrenByKey = {}
        for (var i = 0; i < visibleEntries.length; i++) {
            var d = visibleEntries[i]
            var parent = d.after || d.orderAfter
            if (!parent) continue
            if (!childrenByKey[parent]) childrenByKey[parent] = []
            childrenByKey[parent].push(d)
        }
        for (var k = 0; k < visibleEntries.length; k++) {
            var e = visibleEntries[k]
            if (used[e.key]) continue
            out.push(e)
            used[e.key] = true
            var list = childrenByKey[e.key]
            if (!list) continue
            for (var c = 0; c < list.length; c++) {
                if (used[list[c].key]) continue
                out.push(list[c])
                used[list[c].key] = true
            }
        }
        return out
    }

    // The entries behind each section, worked out once and read by the card, the
    // navigation and the caret's tab lookup alike. Filtering the table once per
    // section on every read would be a pass over every entry each time the caret
    // moves a row, for a table that is fixed while the shell runs.
    readonly property var sectionLists: {
        var out = {}
        for (var i = 0; i < sections.length; i++) out[sections[i].tag] = []
        var rows = arranged()
        for (var e = 0; e < rows.length; e++) {
            var tag = rows[e].section
            if (out[tag] !== undefined) out[tag].push(rows[e])
        }
        return out
    }

    readonly property var tabs: sections.map(function (s) {
        return { name: s.name, items: indexed(sectionLists[s.tag] || []) }
    })

    // The entries behind a tab, for the panel's navigation.
    function tabEntries(tab) {
        var s = sections[tab]
        return s ? (sectionLists[s.tag] || []) : []
    }

    // Which tab an entry sits in, from its section tag. An entry with no tag
    // -- one added without reading the note above -- falls to the first section
    // rather than vanishing, so the card still shows it.
    function tabOf(index) {
        var e = visibleEntries[index]
        if (!e) return 0
        for (var i = 0; i < sections.length; i++) {
            if (sections[i].tag === e.section) return i
        }
        return 0
    }

    function rowOf(index) {
        var e = visibleEntries[index]
        if (!e) return 0
        var list = tabEntries(tabOf(index))
        return Math.max(0, list.indexOf(e))
    }

    // The next live row from `row` in a tab, in either direction, wrapping at the
    // ends. Up/down uses this: a greyed dependent stays on the card so its parent
    // is discoverable, but it never holds the caret, because Enter there could
    // only refuse the change. -1 when the whole tab is inactive.
    function activeIndexNear(tab, row, step) {
        var list = tabEntries(tab)
        var n = list.length
        if (n === 0) return -1
        var idx = Math.max(0, Math.min(row, n - 1))
        var dir = step < 0 ? -1 : 1
        for (var s = 0; s < n; s++) {
            idx = (idx + dir + n) % n
            if (isActive(list[idx])) return visibleEntries.indexOf(list[idx])
        }
        return -1
    }

    // The visibleEntries index of the nearest navigable row at or after `row` in
    // a tab. Greyed rows stay on the card so the dependency is visible, but the
    // caret must never stop on one: search forward first, so a remembered row
    // that has since gone inactive moves on to the next live one, then wrap back
    // for the rows above it. -1 when the whole tab is inactive.
    function activeIndexAt(tab, row) {
        var list = tabEntries(tab)
        var n = list.length
        if (n === 0) return -1
        var start = Math.max(0, Math.min(row, n - 1))
        for (var d = 0; d < n; d++) {
            var e = list[(start + d) % n]
            if (isActive(e)) return visibleEntries.indexOf(e)
        }
        return -1
    }

    // Step to the next or previous option. indexOf answers -1 for a value that
    // is not in the list at all -- an older or hand-edited state file. A stale
    // value takes the first option whichever way the user steps: the bare
    // arithmetic wraps -1 past the end on a step back and would land on the
    // second-to-last option instead.
    //
    // An inactive entry refuses outright. The row is visible but parked behind
    // the setting it waits on, so changing it from the card would edit something
    // with no effect and no way to see that it is doing anything.
    function cycle(entry, delta) {
        if (!entry || !isActive(entry)) return
        // A multi-select row is toggled segment by segment, not cycled as a
        // whole: stepping its array through the options would drop members.
        if (isMulti(entry)) return
        var options = entry.options || []
        // A free-text row has nothing to cycle; the card opens its editor.
        if (options.length === 0) return
        var i = options.indexOf(valueFor(entry))
        if (i === -1) {
            assign(entry, options[0])
            saveSoon()
            return
        }
        assign(entry, options[(i + delta + options.length) % options.length])
        saveSoon()
    }

    // Alt+Shift+P flips the reduced Only style on or off. The style row is the
    // writer, so the stored switches and the card agree; leaving Only restores
    // the Bar or Edge choice kept underneath.
    function toggleSeekerOnly() {
        var entry = entryFor("seekerStyle")
        if (!entry) return null
        assign(entry, store.stripSeekerOnly
            ? (store.stripSeekEdge ? "edge" : "bar") : "only")
        saveSoon()
        return entry
    }

    // Take manual control of the library cover size. The size keys cannot move
    // coverScale while the mode is auto, so the first nudge pins the placement
    // the window actually chose; the row's setter then seeds the size that
    // belongs to that placement (100 pane / 30 floating). The keypress steps
    // from there, so it starts at the cover on screen rather than a number left
    // over from the other placement.
    function pinCoverBand(paneShowing) {
        assign(entryFor("coverBandMode"), paneShowing ? "on" : "off")
        saveSoon()
    }

    // Step a size without wrapping. The size keys are nudges: running up to the
    // last rung should stay there rather than dropping back to the smallest,
    // which looks like the font collapsed. A stale value still steps to an end,
    // the same way cycle() folds it to the first option.
    function stepClamped(entry, delta) {
        if (!entry || !isActive(entry)) return
        var options = entry.options || []
        if (options.length === 0) return
        var i = options.indexOf(valueFor(entry))
        if (i === -1) {
            assign(entry, options[delta < 0 ? 0 : options.length - 1])
            saveSoon()
            return
        }
        var next = Math.max(0, Math.min(options.length - 1, i + delta))
        if (next === i) return
        assign(entry, options[next])
        saveSoon()
    }

    // The value an entry rests at. Kept in one place so reset-all and the
    // per-row reset cannot disagree about what "default" means.
    function defaultOf(entry) {
        return entry ? root.codeDefaults[entry.key] : undefined
    }

    // Restore one row without touching the rest. Called from the card's
    // Backspace, and shared with reset() below so the two paths restore the
    // same value.
    function resetEntry(entry) {
        if (!entry) return
        var value = defaultOf(entry)
        if (value === undefined) return
        assign(entry, value)
        // Back at the derived default means back to "not chosen", so a hint that
        // arrives later (or is already here) can still replace the guess.
        if (entry.key === "musicDir") root.musicDirSaved = false
        saveSoon()
    }

    // Restores each entry's own default rather than options[0]. They are not the
    // same: a setting's natural resting point is often away from the low end of
    // its range -- the font offsets rest at the step the theme already draws at,
    // not at their floor.
    function reset() {
        for (var i = 0; i < entries.length; i++) {
            assign(entries[i], defaultOf(entries[i]))
        }
        // Every row is back at its derived default, the folder included, so the
        // "chosen" record this session held no longer applies.
        root.musicDirSaved = false
        saveSoon()
    }
}
