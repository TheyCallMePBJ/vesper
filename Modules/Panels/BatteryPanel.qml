import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.Commons
import qs.Components
import qs.Services

// Laptop battery: charge, time left, power draw and health, the power
// profile, and the batteries of other devices (mice, controllers, headsets).
// Opened from the battery widget.
BarPanel {
    id: root

    panelWidth: Math.round(Style.fontSize * 25)

    property var device: UPower.displayDevice
    readonly property bool present: !!device && device.ready && device.isLaptopBattery && device.isPresent
    readonly property int percent: present ? Math.round(device.percentage * 100) : 0
    readonly property int state: present ? device.state : UPowerDeviceState.Unknown
    readonly property bool charging: state === UPowerDeviceState.Charging
    readonly property bool full: state === UPowerDeviceState.FullyCharged
    readonly property bool pluggedIn: charging || full || state === UPowerDeviceState.PendingCharge

    // Other devices with a battery level, e.g. a Bluetooth mouse.
    property var devices: UPower.devices.values.filter(d => d && d.ready && !d.isLaptopBattery && d.isPresent
        && d.type !== UPowerDeviceType.LinePower && d.percentage > 0)

    // "1 h 20 min", "45 min".
    function duration(seconds) {
        const mins = Math.round(seconds / 60);
        if (mins < 1)
            return "";
        const h = Math.floor(mins / 60);
        const m = mins % 60;
        return h > 0 ? (m > 0 ? `${h} h ${m} min` : `${h} h`) : `${m} min`;
    }

    readonly property string status: {
        if (!present)
            return "";
        if (full)
            return "Fully charged";
        if (charging) {
            const t = duration(device.timeToFull);
            return t ? `Charging · full in ${t}` : "Charging";
        }
        if (state === UPowerDeviceState.PendingCharge)
            return "Plugged in, not charging";
        const t = duration(device.timeToEmpty);
        return t ? `On battery · ${t} left` : "On battery";
    }

    function batteryIcon(p, charging) {
        return charging ? "battery-charging"
             : p >= 88 ? "battery-4" : p >= 63 ? "battery-3"
             : p >= 38 ? "battery-2" : p >= 13 ? "battery-1" : "battery";
    }

    // ---- Charge ------------------------------------------------------------

    RowLayout {
        visible: root.present
        Layout.fillWidth: true
        spacing: Math.round(Style.fontSize * 0.7)

        VIcon {
            icon: root.batteryIcon(root.percent, root.charging)
            color: root.charging || root.full ? Theme.success : Theme.accent
            size: Math.round(Style.fontSize * 2.2)
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            VText {
                text: `${root.percent}%`
                font.pixelSize: Style.fontSize * 1.6
                font.bold: true
                font.features: { "tnum": 1 }
            }
            VText {
                Layout.fillWidth: true
                text: root.status
                color: Theme.textMuted
                elide: Text.ElideRight
            }
        }
    }

    // Charge bar.
    Rectangle {
        visible: root.present
        Layout.fillWidth: true
        implicitHeight: 6
        radius: 3
        color: Theme.surfaceAlt

        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, root.percent / 100))
            height: parent.height
            radius: 3
            color: root.charging || root.full ? Theme.success
                 : root.percent <= 15 ? Theme.error : Theme.accent
        }
    }

    // Details: power draw, capacity, health.
    GridLayout {
        visible: root.present && detailRepeater.count > 0
        Layout.fillWidth: true
        columns: 2
        columnSpacing: Style.fontSize
        rowSpacing: Math.round(Style.fontSize * 0.25)

        Repeater {
            id: detailRepeater
            model: {
                if (!root.present)
                    return [];
                const d = root.device;
                const rows = [];
                if (Math.abs(d.changeRate) > 0.05)
                    rows.push({ label: root.pluggedIn ? "Charging at" : "Power draw", value: `${Math.abs(d.changeRate).toFixed(1)} W` });
                if (d.energyCapacity > 0)
                    rows.push({ label: "Energy", value: `${d.energy.toFixed(1)} of ${d.energyCapacity.toFixed(1)} Wh` });
                if (d.healthSupported && d.healthPercentage > 0)
                    rows.push({ label: "Health", value: `${Math.round(d.healthPercentage)}%` });
                // Label and value cells, row by row.
                return rows.reduce((cells, r) => cells.concat([{ text: r.label, muted: true }, { text: r.value, muted: false }]), []);
            }

            VText {
                required property var modelData
                Layout.fillWidth: !modelData.muted
                horizontalAlignment: modelData.muted ? Text.AlignLeft : Text.AlignRight
                text: modelData.text
                color: modelData.muted ? Theme.textMuted : Theme.text
                font.pixelSize: Style.fontSize * 0.9
                font.features: { "tnum": 1 }
            }
        }
    }

    VText {
        visible: !root.present
        Layout.fillWidth: true
        text: "No laptop battery found."
        color: Theme.textMuted
        wrapMode: Text.Wrap
    }

    // ---- Power profile -----------------------------------------------------

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Math.round(Style.fontSize * 0.4)

        VText {
            text: "Power profile"
            color: Theme.textMuted
            font.pixelSize: Style.fontSize * 0.85
            font.bold: true
        }

        // Saver / Balanced / Performance, as one segmented control.
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Math.round(Style.fontSize * 2.4)
            radius: Style.radius
            color: Theme.surface

            Row {
                id: segments
                anchors.fill: parent
                anchors.margins: 3
                spacing: 3

                Repeater {
                    id: segmentRepeater
                    model: [
                        { profile: PowerProfile.PowerSaver, icon: "leaf", label: "Saver" },
                        { profile: PowerProfile.Balanced, icon: "scale", label: "Balanced" }
                    ].concat(PowerProfiles.hasPerformanceProfile ? [{ profile: PowerProfile.Performance, icon: "rocket", label: "Performance" }] : [])

                    MouseArea {
                        id: seg
                        required property var modelData
                        readonly property bool current: PowerProfiles.profile === modelData.profile
                        // Equal widths.
                        width: (segments.width - segments.spacing * (segmentRepeater.count - 1)) / segmentRepeater.count
                        height: segments.height
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: PowerProfiles.profile = modelData.profile

                        Rectangle {
                            anchors.fill: parent
                            radius: Style.radius - 1
                            color: seg.current ? Theme.accent : seg.containsMouse ? Theme.surfaceAlt : "transparent"
                        }
                        RowLayout {
                            anchors.centerIn: parent
                            spacing: Math.round(Style.fontSize * 0.35)
                            VIcon {
                                icon: seg.modelData.icon
                                color: seg.current ? Theme.onAccent : Theme.text
                                size: Math.round(Style.fontSize)
                            }
                            VText {
                                text: seg.modelData.label
                                color: seg.current ? Theme.onAccent : Theme.text
                                font.pixelSize: Style.fontSize * 0.85
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- Other devices -----------------------------------------------------

    ColumnLayout {
        visible: root.devices.length > 0
        Layout.fillWidth: true
        spacing: Math.round(Style.fontSize * 0.3)

        VText {
            text: "Devices"
            color: Theme.textMuted
            font.pixelSize: Style.fontSize * 0.85
            font.bold: true
        }

        Repeater {
            model: root.devices

            RowLayout {
                id: devRow
                required property var modelData
                readonly property int devPercent: Math.round(modelData.percentage * 100)
                Layout.fillWidth: true
                spacing: Math.round(Style.fontSize * 0.5)

                VIcon {
                    icon: {
                        const t = devRow.modelData.type;
                        return t === UPowerDeviceType.Mouse ? "mouse"
                             : t === UPowerDeviceType.Keyboard ? "keyboard"
                             : t === UPowerDeviceType.GamingInput ? "device-gamepad-2"
                             : t === UPowerDeviceType.Headset || t === UPowerDeviceType.Headphones ? "headphones"
                             : t === UPowerDeviceType.Phone ? "device-mobile"
                             : t === UPowerDeviceType.Tablet ? "device-tablet"
                             : root.batteryIcon(devRow.devPercent, false);
                    }
                    color: Theme.textMuted
                    size: Math.round(Style.fontSize * 1.15)
                }
                VText {
                    Layout.fillWidth: true
                    text: devRow.modelData.model || UPowerDeviceType.toString(devRow.modelData.type)
                    elide: Text.ElideRight
                }
                VText {
                    text: `${devRow.devPercent}%`
                    color: devRow.devPercent <= 15 ? Theme.error : Theme.textMuted
                    font.features: { "tnum": 1 }
                }
            }
        }
    }
}
