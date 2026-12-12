pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// The media player widgets should show: one that's playing, else the one that
// played most recently, else the first one that can be controlled.
Singleton {
    id: root

    readonly property var players: Mpris.players.values
    property MprisPlayer lastPlaying: null

    readonly property MprisPlayer player: {
        const list = players.filter(p => p && p.canControl);
        const playing = list.find(p => p.isPlaying);
        if (playing)
            return playing;
        if (lastPlaying && list.includes(lastPlaying))
            return lastPlaying;
        return list.length > 0 ? list[0] : null;
    }

    readonly property bool hasPlayer: player !== null
    readonly property bool isPlaying: hasPlayer && player.isPlaying
    readonly property string title: hasPlayer ? (player.trackTitle || player.identity || "") : ""
    readonly property string artist: hasPlayer ? (player.trackArtist || "") : ""

    onPlayerChanged: if (player && player.isPlaying) lastPlaying = player

    Connections {
        target: root.player
        function onIsPlayingChanged() {
            if (root.player && root.player.isPlaying)
                root.lastPlaying = root.player;
        }
    }

    // Pauses everything that's playing; if nothing is, plays the player the
    // widgets show. With two players "playing" (often a muted or background
    // browser tab), toggling just one left the other going, so the press
    // seemed to do nothing and it took a second one.
    function togglePlaying() {
        const playing = players.filter(p => p.canControl && p.isPlaying);
        if (playing.length > 0) {
            for (const p of playing) {
                if (p.canPause)
                    p.pause();
                else if (p.canTogglePlaying)
                    p.togglePlaying();
            }
        } else if (hasPlayer) {
            if (player.canPlay)
                player.play();
            else if (player.canTogglePlaying)
                player.togglePlaying();
        }
    }
    function play() {
        if (hasPlayer && player.canPlay)
            player.play();
    }
    // Every player that's playing, not just the one the widgets show.
    function pauseAll() {
        for (const p of players)
            if (p && p.isPlaying && p.canPause)
                p.pause();
    }
    function next() {
        if (hasPlayer && player.canGoNext)
            player.next();
    }
    function previous() {
        if (hasPlayer && player.canGoPrevious)
            player.previous();
    }
}
