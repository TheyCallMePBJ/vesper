import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Components
import qs.Services

// Shows the new level for a moment when the volume or mic changes (from any
// source: keys, IPC, the bar or another app) or brightness is changed through
// Vesper; and a short message when Caps Lock / Num Lock or the keyboard layout
// changes. Click-through.
Scope {
    id: root

    // What's being shown: "volume", "mic" or "brightness" (a level), or
    // "capslock", "numlock" or "layout" (a message).
    property string kind: "volume"
    readonly property bool isMessage: kind === "capslock" || kind === "numlock" || kind === "layout"
    readonly property string message: kind === "capslock" ? `Caps Lock ${KeyboardService.capsLock ? "on" : "off"}`
                                    : kind === "numlock" ? `Num Lock ${KeyboardService.numLock ? "on" : "off"}`
                                    : kind === "layout" ? (KeyboardService.layoutName || KeyboardService.layoutCode.toUpperCase()) : ""
    readonly property string messageIcon: kind === "capslock" ? (KeyboardService.capsLock ? "letter-case-upper" : "letter-case")
                                        : kind === "numlock" ? "123" : "keyboard"
    readonly property bool messageOn: kind === "capslock" ? KeyboardService.capsLock
                                    : kind === "numlock" ? KeyboardService.numLock : true
    property bool shown: false
    // Keeps the window around while it fades out.
    property bool loaded: false
    property ShellScreen screen: null

    // Changes right after startup or a device switch are the new device
    // reporting its level, not the user changing it.
    property bool ready: false

    readonly property bool isMic: kind === "mic"
    // The monitor whose brightness changed.
    property var brightnessMonitor: null
    readonly property real level: kind === "brightness" ? (brightnessMonitor ? brightnessMonitor.value : 0)
                                : isMic ? AudioService.micVolume : AudioService.volume
    readonly property bool muted: kind === "brightness" ? false : isMic ? AudioService.micMuted : AudioService.muted
    readonly property string icon: kind === "brightness" ? (level < 0.5 ? "brightness-down" : "brightness-up")
                                 : isMic ? (muted ? "microphone-off" : "microphone") : AudioService.volumeIcon(level, muted)

    function show(what, onScreen) {
        if (!ready || !Settings.osd.enabled)
            return;
        // Those panels show the level themselves.
        if (Panels.panel === "controlCenter" && ["volume", "mic", "brightness"].includes(what))
            return;
        if (Panels.panel === "audio" && (what === "volume" || what === "mic"))
            return;
        if (Panels.panel === "brightness" && what === "brightness")
            return;
        // Switching kind or screen restarts the popup there.
        if (onScreen && shown && screen !== onScreen)
            shown = false;
        kind = what;
        if (!shown)
            screen = onScreen || Panels.focusedScreen();
        shown = true;
        loaded = true;
        hideTimer.restart();
    }

    function settle() {
        ready = false;
        settleTimer.restart();
    }

    Component.onCompleted: {
        if (watchLocks)
            KeyboardService.lockKeyWatchers++;
        settle();
    }

    Timer {
        id: settleTimer
        interval: 1000
        onTriggered: root.ready = true
    }

    Timer {
        id: hideTimer
        interval: Math.max(300, Settings.osd.timeout || 1500)
        onTriggered: {
            root.shown = false;
            unloadTimer.restart();
        }
    }

    Timer {
        id: unloadTimer
        interval: Style.animationDuration + 50
        onTriggered: if (!root.shown) root.loaded = false
    }

    Connections {
        target: BrightnessService
        function onChangedByUser(monitor) {
            root.brightnessMonitor = monitor;
            root.show("brightness", monitor.modelData);
        }
    }

    // Lock keys are read from the keyboard LEDs, which KeyboardService only
    // polls while something asks for them.
    readonly property bool watchLocks: Settings.osd.enabled === true && Settings.osd.lockKeys !== false
    onWatchLocksChanged: {
        KeyboardService.lockKeyWatchers += watchLocks ? 1 : -1;
        // The first reading isn't a change.
        if (watchLocks)
            settle();
    }
    Component.onDestruction: if (watchLocks) KeyboardService.lockKeyWatchers--

    Connections {
        target: KeyboardService
        function onCapsLockChanged() { if (root.watchLocks) root.show("capslock"); }
        function onNumLockChanged() { if (root.watchLocks) root.show("numlock"); }
        function onLayoutNameChanged() {
            if (Settings.osd.keyboardLayout !== false && KeyboardService.layoutCount > 1)
                root.show("layout");
        }
    }

    Connections {
        target: AudioService
        function onSinkChanged() { root.settle(); }
        function onSourceChanged() { root.settle(); }
    }

    Connections {
        target: AudioService.sinkReady ? AudioService.sink.audio : null
        function onVolumeChanged() { root.show("volume"); }
        function onMutedChanged() { root.show("volume"); }
    }

    Connections {
        target: AudioService.sourceReady ? AudioService.source.audio : null
        function onVolumeChanged() { root.show("mic"); }
        function onMutedChanged() { root.show("mic"); }
    }

    LazyLoader {
        active: root.loaded

        PanelWindow {
            id: win

            readonly property string position: ["top", "bottom", "left", "right"].includes(Settings.osd.position) ? Settings.osd.position : "bottom"
            readonly property bool vertical: position === "left" || position === "right"
            readonly property real margin: Math.round(Style.fontSize * 2.5)

            screen: root.screen
            WlrLayershell.namespace: "vesper-osd"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Normal
            exclusiveZone: 0
            mask: Region {}
            color: "transparent"

            anchors {
                top: position === "top"
                bottom: position === "bottom"
                left: position === "left"
                right: position === "right"
            }
            margins {
                top: margin
                bottom: margin
                left: margin
                right: margin
            }

            implicitWidth: card.width
            implicitHeight: card.height

            Rectangle {
                id: card

                readonly property real thickness: Math.round(Style.fontSize * 3.2)
                readonly property real length: Math.round(Style.fontSize * 18)
                readonly property real pad: Math.round(Style.fontSize * 0.9)

                // Messages are a pill fitted to their text, on any edge.
                width: root.isMessage ? messageRow.implicitWidth + pad * 2.8 : win.vertical ? thickness : length
                height: root.isMessage ? thickness : win.vertical ? length : thickness
                radius: Math.min(width, height) / 2
                color: Theme.background
                border.width: 1
                border.color: Theme.border
                opacity: root.shown ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Style.animationDuration } }

                RowLayout {
                    id: messageRow
                    visible: root.isMessage
                    anchors.centerIn: parent
                    spacing: Math.round(Style.fontSize * 0.6)

                    VIcon {
                        icon: root.messageIcon
                        color: root.messageOn ? Theme.accent : Theme.textMuted
                        size: Math.round(Style.fontSize * 1.5)
                    }
                    VText {
                        text: root.message
                        font.bold: true
                    }
                }

                // Spans the card lengthways and is centred across it, so the
                // icon, bar and number share the card's centre line.
                LineLayout {
                    visible: !root.isMessage
                    readonly property real endPad: Math.round(card.pad * 1.4)
                    anchors.centerIn: parent
                    width: win.vertical ? implicitWidth : parent.width - endPad * 2
                    height: win.vertical ? parent.height - endPad * 2 : implicitHeight
                    vertical: win.vertical
                    spacing: Math.round(Style.fontSize * 0.8)

                    VIcon {
                        Layout.alignment: Qt.AlignCenter
                        icon: root.icon
                        color: root.muted ? Theme.textMuted : Theme.text
                        size: Math.round(Style.fontSize * 1.5)
                    }

                    // Level bar.
                    Rectangle {
                        Layout.alignment: Qt.AlignCenter
                        Layout.fillWidth: !win.vertical
                        Layout.fillHeight: win.vertical
                        implicitWidth: win.vertical ? 6 : 0
                        implicitHeight: win.vertical ? 0 : 6
                        radius: 3
                        color: Theme.surfaceAlt

                        Rectangle {
                            readonly property real fraction: Math.max(0, Math.min(1, root.level))
                            width: win.vertical ? parent.width : parent.width * fraction
                            height: win.vertical ? parent.height * fraction : parent.height
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            radius: 3
                            color: root.muted ? Theme.textMuted : Theme.accent
                            Behavior on width { NumberAnimation { duration: 80 } }
                            Behavior on height { NumberAnimation { duration: 80 } }
                        }
                    }

                    // Wide enough for "100%", so the bar doesn't move as the number changes.
                    VText {
                        id: percent
                        Layout.alignment: Qt.AlignCenter
                        Layout.preferredWidth: win.vertical ? -1 : Math.ceil(widest.advanceWidth)
                        horizontalAlignment: win.vertical ? Text.AlignHCenter : Text.AlignRight
                        text: `${Math.round(root.level * 100)}%`
                        color: root.muted ? Theme.textMuted : Theme.text
                        font.pixelSize: win.vertical ? Style.fontSize * 0.85 : Style.fontSize
                        font.features: { "tnum": 1 }
                        // Centre the digits themselves, not the line box: digits
                        // have no descenders, so a centred line box sits them low.
                        transform: Translate {
                            y: win.vertical ? 0 : Math.round((percentMetrics.descent - percentMetrics.ascent) / 2 - (widest.tightBoundingRect.y + widest.tightBoundingRect.height / 2))
                        }

                        TextMetrics {
                            id: widest
                            font: percent.font
                            text: "100%"
                        }
                        FontMetrics {
                            id: percentMetrics
                            font: percent.font
                        }
                    }
                }
            }
        }
    }
}
