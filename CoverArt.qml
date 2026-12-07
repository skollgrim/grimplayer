pragma ComponentBehavior: Bound
// Album cover for the track currently playing.
//
// Cover is found on disk beside the tracks first: MPD's `file` is a
// library-relative path, so the album's own directory is just its parent, and the
// cover is the conventional cover.jpg in there.
//
// Failing that, the cover is pulled out of the track itself. A tagged library keeps
// the image inside the file and writes nothing beside it, so those albums would
// otherwise land on the placeholder. MPD can serve embedded cover (`albumart` returns the
// picture as binary), but it cannot be used here: this plugin talks to MPD through
// Quickshell.Io.Socket, whose reads arrive as UTF-8 text, and a JPEG or PNG does
// not survive that decoding. So the file is handed to ffmpeg instead, which writes
// the picture out as a JPEG that is then cached per album and loaded like any
// other cover. ffmpeg is optional throughout -- absent, or failing on a track with
// no embedded cover, and the album simply keeps the placeholder, exactly as before.
//
// Deliberately an overlay rather than a column in the now-playing strip. The
// strip already carries title, artist, seek bar, transport and volume, and adding
// a 168px square to that row would push the transport controls around and change
// the strip height. Bottom-right over the tracks pane keeps it out of the way of
// everything you interact with, and the pane behind it is a list, so the cover
// lands on mostly-empty space.
//
// The probe walks a candidate list because cover.jpg is only a convention.
// Folder.jpg, cover.png, front.jpg and album.jpg all turn up in real collections,
// and guessing once would mean a silently blank square for those albums. The list
// also carries the capitalised spellings, because the filesystem is case
// sensitive, and the tag-derived "<artist> - <album>" and "<album>" names that
// taggers use when one folder holds several releases. The cached extraction is
// last, which is what makes a sidecar image win over the one inside the file: a
// re-tag that changes the embedded cover leaves the old sidecar behind, and having
// the tag win would make the two disagree.
//
// The walk is driven by the Image's own load status rather than by a separate
// existence check. Qt6 dropped QtQuick's FileIO entirely, and the alternative --
// probing with a throwaway loader and then handing the path to the Image -- reads
// every cover twice. Letting the Image that has to load the file anyway report
// back whether it worked costs nothing and needs no extra API.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import qs.Commons
import "Covers.js" as Covers
import "Paths.js" as Paths

Item {
    id: root

    // Declared explicitly rather than reaching for the panel's own `mpd`: a
    // sibling component file does not inherit the panel root's scope, so it has
    // to be handed the service.
    property var mpd: null

    // The panel shows the playing track's cover; the tag editor shows the cover for
    // its selection, which need not be what is playing. `subject` is that
    // selection's first song plus its library-relative file, and when it is set
    // it stands in for `mpd.current` everywhere the context is read. Null in the
    // panel, where the playing track is the answer.
    property var subject: null

    // Whether this instance is on screen and worth doing any work for. The tag
    // editor keeps a second instance for its selection preview, and that one has
    // no business probing the playing album while the editor is closed.
    property bool active: true

    // Whether going off screen keeps the cover this instance settled on. The
    // panel's copy does, because its cover belongs to the album that is playing:
    // dropping it meant the next summon walked the candidate list from the top
    // again, with the placeholder up for as long as that took, which read as the
    // cover reloading every time the panel was shown. The tag editor's preview
    // does not -- its selection can carry a cover the user chose and never saved,
    // so it starts clean rather than reopening on that preview.
    property bool keepCoverWhileHidden: false

    // Whether an album with no cover on disk or in the files may have one
    // fetched from the stores. On by default; off keeps the player entirely
    // offline and such albums on the placeholder. Injected from the settings,
    // with the code default here for a component placed on its own.
    property bool fetchCovers: true

    // Whether to extract a palette from the cover. The panel's main cover feeds
    // its theme from it; the small up-next preview has no use for one, and
    // leaving it on would run the colour pass for a cover nothing recolours.
    property bool quantize: true

    // The largest size this cover may be drawn at, in logical pixels, so both
    // Image layers decode at one stable size instead of following the current
    // placement. Changing sourceSize makes Qt reload the picture, and a view
    // switch that moved the cover between placements (browser pane to karaoke,
    // say) blanked it for a frame or two while that happened. A stable bound
    // means the move is a scale, not a reload. Zero means decode at the current
    // width/height instead, which is right for a cover whose size never changes,
    // such as the tag editor's preview or the up-next tile.
    property int decodeBoundWidth: 0
    property int decodeBoundHeight: 0

    // The panel's colour tokens, injected the same way as the service. The
    // aliases below fall back to the shell theme so this file still draws
    // correctly if it is ever placed on its own.
    property var theme: null
    readonly property color colBackground: theme ? theme.background : Color.background
    readonly property color colForeground: theme ? theme.foreground : Color.foreground
    readonly property color colMuted: theme ? theme.muted : Color.muted
    readonly property color colAccent: theme ? theme.accent : Color.accent
    readonly property bool lightPanel: theme ? theme.light : false

    // ---- cover palette ----
    //
    // The quantizer reads the URL the Image has actually settled on, not the one
    // it is currently loading: `imageSource` changes once per candidate, and
    // quantizing each of those runs the colour pass on every name the walk tries
    // -- most of which do not exist -- before the real cover is even reached.
    // `resolvedSource` is set when a picture reaches Ready, so the pass runs once
    // per resolved cover, including the ffmpeg extraction that lands in the cache
    // directory.
    //
    // `quantizeSource` is its own property rather than a binding straight to
    // `resolvedSource`, so a cover already in the panel's palette cache can skip
    // the pass without the pass's own answer clearing it again. depth 4 is
    // sixteen colours: enough for a small vivid detail to hold its own cluster
    // instead of being averaged into a neighbouring one, at one split level more
    // than eight; rescaleSize is the recommended shrink that keeps the pass
    // cheap. The panel watches `coverColors` and folds it into its theme.
    property string quantizeSource: ""

    // Which resolved source `coverColors` was quantized from, or "" while the pass
    // for the cover now on screen is still running. `coverColors` is the quantizer's
    // colour list and keeps the previous cover's answer until the new pass
    // lands, so the panel must not treat it as belonging to `resolvedSource`
    // just because both are non-empty: doing so stores the old album's colours
    // against the new cover and the cache then hands them back forever.
    property string paletteSource: ""

    // Claim the current colours for their source, or drop the claim when they
    // are empty. Called from the panel's own palette-change handler, before it
    // asks for the theme to be updated, so the two cannot disagree about which
    // cover the colours belong to.
    function notePalette() {
        root.paletteSource = (root.coverColors && root.coverColors.length > 0)
            ? root.quantizeSource : ""
    }

    // Whether the panel already holds a derived palette for this cover. The
    // theme is injected, and a component placed on its own may not have one, so
    // every step is guarded.
    function hasCachedPalette() {
        if (!root.quantize || !root.resolvedSource || !root.theme) return false
        return typeof root.theme.hasPalette === "function"
            && root.theme.hasPalette(String(root.resolvedSource))
    }

    // Start the colour pass only when there is a cover and it is not cached.
    // Called when a picture reaches Ready and when adaptive colouring is turned
    // back on, never from a binding: the cache filling up during the pass must
    // not cancel the pass that filled it.
    function armQuantizer() {
        // Whatever colours are held now are not the ones this cover will have:
        // drop the claim so nothing derived from the previous pass can be read
        // or cached as this cover's while the new pass runs.
        root.paletteSource = ""
        if (!root.quantize || !root.resolvedSource || root.hasCachedPalette()) {
            root.quantizeSource = ""
            return
        }
        root.quantizeSource = String(root.resolvedSource)
    }

    onQuantizeChanged: root.armQuantizer()

    ColorQuantizer {
        id: quantizer
        source: root.quantize ? root.quantizeSource : ""
        depth: 4
        // Downscale aggressively for palette extraction - full resolution not needed
        rescaleSize: 48
    }

    // Named `coverColors`, not `palette`: Item already has a `palette` property
    // and shadowing it makes qmllint warn on every build.
    readonly property var coverColors: quantizer.colors

    // Real cover, as opposed to the placeholder the CD is drawn for. The
    // panel only recolours on a Ready image, so the flash through Loading when
    // one album replaces another never reaches the UI.
    readonly property bool hasArt: art.status === Image.Ready

    // Whether a cover has been found for the current album at any point. Set as
    // soon as the Image reaches Ready and cleared only when the album changes
    // (see probe()). Unlike the Image's live status it does not fall back to
    // false when the surface is hidden and the image is unloaded, so the palette
    // is not thrown away and rebuilt just because the panel went away for a
    // moment.
    property bool foundArt: false

    // Bumped on every probe. A fetch or a deferred image assignment from an
    // abandoned probe can name the same album as the current one, so checking
    // the directory alone would let it overwrite a cover that arrived later.
    property int probeGeneration: 0

    // Whether the candidate walk has given up: every name has been tried, or
    // there was none to try. Set where the walk runs off its end (see the Image's
    // onStatusChanged) and, for an empty list, at once by probe().
    //
    // Kept apart from candidateIndex resting on the last name, which is also true
    // while that name is still loading. Reading that as "exhausted" declared no
    // cover one name early -- the held cover was dropped to the placeholder in the
    // gap before the last candidate had even been given its chance.
    property bool walkDone: false

    // A picture is known to be in hand -- ffmpeg wrote it, or a tag editor set one
    // -- but the Image has not loaded it yet. Holds noArt false across that gap
    // (see noArt). Set by showCached, cleared when the Image reaches Ready or Error
    // and whenever a new album is probed. The download path needs no flag of its
    // own: onlineState stays non-empty from the probe until the picture is shown or
    // abandoned, and that already holds noArt false.
    property bool resolving: false

    // Definitively no cover for this album: nothing was ever found, the
    // candidate walk has run off its end, and the embedded-picture fallback has
    // finished without producing one.
    //
    // This, not the Image's status, is what the panel falls back to the theme on.
    // The status is not a truthful "there is no cover" signal while the probe is
    // still working -- between candidates it sits in Error, and treating each of
    // those as "no cover" reset the panel to the theme for a frame in the middle of
    // every album change, which is exactly the flash this replaces.
    //
    // `resolving` is the one gap the other terms miss: ffmpeg can exit having
    // written a picture, and the Image has yet to load it. Walk-done is already
    // true (the sidecars were all absent) and the extractor has stopped, so
    // without this the frame between the extraction landing and the Image
    // reaching Ready read as no cover and flashed the theme.
    readonly property bool noArt: !foundArt
                                  && walkDone
                                  && !extractor.running
                                  && !extractingDir
                                  && !resolving
                                  && root.onlineState === ""

    // MPD reports paths relative to its music_directory, which is usually
    // $XDG_MUSIC_DIR with ~/Music as the fallback. The service holds the live
    // root (the panel seeds it from the saved setting), so reading it from there
    // keeps the cover walk on the same library as every other local path.
    readonly property string musicDir: {
        if (root.mpd && root.mpd.musicDir) return String(root.mpd.musicDir)
        return Paths.musicDir(Quickshell.env("XDG_MUSIC_DIR"), Quickshell.env("HOME"))
    }

    // ---- embedded cover cache ----
    //
    // Sits beside the settings file the panel already keeps, because it is the
    // same kind of thing: something derived from the library that should survive a
    // shell restart without being recomputed. Keyed by album rather than by track,
    // since every track on an album carries the same picture.
    readonly property string cacheDir:
        Paths.stateDir(Quickshell.env("XDG_STATE_HOME"), Quickshell.env("HOME")) + "/covers"
    readonly property int maxCachedCovers: 150
    property var coverAccess: ({})

    // A use of a cached cover. Only call this when one is actually shown or
    // written: computing a cache path during the probe must not count, or an
    // album looked at once would keep a slot (and a map entry with no file
    // behind it) that a cover actually in the cache needs.
    function markAccess(dir) {
        if (!dir) return
        if (!root.coverAccess) root.coverAccess = ({})
        root.coverAccess[dir] = Date.now()
        root.pruneCacheIfNeeded()
    }

    // One pass drops every file it evicts with a single `rm -f`: the paths are
    // independent, and a Process per eviction both churned objects on every
    // prune and leaked them, because Qt.createQmlObject instances were never
    // destroyed. Reusing this one is what keeps a long session from collecting
    // dead children.
    Process {
        id: cachePrune
        running: false
        command: []
    }

    // ffmpeg opens its output before it can know the file holds a picture, so a
    // failed run can leave a partial JPEG behind. A success renames the temporary
    // into the cache; a failure queues it here instead, or a long session
    // collects hidden temp files that the in-memory prune never sees.
    property var tempDrops: []

    Process {
        id: tempCleaner
        running: false
        command: []
        onExited: function () { Qt.callLater(root.flushTempDrops) }
    }

    function dropTemp() {
        if (root.extractTemp !== "") root.tempDrops.push(root.extractTemp)
        root.flushTempDrops()
    }

    function flushTempDrops() {
        if (tempCleaner.running || root.tempDrops.length === 0) return
        var files = root.tempDrops
        root.tempDrops = []
        tempCleaner.command = ["rm", "-f"].concat(files)
        tempCleaner.running = true
    }

    function pruneCacheIfNeeded() {
        if (!root.coverAccess) return
        // A pass already in flight has its own list; the next call will see the
        // map without the entries this one is about to drop.
        if (cachePrune.running) return
        // Count first: this runs on every cover change, and the common case is a
        // cache well under the limit, which should not pay for building and
        // sorting the whole entry list.
        var count = 0
        for (var d in root.coverAccess) {
            if (root.coverAccess.hasOwnProperty(d)) count++
        }
        if (count <= root.maxCachedCovers) return
        var entries = []
        for (var dir in root.coverAccess) {
            if (root.coverAccess.hasOwnProperty(dir)) entries.push({ dir: dir, t: root.coverAccess[dir] || 0 })
        }
        entries.sort(function (a, b) { return a.t - b.t })
        var current = root.currentAlbumDir()
        // An extraction or a store fetch may still write into one of these cache
        // paths after the rm below is planned. Evicting it now would delete the
        // picture moments after it landed, so leave those entries for the next
        // pass.
        var busy = {}
        if (root.extractingDir) busy[root.extractingDir] = true
        if (root.queuedDir) busy[root.queuedDir] = true
        if (root.onlineState === "fetch" && root.onlineDir) busy[root.onlineDir] = true
        var files = []
        var toRemove = entries.length - root.maxCachedCovers
        for (var i = 0; i < entries.length && toRemove > 0; i++) {
            var e = entries[i]
            if (e.dir === current || busy[e.dir] === true) continue
            files.push(root.cacheDir + "/" + Covers.fileName(e.dir))
            files.push(root.cacheDir + "/" + Covers.onlineFileName(e.dir))
            delete root.coverAccess[e.dir]
            toRemove--
        }
        if (files.length === 0) return
        cachePrune.command = ["rm", "-f"].concat(files)
        cachePrune.running = true
    }

    // FNV-1a naming lives in Covers.js, shared with the service so a cover the
    // user clears there deletes the same cached file this loads. See that file.
    // Paths are pure: recency is recorded where a file is shown or written, not
    // where a candidate name is merely built for the probe.
    function cachedCover(dir) {
        return root.cacheDir + "/" + Covers.fileName(dir)
    }

    function onlineCover(dir) {
        return root.cacheDir + "/" + Covers.onlineFileName(dir)
    }

    // The library-relative path of the track being shown: the tag editor's
    // selection when there is one, otherwise what is playing. Empty when there
    // is nothing to show a cover for.
    function currentFile() {
        if (root.subject && root.subject.file) return String(root.subject.file)
        if (!mpd || !mpd.current || !mpd.current.file) return ""
        return String(mpd.current.file)
    }

    // The cue fold and the "." root key live in one shared implementation now,
    // Covers.albumDir; this component reads it through currentAlbumDir below.

    // Absolute paths ffmpeg should try for embedded cover, in order.
    //
    // A normal track is one path. A cue album's audio is a single file beside
    // the cue whose name the cue does not have to share, so the cue's own stem
    // is combined with the audio extensions CD rips use and tried in turn. The
    // name is a guess because the cue's FILE line would have to be read to do
    // better, and a wrong guess costs nothing: ffmpeg fails on a missing file
    // exactly as it does on one with no picture, and the next candidate runs.
    function currentFileCandidates() {
        var f = root.currentFile()
        if (!f) return []
        var m = /\.cue\/track\d+$/i.exec(f)
        if (m) {
            var stem = f.substring(0, m.index)          // "<dir>/<album>"
            var exts = ["flac", "ape", "wav", "wv", "tta", "m4a", "mp3", "ogg"]
            var out = []
            for (var i = 0; i < exts.length; i++)
                out.push(root.musicDir + "/" + stem + "." + exts[i])
            return out
        }
        return [root.musicDir + "/" + f]
    }

    // Album directories already found to carry no embedded cover. In memory rather
    // than as marker files on disk: ffmpeg runs again for them once per shell
    // session, which for a handful of albums is invisible, and it keeps the state
    // directory holding only things worth keeping.
    property var noEmbedded: ({})

    // Album directories the stores had nothing for, and the dirs a deliberate
    // cover removal has taken out of the fetch for this session. Keyed the same
    // way as noEmbedded and forgotten on a restart, which is fine: the search is
    // cheap, and a stale negative is worse than one extra lookup.
    property var noOnline: ({})

    // The online fallback's own little state machine. "" is idle; "probe" means
    // the Image is being pointed at a cached download to see whether one is
    // already there; "fetch" means the helper is being asked; "show" means the
    // download is being loaded. Non-empty also holds the panel off the
    // placeholder while the answer is still coming, so a first-time fetch does
    // not flash an empty frame before the cover lands.
    property string onlineState: ""
    property string onlineDir: ""
    property string queuedOnlineDir: ""

    property string extractingDir: ""
    // Where the current ffmpeg run writes. The panel and the tag editor keep a
    // CoverArt each, and both can want the same album at once; two runs writing
    // the shared cache path interleave into a corrupt JPEG that no Image will
    // load. Each run therefore writes its own temporary and is moved into the
    // cache only once ffmpeg has exited cleanly, so the path an Image reads is
    // always a whole picture -- the later of two runs simply wins the rename.
    property string extractTemp: ""
    property string queuedDir: ""
    property var queuedFiles: []

    // The audio paths the current extraction is walking, and how far it has got.
    // More than one only for a cue album, whose audio name is a guess (see
    // currentFileCandidates).
    property var extractFiles: []
    property int extractIndex: 0

    // Point the Image straight at a cached cover we know exists, rather than
    // walking the candidate list again for an answer already in hand.
    function showCached(dir) {
        var target = Covers.fileUrl(root.cachedCover(dir))
        // A picture is in hand as of now -- the extractor wrote it, or a tag editor
        // set one -- so noArt has to stay false while it loads rather than flashing
        // the theme in the gap (see the resolving property).
        root.resolving = true
        // The cover about to load may be a rewrite of the URL the quantizer has
        // already read -- an edit re-extracts to the same cache path. Clearing the
        // resolved source first is what makes the Ready assignment below a change
        // the quantizer notices, so the palette is read from the new picture rather
        // than kept from the one that was just replaced.
        root.resolvedSource = ""
        root.quantizeSource = ""
        // The Image is sitting in Error on this exact URL, and assigning a property
        // the value it already holds does not re-evaluate it. Clearing it first is
        // what makes the next assignment a change the Image reacts to.
        root.imageSource = ""
        // Same re-check as showOnline, with the probe generation as well as the
        // directory: a forced re-probe of this album replaces the picture, and
        // the old assignment must not put it back a tick later.
        var generation = root.probeGeneration
        Qt.callLater(function () {
            if (generation === root.probeGeneration && dir === root.loadedDir)
                root.imageSource = target
        })
    }

    // Last resort for the sidecar-less: pull the picture out of the track itself.
    //
    // Re-encoding to mjpeg rather than copying the embedded stream, so the cached
    // file is always a real JPEG at a real extension. Copying would be faster and
    // lossless, but the source can be a PNG, and naming that .jpg leaves the cache
    // depending on the image loader sniffing past the extension. The cover is drawn
    // at most a share of the pane height, so nothing is lost by rescaling a 1200px
    // original down to something displayable.
    function requestEmbedded(dir, files) {
        if (!dir) return
        // Resolve the audio name now, not when the request is served. A queued
        // request is drained after the extractor exits, and by then the playing
        // track may have moved on -- reading the current file then would point
        // ffmpeg at the wrong album's audio and cache its picture under this
        // album's name.
        if (files === undefined) files = root.currentFileCandidates()
        if (extractor.running || extractMover.running) {
            queuedDir = dir
            queuedFiles = files
            return
        }
        if (root.noEmbedded[dir] === true) {
            // Already established this session that the file holds no picture.
            // The stores are the only place left, and skipping straight there is
            // what keeps a second visit to the album from stalling on the disc.
            root.requestOnline(dir)
            return
        }
        if (files.length === 0) {
            root.requestOnline(dir)
            return
        }
        root.extractFiles = files
        root.extractIndex = 0
        root.extractingDir = dir
        root.runExtraction()
    }

    // Point ffmpeg at the current audio-name candidate. Split out so onExited can
    // advance to the next one without repeating the argument list.
    //
    // The output is a per-run temporary rather than the cache path itself (see
    // extractTemp). The ".jpg" suffix is what tells ffmpeg which muxer to use;
    // the random infix is what keeps two runs on the same album from meeting.
    function runExtraction() {
        var stamp = Math.floor(Math.random() * 0xffffffff).toString(36)
        root.extractTemp = root.cacheDir + "/." + Covers.fileName(root.extractingDir)
            + "." + stamp + ".jpg"
        extractor.command = ["ffmpeg", "-v", "error", "-y",
                             "-i", root.extractFiles[root.extractIndex],
                             "-an", "-map", "0:v:0", "-frames:v", "1",
                             "-c:v", "mjpeg", "-q:v", "3",
                             root.extractTemp]
        extractor.sawExit = false
        extractor.running = true
    }

    // Serve the album that arrived while a run was in flight. Split out so the
    // failure path and the rename that ends a success drain it the same way.
    function drainEmbeddedQueue() {
        if (!root.queuedDir) return
        var queued = root.queuedDir
        var queuedFiles = root.queuedFiles
        root.queuedDir = ""
        root.queuedFiles = []
        root.requestEmbedded(queued, queuedFiles)
    }

    Process {
        id: extractor
        running: false
        command: []
        // Quickshell's Process emits runningChanged but not exited when it
        // cannot be started (FailedToStart). Seeing a run end with no exit is
        // treated as failure so the probe does not wedge on missing ffmpeg.
        property bool sawExit: false
        onRunningChanged: if (!running && !sawExit && root.extractingDir !== "") handleExit(-1)
        onExited: function (exitCode) { handleExit(exitCode) }
        function handleExit(exitCode) {
            if (sawExit) return
            sawExit = true
            var dir = root.extractingDir
            if (exitCode !== 0) {
                // The audio was not under the name ffmpeg was given -- the usual
                // case for a cue album, where the name is only a guess. Try the
                // next spelling before concluding there is no picture at all.
                var next = root.extractIndex + 1
                if (next < root.extractFiles.length) {
                    root.dropTemp()
                    root.extractIndex = next
                    root.runExtraction()
                    return
                }
                root.dropTemp()
                root.extractingDir = ""
                root.extractTemp = ""
                // ffmpeg exits non-zero on a track with no attached picture, which is
                // the common case and not an error worth surfacing -- it just means this
                // album keeps the placeholder, so remember it and stop asking.
                var missing = root.noEmbedded
                missing[dir] = true
                root.noEmbedded = missing
                // Nothing inside the file either, so the last place to look is the
                // stores -- for the album on screen, and only while it is still
                // the album on screen; requestOnline checks both.
                root.requestOnline(dir)
                root.drainEmbeddedQueue()
                return
            }
            // Clean exit: the picture is whole, in the temporary. Move it onto the
            // cache path now, so the Image only ever opens a finished file.
            extractMover.command = ["mv", "-f", root.extractTemp, root.cachedCover(dir)]
            extractMover.sawExit = false
            extractMover.running = true
        }
    }

    // The rename that lands an extraction. Kept apart from ffmpeg because there is
    // no atomic write-and-rename in one call; the two paths are in the same
    // directory, so this is a plain rename(2) and no reader ever sees a partial
    // cover.
    Process {
        id: extractMover
        running: false
        command: []
        property bool sawExit: false
        onRunningChanged: if (!running && !sawExit && root.extractingDir !== "" && !extractor.running) handleExit(-1)
        onExited: function (exitCode) { handleExit(exitCode) }
        function handleExit(exitCode) {
            if (sawExit) return
            sawExit = true
            var dir = root.extractingDir
            // A failed rename leaves the picture in the temporary, so drop it
            // before the path is forgotten.
            if (exitCode !== 0) root.dropTemp()
            root.extractingDir = ""
            root.extractTemp = ""
            if (exitCode === 0) {
                // Count the new file even when the selection moved on before it
                // landed; otherwise the next prune would have no record of it.
                root.markAccess(dir)
                // The picture landed while this album was still the one on screen.
                // If the selection moved on, showCached's own loadedDir check makes
                // this a no-op anyway.
                if (dir === root.loadedDir) root.showCached(dir)
            } else {
                // The rename failed -- a permissions problem on the cache
                // directory, or a full disk. The picture is unusable, so treat it
                // as a track with nothing to extract and let the stores try.
                if (dir) {
                    var missing = root.noEmbedded
                    missing[dir] = true
                    root.noEmbedded = missing
                }
                root.requestOnline(dir)
            }
            root.drainEmbeddedQueue()
        }
    }

    // ---- online fallback ----
    //
    // The last place a cover can come from. A cached download is loaded rather than
    // probed with a throwaway loader, the same trick the candidate walk uses: the
    // Image that has to load the file anyway is what reports whether it worked.
    // A miss is not an error, it just moves the state machine on to asking the
    // service, which runs the helper once and writes the result into the cache.
    function requestOnline(dir) {
        if (!root.fetchCovers) return
        // The album was deliberately cleared in the tag editor; the stores must
        // not quietly undo that.
        if (root.mpd && typeof root.mpd.coverOverrideFor === "function"
                && root.mpd.coverOverrideFor(dir) === "none") return
        // Only for the album actually on screen. A cue album's real directory is
        // already folded out (currentAlbumDir), so this is the same key the
        // candidate walk and the cache use.
        if (!dir || dir !== root.loadedDir) return
        if (root.noOnline[dir] === true) return
        if (!root.mpd || typeof root.mpd.fetchAlbumCover !== "function") return
        if (root.onlineState !== "") {
            // Something is already in flight. If it is another album, remember
            // this one and take it up when that finishes; the service serialises
            // the helper runs underneath either way.
            if (root.onlineDir !== dir) root.queuedOnlineDir = dir
            return
        }
        root.onlineDir = dir
        root.onlineState = "probe"
        root.imageSource = Covers.fileUrl(root.onlineCover(dir))
    }

    // The cached download is not there, so ask the service to fetch one. The
    // album's tags are what the stores are searched with; a folder the probe
    // reached knows its own Album tag or it would not have got this far.
    function startOnlineFetch() {
        var dir = root.onlineDir
        if (!dir || dir !== root.loadedDir || root.noOnline[dir] === true) {
            root.resetOnline()
            root.runQueuedOnline()
            return
        }
        // The album may have been cleared while the fetch was in flight; a
        // deliberate removal outranks a store's guess.
        if (root.mpd && typeof root.mpd.coverOverrideFor === "function"
                && root.mpd.coverOverrideFor(dir) === "none") {
            root.markNoOnline(dir)
            root.resetOnline()
            root.runQueuedOnline()
            return
        }
        var album = currentTag("Album")
        if (!album) {
            root.markNoOnline(dir)
            root.resetOnline()
            root.runQueuedOnline()
            return
        }
        root.onlineState = "fetch"
        var artist = currentTag("Artist") || currentTag("AlbumArtist")
        var year = String(currentTag("Date") || "").slice(0, 4)
        // The fetch outlives this probe; a cover edit can re-probe the same
        // directory while it runs. The answer is only usable while both still
        // belong together.
        var generation = root.probeGeneration
        root.mpd.fetchAlbumCover({
            artist: artist,
            album: album,
            year: year,
            size: 600,
            out: root.onlineCover(dir)
        }, function (result) {
            // `dir` is the local captured above, not root.onlineDir: by the time
            // the helper answers the user may have moved to another album, and
            // the answer still belongs to the album that asked. A re-probe of
            // this same album invalidates it too -- a user-set embedded cover
            // may already be on screen, and a store's guess must not replace it.
            if (generation !== root.probeGeneration || root.foundArt) {
                root.resetOnline()
                root.runQueuedOnline()
                return
            }
            var ok = result && result.status === "ok"
                && result.cover && result.cover !== ""
            if (!ok) {
                root.markNoOnline(dir)
                root.resetOnline()
                root.runQueuedOnline()
                return
            }
            // The download is on disk now, so it is a real cache entry from
            // this point on even if the user has already moved to another album.
            root.markAccess(dir)
            // The album may have been cleared while the fetch was in flight; a
            // deliberate removal outranks a store's guess, the same as in
            // startOnlineFetch before the request went out.
            if (dir === root.loadedDir && root.mpd
                    && typeof root.mpd.coverOverrideFor === "function"
                    && root.mpd.coverOverrideFor(dir) === "none") {
                root.markNoOnline(dir)
                root.resetOnline()
                root.runQueuedOnline()
                return
            }
            if (dir === root.loadedDir) {
                root.onlineState = "show"
                root.showOnline(dir)
            } else {
                root.resetOnline()
                root.runQueuedOnline()
            }
        })
    }

    // Point the Image at a download that is now on disk. Same clearing trick as
    // showCached: the Image is sitting in Error on this exact URL from the probe,
    // and re-assigning the value it holds changes nothing until it is emptied.
    // The deferred assignment re-checks the album, so a change landing in the
    // same tick cannot be overwritten by a cover that is no longer current.
    function showOnline(dir) {
        var target = Covers.fileUrl(root.onlineCover(dir))
        var generation = root.probeGeneration
        root.imageSource = ""
        Qt.callLater(function () {
            if (generation === root.probeGeneration
                    && root.onlineState === "show" && root.onlineDir === dir)
                root.imageSource = target
        })
    }

    function resetOnline() {
        root.onlineState = ""
        root.onlineDir = ""
    }

    function markNoOnline(dir) {
        if (!dir) return
        var missing = root.noOnline
        missing[dir] = true
        root.noOnline = missing
    }

    function runQueuedOnline() {
        if (!root.queuedOnlineDir) return
        var queued = root.queuedOnlineDir
        root.queuedOnlineDir = ""
        root.requestOnline(queued)
    }

    // The directory has to exist before ffmpeg can write into it, and Quickshell.Io
    // has no mkdir. This is the same trade the settings file makes, and the same
    // shape: one idempotent call at startup, argv rather than a shell so there is
    // nothing to quote.
    Process {
        id: cacheMkdir
        running: true
        command: ["mkdir", "-p", root.cacheDir]
    }

    property int candidateIndex: 0
    property var candidates: []
    property url imageSource: ""

    // The URL the Image last turned Ready on. The quantizer reads this rather
    // than imageSource, so the colour pass runs once per resolved cover instead of
    // once per candidate name the walk tries (see the quantizer above).
    property url resolvedSource: ""

    // The frame is sized by the parent (a share of the pane height); this only
    // carries the scale so the corner radius rides along with it.
    property real uiScale: 1.0

    // Device pixel ratio of the window's screen, so the cover Image decodes at
    // display size in physical pixels rather than at full source resolution. A
    // 1500px sidecar decoded into a ~9MB pixmap to be drawn at ~210px, and those
    // oversized pixmaps are what filled the pixmap cache while scrolling.
    property real pixelRatio: 1.0

    // The largest edge the Image may decode at, in logical pixels; 0 means no
    // cap. Both the held layer and the incoming layer ask for the same figure,
    // so the rule lives here once rather than in four copies of the same chain.
    readonly property int decodeCap: {
        if (!prefs) return 1024
        if (prefs.coverDecodeSize === "large") return 1536
        if (prefs.coverDecodeSize === "full") return 0
        return 1024
    }

    function decodeSize(value) {
        if (value <= 0) return 0
        var capped = root.decodeCap > 0 ? Math.min(value, root.decodeCap) : value
        return Math.round(capped * (root.pixelRatio || 1))
    }

    // Ring around the cover. The toggle and its thickness are separate so the
    // ring can be dropped without losing the thickness it was set to.
    property bool coverBorder: true
    property int coverBorderWidth: 1

    // A soft ground behind the framed cover: a blurred accent silhouette and
    // a short contact shadow. It sits behind the ring, so turning the ring off
    // leaves the glow rather than removing both. Off is the flat frame. The
    // caller enables this only for album view and karaoke's side cover; the
    // library's pane and floating cover, the background wash, the up-next tile
    // and the tag editor's thumbnail stay flat.
    property bool coverGlow: false

    // Corner radius of the cover in logical pixels. Zero draws it as a plain
    // square, corner to corner; the ring above follows the same radius, so a
    // square cover gets a square ring.
    property int cornerRadiusPx: 20

    // The corner radius the frame and its ring share, scaled with the interface.
    readonly property int cornerRadius: Math.round(root.cornerRadiusPx * root.uiScale)

    // Whether an album with no cover anywhere shows the disc. Off leaves the
    // corner empty rather than standing in a graphic for a cover that does not
    // exist. Real cover always shows regardless: this is only about the
    // absence of a cover.
    property bool placeholder: true

    // When set, this image is shown directly instead of probing for one. The tag
    // editor uses it to preview a cover the user has chosen but not yet written.
    //
    // A plain string, not a `url`: a url-typed property never compares equal to
    // `""` (it is a QUrl, not the string), so the emptiness checks below would
    // read as "set" even when it is empty and the Image would be pointed at
    // nothing, blanking every cover.
    property string overrideSource: ""

    // Album directory whose cover is currently displayed. Used to skip redundant
    // probes; see refresh().
    property string loadedDir: ""

    // How long a cover takes to fade in over the previous one when the album
    // changes, in milliseconds. Zero is an instant swap. Holding the old cover is
    // what makes even zero flicker-free: the previous picture stays up until the
    // new one is ready, so a change is never a blink through the placeholder.
    property int transitionDuration: 0

    // The cover currently settled on screen, drawn under the incoming layer. Set
    // when a picture finishes fading in -- or immediately, when the duration is
    // zero -- so what a change reveals is the last picture rather than a hole.
    property string heldSource: ""

    // The picture the incoming layer settled on, remembered from the moment it
    // became Ready so the fade and the promotion to `held` agree on it even if the
    // probe moves on before the fade is done.
    property string pendingSource: ""

    // The incoming layer's opacity, animated by the fade below.
    property real incoming: 0

    // Whether the frame has anything to show: a settled cover, or one the incoming
    // Image is drawing right now. The disc is hidden whenever this is true, so it
    // never flashes between two covers during a change.
    readonly property bool showingArt: root.heldSource !== "" || art.status === Image.Ready

    // Whether the frame draws anything at all: the cover, or the disc standing in
    // for it while the placeholder is wanted. The panel's instance sets `visible`
    // from the view it belongs to, which overrides the binding at the bottom of
    // this file, so the frame's children gate on this instead. With the
    // placeholder off and no cover the corner stays empty rather than showing a
    // disc the setting was turned off to remove.
    readonly property bool paintsCover: root.showingArt || root.placeholder

    // Parent directory of the current track, relative to the music root:
    // "Some Artist/2019 - Some Album [Live]/12 - Track.flac" -> "Some Artist/2019
    // - Some Album [Live]".
    //
    // A cue album's reported path is folded back onto the cue first, so the
    // probe looks beside the cue and its audio rather than inside a "<album>.cue"
    // directory that does not exist; that fold lives in Covers.albumDir, the one
    // implementation the service keys its own maps on too. Empty means "no
    // track"; a track sitting directly in the music root gets "." instead, so it
    // is still a real, distinguishable place to probe and refresh() can tell it
    // apart from having nothing to show.
    //
    // Computed imperatively rather than as a binding. The service is injected
    // after this component is created, and the handler that reacts to that
    // injection runs immediately -- before the albumDir binding has been
    // re-evaluated, so a bound property still read back as empty and the panel
    // never found the cover for a track that was already playing.
    function currentAlbumDir() {
        return Covers.albumDir(root.currentFile())
    }

    // Tag value for the current track, or "" when MPD has nothing loaded. Album
    // cover is sometimes named after the tags rather than a fixed word, so the
    // candidate list needs them.
    function currentTag(key) {
        var src = root.subject && root.subject.song ? root.subject.song
                                                    : (mpd ? mpd.current : null)
        if (!src) return ""
        var v = src[key]
        return v === undefined || v === null ? "" : String(v).trim()
    }

    // "<artist> - <album>" and "<album>" are how cover gets named when a
    // folder holds more than one release, so those names are probed too: a folder
    // can sit next to "Artist - Album.jpg" with nothing called cover.jpg anywhere
    // near it.
    //
    // Built from the tags rather than the folder name, since these folders are
    // "<artist>/<year> - <album>" and no tagger writes the year into an image
    // filename. A tag containing a character the filesystem cannot hold cannot
    // match either, so those albums keep the placeholder.
    function namedCandidates() {
        var artist = currentTag("Artist") || currentTag("AlbumArtist")
        var album = currentTag("Album")
        var out = []
        if (artist && album) {
            out.push(artist + " - " + album + ".jpg")
            out.push(artist + " - " + album + ".png")
        }
        if (album) {
            out.push(album + ".jpg")
            out.push(album + ".png")
        }
        return out
    }

    // Cover names for one directory. Pulled out so the album directory and, for
    // a multi-disc release, its parent share exactly the same list.
    //
    // cover.jpg is only a convention. folder.jpg, cover.png, front.jpg and
    // album.jpg all turn up in real collections, and stopping at the first name
    // would mean a silently blank square for those albums. The .jpeg spelling is
    // accepted too, since it names the same format and is what some rippers write.
    //
    // The capitalised spellings are listed after the lowercase ones because the
    // filesystem is case sensitive: Cover.jpg and Folder.jpg are not found by a
    // request for cover.jpg, and capitalised names are common. The
    // tag-derived names come last so that a folder holding both cover.jpg and
    // "<album>.jpg" still resolves to cover.jpg, the way it did before.
    function dirCandidates(dir) {
        if (!dir) return []
        // "." is the music root itself, which a track sitting directly in it
        // calls home; there is no directory name to join on.
        var base = dir === "." ? root.musicDir : root.musicDir + "/" + dir
        var names = ["cover.jpg", "folder.jpg", "cover.png", "front.jpg", "album.jpg",
                     "cover.jpeg", "folder.jpeg", "front.jpeg", "album.jpeg",
                     "Cover.jpg", "Folder.jpg", "Cover.png", "Front.jpg", "Album.jpg",
                     "Cover.jpeg", "Folder.jpeg", "Front.jpeg", "Album.jpeg"]
        var named = namedCandidates()
        for (var n = 0; n < named.length; n++) names.push(named[n])
        var out = []
        for (var i = 0; i < names.length; i++) {
            out.push(base + "/" + names[i])
        }
        return out
    }

    function parentDir(dir) {
        if (!dir) return ""
        var i = dir.lastIndexOf("/")
        return i > 0 ? dir.substring(0, i) : ""
    }

    // Whether a directory name reads as one disc of a multi-disc release --
    // "Disc 1", "CD2", "side 1", "Vol. 3", or a bare small number. Only these look
    // one level up for the cover (see candidateList): a normal "Artist/Album"
    // wants the cover inside Album, and reaching into Artist unconditionally would
    // let an artist image stand in for the album cover.
    //
    // A bare number is only a disc when it is small. A folder named for a year
    // ("1975") is an ordinary album directory -- often the only folder under the
    // artist -- and reaching up from it would probe the artist folder for a cover,
    // which is where an artist image sits. Discs are numbered in the low tens;
    // years are four digits, so the cap separates them without a whitelist.
    function isDiscDir(dir) {
        if (!dir) return false
        var base = dir.substring(dir.lastIndexOf("/") + 1)
        var bare = /^(\d+)$/.exec(base)
        if (bare && Number(bare[1]) <= 99) return true
        return /^(disc|disk|cd|side|vol|volume|part|book)[\s\-._]*\d*$/i.test(base)
    }

    // The probe order, most specific first.
    function candidateList(dir) {
        if (!dir) return []
        // A cover the user set or cleared in the tag editor is remembered on the
        // service, and wins over what the folder holds. The folder is never
        // written to, so without this a sidecar image beside the tracks would keep
        // showing after the editor embedded a new picture, and a cleared album
        // would be filled straight back in by the sidecar.
        var override = (root.mpd && typeof root.mpd.coverOverrideFor === "function")
            ? root.mpd.coverOverrideFor(dir) : ""
        if (override === "none") return []
        if (override === "embedded") {
            // Only the cached extraction: the sidecars are deliberately skipped,
            // and the picture is pulled out of the files by requestEmbedded when
            // the cache is not there yet.
            return [root.cachedCover(dir)]
        }
        var out = dirCandidates(dir)
        // A multi-disc release commonly keeps one cover at the album root and
        // splits the tracks into side/CD subfolders. The cover is one level up
        // from the disc, so probe the parent too -- only for a disc-shaped
        // directory, so a plain album never reaches past its own folder. One
        // level is enough: the standard "Artist/Album/Disc 1" puts the root at
        // the parent, and walking further would only find Artist again.
        if (isDiscDir(dir)) {
            var up = parentDir(dir)
            if (up) {
                var parents = dirCandidates(up)
                for (var p = 0; p < parents.length; p++) out.push(parents[p])
            }
        }
        // Last, so anything on disk wins. The cached extraction is a fallback for
        // albums a tagger left with no sidecar file at all, not a replacement for
        // one: where both exist the sidecar is what the user (or the tagger) put in
        // the folder, and re-tagging the file should not silently change the cover.
        out.push(root.cachedCover(dir))
        return out
    }

    function probe(force) {
        // Invalidate every deferred answer from the walk being replaced. A cover
        // edit re-probes the very same directory, which `loadedDir` cannot tell
        // apart from the probe that is still in flight.
        root.probeGeneration++
        // A change mid-fade abandons the fade: the incoming layer is about to be
        // pointed at a different album, and letting the old fade finish would
        // promote a cover that is no longer the one being shown.
        if (fade.running) fade.stop()
        // The online state machine's probe and show phases are driven through the
        // Image, which is about to be repointed at the new album's candidates, so
        // they are abandoned with it. A fetch already running is left alone: the
        // service owns that subprocess, and its callback checks the album before
        // showing anything.
        if (root.onlineState === "probe" || root.onlineState === "show") root.resetOnline()
        root.incoming = 0
        // A new album's resolution starts from nothing: the previous album's
        // "picture in flight" answer does not apply to this one.
        root.resolving = false
        var dir = currentAlbumDir()
        candidates = candidateList(dir)
        candidateIndex = 0
        // An empty list has no name to walk, so it is exhausted from the start:
        // the cleared album (override "none") lands here and must read as no cover.
        walkDone = candidates.length === 0
        foundArt = false
        var first = candidates.length > 0 ? Covers.fileUrl(candidates[0]) : ""
        // Assigning the URL the Image already holds is a no-op -- no statusChanged
        // fires -- and the incoming layer has just been dropped to opacity 0 with
        // nothing held, so returning to the same album (the tag editor reopening
        // on it, or the panel coming back) would show an empty frame. If the Image
        // is already Ready on exactly this source, take the ready path again
        // instead of assigning a value it will not react to. A forced probe skips
        // this: it is only ever forced by a cover edit, and there what the Image
        // holds Ready is the picture that edit just replaced.
        if (!force && first !== "" && art.status === Image.Ready
                && String(art.source) === first) {
            root.foundArt = true
            root.reveal()
            return
        }
        // Pointed at the same URL but not showing it -- the file was deleted by a
        // cover edit and ffmpeg has yet to rewrite it, or a previous walk left it
        // in Error on a name it has since re-tried. An assignment of the value it
        // holds changes nothing, so empty the source and re-point on the next tick
        // to force the Image to re-stat the file.
        if (first !== "" && String(art.source) === first) {
            root.imageSource = ""
            var generation = root.probeGeneration
            Qt.callLater(function () {
                if (generation === root.probeGeneration && root.loadedDir === dir)
                    root.imageSource = first
            })
            return
        }
        imageSource = first
    }

    // The incoming layer has a real picture. Promote it: instantly, or by fading
    // it in over the held cover. Promotion to `held` happens only once the fade is
    // done, which is what makes this a crossfade rather than a swap -- moving the
    // held layer to the new picture while the incoming one is still transparent
    // would put the new cover up immediately and there would be nothing to fade.
    function reveal() {
        root.pendingSource = String(art.source)
        if (root.transitionDuration <= 0) {
            root.heldSource = root.pendingSource
            root.incoming = 0
            return
        }
        root.incoming = 0
        fade.restart()
    }

    NumberAnimation {
        id: fade
        target: root
        property: "incoming"
        from: 0
        to: 1
        duration: root.transitionDuration
        easing.type: Easing.InOutQuad
        onFinished: {
            root.heldSource = root.pendingSource
            root.incoming = 0
        }
    }

    // Probe only when the album directory actually changes.
    //
    // mpd.current is a plain map rebuilt from every `currentsong`, so it changes
    // identity on every status update -- including play and pause on the same
    // track. Reloading the cover on each of those made the Image drop back to
    // Null and flash the placeholder over cover that had not changed at all.
    // The same applies to moving within one album: every track change fires
    // currentChanged, but the cover lives in the album directory and is already
    // on screen. Keying on the directory skips both cases.
    function refresh(force) {
        // An off-screen instance does nothing and leaves loadedDir alone, so the
        // first refresh after it comes back does the probe rather than being
        // skipped as unchanged.
        if (!root.active) return
        var dir = currentAlbumDir()
        // `force` is the cover-edit path: the album directory has not changed but
        // what is on disk has, so the same-directory skip must not apply.
        if (!force && dir === loadedDir) return
        loadedDir = dir
        probe(force)
    }

    // The selection being previewed changed -- the editor opened on a different
    // album -- so re-probe. The playing track's instance carries no subject and
    // never fires this.
    onSubjectChanged: refresh()

    // Coming back on screen re-probes, but going off it is not a teardown. The
    // held cover, the album directory it belongs to, the palette and any fade or
    // fetch in flight all stay as they were, so showing the panel again is not a
    // fresh probe; one would reload the cover and blank it for a moment.
    onActiveChanged: {
        if (!root.active) {
            // The panel's own copy keeps everything (see keepCoverWhileHidden).
            if (root.keepCoverWhileHidden) return
            // The editor's preview starts clean: stopping the fade and dropping
            // the held cover is what stops it reopening on a chosen cover the
            // user never saved, and clearing the album directory makes the first
            // refresh after it comes back probe rather than be skipped.
            if (fade.running) fade.stop()
            root.incoming = 0
            root.heldSource = ""
            root.loadedDir = ""
            root.resolving = false
            // Whatever the online machine was doing for it is moot; a running
            // helper is left to finish and its callback no-ops against the
            // now-empty loadedDir.
            root.resetOnline()
            root.queuedOnlineDir = ""
            return
        }
        // Nothing is on screen for the album that is current, so ask again rather
        // than leave the frame empty: the panel was closed while the first cover
        // was still being found, or the album has no cover at all. refresh() skips
        // this case on its own, the album directory having not changed.
        if (root.keepCoverWhileHidden && !root.foundArt) root.loadedDir = ""
        refresh()
    }

    // The album has been found to have no cover anywhere. Drop the held cover so
    // the placeholder takes over instead of the previous album's cover lingering.
    // The palette's source has to go with it: `resolvedSource` is only assigned
    // when a picture reaches Ready, so it still names the last album here, and
    // leaving it would let a cached palette for that album be mistaken for this
    // one's. `paletteSource` is the quantizer's claim on the held colours, so it
    // must not keep claiming them for a source that no longer exists.
    onNoArtChanged: if (root.noArt) {
        root.heldSource = ""
        root.resolvedSource = ""
        root.quantizeSource = ""
        root.paletteSource = ""
    }

    Connections {
        target: root.mpd
        function onCurrentChanged() { root.refresh() }
        function onConnectedChanged() {
            if (root.mpd.connected) root.refresh()
        }
        // The service rewrote this album's cover (the tag editor set or cleared
        // it). The album directory has not changed, so refresh() would skip it,
        // but what is on disk has -- drop the memory of the loaded directory and
        // probe again. noEmbedded is cleared too, so an album whose embedded cover
        // was just added or removed is asked afresh rather than trusting the
        // answer from before the edit.
        //
        // A removal is honoured in the other direction as well: an album the user
        // deliberately emptied should stay empty rather than have the stores fill
        // it straight back in, so that directory is marked as one not to fetch.
        // Setting a cover clears any such mark, since the album now has cover of
        // its own and a later fallback is allowed again.
        function onCoversChanged() {
            // Only the albums this edit touched are re-armed: a set or a removal
            // can change whether a file now holds a picture worth extracting, but
            // every other album's answer still stands, and forgetting them all
            // would re-run ffmpeg on each one's next visit for nothing.
            var dirs = (root.mpd && root.mpd.lastCoverDirs) ? root.mpd.lastCoverDirs : []
            var action = root.mpd ? root.mpd.lastCoverAction : ""
            var embedded = {}
            for (var k in root.noEmbedded) embedded[k] = root.noEmbedded[k]
            var missing = {}
            for (var k2 in root.noOnline) missing[k2] = root.noOnline[k2]
            for (var i = 0; i < dirs.length; i++) {
                var d = String(dirs[i])
                if (embedded[d] !== undefined) delete embedded[d]
                if (action === "remove") missing[d] = true
                else if (missing[d] !== undefined) delete missing[d]
            }
            root.noEmbedded = embedded
            root.noOnline = missing
            // The picture behind this path has just been rewritten, so the
            // palette derived from the old one is stale even though the URL is
            // unchanged. Drop the cache and clear the resolved source so the
            // re-quantize below is a change the quantizer reacts to.
            if (root.theme && typeof root.theme.clearPaletteCache === "function")
                root.theme.clearPaletteCache()
            root.resolvedSource = ""
            root.quantizeSource = ""
            // The edit rewrote what is on disk without the album's directory
            // changing, so the probe is forced rather than skipped, and the source
            // is emptied so a much-held Ready image of the file that was just
            // deleted does not survive as a stale picture (see probe()).
            root.imageSource = ""
            root.loadedDir = ""
            root.refresh(true)
        }
    }

    // The service is injected after this component finishes creating, so the
    // Connections above have no target yet and Component.onCompleted probes an
    // empty library. Without this the first track is never picked up: by the
    // time the service arrives its `current` is already populated, so no
    // currentChanged is left to fire.
    onMpdChanged: {
        if (mpd) refresh()
    }

    Component.onCompleted: refresh()

    // Sized against the pane it sits in rather than picked round: this is the
    // one large element on the screen. The size is the cover-size setting -- a
    // share of the pane height, so it scales with the window -- and the panel
    // sets width and height from it.

    // On screen whenever there is something to show: real cover, or the disc when
    // an album has none and the placeholder is left on. With the placeholder off
    // and no cover, the whole frame goes -- an empty corner rather than a graphic
    // standing in for a cover that does not exist.
    //
    // Callers that place this frame in a view of their own set `visible` as well
    // (the panel's main cover shows only while the lyrics pane wants it), and
    // that assignment replaces this binding rather than narrowing it. The frame's
    // children gate on paintsCover for that reason; this stays as the right
    // default when nothing overrides it.
    visible: root.paintsCover

    // Ambient ground: the cover's accent silhouette, blurred into the pane, plus
    // a short shadow beneath it so the frame sits on the surface rather than
    // floating over it. Both come from the one MultiEffect pass, which is the
    // cheapest way to draw them together; the source is a plain colour, so no
    // second copy of the cover is decoded or blurred. The silhouette reaches
    // past the frame before it blurs, so the halo starts outside the picture
    // rather than being clipped to its edge. The effect only runs while there is
    // real cover, and the caller turns it off for washes and thumbnails. Static: it
    // is re-rendered on an album or layout change, never animated.
    Item {
        id: glow
        anchors.fill: parent
        visible: root.coverGlow && root.showingArt

        // The halo is a share of the frame, not a fixed number of pixels: the
        // floating corner cover is small while album view and karaoke draw a
        // much larger one, and the same glow should read the same on both.
        readonly property real span: Math.min(width, height)
        readonly property int reach: Math.max(3, Math.round(span * 0.04))
        readonly property int blurRadius: Math.max(10, Math.round(span * 0.16))
        readonly property int shadowDrop: Math.max(2, Math.round(span * 0.02))

        Rectangle {
            anchors.centerIn: parent
            width: parent.width + 2 * glow.reach
            height: parent.height + 2 * glow.reach
            radius: root.cornerRadius + glow.reach
            // The glow is the panel's own accent token: when adaptive colouring
            // is on that is the cover's derived accent, so the halo belongs to
            // the sleeve; with it off it is the shell accent. Not a fixed hue.
            color: Util.alpha(root.colAccent, root.lightPanel ? 0.38 : 0.50)
            layer.enabled: true
            layer.smooth: true
            layer.effect: MultiEffect {
                blurEnabled: true
                blur: 1.0
                // MultiEffect stops at 64; the multiplier carries a large frame
                // past that without raising the lookup count.
                blurMax: Math.min(64, glow.blurRadius)
                blurMultiplier: Math.max(0, (glow.blurRadius - 64) / 64)
                shadowEnabled: true
                shadowColor: "#ff000000"
                shadowBlur: 0.85
                shadowOpacity: root.lightPanel ? 0.40 : 0.62
                shadowHorizontalOffset: 0
                shadowVerticalOffset: glow.shadowDrop
            }
        }
    }

    // Outward border: a larger rounded rectangle behind the cover, so the
    // visible ring sits on the dark pane background rather than on the image.
    // That keeps the border readable on bright covers and frames the cover
    // into the surrounding UI instead of letting it float above the panel.
    // The clipped image on top covers the centre, leaving only the ring.
    Rectangle {
        anchors.centerIn: parent
        width: parent.width + Math.max(2, Math.round(2 * root.coverBorderWidth * root.uiScale))
        height: parent.height + Math.max(2, Math.round(2 * root.coverBorderWidth * root.uiScale))
        radius: root.cornerRadius
        color: Util.alpha(root.colForeground, 0.24)
        visible: root.coverBorder && root.paintsCover
    }

    Rectangle {
        id: clipRect
        anchors.fill: parent
        radius: root.cornerRadius
        // Item.clip cuts to the bounding rectangle, not to the rounded shape, so
        // on its own it leaves the cover's own square corners sticking out past
        // the radius and the frame reads as a rounded border drawn over a square
        // photo. The layer below masks the whole subtree by the rounded outline
        // instead, which is what actually has to happen to the corners. clip stays
        // on to catch any sub-pixel bleed at the straight edges.
        clip: true
        layer.enabled: true
        layer.smooth: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: artMask
            maskThresholdMin: 0.5
            // The mask rectangle's corner is already antialiased. A near-zero
            // spread turned that ramp back into a hard cut and the corners
            // stair-stepped; a full spread keeps the smooth edge.
            maskSpreadAtMin: 1.0
        }
        // Nothing to show and no placeholder wanted: the frame must not paint its
        // background-coloured slab over the pane either, so the corner stays bare.
        visible: root.paintsCover
        // Opaque, and in the panel's own background colour, so the frame behind this
        // shows as nothing but its rim. The frame is a filled rectangle rather than
        // an outline -- the cover fills its centre and leaves only the ring --
        // and a fill that let it through would put the placeholder on a pale slab
        // and read as a lit square rather than a CD on the pane. It also gives the
        // centre hole something true to be a hole in.
        color: root.colBackground

        // Shown until real cover is Ready, and permanently when the album has none.
        // A CD sitting on the pane: a circle and nothing else. A washed square
        // would read as a lit tile with a faint circle on it rather than as a disc.
        //
        // Every tone is `muted`, the hue the panel already uses for de-emphasised
        // text. `foreground` is the theme's text colour, bright by design, so
        // anything drawn in it at a strength you can see pulls the eye towards an
        // empty shape -- and the placeholder is the one element here never meant
        // to be read.
        // An Item, not a Rectangle: this only exists to centre the disc, and a
        // Rectangle with no colour of its own falls back to opaque white.
        Item {
            anchors.fill: parent
            // The disc is the placeholder, so it is only painted while the
            // placeholder is wanted; with the setting off, an album without
            // cover gets a bare corner. And not while a cover is on screen,
            // which is what keeps it from flashing between two covers.
            visible: root.placeholder && !root.showingArt

            Rectangle {
                anchors.centerIn: parent
                width: Math.round(parent.width * 0.76)
                height: width
                radius: width / 2
                color: Util.alpha(root.colMuted, 0.05)
                border.width: 1
                border.color: Util.alpha(root.colMuted, 0.16)

                // The spindle hole, which is what makes a circle read as a CD rather
                // than as a dot. Punched back out to the panel background rather
                // than tinted: a lighter centre reads as a spot printed on the disc.
                Rectangle {
                    anchors.centerIn: parent
                    width: Math.round(parent.width * 0.15)
                    height: width
                    radius: width / 2
                    color: root.colBackground
                }
            }
        }

        // The cover currently on screen, held under the incoming layer so that an
        // album change crossfades instead of blinking through the placeholder while
        // the next picture is found and loaded. A source rather than a copy of the
        // pixels: both layers are the same kind of Image, and this one is simply
        // the picture the incoming one last settled on. Empty before any cover has
        // loaded, which is what leaves the disc showing through.
        Image {
            id: held
            anchors.fill: parent
            source: root.heldSource
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            smooth: true
            mipmap: true
            // Decode at display size in physical pixels rather than at the
            // source's full resolution, which is what keeps a large sidecar
            // from filling the pixmap cache while the lists scroll. When the
            // panel supplies a stable bound, decode at that instead, so a
            // placement change is a scale rather than a reload.
            sourceSize.width: root.decodeSize(root.decodeBoundWidth > 0 ? root.decodeBoundWidth : width)
            sourceSize.height: root.decodeSize(root.decodeBoundHeight > 0 ? root.decodeBoundHeight : height)
        }

        Image {
            id: art
            anchors.fill: parent
            source: root.overrideSource !== "" ? root.overrideSource : root.imageSource
            opacity: root.incoming
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            smooth: true
            mipmap: true
            sourceSize.width: root.decodeSize(root.decodeBoundWidth > 0 ? root.decodeBoundWidth : width)
            sourceSize.height: root.decodeSize(root.decodeBoundHeight > 0 ? root.decodeBoundHeight : height)

            onStatusChanged: {
                if (status === Image.Ready) {
                    root.resolving = false
                    root.foundArt = true
                    // Only a cache-backed cover is an LRU use. A sidecar or an
                    // embedded-by-override path has no file in the cache to keep
                    // alive, and recording it would let it displace a real entry.
                    var shownDir = root.loadedDir
                    if (shownDir) {
                        var shown = String(art.source)
                        if (shown === Covers.fileUrl(root.cachedCover(shownDir))
                                || shown === Covers.fileUrl(root.onlineCover(shownDir)))
                            root.markAccess(shownDir)
                    }
                    // The quantizer's cue to run: the picture it has to read is now
                    // the one on screen. Set here rather than left on imageSource so
                    // the colour pass is not run once per candidate the walk tries.
                    root.resolvedSource = String(art.source)
                    root.armQuantizer()
                    root.resetOnline()
                    root.reveal()
                    return
                }
                if (status !== Image.Error) return
                // An error settles whatever was in flight: no picture is coming.
                root.resolving = false
                // A previewed image is not part of the candidate walk: whatever it
                // did, there is no next name to try.
                if (root.overrideSource !== "") return
                // The cached download was being tested and is not there, so the
                // stores are the next question.
                if (root.onlineState === "probe") { root.startOnlineFetch(); return }
                // A download that was fetched but will not load is treated as a
                // miss: the album is remembered as having no online cover and the
                // placeholder stays, rather than the probe looping.
                if (root.onlineState === "show") {
                    root.markNoOnline(root.onlineDir)
                    root.resetOnline()
                    root.runQueuedOnline()
                    return
                }
                // This candidate is not on disk. Try the next name; when they are
                // all exhausted the placeholder stays on screen, which is the right
                // outcome for an album with no cover beside the tracks -- unless the
                // cover is inside the file, which is the last thing worth asking.
                var next = root.candidateIndex + 1
                if (next < root.candidates.length) {
                    root.candidateIndex = next
                    root.imageSource = Covers.fileUrl(root.candidates[next])
                } else {
                    // Engage the embedded fallback before declaring the walk done,
                    // so noArt cannot read true in the gap between the two: the
                    // request is what puts the decision in the extractor's or the
                    // online machine's hands, and both keep noArt false.
                    root.requestEmbedded(root.loadedDir)
                    root.walkDone = true
                }
            }
        }
    }

    // Mask source for clipRect's layer. MultiEffect samples it as an alpha
    // silhouette, so the item itself must never be composited into the scene --
    // visible: false keeps it off screen, and layer.enabled is what still gets it
    // rendered into a texture for the effect to read.
    Item {
        id: artMask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        // The effect samples this texture rather than the item directly, so it
        // has to be filtered on the way out or the rounded edge is lost before
        // the mask's own smoothing can do anything with it.
        layer.smooth: true

        Rectangle {
            anchors.fill: parent
            radius: clipRect.radius
            color: "white"
        }
    }

}