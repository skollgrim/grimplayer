pragma ComponentBehavior: Bound
// The settings card, modal over the browser.
//
// The settings are cut into tabs by topic: General, Now playing, Cover,
// Library view, Album view and Karaoke view. A tab is one subject
// rather than one kind of control, so a slider and a switch sit together where
// their subject says they should, and a setting is always in the same place every
// time the card opens.
//
// A setting that waits on another is drawn greyed rather than hidden, and is
// indented beneath the row it waits on, so the row above is why it is greyed and
// the block of rows reads as one setting's details. Keeping the row in place
// means a hunt for it always finds it; the caret never rests on a greyed row.
//
// A row holding one of a short set of named choices draws every option at once,
// with the held one filled, so choosing is picking rather than pressing Enter
// until the wanted word appears. A row holding several at once draws the same
// segments as lights: each can be turned on or off without disturbing the rest,
// so "which details show" is one row instead of four. Numeric rows keep the
// slider: its track already shows the scale, and a ladder of seventeen labels
// would read as noise.
//
// Within a cell the label sits on the left and a fixed-width control block on the
// right, so every value in a tab lines up on the same vertical edge. That fixed
// width is what makes it look deliberate rather than ragged: without it the
// numeric rows push their values further right than the switches do. Choice rows
// are the exception: their width is the width of their own options.
//
// The visible tab scrolls, and the caret's own cell is brought into view as it
// moves, so a keyboard walk never lands on a row off the bottom edge.
//
// The selected row is marked three ways at once -- a filled background, an accent
// bar down its edge, and its label picked out in the accent -- so the caret is
// unmistakable whether the pointer or the keyboard put it there.
//
// Clicking the scrim closes the card.
import QtQuick
import QtQuick.Layouts
import qs.Commons
import "Shortcuts.js" as Shortcuts

Item {
    id: root
    // A var alias for the shell's theme font object: qmllint cannot see the
    // tokens inside Style.font, so reading them directly warns on every one.
    readonly property var themeFont: Style.font

    property var config: null
    property int index: 0
    property bool editMode: false
    // Which segment of a multi-select row has the keyboard's attention while it
    // is open for editing. It resets when the caret moves to another row, so a
    // different set starts at its first option; reopening the same row keeps the
    // light you were last on.
    property int partIndex: 0
    property real uiScale: 1.0

    // The tab always follows the caret: a setting lives in exactly one section,
    // so the section that contains the caret is the one to show. Tab clicks move
    // the caret into the tab they choose, which is what changes this.
    readonly property int categoryIndex: config ? config.tabOf(index) : 0

    // The row the caret last held in each tab, so stepping away and back returns
    // to the row you left rather than to the tab's first row. The caret itself
    // lives in the panel; this is only the card's memory of where it was.
    property var tabRow: ({})

    // The panel's colour tokens, injected. The card is modal over the panel, so
    // it follows the same palette as everything behind it.
    property var theme: null
    readonly property color colBackground: theme ? theme.background : Color.background
    readonly property color colForeground: theme ? theme.foreground : Color.foreground
    readonly property color colMuted: theme ? theme.muted : Color.muted
    readonly property color colAccent: theme ? theme.accent : Color.accent
    readonly property color colSelectedFill: theme ? theme.selectedFill : Style.selectedFill

    // The caret belongs to the panel, which also drives it from the keyboard, so
    // the card asks for a change instead of making one: assigning `index` or
    // `editMode` from in here would delete the binding the panel established and
    // every later keyboard move would stop reaching the card.
    signal indexRequested(int index)
    signal editModeRequested(bool on)
    // The native editor handles text itself, but command keys have to reach the
    // panel's one key handler. `forwardKey` accepts the keys it hands over; the
    // panel then runs the same code it runs for the catcher.
    signal keyForwarded(var event)
    signal dismissed()

    // The card renders the config's tabs directly. Each tab arrives as a
    // name plus its entries, and each entry carries its own index into the
    // visible list along with whether it is currently active -- that index, not
    // the entry object, is what the caret compares against, because an object
    // identity does not survive the trip through the Repeater's model.
    readonly property var tabs: config ? config.tabs : []

    // Slider plus value, in one fixed-width block, so the values line up down the
    // tab. The value block is the widest text any setting produces ("300 ms",
    // "instant"), so it holds the odd one without the numbers jumping about.
    readonly property int sliderWidth: Math.round(56 * uiScale)
    readonly property int valueWidth: Math.round(44 * uiScale)
    readonly property int controlWidth: sliderWidth + Math.round(6 * uiScale) + valueWidth
    // A free-text row prints a whole path, which is far wider than any switch
    // value. It gets its own width and elides on the left, so the tail -- the
    // part that says which folder -- is what stays visible.
    readonly property int textWidth: Math.round(260 * uiScale)

    // The hint belongs to the entry under the caret, and the caret is an index
    // into config.visibleEntries -- the same list the panel walks.
    readonly property var current: config && config.visibleEntries.length > 0
        ? config.visibleEntries[Math.max(0, Math.min(index, config.visibleEntries.length - 1))]
        : null

    // Park the caret on a row and leave edit mode.
    function caretAt(i) {
        root.indexRequested(i)
        root.editModeRequested(false)
    }

    // The text field owns typing, selection, the caret and the native text
    // shortcuts. Only keys that would otherwise be swallowed by the editor are
    // handed to the panel: Up/Down leave the field for another row, Alt opens a
    // view or changes a presentation setting, and the Ctrl transport keys keep
    // their meaning while a path is being typed. Everything else stays here.
    function forwardKey(event) {
        var alt = (event.modifiers & Qt.AltModifier) !== 0
        var ctrl = (event.modifiers & Qt.ControlModifier) !== 0
        var shift = (event.modifiers & Qt.ShiftModifier) !== 0
        var upDown = !alt && !ctrl
            && (event.key === Qt.Key_Up || event.key === Qt.Key_Down)
        var transport = ctrl && !alt
            && (event.key === Qt.Key_Up || event.key === Qt.Key_Down
                || event.key === Qt.Key_Left || event.key === Qt.Key_Right
                || event.key === Qt.Key_M || event.key === Qt.Key_S
                || event.key === Qt.Key_R)
        // Sizing keys share Shortcuts.js with the panel's catcher, so a chord
        // that only one of them recognises cannot be swallowed by the editor.
        var altCommand = alt && (event.key === Qt.Key_S || event.key === Qt.Key_T
            || event.key === Qt.Key_K
            || event.key === Qt.Key_A || event.key === Qt.Key_C
            || event.key === Qt.Key_O || event.key === Qt.Key_P
            || Shortcuts.isSizingKey(shift, event.key, event.text))
        if (!upDown && !transport && !altCommand) return false
        // Accepting here stops the native field from also inserting whatever
        // character an Alt chord produced.
        event.accepted = true
        root.keyForwarded(event)
        return true
    }

    // Remember where the caret sits inside its tab, so a later return to that
    // tab can restore the row instead of landing on its first entry.
    function rememberRow() {
        if (!root.config) return
        var c = root.config.tabOf(root.index)
        var r = root.config.rowOf(root.index)
        var next = {}
        for (var k in root.tabRow) next[k] = root.tabRow[k]
        next[c] = r
        root.tabRow = next
    }

    onIndexChanged: {
        root.partIndex = 0
        root.rememberRow()
    }
    Component.onCompleted: root.rememberRow()

    // Move the keyboard's attention across a multi-select row. Clamped rather
    // than wrapped: the last option is visibly the last, so running past it
    // should stop there instead of jumping back to the first light.
    function movePart(delta) {
        if (!root.config) return
        var e = root.current
        if (!e || !root.config.isMulti(e)) return
        var n = (e.options || []).length
        if (n === 0) return
        root.partIndex = Math.max(0, Math.min(n - 1,
            root.partIndex + delta))
    }

    // Turn the focused segment on or off. The caret stays on the row and edit
    // mode stays open, since a multi-select row usually wants more than one
    // change; Esc leaves it.
    function togglePart() {
        if (!root.config) return
        var e = root.current
        if (!e || !root.config.isMulti(e)) return
        var opts = e.options || []
        if (root.partIndex < 0 || root.partIndex >= opts.length) return
        root.config.togglePart(e, opts[root.partIndex])
    }

    // One setting cell. The same component draws every tab; the model
    // states the entry and its index, and the cell reads the entry for the label
    // and value and for whether it is a slider.
    Component {
        id: settingCell

        Rectangle {
            id: row

            required property var modelData
            readonly property var entryData: modelData.entry
            readonly property string keyName: String(entryData && entryData.key ? entryData.key : "")
            readonly property var opts: entryData.options || []
            readonly property bool numeric: root.config ? root.config.isSlider(entryData) : false
            readonly property bool textRow: root.config ? root.config.isText(entryData) : false
            readonly property bool actionRow: root.config ? root.config.isAction(entryData) : false
            readonly property bool choiceRow: root.config ? root.config.isChoice(entryData) : false
            readonly property bool multiRow: root.config ? root.config.isMulti(entryData) : false
            // Both kinds draw their options as segments. A choice is one of the
            // set; a multi-select row is however many are lit.
            readonly property bool segmented: choiceRow || multiRow
            // Only the row whose draft is open gets a native editor. The value
            // text keeps its place in the layout, but turns transparent while
            // this is true so the input's own caret is the one being read.
            readonly property bool textEditing: textRow && root.editMode && root.config
                && root.config.textEditKey === entryData.key
            readonly property int optIndex: root.config
                ? opts.indexOf(root.config.valueFor(entryData)) : -1
            readonly property real fraction: opts.length > 1 ? Math.max(0, optIndex) / (opts.length - 1) : 0
            // The caret's currency is this integer, straight from the model.
            readonly property int visIndex: modelData.index
            readonly property bool selected: visIndex === root.index
            // A dependent whose parent is off. It is drawn, but greyed and kept
            // out of the caret's way, so it cannot change a value nothing reads.
            readonly property bool active: modelData.active !== false
            // A row that names a parent in `after` is a child of that row, and
            // tucks in a step so the block reads as one setting's details. The
            // indent is what lets a child carry a bare name -- "Size", "Position"
            // -- without the row above being the only thing that says what it
            // sizes. It is layout, not state: the row does not move when its
            // parent flips, only fades.
            readonly property bool dependent: !!entryData.after
            readonly property int indent: Math.round(16 * root.uiScale)
            // Qt hands hover to the topmost target only, so the controls inside
            // the row stop it reaching the row's own mouse area. Counting the
            // hovers started by the track and its segments keeps the row lit
            // while the pointer is on the value, instead of going dark exactly
            // where the pointer is working.
            property int controlHovers: 0
            readonly property bool hovered: rowMouse.containsMouse || controlHovers > 0

            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(32 * root.uiScale)
            // The row's own content width, exposed so the tab has something to
            // size to. The inner RowLayout is anchored, so it does not feed the
            // implicit width on its own; its natural width plus the two margins
            // is what the cell actually needs. The child indent is part of that,
            // or an indented row would claim less width than it draws.
            implicitWidth: innerRow.implicitWidth
                + Math.round(16 * root.uiScale) + Math.round(10 * root.uiScale)
                + (dependent ? indent : 0)
            radius: Math.round(6 * root.uiScale)
            // The caret's fill snaps from row to row. Animating it along with
            // the hover fill makes an up/down step look like the selection is
            // still catching up while the accent bar and the label have already
            // moved.
            color: selected ? root.colSelectedFill : "transparent"

            // The pointer's own answer, drawn under the row's content and faded
            // in and out separately. Keeping it off the row's background is what
            // lets selection stay instant without losing the soft hover.
            Rectangle {
                anchors.fill: parent
                radius: row.radius
                color: Util.alpha(root.colForeground, 0.07)
                opacity: (row.active && !row.selected && row.hovered) ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Style.duration(90) } }
            }

            // A greyed dependent stays visible but reads as switched off: the
            // whole row fades, and the value ink stops being the accent it is on a
            // live row. It is drawn for discovery only; the caret skips it.
            opacity: active ? 1.0 : 0.4

            // Keep the caret's row on screen as it moves, and once more when the
            // cell is created, since a cell that appears already selected never
            // fires selectedChanged.
            onSelectedChanged: if (selected) Qt.callLater(function() { if (flick) flick.reveal(row) })
            Component.onCompleted: if (selected) Qt.callLater(function () { if (flick) flick.reveal(row) })

            // An accent bar down the selected row's edge: a second, pointer-proof
            // mark of the caret, so selection reads even where the fill alone is
            // faint against a busy cover colour.
            Rectangle {
                visible: row.selected
                anchors.left: parent.left
                anchors.leftMargin: Math.round(4 * root.uiScale)
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(2, Math.round(3 * root.uiScale))
                height: Math.max(0, parent.height - Math.round(10 * root.uiScale))
                radius: width / 2
                color: root.colAccent
            }

            MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: row.active ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: {
                    // A greyed row is drawn only so its dependency is discoverable.
                    // It never takes the caret and never edits a value nothing on
                    // screen reads; the row above it says what it waits on.
                    if (!row.active) return
                    // Clicking elsewhere just parks the caret.
                    if (root.index !== row.visIndex) {
                        root.caretAt(row.visIndex)
                        return
                    }
                    // Clicking the row you are already on does what Enter does: a
                    // plain switch flips, a slider, text row or multi-select row
                    // opens for editing (and clicking it again accepts the
                    // edit), and an action row fires its action.
                    if (row.numeric || row.textRow || row.multiRow) {
                        root.editModeRequested(!root.editMode)
                    } else if (row.actionRow && root.config) {
                        root.config.triggerAction(row.entryData)
                    } else if (root.config) {
                        root.config.cycle(row.entryData, 1)
                    }
                }
            }

            RowLayout {
                id: innerRow
                anchors.fill: parent
                anchors.leftMargin: Math.round(16 * root.uiScale)
                    + (row.dependent ? row.indent : 0)
                anchors.rightMargin: Math.round(10 * root.uiScale)
                spacing: Math.round(8 * root.uiScale)

                // The label is deliberately not bolded when the row is selected.
                // Bolding changes its advance, which moves the elide point and
                // makes the longest label jitter under the caret. The filled row
                // and the bar down its edge carry the selection; the label keeps
                // the card's own ink rather than the accent so it stays crisp on
                // the accent-tinted fill, and brightens to full strength under
                // the pointer.
                //
                // A greyed dependent carries no note of its own: the indented row
                // above is the only explanation. When active but not selected, a
                // child label reads a touch quieter than a top-level row so the
                // parent-child link is clearer without adding extra chrome.
                Text {
                    Layout.fillWidth: true
                    text: row.entryData.label
                    textFormat: Text.PlainText
                    color: root.colForeground
                    font.pixelSize: Math.round(root.themeFont.body * root.uiScale)
                    opacity: (row.selected || row.hovered) ? 1.0
                        : (row.dependent ? 0.58 : 0.72)
                    elide: Text.ElideRight
                }

                // Only a slider row reserves the track. A switch only needs the
                // value, and holding it a track's width from its label across an
                // empty gap would read as a broken row; values still line up
                // within a tab, which is what the layout asks for.
                RowLayout {
                    // A segmented row's control is as wide as its own options;
                    // the rest keep the fixed value block that lines the tab up.
                    Layout.preferredWidth: row.numeric ? root.controlWidth
                        : (row.textRow ? root.textWidth
                            : (row.actionRow ? Math.round(90 * root.uiScale)
                                : (row.segmented ? -1 : root.valueWidth)))
                    Layout.alignment: Qt.AlignRight
                    spacing: 8

                    Item {
                        visible: row.numeric
                        Layout.preferredWidth: root.sliderWidth
                        Layout.preferredHeight: Math.round(20 * root.uiScale)

                        // The knob has a width, so its centre can only travel
                        // between half a knob from each end. Measuring the
                        // fraction over the whole track and then clamping the
                        // knob inside it parked the first two and last two rungs
                        // on the same pixel -- a twelve-step size ramp stopped
                        // moving at 6/8 and 26/28 even as the value changed.
                        // Walk the fraction over the remaining travel instead,
                        // and take clicks through the same inset so the knob
                        // sits under the rung a click picks.
                        readonly property real knobWidth: Math.min(
                            Math.round(12 * root.uiScale), width / 2)
                        readonly property real travel: Math.max(1, width - knobWidth)
                        readonly property real knobCenter: knobWidth / 2 + travel * row.fraction

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: Math.max(1, Math.round(4 * root.uiScale))
                            radius: Math.max(1, Math.round(2 * root.uiScale))
                            color: Util.alpha(root.colForeground, row.selected ? 0.18 : 0.10)
                        }
                        Rectangle {
                            objectName: "sliderFill-" + row.keyName
                            anchors.verticalCenter: parent.verticalCenter
                            // End at the knob's centre, not its trailing edge:
                            // the fill and the knob then say the same rung.
                            width: Math.min(parent.width, parent.knobCenter)
                            height: Math.max(1, Math.round(4 * root.uiScale))
                            radius: Math.max(1, Math.round(2 * root.uiScale))
                            color: root.colAccent
                            opacity: row.selected ? 1.0 : 0.55
                        }
                        // Drawn only once the setting is under the caret, so a
                        // stack of resting sliders reads as a scale rather than
                        // a row of knobs competing with the labels.
                        Rectangle {
                            objectName: "sliderHandle-" + row.keyName
                            anchors.verticalCenter: parent.verticalCenter
                            x: parent.travel * row.fraction
                            width: parent.knobWidth
                            height: parent.knobWidth
                            radius: width / 2
                            color: root.colAccent
                            border.width: (row.selected && root.editMode) ? 2 : 1
                            border.color: root.colBackground
                            visible: row.selected
                        }

                        MouseArea {
                            objectName: "sliderTrack-" + row.keyName
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            function pick(mx) {
                                // A greyed row's track is inert: clicks do nothing.
                                if (!row.active) return
                                if (row.opts.length === 0) return
                                var f = Math.max(0, Math.min(1,
                                    (mx - parent.knobWidth / 2) / parent.travel))
                                var i = Math.round(f * (row.opts.length - 1))
                                // Move the caret through the same path as a keyboard
                                // move, so an open text draft is committed before the
                                // index changes. Setting the index first would leave
                                // `textEditKey` on the old row with edit mode still
                                // true, and the native editor would keep taking keys
                                // for a draft the user can no longer see.
                                root.caretAt(row.visIndex)
                                if (!root.config) return
                                root.config.assign(row.entryData, row.opts[i])
                                // Debounced inside the config, so a drag is one
                                // write and not one per pixel.
                                root.config.saveSoon()
                            }
                            onClicked: function (mouse) { pick(mouse.x); root.editModeRequested(true) }
                            onPositionChanged: function (mouse) { if (pressed) { pick(mouse.x); root.editModeRequested(true) } }
                        }
                    }

                    // The value keeps one weight: a bold one is wider, and since
                    // the box is fixed and the ink right-aligned, bolding would
                    // nudge the value sideways as the caret lands on the row.
                    Text {
                        id: valueText
                        objectName: "valueText"
                        text: root.config ? root.config.displayText(row.entryData) : ""
                        textFormat: Text.PlainText
                        // A segmented row spells its options out below instead,
                        // so this single-word copy would only repeat the choice
                        // already filled on the track.
                        visible: !row.segmented
                        // The accent marks a live value; a greyed row's value is
                        // muted so it reads as held-but-inactive rather than
                        // current. While a native editor is over the cell, this
                        // copy goes transparent: the input draws the same draft
                        // with the same ink, and two copies of it would blur.
                        color: row.textEditing ? "transparent"
                            : (row.active ? root.colAccent : root.colMuted)
                        font.pixelSize: Math.round((row.textRow
                            ? root.themeFont.bodySmall : root.themeFont.body) * root.uiScale)
                        // The path's tail names the folder; the head is what can
                        // be spared on a narrow card.
                        elide: row.textRow ? Text.ElideLeft : Text.ElideNone
                        // An underline on the row being typed into is the one
                        // cue that the text is a draft and not the stored value.
                        font.underline: row.textEditing || row.actionRow
                        horizontalAlignment: Text.AlignRight
                        Layout.preferredWidth: row.textRow || row.actionRow ? -1 : root.valueWidth
                        Layout.fillWidth: row.textRow || row.actionRow

                        // While the row is being edited, a real TextInput takes
                        // over the value cell. That buys the three things a hand-
                        // rolled keymap kept getting wrong: a caret that blinks
                        // and scrolls with a long path, native selection and paste,
                        // and whatever character the layout produces for the tilde
                        // key. Command keys this field cannot own are forwarded to
                        // the panel's shared handler instead of being duplicated here.
                        TextInput {
                            id: draftInput
                            objectName: "draftInput"
                            // Exposed for the QML tests: the harness has no window,
                            // so an item's effective `visible` is always false
                            // there even when this flag says the editor is live.
                            readonly property bool editorActive: row.textEditing
                            visible: editorActive
                            focus: editorActive
                            anchors.fill: parent
                            font.pixelSize: valueText.font.pixelSize
                            font.family: valueText.font.family
                            font.underline: true
                            color: row.active ? root.colAccent : root.colMuted
                            horizontalAlignment: TextInput.AlignRight
                            verticalAlignment: TextInput.AlignVCenter
                            cursorVisible: true
                            selectByMouse: true
                            selectionColor: root.colAccent
                            selectedTextColor: root.colBackground

                            // Plain property rather than a binding: Qt owns every
                            // keystroke and paste, and the two connections below
                            // mirror that result into the config's draft so an
                            // Esc, a caret move or a save reads the same text
                            // the field is showing.
                            text: ""
                            // Guards the two-way mirror: a programmatic change
                            // from either side must not bounce straight back as
                            // a user edit and overwrite the other side's position.
                            property bool syncing: false

                            // `forceCaret` is for opening the editor, where the
                            // draft may already match but the caret still has to
                            // be placed. A routine draft change from typing must
                            // not put the caret back: Qt has just advanced it.
                            function syncDraft(forceCaret) {
                                if (!root.config || syncing) return
                                syncing = true
                                var draft = root.config.textEditDraft
                                var textChanged = text !== draft
                                if (textChanged) text = draft
                                if (forceCaret || textChanged) {
                                    var caret = root.config.textEditCaret
                                    if (cursorPosition !== caret)
                                        cursorPosition = Math.max(0, Math.min(text.length, caret))
                                }
                                syncing = false
                            }

                            function syncCaret() {
                                if (!root.config || syncing) return
                                syncing = true
                                var caret = root.config.textEditCaret
                                if (cursorPosition !== caret)
                                    cursorPosition = Math.max(0, Math.min(text.length, caret))
                                syncing = false
                            }

                            Connections {
                                target: root.config
                                function onTextEditDraftChanged() {
                                    if (draftInput.editorActive) draftInput.syncDraft(false)
                                }
                                function onTextEditCaretChanged() {
                                    if (draftInput.editorActive) draftInput.syncCaret()
                                }
                            }

                            onTextChanged: function () {
                                if (syncing || !root.config || !editorActive) return
                                if (text !== root.config.textEditDraft)
                                    root.config.textEditDraft = text
                            }
                            onCursorPositionChanged: function () {
                                if (syncing || !root.config || !editorActive) return
                                if (root.config.textEditCaret !== cursorPosition)
                                    root.config.textEditCaret = cursorPosition
                            }
                            onEditorActiveChanged: function () {
                                if (editorActive) syncDraft(true)
                            }
                            Component.onCompleted: syncDraft(true)
                            onVisibleChanged: function () {
                                if (!visible) return
                                syncDraft(true)
                                // A summon hands focus back to the panel's key
                                // catcher on a later tick; doing the same here
                                // keeps the caret in this field whichever call
                                // lands last.
                                Qt.callLater(function () {
                                    if (visible) forceActiveFocus()
                                })
                            }

                            Keys.onPressed: function (event) {
                                // Ctrl+A keeps the card's long-standing meaning
                                // of clearing the field. A native TextInput would
                                // otherwise only select its text.
                                if (event.key === Qt.Key_A
                                        && (event.modifiers & Qt.ControlModifier)) {
                                    if (root.config) root.config.textClear()
                                    event.accepted = true
                                    return
                                }
                                // Some layouts send the tilde key with no text.
                                // Without this the native input would swallow a
                                // key that typed nothing. An unshifted backtick
                                // still arrives as text and stays a legal path
                                // character.
                                if (event.key === Qt.Key_AsciiTilde
                                        && (!event.text || event.text.length === 0)) {
                                    if (root.config) root.config.textKeyStroke("~")
                                    event.accepted = true
                                }
                                // Text editing stays native; the command keys
                                // picked out by forwardKey travel to the panel's
                                // shared handler instead.
                                root.forwardKey(event)
                            }
                            Keys.onReturnPressed: function (event) {
                                event.accepted = true
                                root.editModeRequested(false)
                            }
                            Keys.onEscapePressed: function (event) {
                                event.accepted = true
                                if (root.config) root.config.endTextEdit(false)
                                root.editModeRequested(false)
                            }
                        }
                    }

                    // A named choice draws its whole vocabulary: every option
                    // sits on one quiet track and the held one is filled, so the
                    // options are readable without pressing Enter and guessing.
                    // A multi-select row uses the same track of lights, with
                    // every chosen option filled; the options are short by
                    // design, so the row stays a row. Numbers keep the slider
                    // above, whose track is the scale itself.
                    Rectangle {
                        id: choiceTrack
                        objectName: "choiceTrack-" + String(row.entryData && row.entryData.key ? row.entryData.key : "")
                        visible: row.segmented
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: choiceSegments.implicitWidth
                            + Math.round(4 * root.uiScale)
                        implicitHeight: Math.round(22 * root.uiScale)
                        radius: Math.round(5 * root.uiScale)
                        color: Util.alpha(root.colForeground, row.active ? 0.07 : 0.05)

                        // Padding around the segments is part of the control but
                        // not an option. Sitting behind the segments, it parks
                        // the caret when clicked rather than cycling the value
                        // from a spot that looks inert. Its hover is counted on
                        // the row so the row stays lit while the pointer crosses
                        // the track between segments.
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: row.controlHovers++
                            onExited: row.controlHovers = Math.max(0, row.controlHovers - 1)
                            // A greyed row is drawn for discovery only; it must
                            // not take the caret, which never rests on it.
                            onClicked: if (row.active) root.caretAt(row.visIndex)
                        }

                        Row {
                            id: choiceSegments
                            anchors.centerIn: parent
                            // A multi row can have several neighbours lit at
                            // once, and with no gap they would merge into one
                            // long bar. The seam of the track showing through
                            // keeps each light readable as its own toggle. A
                            // single-choice row keeps its one continuous track.
                            spacing: row.multiRow ? Math.round(2 * root.uiScale) : 0

                            Repeater {
                                model: row.segmented ? row.opts : []

                                delegate: Rectangle {
                                    id: segment
                                    required property var modelData
                                    required property int index
                                    readonly property bool on: row.multiRow
                                        ? (root.config ? (root.config.valueFor(row.entryData) || []).indexOf(segment.modelData) !== -1 : false)
                                        : row.optIndex === index
                                    // The open multi row shows which light the
                                    // keyboard is on, so Enter has an obvious
                                    // target without a second column of text.
                                    readonly property bool focused: row.multiRow
                                        && row.selected && root.editMode
                                        && root.partIndex === index
                                    readonly property bool hovered: segmentMouse.containsMouse
                                        && row.active
                                    width: segmentText.implicitWidth
                                        + Math.round(12 * root.uiScale)
                                    height: choiceTrack.height
                                        - Math.round(4 * root.uiScale)
                                    radius: Math.round(4 * root.uiScale)
                                    // A held option -- the one choice, or every
                                    // lit piece of a multi row -- takes the fill,
                                    // and grows a little brighter under the
                                    // pointer. A hover over a dark option is a
                                    // soft wash of the same accent, so the target
                                    // is obvious without looking already chosen.
                                    color: segment.on
                                        ? Util.alpha(root.colAccent, segment.hovered ? 0.38 : 0.30)
                                        : (segment.hovered
                                            ? Util.alpha(root.colAccent, 0.12)
                                            : "transparent")
                                    border.width: focused
                                        ? Math.max(1, Math.round(1 * root.uiScale)) : 0
                                    border.color: root.colAccent

                                    Text {
                                        id: segmentText
                                        anchors.centerIn: parent
                                        text: root.config
                                            ? root.config.optionText(row.entryData, segment.modelData)
                                            : String(segment.modelData)
                                        textFormat: Text.PlainText
                                        // Held and hovered options both take full
                                        // ink: the accent wash alone tells them
                                        // apart, so neither loses its words to the
                                        // fill behind them.
                                        color: (segment.on || segment.hovered)
                                            ? root.colForeground : root.colMuted
                                        font.pixelSize: Math.round(
                                            root.themeFont.bodySmall * root.uiScale)
                                        // No weight change on the held option:
                                        // the fill and the accent ink already say
                                        // which one it is, and bolding would resize
                                        // every segment as the choice moved.
                                    }

                                    MouseArea {
                                        id: segmentMouse
                                        objectName: "choiceSegment-"
                                            + String(row.entryData && row.entryData.key ? row.entryData.key : "")
                                            + "-" + segment.index
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onEntered: row.controlHovers++
                                        onExited: row.controlHovers = Math.max(0, row.controlHovers - 1)
                                        cursorShape: row.active
                                            ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        // Exposed so the QML test can drive the
                                        // same path a click takes, the way the
                                        // slider exposes pick().
                                        function pick() {
                                            if (!row.active || !root.config) return
                                            // Move the caret through the same path
                                            // as a row click, which commits an open
                                            // text draft before the value changes.
                                            root.caretAt(row.visIndex)
                                            if (row.multiRow) {
                                                root.partIndex = segment.index
                                                root.editModeRequested(true)
                                                root.config.togglePart(row.entryData,
                                                    segment.modelData)
                                                return
                                            }
                                            root.config.assign(row.entryData, segment.modelData)
                                            root.config.saveSoon()
                                        }
                                        onClicked: pick()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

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
        // Wide enough for a label-left / control-right row without the labels
        // having to elide, and no wider than the window allows: on a panel too
        // small for the full width this falls back to the panel width less its
        // margin rather than overflowing it. The tabs take turns in this width
        // rather than sharing it, so the card never has to grow to fit every
        // topic at once.
        width: Math.min(Math.round(700 * root.uiScale),
                        parent.width - Math.round(16 * root.uiScale))
        // Fixed rather than window-relative: the list scrolls inside a Flickable,
        // so the card has no reason to grow with the panel.
        height: Math.min(Math.round(700 * root.uiScale), parent.height - Math.round(32 * root.uiScale))
        radius: Math.round(12 * root.uiScale)
        color: root.colBackground
        // The scrim still dims the panel behind the card; this only decides how
        // much of that dimmed panel shows through the card itself.
        opacity: root.config ? root.config.settingsOpacity : 1
        border.width: 1
        border.color: Util.alpha(root.colForeground, 0.10)

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Math.round(24 * root.uiScale)
            spacing: 0

            Text {
                text: "Settings"
                textFormat: Text.PlainText
                color: root.colForeground
                font.pixelSize: Math.round(root.themeFont.body * root.uiScale)
                font.weight: Font.DemiBold
                font.letterSpacing: 0.6
            }

            // A Flow rather than a Row: the topics outgrew one row when album
            // view got a tab of its own. A Row would shrink every pill below
            // its label and let the text spill over its neighbours; wrapping
            // keeps each pill at its natural width and puts the remainder on a
            // second line, which is also what a large uiScale needs on a narrow
            // panel.
            Flow {
                id: tabFlow
                Layout.fillWidth: true
                Layout.topMargin: Math.round(10 * root.uiScale)
                Layout.bottomMargin: Math.round(10 * root.uiScale)
                Layout.preferredHeight: childrenRect.height
                spacing: Math.round(6 * root.uiScale)

                Repeater {
                    model: root.tabs
                    delegate: Rectangle {
                        id: tab
                        required property var modelData
                        required property int index
                        height: Math.round(28 * root.uiScale)
                        width: tabText.implicitWidth + Math.round(14 * root.uiScale)
                        radius: Math.round(6 * root.uiScale)
                        color: tab.index === root.categoryIndex
                            ? Util.alpha(root.colAccent, 0.18)
                            : (tabMouse.containsMouse ? Util.alpha(root.colForeground, 0.05) : "transparent")
                        border.width: tab.index === root.categoryIndex ? 0 : 1
                        border.color: Util.alpha(root.colForeground, 0.12)

                        MouseArea {
                            id: tabMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                // Clicking the tab the caret is already in changes
                                // nothing: moving to its first row would throw away
                                // the row you were on for no reason.
                                if (root.categoryIndex === tab.index) {
                                    root.editModeRequested(false)
                                    return
                                }
                                var items = root.tabs[tab.index]
                                    ? root.tabs[tab.index].items : []
                                if (items.length === 0) return
                                var row = root.tabRow[tab.index] || 0
                                // A remembered row may have gone inactive while
                                // we were away. Let the config find the nearest
                                // live row rather than parking the caret on a
                                // greyed one that refuses every editing key.
                                var target = root.config
                                    ? root.config.activeIndexAt(tab.index, row) : -1
                                if (target < 0) return
                                root.indexRequested(target)
                                root.editModeRequested(false)
                            }
                        }

                        Text {
                            id: tabText
                            anchors.centerIn: parent
                            text: tab.modelData.name
                            color: tab.index === root.categoryIndex ? root.colForeground : root.colMuted
                            font.pixelSize: Math.round(root.themeFont.bodySmall * root.uiScale)
                            font.weight: tab.index === root.categoryIndex ? Font.DemiBold : Font.Normal
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.bottomMargin: Math.round(10 * root.uiScale)
                Layout.preferredHeight: 1
                color: Util.alpha(root.colForeground, 0.08)
            }

            Flickable {
                id: flick
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: width
                contentHeight: itemList.implicitHeight + Math.round(20 * root.uiScale)
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick

                function reveal(item) {
                    if (!item) return
                    var y = item.mapToItem(contentItem, 0, 0).y
                    var h = item.height
                    var pad = Math.round(12 * root.uiScale)
                    var bottom = Math.max(0, contentItem.height - height)
                    if (y - pad < contentY) {
                        contentY = Math.max(0, y - pad)
                    } else if (y + h + pad > contentY + height) {
                        contentY = Math.max(0, Math.min(bottom, y + h + pad - height))
                    }
                }

                ColumnLayout {
                    id: itemList
                    width: flick.width
                    spacing: Math.round(2 * root.uiScale)

                    Repeater {
                        model: root.tabs[root.categoryIndex] ? root.tabs[root.categoryIndex].items : []
                        delegate: settingCell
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
                Layout.fillWidth: true
                text: root.current ? root.current.hint : ""
                textFormat: Text.PlainText
                color: root.colMuted
                font.pixelSize: Math.round(root.themeFont.bodySmall * root.uiScale)
                wrapMode: Text.WordWrap
                elide: Text.ElideRight
                maximumLineCount: 1
                Layout.bottomMargin: Math.round(6 * root.uiScale)
            }

            Text {
                Layout.fillWidth: true
                text: root.editMode
                    ? (root.config && root.config.textEditKey !== ""
                        ? "EDITING — arrows move caret  ·  Ctrl+A clear  ·  Ctrl+V paste  ·  ~ home  ·  Enter save  ·  Esc cancel"
                        : "EDITING — arrows adjust  ·  Enter/Esc back")
                    : "Arrows/JKHL move  ·  Enter change/edit  ·  g/G ends  ·  Backspace reset row  ·  R reset all  ·  ? keys  ·  Esc/Q close"
                textFormat: Text.PlainText
                color: root.editMode ? root.colAccent : root.colMuted
                font.pixelSize: Math.round(root.themeFont.caption * root.uiScale)
                opacity: 0.8
            }
        }
    }
}
