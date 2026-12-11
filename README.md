# GrimPlayer

An MPD browser for the [Omarchy](https://omarchy.org) shell: artist, album and
track panes with covers and a now-playing strip, written as a Quickshell
plugin. It talks to MPD over its Unix socket and stays in sync by push, so
nothing polls.

![GrimPlayer](preview.png)

With **Adaptive colours** on, the panel follows the playing album's sleeve:

![GrimPlayer recoloured from the album cover](preview2.png)

## What it does

- **Simple, minimal, three-pane layout** for browsing artists, albums and tracks.
- **Album-focused** — plays albums locally and offline with no queue management or saved playlists.
- **Covers** — finds them in the album folder, falls back to embedded covers (extracted with `ffmpeg` and cached), and can optionally fetch missing ones online. **Cover rounding** under Cover sets the corner radius from 0 (square) to 24px, and the border ring follows it. One value dresses the library's small floating cover, album view and karaoke's side cover; the library's full cover pane and karaoke's background wash stay square. **Cover glow**, under Cover and on by default, adds a static cover-tinted halo and a short shadow behind the large framed cover in album view and karaoke; off leaves it flat, and the library's cover never takes it.
- **Responsive cover** — the cover gets its own pane on a window with room for it, and folds back to a small floating corner cover when the window is small. `Cover pane` under Library view pins that on or off, or leaves it to `auto`, which measures the window against the monitor it is on; `Pane above` tunes the window size floor the pane is kept to.
- **Adaptive colours** — optionally matches the panel's colors to the playing album.
- **A strip that gives way** — on a narrow window the now-playing strip tightens its margins and shortens the volume track, then drops the track and keeps the speaker, so the title and the transport never squeeze each other. Optional refinements draw a quiet **Strip separator** along its top edge in the pane rule colour and width. **Seeker style** picks where the bar itself sits: **Bar** keeps the thin seeker in the track line, **Edge** makes it the strip's full-width top boundary and holds **Inline progress** on, and **Only** reduces the whole footer to one square accent bar filling the strip on all four sides. **Seeker height** is one rung for all three, from 3px to 25px, and **Only** takes precedence over the separator, top gap and edge visually while leaving every stored choice underneath untouched. Inline progress places the seeker on the artist's line in the stacked track layout, right after the name, with `elapsed / total` at its end; the title stays above, and a long artist is capped and elided so the bar keeps its room. The country flag opens the artist line, to the left of the name, in both track layouts; **Country flag** turns it off. A taller seeker grows the strip while it sits inside the row (Bar) so the title keeps its room; as the top edge it claims only its own inset. **Now playing bar** hides the whole footer — title, seeker and transport — so the views, album view included, can use the full height; `Alt` + `P` toggles the same setting. **Track line** chooses **Stacked**, the title above its artist, or **Artist – Title**, both names on one line, which shortens the strip by a row and always keeps its seeker on the row below. **Artist emphasis** and **Title emphasis** choose whether each half takes the brighter foreground ink or the muted ink; both start on and neither ever adds bold weight. **Seeker style: Only** pairs with it as `Alt` + `Shift` + `P`. Karaoke starts barless regardless of it and has its own `Alt` + `P` state for the session. **Strip top gap** sets the air above the title from 0 to 24px, starting tight at 2px; the strip grows with it while the title and transport stay put. **Time size** is a theme offset from the small body, like Track and Artist size. All are in Now playing.
- **Keyboard style** — choose what letter keys do: `Find` jumps to a matching row as you type (the default), `Vim` uses `j/k/h/l/g/G` to navigate, and `Off` leaves letters inert while arrows still work. During a find, `Space` adds a word to the search instead of toggling playback. Typed letters, transport replies and MPD errors all share one position and size — **Notice position** under General puts them above the now-playing strip or in the middle of the tracks pane, and **Notice size** sets their text size together. In the tracks pane a number jumps to that track.
- **Quiet track numbers** — the tracks pane writes `01.` or `01 -` before each title, and can hold the number back in the same muted ink as the durations.
- **Lyrics** — embedded lyrics, a `.lrc`/`.txt` beside the track, or the shared `~/.lyrics` cache, read before anything is fetched; synced lyrics highlight the playing line, and can follow it. The words appear in karaoke or beside album view's titles, with one size, heading, margin and behaviour choice under **Karaoke view**.
- **Karaoke** (`Alt` + `K`) — turns the open player into a lyrics-only view: large text, centred by default but configurable under **Karaoke view**, the current line bold while marking is on, everything else out of the way.
- **Album view** (`Alt` + `A`) — a now-playing surface rather than a browser: the album's titles in large centred type, every track but the playing one held back, and the cover beside them. A small preview of the next album's cover sits above the bar, and the playing lyrics can share the surface. `Esc` returns to the browser.
- **Extensive settings** (`Alt` + `S`) — layout, fonts, spacing, covers, the album view, lyrics, themes, the music folder and optional features. The music folder types at a visible caret that the arrow keys move, `Ctrl+A` clears it, `Ctrl+V` pastes at the caret, and `~` means your home folder.
- **Vim motions (optional)** — pick `Vim` as the Keyboard style and `j` `k` `h` `l` `g` `G` navigate alongside arrows; `Shift` + `h`/`l` seek.
- **Key reference** (`?`) — quick overview of keys.

## Optional features

Everything here is optional, and so are the dependencies each one needs. With
none of it installed the player still browses, plays, and shows any cover
that sits beside the tracks. What a missing dependency costs depends on the
feature: a cover that cannot be found falls back to the placeholder, while a row
with a job of its own reports the failure there. The table says which is which.

| Feature | Needs | Without it |
| --- | --- | --- |
| Embedded covers | `ffmpeg` | Albums whose cover is inside the file fall back to the placeholder; sidecar and fetched covers are unaffected. |
| Tag and cover editing, country flags | `mid3v2` (MP3) or `metaflac` (FLAC), and `zenity` to pick a cover file | The tag editor opens and shows what the files hold, but saving writes nothing and Browse cannot choose a cover file. |
| Look up | `python3` with [`mutagen`](https://mutagen.readthedocs.io/) and [`musicbrainzngs`](https://python-musicbrainzngs.readthedocs.io/), and network access | The Match row reports the failure; editing by hand still works. |
| Fetch covers | `python3` (standard library only) and network access | Albums with no cover keep the placeholder. On by default; turned off under **General** in the settings. |
| Fetch lyrics | `python3` (standard library only) and network access | Tracks with no lyrics on disk show “No lyrics found”. On by default; turned off under **General** in the settings, which keeps the player local-only. |

## Requirements

- Omarchy 4.x, with third-party plugin support (`omarchy plugin add`).
- [MPD](https://www.musicpd.org/) with a Unix socket. The default location is
  `~/.mpd/socket`; set `GRIM_LIBRARY_MPD_SOCKET` to point somewhere else.

Nothing else is required. The features that need extra tools or a network
connection are listed in [Optional features](#optional-features).

## Install

```bash
omarchy plugin add https://github.com/skollgrim/grimplayer.git
omarchy plugin enable skollgrim.grimplayer
```

`add` clones into `~/.config/omarchy/plugins/skollgrim.grimplayer/` and lands
the plugin disabled so you can read it first; `enable` records it in
`shell.json`. `add` confirms in a terminal — it prints what it is about to do —
while `enable` does not prompt; `omarchy plugin add --yes` skips the prompts if
you are scripting.

Optional, to get GrimPlayer in the app launcher:

```bash
install -Dm644 extras/GrimPlayer.desktop ~/.local/share/applications/GrimPlayer.desktop
```

### Opening it

The shell exposes three verbs to summon GrimPlayer:

```bash
omarchy-shell -q shell summon skollgrim.grimplayer   # open, or do nothing if open
omarchy-shell -q shell toggle skollgrim.grimplayer   # open if closed, close if open
omarchy-shell -q shell hide   skollgrim.grimplayer   # close
```

*Optional:* Add a keybinding in `~/.config/hypr/bindings.lua` to call the
`summon` command, e.g. `ALT + M`: `o.bind("ALT + M", "GrimPlayer", "omarchy-shell -q shell summon skollgrim.grimplayer")`

`summon` is the one to reach for from a launcher or a script: it is idempotent, so
binding it to a key cannot accidentally toggle the panel shut. A keybinding is
then a one-liner around whichever of the three you prefer.

## Keys

| Key | Action |
| --- | --- |
| `↑` `↓` | Change row |
| `←` `→` | Change pane |
| any letter, digit or `-` | Type-to-find; a number jumps to that track in the tracks pane *(Keyboard style: Find)* |
| `Space` during a find | Continue the search with a space instead of playing / pausing |
| `Enter` | Play the artist, album or track under the caret |
| `Space` | Play / pause |
| `Ctrl` + `←` `→` | Previous / next track |
| `Ctrl` + `↑` `↓` | Volume − / + 5% |
| `Ctrl` + `M` | Mute / unmute |
| `Ctrl` + `S` | Shuffle: off → album → artist → library |
| `Ctrl` + `R` | Repeat: off → album → song |
| `Shift` + `←` `→` | Seek ∓ 5 s |
| `j` `k` | Change row *(Keyboard style: Vim)* |
| `h` `l` | Change pane *(Keyboard style: Vim)* |
| `Shift` + `h` `l` | Seek ∓ 5 s *(Keyboard style: Vim)* |
| `g` / `G` | First / last row *(Keyboard style: Vim)* |
| `Alt` + `S` | Settings card |
| `Alt` + `T` | Tag editor |
| `Alt` + `K` | Karaoke view (toggle) |
| `Alt` + `A` | Album view (toggle) |
| `Alt` + `P` | Now playing bar (toggle; karaoke starts without it and toggles for that session only) |
| `Alt` + `Shift` + `P` | Seeker style: Only (toggle; the bar becomes one seek bar, saved for next time) |
| `Alt` + `C` | Cycle the cover pane (library) or karaoke cover placement |
| `Alt` + `O` | Karaoke background opacity (when that cover is showing) |
| `Alt` + `=` / `-` | Text size for the current view (`Shift` + `=` on Nordic layouts) |
| `Alt` + `Shift` + `+` / `-` | Cover size in the current view (`?` / `_` on Nordic layouts) |
| Right-click a row | Open the folder behind it, or its file selected in the file manager |
| `?` | Key reference |

`Alt` + `K` and `Alt` + `A` each switch straight to their view from the other,
and pressing the key of the view already showing returns to the browser. Closing
the panel keeps the view, so the next summon comes back to karaoke or album view
rather than resetting to the browser.

The Ctrl keys and the Alt cover and size keys say what they did: a mode change,
a volume step or a new size flashes a one-line readout and fades after a moment.
It lands in the same place as type-to-find, set by **Notice position** under
General, and an MPD connection error uses that home too; when more than one is
up they stack rather than overlap. The strip's own buttons and slider are hidden
in karaoke, so without the readout a shuffle or repeat change would be silent
there. Transport replies keep their own text size (Now playing → Transport
readout), so they can be made easier to catch without touching the lists.

Shuffle has three pools, not one: the playing album, the artist, or the whole
library. `Ctrl` + `S` (or the shuffle button) cycles off → album → artist →
library, and a small `Alb`, `Art` or `Lib` sits above the button naming the pool.
Repeat's badge uses `A` for album and `S` for song the same way. The two modes
are mostly independent, with one exception each way: choosing repeat album
narrows the shuffle to album, because the queue is about to hold one album, and
choosing a wider shuffle pool steps out of repeat album for the same reason. The
readout names the change that came along with the key you pressed.

In the settings card: arrows or `hjkl` move — up/down walks the visible tab and
wraps at its ends, left/right crosses the tabs — `Enter` (or `Space`) toggles a
switch, steps a named choice to its next option, or opens a slider or a
multi-select row, `←` `→` (or `h` `l`) adjust the open slider or walk a row's
lights, `g` / `G`
jump to the first or last setting, `Backspace` resets the row under the caret, `R`
resets everything, `?` switches to the key reference, `Esc` steps back out and `Q`
closes. The visible tab follows the caret, and each tab remembers the row you
left it on.

A row that holds a short set of named choices — a switch's two states, an
alignment, the highlight mode — draws every option across its control, with the
held one filled, so the alternatives are all readable and a click picks one
directly rather than pressing `Enter` until the wanted word comes round. A
multi-select row such as **Heading details** uses the same track as
a row of lights: every chosen piece is filled, each can be clicked off or on
without disturbing the rest, and `Enter` opens the row so `←` `→` walk the lights
and `Enter` / `Space` toggle the one under the cursor. Rows of numbers keep the
slider, whose track is already the scale; a ladder of a dozen labels would read
as noise.

The card is cut into tabs by topic — General (library folder, keys, list wrapping,
UI scale, card opacity, adaptive colours and fetching), Now playing (the strip),
Cover, Library view (the three-pane browser and its row type), Album view and
Karaoke view — so a slider and a switch sit together
where their subject says they should, and a setting is always in the same place.
A setting that only matters while another is on — a cover border's width, the
cover pane's position — stays on the card but is
greyed, sitting directly beneath the setting it waits on, so the row above is why
it is greyed and you never edit a value nothing reads. Its value is kept for when
the parent comes back. A setting that adjusts the one above — the heading's
position and size beneath its details — indents a step, so a group reads as one
choice with its refinements rather than as separate settings.

In karaoke: `k` / `j` or `↑` / `↓` jump to the previous or next timed lyric
line, `h` / `l` or `←` / `→` scroll the words up and down a line,
`PgUp` / `PgDn` a page, `Home` / `End` jump to the top or bottom, `Space` plays
and pauses, and a click on a timed line seeks to it. `Shift` + `←` / `→` still
seeks ∓ 5 s. `Esc` or `Q` leaves karaoke for the browser.
Scrolling by hand pauses following for the wait set under **Resume after
scroll**; with that set to **Never** the words stay where you put them until the
track changes. A line jump moves the words back under the highlight even with
that pause on, since asking for a particular line means seeing it. The lyrics
beside album view's titles pause and resume the same way on a wheel scroll, and
a timed line click seeks there too; the list keys still drive the record.

In the key reference: it lists the browser keys and how to reach each screen,
cut into the same topics as the settings card — General, Now playing, Cover,
Library view, Album view and Karaoke view — each key sitting under the
topic whose settings it belongs to. A row of chips over the sheet filters it to
one topic, and `←` / `→` (or `h` / `l`) walk those chips, wrapping past **All**;
the sheet reopens on **All** at the top, since a filter is a look-up rather than
a preference. `j` / `k`, `PgUp` / `PgDn`, `Home` / `End` and `Space` scroll it,
and `Esc`, `Q` or `?` closes it.

In the tag editor: `Enter`, the **Save** button and **Close** all do the same
thing (see below); `Esc` or **Cancel** discards and closes at once, with no
confirmation, because nothing is written until Save; `Tab` / `↑` `↓` move
through the fields, the file name row, the match row, the cover row and the two
decision buttons, wrapping at both ends. On the file name row, `←` `→` move
between From name and Rename; on the match row, `←` `→` move between Look up,
Prev, Next and Revert; on the cover row, `←` `→` move between Browse and Remove.
`L` runs a lookup from the card itself and `F` reads the file's own name into
the fields — a field that has focus just types the letter.

### Tag editor

`Alt` + `T` edits the tags of whatever the caret is on: one track in the tracks
pane, the whole album in the albums pane, or everything by that artist in the
artists pane. The panel must be open for the keybinding to work.

Each field shows what the selected tracks agree on. A field they disagree about
reads `multiple` and is **not written** — so retagging a genre across an album
cannot quietly flatten the track titles with it. Change it and that one value is
written to every selected track; clear it and the tag is removed. Opening the
editor and saving without touching anything writes nothing. Once a save lands,
the button reads **Close** until you edit again — so the same key finishes the
session rather than answering “Nothing changed”.

Fields: Title, Artist, Album artist, Album, Track, Disc, Year, Genre, Country.

Under the title the card names what it is about to write: the file's path for a
lone track, or the deepest folder the whole selection shares when several tracks
are open. Paths are shown relative to the music library when they live inside it,
and a cue album's virtual tracks name the cue sheet, the file that really exists.
The line is elided in the middle, so the filename stays readable.

Below the fields, reading as one more field, is a **File name** row. **From name**
reads the file's own name into Track, Disc and Title, so a library that arrived
as `01 - Title.flac` can be tagged without retyping it. `01 - Title`,
`01. Title`, `01_Title`, `01 Title`, `1-02 Title` and
`Artist - Album - 01 Title` are all understood, and the artist/album prefix is
left in the name rather than guessed into a tag. A name with dashes but no
number is left alone, because `Artist - Title` and `Album - Title` cannot be
told apart, and a value that already matches its tag is not staged. Reading a
name is a staged edit like a lookup: untouched until Save, undoable with
**Revert**, and a lone track's values also appear in the fields.

**Rename** is the other direction: it writes the staged tags and then moves each
selected file to `NN - Title.ext`, the track padded to two digits (or three when
the album numbers past 99), keeping its own extension. A missing Title or Track
falls back to what the current name says, so a well-named but untagged album can
be normalized in one pass; with no title anywhere the file is left alone rather
than named `01 - .flac`. An existing file is never overwritten — a name already
taken is skipped and reported — and a cue album's virtual tracks are skipped as
everywhere else. Once a file has moved the editor closes, because the paths it
was opened on no longer exist, and MPD is told to update so the browser follows
the new names.

Below the file name row is a **Match** row with a **Look up** button:
it searches [MusicBrainz](https://musicbrainz.org/) for the selected album and
pre-fills everything from the best match — Artist, Album artist, Album, Year and
Country, each track's own Title, Track and Disc, and a front cover. The cover is
not taken from MusicBrainz: the two stores that serve clean, square, high-res
sleeves (iTunes, then Deezer) are asked first, at up to 1200px, and the
[Cover Art Archive](https://coverartarchive.org/) is used only when neither has
a confident match. The status line says which source won and how big it is. It
writes nothing on its own: the match is shown so it can be reviewed, corrected
by hand, or stepped past with **Next** before Save commits it. Every field the
match moved shows a muted `was:` line with what it held before, so the change
can be judged rather than trusted, and a **Revert** button beside the match
buttons hands the selection back — every field and the cover — to what it held
before the first lookup. Revert keeps the candidates, so **Next** can still
re-apply a match afterwards.

The search uses the selection's own Artist and Album tags; for a folder that has
none, it falls back to the `Artist/Album` directory names. When several pressings
match, the folder's year and track count rank them, and **Prev** /
**Next** walk the candidates — each step re-fetches only that release, so a
wrong first guess costs one click rather than a retype. It is offered for a single
album only: a selection spanning several albums (an artist's whole shelf) is
refused rather than guessed at. Look up needs `python3` with `mutagen` and
`musicbrainzngs` (see Requirements); without them the row reports the failure and
the editor is otherwise unchanged.

Below the match row is a **Cover** row: a preview of the
selection's cover, a **Browse…** button that opens a file chooser in the album
folder (so the covers already beside the tracks are the first thing on offer), and
a **Remove** button. The preview is drawn at a size you can actually judge, and
the picture's own resolution sits underneath it, so a full-size sleeve is
distinguishable from an upscaled thumbnail before it is embedded. Saving a chosen
image embeds it into every selected file;
removing strips the embedded picture back out. The album folder itself is left
alone either way — no `cover.jpg` is written and an existing one is not touched —
so the embedded copy is what travels with the files, and the cached extraction is
dropped so the player re-reads what the files now hold.

Because the folder is left alone, an album that already has a sidecar image would
otherwise keep showing it. The editor therefore remembers the decision per album
(in `~/.local/state/skollgrim.grimplayer/coveroverrides.json`): a set cover tells
the player to show the embedded picture and ignore the sidecar beside the tracks,
and a removal tells it to show no cover at all rather than falling back to the
sidecar or the stores. The choice survives a restart and is undone by deleting
that album's entry from the file (or the file itself).

Country takes a two-letter ISO code (`SE`, `FI`, `US`) rather than a name, and
the flag shown beside the field is the one the now-playing strip will show when **Country flag** is on.
Releases tagged Worldwide (`XW`, which MusicBrainz uses when there is no single
territory) get a globe instead, since there is no flag to draw.

The UK home nations have no two-letter code of their own — ISO 3166-1 gives the
UK a single `GB` — so they are accepted as ISO 3166-2 subdivisions, which is what
the subdivision flag emoji are keyed on: `GB-ENG`, `GB-SCT` and `GB-WLS`.
Northern Ireland (`GB-NIR`) is left out, because the emoji font has no glyph for
it and it renders as an empty white flag.

MPD cannot write tags — it treats the library as read-only — so the files are
edited in place by `mid3v2` and `metaflac`, one file at a time. Both rewrite only
the tag block and leave the audio alone. Nothing else is discovered at runtime
and there is no re-encoding fallback.

Some things to know:

- **Cue sheets are skipped.** MPD presents a cue album as one virtual song per
  track, at a path (`<album>.cue/track0001`) that does not exist on disk. Their
  per-track tags live inside the cue sheet, which these tools cannot open, so
  they are reported as skipped rather than guessed at.
- **Track numbers count through the album.** A multi-disc release is numbered
  straight on (disc 2 starts where disc 1 stopped) while the Disc tag still
  records which disc a track is on, so the tracks pane needs no disc prefix. A
  vinyl side's printed position (`A1`, `B2`) is written as the number it stands
  for, since a tag cannot hold a side letter.
- **Country is not a tag MPD reports.** MPD's song model has no country field at
  all, so the value is read from the file directly — once per album, then kept in
  `~/.local/state/skollgrim.grimplayer/countries.json`, including when the answer is
  "no country here". Editing it through GrimPlayer updates that cache.
- The tag is Picard's, which is what most libraries are already tagged with:
  `MusicBrainz Album Release Country` on MP3, and both
  `MUSICBRAINZ_ALBUMRELEASECOUNTRY` and `RELEASECOUNTRY` on FLAC.

### Lyrics

Lyrics are shown on two surfaces: karaoke and, with **Lyrics beside tracks**
turned on, beside album view's titles. Nothing is fetched while neither surface
is open, and nothing is fetched for a track whose lyrics are already on disk:
the player reads embedded lyrics, a `.lrc` or `.txt` beside the track, and
the shared `~/.lyrics` cache first, and only then starts the
bundled `fetch_lyrics.py` — which asks [lrclib](https://lrclib.net/) and writes
what it finds back to that cache. Turning **Fetch lyrics** off under **General**
keeps even that last step local-only, so the player never opens a socket.

Synced lyrics (`.lrc`, or the `syncedLyrics` field lrclib returns) carry a time on
each line. **Highlight** marks the current line; its default value also keeps
that line in the middle of the view as playback moves, while **Highlight only**
marks it without scrolling. The lines around it fade so the reading line stands
out. A manual scroll pauses following for the configured wait rather than
fighting the wheel. Plain lyrics still display, just without a time to mark or
seek to; clicking a timed line seeks to it. Line jumps keep the timestamp's
hundredths, so a line at `1:23.45` lands on that line and the next-line key
keeps advancing.

Every lyric choice lives under **Karaoke view**, since the words themselves are
that surface wherever they appear. It holds both what karaoke alone controls and
what the two word surfaces share: line spacing, how far the lines around the
current one dim, how long a manual scroll holds before following resumes,
click-to-seek, alongside **Highlight** — marking the
current line, with scrolling as a secondary value of that setting — lyrics size
as an offset from the theme, alignment, the heading, the words' vertical margin,
and karaoke's cover placement — hidden, beside the lyrics, or behind them as a low-opacity
background — with the background's own size and opacity. The heading
is one group: **Heading details** chooses what it says, and **Heading position**
and **Heading size** indent beneath it to place and size those same pieces.
Those word settings also dress the lyrics beside album view's titles;
the album's titles keep their own alignment and type. The size offset runs from
`-8` to `+8`, so the words can shrink below the theme as well as grow for a
distant read. Fetching is a player-wide choice under **General**, not a word
setting. Every lyric default keeps the two surfaces as they looked before the
tabs existed; album view's own defaults are described below.

**Album view** is its own tab, because those choices belong to the now-playing
surface rather than to the lists or to the words: which pieces of the record's
heading are written and how they look, the alignment of its titles, whether the
lyrics join them, and the small preview of the album that follows. With
**Lyrics beside tracks** on, the surface uses three columns — the titles, the
words, and the cover pane. Album view's titles keep that surface's own scale and
spacing when the lyrics join them. **Track alignment** on that tab centres the
titles or draws them from the left margin, while the words' **Alignment** under
Karaoke view moves them independently, so the two columns can be lined up
separately. The view shows the record that is playing, so clicking a title in it
plays that track at once and right-clicking opens its folder. When the window is
too narrow for both columns, the titles keep the surface rather than squeezing
the words into a sliver.

`Alt` + `K` turns the open player into karaoke: the lists are hidden and the
now-playing strip starts off regardless of the saved setting, so the words get
the window. `Alt` + `P` in this view brings the strip back for the session
without changing the preference, and presses again to hide it. The text is set
large (centred by default, with its own alignment setting) — **Lyrics size** under
**Karaoke view** is an offset from the theme from `-8` to `+8`, multiplied here so
the words read from across the room, while the lyrics beside album view's titles
use the same offset without that boost. The current line is marked by default —
**Highlight** chooses whether it is followed, marked in place, or not marked at
all. **Vertical margin** under Karaoke view sets the air above the heading and
below the last line together, in logical pixels scaled with the interface; one
value moves both ends, so the frame stays symmetric, and zero runs the words
flush top and bottom, letting them reach the playing strip the way album view's
titles do. The track
heading sits directly above the words as one centred block by default, the way
album details sit above the titles; **Heading position** can pin it to the top of
the pane instead, where it holds still while the words scroll beneath it. Under
a pinned heading, a short set centres in the room that remains, the way a short
album centres below its pinned heading. The
lit pieces
of **Heading details** share one byline — **Artist** and **Title** read
`artist – title` — so the performance is named at a glance, while **Album** and
**Length** form one credit line under it — `album · length` — so any piece can
stand alone and a missing one drops out without leaving a separator or a
dangling dash. With no artist lit the title heads the line; with no title the
artist stands alone. The heading is always drawn as a label: every line is bold,
with the performance line taking the panel's ink and the credit line staying
muted, the same look as album view's heading. **Heading size** under Karaoke view sets
their pixel size on its own slider, resting at 12px. A set too long to fit puts
the heading at the top and scrolls the words beneath it.
The **Cover** setting runs from **Hidden** through **Beside** to **Background**.
**Beside** puts a
full-size cover to the right of the lyrics, matching the cover pane at full
size, which shifts the text left into the room that leaves; **Background**
lays the cover over the view at the chosen size and opacity with the lyrics on
top, while **Hidden** leaves the text centred on its own. It is a view of the same
window, toggled exactly like `Alt` + `A` — press it again to go back to the
browser, or press `Alt` + `A` to step straight to album view. The shared
settings still apply where they make sense — spacing, dimming, resume,
click-to-seek — and the word settings under **Karaoke view** are the one choice
for both surfaces. `Esc` or `Q`
also returns to the browser. The view is remembered: closing and reopening the
player comes back to karaoke, as it does to album view.

The highlight stays readable on light sleeves. Adaptive colours guarantee the
accent at least 3:1 against the panel, measured against the ground actually
derived from the cover rather than an assumed one; on a near-white cover that
still reads as a faint tint, so the current line is also set in a heavier weight,
and the accent is used for it only when it clears 4.5:1 against the background;
otherwise the line takes the panel's ordinary foreground ink.

### Album view

`Alt` + `A` shows the record that is playing as a now-playing surface rather than
a browser: the album's titles in large centred type, every track but the playing
one held back, and the cover beside them. Entering the view snaps the browser's
selection to the playing album, and a track change moves it along, so the same
keys work there — `↑`/`↓` or `j`/`k` to move, typing to jump, `Enter` to play the
row under the caret. The cover is the same square karaoke uses beside the words,
so equal **Cover size** settings put the cover at the same size and the same spot
in both views; the cover-pane margin, position and border settings apply as they
do in the browser. In the library the right edge follows **Cover padding**: with
it off the cover runs flush to the panel edge. Album view instead keeps the same
margin as karaoke, so the cover stays framed when switching between the two.
`Alt` + `A` again, or `Esc`, returns to the browser, and `Alt` + `K` switches
straight to karaoke. `Alt` + `P` hides
the now-playing bar here too, giving the record the whole panel. Clicking a title
plays it at once, rather than selecting it and waiting for `Enter`. Nothing
playing leaves the current selection in place, so the view still has an album to
show. The record's heading is two lines. **Heading details** is one row of
lights — **Artist**, **Album**, **Year** and **Length** — and every lit piece is
written. Every heading line is bold: the artist takes the ink, and without one
the album name takes that line. Album, year and running time are one
credit line under it — `album · year · length`, cited in that order — rather than
three rows, so any piece can stand alone and a missing one drops out without
leaving a separator. The heading is always drawn as a label now, so **Heading
size** is its only appearance knob: pixels from 6px up, resting at 12px. Karaoke's
heading uses the same label look, with its own **Heading size** slider under
Karaoke view. Both ask the theme font for its slashed zero, keeping JetBrains
Mono's letterforms without the dot inside `0`.
The heading follows **Track alignment**. **Heading position** keeps it just above
the first title, centred with the list as one block, or pins it to the top of the
column at the reading margin, level with a full-size cover's top edge. Pinned,
the details hold still while the album changes and a short record centres below
them instead of dragging the heading down; the now-playing bar can then shrink
to just the seeker without losing the record's name. In either position there is
a little more air below the credit line than between the two, so the heading
does not read as another row. `Up next text` now sizes only the
*Up next* label and the MPD status line, resting at `+4 px`. The same tab's
`Track title size` and `Track spacing` set the type size and the gap between
titles for album view alone, so the browser's `Rows` no longer changes them;
`Alt` + `=` / `-` nudges the title size while this view is showing.
`Lyrics beside tracks` on the same tab puts the playing track's lyrics beside
the titles, with the cover still in its pane; the titles keep their scale and
spacing, follow the tab's `Track alignment`, and the words follow the one
`Alignment` setting under Karaoke view, so the two columns can be lined up
independently. Their size, header and highlight come from those same word
settings too. On a window too narrow for both, the titles keep the surface.
`Alt` + `Shift` + `+` / `-` resizes the cover in whichever view is showing: the
browser and library view use the cover-pane **Cover size** under Library view,
album view uses **Cover size** under Album view, karaoke's framed cover uses
**Cover size** under Karaoke view, and its background wash uses **Background
cover size** while it is showing. Album view runs from 50% to 150% of the natural
fit, karaoke from 50% to 110%, each stopping short of the room the titles or
words need. Below that natural fit the cover stays centred in its own slot, so the
titles or words beside it keep their place while the cover shrinks around its
middle. **Cover glow** under Cover dresses album view and karaoke's side
cover only; the library's pane and floating cover stay flat. So do the
background wash, the up-next thumbnail and the tag editor's preview. Hovering a
title lights it exactly as the caret does, but the highlight follows a live pointer: a key press
hides the cursor and takes the highlight with it, and moving the pointer again
brings both back.

Above the now-playing bar, tucked into the lower-left corner, sits a small cover
for the album that follows this one in the library, captioned **Up next**. It is
a glance rather than a control: it takes no input, and it disappears when there
is no next album, when shuffle or repeat is on (neither walks the library in
tree order), when **Up next cover** under **Album view** is off, and when the
lyrics share the surface and would sit under it. Its two child rows sit under
**Up next cover**: **Up next text** sizes the caption and the MPD status line,
defaulting to `+4 px`, and **Up next cover size** runs from 100% (the smallest
tile) through 150% (the default) to 200%.

The mouse works too: click a row in the browser to select it and move the caret
into the next pane (playback still needs `Enter`; in album view a click plays the
track at once), click a setting to change it, drag the seek bar or the volume
slider, click the volume icon to mute. Right-click a row — in the browser or in
album view — to open what is behind it: an artist's folder, an album's folder, or
a track's file selected in the file manager. The file manager is Flea on Omarchy,
with Nautilus, the desktop `FileManager1` service and `xdg-open` as fallbacks.

## Notes and limitations

- **Embedded covers need `ffmpeg`, and are always the second choice.** MPD can
  serve it (`albumart`), but this plugin talks to MPD over a text socket, and a
  JPEG does not survive that decoding, so the file is handed to `ffmpeg` instead.
  Without it, an album with no sidecar image keeps the placeholder exactly as
  before. Where both exist, the sidecar wins — see
  [`CoverArt.qml`](CoverArt.qml) for why. The one exception is an album whose
  cover was set or removed through the tag editor: that decision is remembered,
  and the embedded picture (or nothing) wins there until the entry is deleted. For a cue album the audio is a single
  file beside the cue whose name MPD never reports, so `ffmpeg` is pointed at
  the cue's own stem with the usual rip extensions tried in turn; a cue whose
  audio is named differently will not have its embedded cover found.
- **Fetched covers are the last choice and are never written into the music.** A
  downloaded cover is cached as `covers/<hash>.online.jpg`, beside the
  `<hash>.jpg` the `ffmpeg` extraction writes, and is used only once the sidecars
  and the embedded picture have both come up empty — so a store's guess never
  stands in for what the file actually holds, and clearing the embedded cover lets
  the download show again. Nothing is written to the album folder and no sidecar
  is created. Removing a cover by hand hides the download for that album, so a
  deliberate removal stays empty rather than being filled back in; the decision is
  remembered — see the tag editor's cover overrides above — so a shell restart
  keeps it empty too, until that album's entry is deleted from
  `coveroverrides.json`. Deleting the file under
  `~/.local/state/skollgrim.grimplayer/covers/` forces a fresh lookup. Asking the
  stores means telling them the artist and album name — the same query iTunes and
  Deezer's own search boxes send — so this is on by default but can be turned off
  for a library that should stay offline.
- **The music directory** is set under **General** in the settings card.
  On a first run it is taken from MPD's own `music_directory` (read with the
  `config` command after connecting), which is the folder every path MPD reports
  is relative to; a server that refuses `config` falls back to `XDG_MUSIC_DIR`,
  then to `~/Music`. The answer is adopted as an ordinary setting, so the card
  always shows what the player uses and a library you choose is never moved by a
  later hint. `~` expands to your home folder and a relative path is
  refused, so a typo cannot point tag saves or covers at a folder that is not
  the library.
- **Type-to-find accepts ASCII letters and digits plus `æøåÆØÅ` and `-`.** Widen
  the regex at the bottom of the key handler in `GrimPlayer.qml` for other scripts.
- **Album repeat is client-side**, so there is a fraction of a second of silence
  at the album boundary.
- **No stored playlists and no queue view**, by design: the queue is the
  current album from its first track, then the rest of the library from there.
  Starting mid-album keeps the earlier tracks in front of you so `Ctrl` + `←`
  can walk back to the top of the record.

## Development

The plugin is two entry points: `GrimPlayerMpd.qml` (the service — socket,
protocol, library tree, queue policy) and `GrimPlayer.qml` (the panel). The
socket has to outlive the panel, hence `kinds: ["service", "panel"]`: a service
is created at shell start and lives for the session whatever the panel does. The
manifest also sets `keepLoaded`, which keeps the panel mounted while it is closed
so that opening it again comes back to the same artist, album and scroll
position rather than re-summoning from the top.

Adaptive colouring is two more files: [`GrimTheme.qml`](GrimTheme.qml) holds the
panel's own colour tokens and folds a cover's palette into them, and
[`Palette.js`](Palette.js) is the pure colour maths behind it. The shell's
`Color` singleton is global, so the panel never writes to it — it keeps this
copy instead. `CoverArt.qml`'s `ColorQuantizer` exposes the palette the panel
reads, and the derived result is cached against the resolved cover URL so a
revisited album skips both the colour pass and the derivation. That cache is
kept in `palettes.json` under the state directory, bounded to 48 entries, so a
shell restart does not make every album pay the colour pass again. It is
versioned by the rules that derived it: entries are depth-4 palettes (sixteen
clusters, repeats kept so a colour that fills the sleeve carries its weight),
and entries from an older derivation are discarded on load rather than served
as if they were the same thing.

Lightness is moved in OKLCH rather than HSL: OKLCH keeps a colour's perceived
brightness and hue while the lightness changes, where HSL's channel average
makes a darkened blue turn navy and a lightened red turn pink. Colours that fall
outside the display gamut are brought back by reducing chroma at constant
lightness and hue, not by clipping channels; the accent is then walked away from
the derived ground until it clears 3:1. The light/dark split reads the mean
cluster's OKLCH lightness, not a green-weighted luma, so a vivid pink sleeve gets
the light panel its brightness calls for while a genuinely mid-dark olive one
stays dark.

`Covers.js` and `Palette.js` are deliberately plain scripts rather than
`.pragma library`: a library is compiled once per engine and cached across
reloads, so a library edit would never be picked up, while a plain script is
recompiled with the component that imports it. `Paths.js`, `Names.js`,
`PaletteSync.js`, `Lyrics.js`, `Layout.js`, `TagFrames.js`, `TagSave.js` and
`Scroll.js` follow the same rule, keeping the lyrics parser and its timing, the
cover geometry, the tag writers' argv, the save's decisions about what is
pending and what its result means, the whole-row scroll arithmetic, and the
panel and editor's path arithmetic testable outside the shell:

```bash
./extras/test-all.sh
```

That runs `lint.sh`, every Node suite and the QML suite below. The Node suites
can also be run one at a time (`node extras/test-paths.js`, `test-names.js`,
`test-palette.js`, `test-palette-sync.js`, `test-lyrics.js`, `test-layout.js`,
`test-tag-frames.js`, `test-tag-save.js`, `test-scroll.js`).

The last line is the QML-level half: it runs `qmltestrunner` against the real
`GrimPaletteStore.qml`, `GrimTheme.qml`, `PaletteSync.js` and
`GrimPlayerConfig.qml`, with Quickshell's `FileView`/`Process` and the shell's
`qs.Commons` tokens swapped for the small stand-ins under
`extras/qmltest/stubs`. That covers the cache's hit/miss path, the JSON round
trip and its validation, the theme's delegation, the race guard that keeps a
stale quantization from being applied to or cached under the next cover, and the
settings table's schema -- every row naming a real store property, offering
rungs of that property's own type, and landing in a tab. Nothing in the suite
writes to the real state directory.

Lint the QML against the shell's own module root:

```bash
./lint.sh
```

A bare `qmllint` cannot resolve `qs.Commons`, so it reports every `Color.*`,
`Style.*` and `Util.*` token as an unknown member. The script puts the shell's
modules on the import path first; the only remaining concession is the `var`
alias for `Style.font` at the top of the components that use it, because
qmllint cannot see the tokens inside that dynamic object.

Edit the files under `~/.config/omarchy/plugins/skollgrim.grimplayer/` and the
shell notices on save — but in practice a save still does not swap the running
code, and that is Omarchy's, not this plugin's. Omarchy's plugin reload finishes
by clearing the QML component cache with `Qt.clearComponentCache()`, which is not
part of the QML `Qt` object, so the guarded call never runs and a reload
re-instantiates the previously compiled QML. Until that is fixed upstream
(omarchy#6981) an edit to any plugin file — service, panel or script — needs
`omarchy restart shell` to take effect. `keepLoaded` compounds this for the
service alone: a kept service instance is not rebuilt at all, so no reload fix
short of dropping the flag can reach it, and dropping the flag gives up the warm
panel described above.

Check a manifest before pushing it out:

```bash
omarchy plugin validate ~/.config/omarchy/plugins/skollgrim.grimplayer
```

Beyond the palette suite, the plugin is verified against a live MPD: kill MPD
underneath it, restart it, add an album and confirm the tree follows.

## Licence

MIT. See [LICENSE](LICENSE).
