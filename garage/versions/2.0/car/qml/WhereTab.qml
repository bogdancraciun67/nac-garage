// Where the battery's energy goes in the electric car: the motor, heating and climate, everything else. In kW now, in kWh and % of this
// drive. The car itself only says the battery's power and the % of its gauge for heating and climate; every value with a "\u2248" is
// worked out from these two (Format.js, reader/climate.h). Until the reader knows what the % mean in kW, only the % are shown.
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F

Item {
    id: tab
    property var reader: null
    readonly property real u: height / 533
    readonly property bool on: !!reader && reader.on
    readonly property var live: on ? reader.live : ({})
    readonly property var d: live.drive && live.drive.moved ? live.drive : ({})
    readonly property var c: live.climate || ({})
    readonly property bool learned: c.full !== undefined
    readonly property bool noKw: on && live.kw === undefined && live.needle !== undefined      // both come in one message: this car leaves the kW at 0, as the 508 does
    readonly property var now: F.splitNow(live)
    readonly property var sum: F.splitDrive(d, c)
    readonly property real km: F.covered(d) >= 1 ? F.covered(d) : 0          // for which the kWh are
    readonly property var colours: [Style.ambiance.color_power, Style.ambiance.color_orange, Style.ambiance.color_info]
    readonly property var gauge: reader && reader.drive.gauge ? reader.drive.gauge : []      // % in each minute of this drive
    readonly property real most: Math.max.apply(null, gauge.concat([0]))
    function row(name, key, digits) {
        return [name, F.about(now[key], digits, "kW"), F.about(sum[key], sum[key] < 1 ? 2 : 1, "kWh"),
                F.about(km && sum[key] !== undefined ? 100 * sum[key] / km : undefined, 1, "kWh"), F.about(F.part(sum, key), 0, "%")]
    }

    Table {
        x: 40 * u; width: parent.width - 80 * u; height: 246 * u
        size: 34 * u
        places: [0, 0.47, 0.66, 0.85, 1]
        marks: tab.learned ? tab.colours : []
        head: ["", "Now", "This drive", "Per 100 km", "Share"]
        rows: [
            tab.row("Motor", "motor", 0),
            tab.learned ? tab.row("Heating and climate", "heat", 1) :
                ["Heating and climate", F.unit(tab.live.gauge, 0, "%"), tab.d.ready ? "average " + F.unit(tab.d.gauge * 3600 / tab.d.ready, 0, "%") : F.NONE, F.NONE, F.NONE],
            tab.row("Everything else", "other", 1),
            ["Together", (tab.live.edge ? (tab.live.kw > 0 ? "> " : "< ") : "") + F.unit(tab.now.all, 0, "kW"), F.unit(tab.sum.all, 1, "kWh"),
             F.unit(tab.km && tab.sum.all !== undefined ? 100 * tab.sum.all / tab.km : undefined, 1, "kWh"), tab.sum.all > 0.05 ? "100 %" : F.NONE]
        ]
    }
    Item {                                        // this drive as one bar
        id: bar
        x: 40 * u; y: 260 * u; width: parent.width - 80 * u; height: 26 * u
        readonly property var parts: [F.part(tab.sum, "motor"), F.part(tab.sum, "heat"), F.part(tab.sum, "other")]
        readonly property bool known: parts[0] !== undefined
        Repeater {
            model: 3
            Rectangle {
                property real before: !bar.known || !index ? 0 : bar.parts[0] + (index > 1 ? bar.parts[1] : 0)
                visible: bar.known
                x: Math.round(bar.width * before / 100) + (index ? 2 * u : 0)
                width: Math.max(0, Math.round(bar.width * (bar.known ? before + bar.parts[index] : 0) / 100) - x); height: bar.height
                color: tab.colours[index]
            }
        }
        Text1 {
            visible: !bar.known
            anchors.verticalCenter: parent.verticalCenter
            size: 27 * u; color: Style.ambiance.color_info
            text: !tab.on ? (tab.reader ? tab.reader.silent : "") : tab.noKw ? "The car has sent no battery power in kW so far. Without it there is nothing to split" :
                  tab.live.gauge === undefined ? "The car does not send what heating and climate take" :
                  !tab.learned ? "The car gives heating and climate only in %. Garage can say kW once the car has stood ready" : "No drive yet"
        }
    }
    Text1 {
        x: 40 * u; y: (tab.learned ? 296 : 292) * u; size: (tab.learned ? 25 : 27) * u; color: Style.ambiance.color_info
        text: !tab.learned ? (tab.noKw || tab.live.gauge === undefined ? "" : "to drive at a few different heater levels, a quarter of a minute each. Levels so far: " + (tab.c.steps || 0)) : "\u2248 from the car\u2019s gauge (now " + F.unit(tab.live.gauge, 0, "%") + "): 100 % is about " + F.unit(tab.c.full, 1, "kW") + " \u00b1 " + tab.c.off + " %, everything else " + F.unit(tab.c.base, 1, "kW") + " \u00b1 " + F.fixed(tab.c.baseoff, 1)
    }
    Text1 { x: 40 * u; y: 338 * u; size: 28 * u; text: "Heating and climate, minute by minute" }
    Text1 {
        anchors { right: parent.right; rightMargin: 40 * u } y: 338 * u; size: 28 * u; color: Style.ambiance.color_info
        text: !tab.gauge.length ? "" : tab.learned ? "highest minute " + F.about(tab.c.full * tab.most / 100, 1, "kW") : "in % of the car\u2019s gauge, highest minute " + F.unit(tab.most, 0, "%")
    }
    DriveChart {
        x: 40 * u; y: 380 * u; width: parent.width - 80 * u; height: 153 * u
        u: tab.u
        hybrid: false; oneSided: true
        unit: tab.learned ? "kW" : "%"
        least: tab.learned ? 2 : 100
        upColor: Style.ambiance.color_orange
        property real factor: tab.learned ? tab.c.full / 100 : 1
        drive: tab.reader && tab.gauge.length ? {secs: tab.reader.drive.secs, column: tab.reader.drive.column,
            used: tab.gauge.map(function(x) { return x * factor * tab.reader.drive.column / 3.6 }), back: [], byengine: [], engine: []} : ({})
    }
}
