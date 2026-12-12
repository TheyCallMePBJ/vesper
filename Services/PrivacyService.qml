pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.Commons

// What's using the microphone, camera or screen, as seen in PipeWire:
// - microphone: apps recording audio (ignoring privacy.ignoredApps)
// - camera: anything linked to a camera (only apps that use the camera
//   through PipeWire; apps opening /dev/video directly aren't seen)
// - screen: screen sharing through xdg-desktop-portal-hyprland
Singleton {
    id: root

    function ignored(name) {
        const n = String(name || "").toLowerCase();
        return (Settings.privacy.ignoredApps || []).some(a => a && n.includes(String(a).toLowerCase()));
    }

    readonly property var nodes: Pipewire.nodes.values
    readonly property var links: Pipewire.linkGroups.values

    // PipeWire node names, as apps set them.
    readonly property var micNodes: unique(nodes.filter(n => n.isStream && n.type === PwNodeType.AudioInStream && !ignored(n.name)).map(n => n.name))
    readonly property var cameraNodes: unique(links.filter(g => g.source && g.target && g.source.type === PwNodeType.VideoSource && !isScreen(g.source))
                                                  .map(g => g.target.name))
    readonly property var screenNodes: links.filter(g => g.source && g.target && isScreen(g.source)).map(g => g.target.name)

    // Names to show. Apps aren't consistent: OBS calls its microphone stream
    // "OBS" and its camera reader "obs". So each name is looked up in the
    // installed apps ("OBS Studio"), and spellings that differ only in case
    // are shown one way everywhere.
    readonly property var micApps: displayNames(micNodes)
    readonly property var cameraApps: displayNames(cameraNodes)
    readonly property var screenApps: {
        if (!nodes.some(n => isScreen(n)))
            return [];
        return screenNodes.length > 0 ? displayNames(screenNodes) : ["Screen sharing"];
    }

    // Lowercase name -> the spelling with the most capitals among all names in use.
    readonly property var spellings: {
        const best = {};
        const capitals = s => (s.match(/[A-Z]/g) || []).length;
        for (const name of micNodes.concat(cameraNodes, screenNodes)) {
            const key = String(name || "").toLowerCase();
            if (key && (!(key in best) || capitals(name) > capitals(best[key])))
                best[key] = name;
        }
        return best;
    }

    function displayName(name) {
        // (Depends on the app list, so names update once it has loaded.)
        const entry = DesktopEntries.applications.values.length > 0 ? DesktopEntries.heuristicLookup(name) : null;
        return entry && entry.name ? entry.name : (spellings[String(name).toLowerCase()] || name);
    }

    function displayNames(list) {
        const out = [];
        for (const name of list) {
            const shown = displayName(name);
            if (shown && !out.some(o => o.toLowerCase() === shown.toLowerCase()))
                out.push(shown);
        }
        return out;
    }

    readonly property bool micInUse: micApps.length > 0
    readonly property bool cameraInUse: cameraApps.length > 0
    readonly property bool screenShared: screenApps.length > 0
    readonly property bool anyInUse: micInUse || cameraInUse || screenShared

    function isScreen(node) {
        return /^xdph/.test(node.name || "");
    }

    function unique(list) {
        return list.filter((v, i) => v && list.indexOf(v) === i);
    }
}
