import QtQuick
import QtQuick.Layouts
import qs.Commons

// Saturation/brightness square and a hue bar. Set `value`; `picked(color)`
// fires while the user drags.
ColumnLayout {
    id: root

    property color value: "#ffffff"
    signal picked(color value)

    // Kept separately so dragging through greys (no hue) doesn't lose the hue.
    property real hue: 0
    property real sat: 0
    property real val: 1

    spacing: Math.round(Style.fontSize * 0.5)

    function syncFrom(c) {
        if (c.hsvHue >= 0)
            hue = c.hsvHue;
        sat = c.hsvSaturation;
        val = c.hsvValue;
    }
    function emit() {
        picked(Qt.hsva(hue, sat, val, 1));
    }

    Component.onCompleted: syncFrom(value)
    // Typed in the hex field, or another colour chosen.
    onValueChanged: if (!square.pressed && !hueBar.pressed) syncFrom(value)

    // Saturation (left to right) and brightness (bottom to top).
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: Math.round(Style.fontSize * 9)
        radius: Style.radius
        color: Qt.hsva(root.hue, 1, 1, 1)
        clip: true

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#ffffffff" }
                GradientStop { position: 1; color: "#00ffffff" }
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0; color: "#00000000" }
                GradientStop { position: 1; color: "#ff000000" }
            }
        }

        // Handle.
        Rectangle {
            x: Math.round(root.sat * parent.width - width / 2)
            y: Math.round((1 - root.val) * parent.height - height / 2)
            width: Math.round(Style.fontSize)
            height: width
            radius: width / 2
            color: Qt.hsva(root.hue, root.sat, root.val, 1)
            border.width: 2
            border.color: root.val > 0.6 && root.sat < 0.4 ? "black" : "white"
        }

        MouseArea {
            id: square
            anchors.fill: parent
            preventStealing: true
            cursorShape: Qt.CrossCursor
            function pick(mouse) {
                root.sat = Math.max(0, Math.min(1, mouse.x / width));
                root.val = Math.max(0, Math.min(1, 1 - mouse.y / height));
                root.emit();
            }
            onPressed: mouse => pick(mouse)
            onPositionChanged: mouse => { if (pressed) pick(mouse); }
        }
    }

    // Hue.
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: Math.round(Style.fontSize * 1.1)
        radius: height / 2
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0 / 6; color: "#ff0000" }
            GradientStop { position: 1 / 6; color: "#ffff00" }
            GradientStop { position: 2 / 6; color: "#00ff00" }
            GradientStop { position: 3 / 6; color: "#00ffff" }
            GradientStop { position: 4 / 6; color: "#0000ff" }
            GradientStop { position: 5 / 6; color: "#ff00ff" }
            GradientStop { position: 1; color: "#ff0000" }
        }

        Rectangle {
            x: Math.round(root.hue * (parent.width - width))
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(Style.fontSize * 1.1) + 4
            height: width
            radius: width / 2
            color: Qt.hsva(root.hue, 1, 1, 1)
            border.width: 2
            border.color: "white"
        }

        MouseArea {
            id: hueBar
            anchors.fill: parent
            preventStealing: true
            cursorShape: Qt.PointingHandCursor
            function pick(mouse) {
                root.hue = Math.max(0, Math.min(0.999, mouse.x / width));
                root.emit();
            }
            onPressed: mouse => pick(mouse)
            onPositionChanged: mouse => { if (pressed) pick(mouse); }
        }
    }
}
