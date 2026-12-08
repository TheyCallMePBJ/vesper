import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Components

// Edits a custom theme file. Every change is saved straight away, and the
// shell reloads the theme from the file, so the whole shell is the preview.
SettingsSection {
    id: root

    required property string themeId
    readonly property string path: Settings.themesDir + "/" + themeId + ".json"

    // The file's contents: { name, colors, ... }.
    property var data: null
    // Colour whose picker is open.
    property string expanded: ""

    title: "Edit theme"
    description: `Changes apply as you make them. Saved in ${path.replace(Quickshell.env("HOME"), "~")}.`

    FileView {
        path: root.path
        blockLoading: true
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text());
                d.colors = Object.assign({}, Theme.fallback, d.colors || {});
                root.data = d;
            } catch (err) {
                root.data = { name: root.themeId, colors: Object.assign({}, Theme.colors) };
            }
        }
    }

    // Writes a moment after the last change, not on every drag step.
    Timer {
        id: saveTimer
        interval: 200
        onTriggered: Theme.writeTheme(root.themeId, root.data, false)
    }

    function update(change) {
        const d = JSON.parse(JSON.stringify(data));
        change(d);
        data = d;
        saveTimer.restart();
    }

    SettingsRow {
        label: "Name"
        VTextField {
            implicitWidth: Math.round(Style.fontSize * 16)
            value: root.data ? (root.data.name || "") : ""
            onChangedByUser: t => root.update(d => d.name = t.trim() || root.themeId)
        }
    }

    Repeater {
        model: Theme.colorKeys

        ColumnLayout {
            id: colorRow
            required property var modelData
            readonly property string current: root.data ? root.data.colors[modelData.key] : "#000000"
            readonly property bool open: root.expanded === modelData.key
            Layout.fillWidth: true
            spacing: Math.round(Style.fontSize * 0.5)

            SettingsRow {
                label: colorRow.modelData.label
                description: colorRow.modelData.hint

                // Swatch: opens the picker.
                MouseArea {
                    implicitWidth: Math.round(Style.fontSize * 2.4)
                    implicitHeight: Math.round(Style.fontSize * 2.4)
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.expanded = colorRow.open ? "" : colorRow.modelData.key

                    Rectangle {
                        anchors.fill: parent
                        radius: Style.radius
                        color: colorRow.current
                        border.width: colorRow.open ? 2 : 1
                        border.color: colorRow.open ? Theme.accent : Theme.border
                    }
                }
                VTextField {
                    implicitWidth: Math.round(Style.fontSize * 7)
                    value: colorRow.current
                    font.features: { "tnum": 1 }
                    onChangedByUser: t => {
                        const hex = t.trim().replace(/^#?/, "#").toLowerCase();
                        if (/^#[0-9a-f]{6}$/.test(hex))
                            root.update(d => d.colors[colorRow.modelData.key] = hex);
                    }
                }
            }

            VColorPicker {
                visible: colorRow.open
                Layout.fillWidth: true
                Layout.bottomMargin: Math.round(Style.fontSize * 0.5)
                value: colorRow.current
                onPicked: c => root.update(d => d.colors[colorRow.modelData.key] = c.toString())
            }
        }
    }

    RowLayout {
        Layout.topMargin: Math.round(Style.fontSize * 0.3)

        VButton {
            id: deleteButton
            property bool armed: false
            iconName: "trash"
            text: armed ? "Click again to delete" : "Delete theme"
            style: "danger"
            onClicked: {
                if (armed) {
                    Theme.deleteTheme(root.themeId);
                } else {
                    armed = true;
                    disarm.restart();
                }
            }
            Timer {
                id: disarm
                interval: 3000
                onTriggered: deleteButton.armed = false
            }
        }
    }
}
