// Horizon: one dashboard over the whole screen, with the drive as a landscape. Above the line what drives the car (blue: the battery, orange: the petrol engine runs), below it what comes back (green). To the right of the
// bright line the way that is left in the battery. Pale behind it: the last two drives. Below: this drive in numbers. At a cable the curve of the battery takes the place of
// the landscape. Everything comes from "stage" (Stage.qml); what the car does not say is "--", what is worked out has a "≈".
// The landscape is drawn anew every two seconds and only while it is on the screen; nothing moves in between.
import QtQuick 2.0
import UiKit 1.0
import "../../qml"
import "../../qml/Format.js" as F
import "../../qml/Trips.js" as T
import "Land.js" as Land

Item {
    id: art
    property var stage: null
    readonly property real u: height / 720
    readonly property bool broad: width > 1.9 * height * 1.25                            // the whole screen, not only its middle
    readonly property real edge: (broad ? 70 : 36) * u
    readonly property bool electric: !!has.battery && !has.engine                        // then the big number is the range, else the power
    readonly property real here: Math.round((electric ? (broad ? 800 : 500) : broad ? 1100 : 680) * u)                    // where "now" is
    readonly property real line: Math.round(440 * u)
    readonly property real high: 268 * u                                                 // height of the scale's top
    readonly property int n: Math.max(2, Math.floor(here / 3) + 1)                       // one value for three pixels

    readonly property var live: stage ? stage.live : ({})
    readonly property var has: stage ? stage.has : ({})
    readonly property bool known: !!stage && stage.known
    readonly property bool kw: !!stage && stage.kw
    readonly property real value: known ? (kw ? live.kw : live.needle) || 0 : 0
    readonly property bool engine: known && live.engine === 1
    readonly property var about: known && !kw ? F.driving(live, has.scale) : undefined
    readonly property color used: Style.ambiance.color_power
    readonly property color back: Style.ambiance.color_charge
    readonly property color petrol: Style.ambiance.color_orange
    readonly property color soft: "#9db4c9"
    readonly property color mark: value < 0 ? back : engine ? petrol : used
    readonly property var range: stage ? F.value(stage.car, 346) : undefined             // km in the battery
    readonly property var tank: stage && has.engine ? F.value(stage.car, 755) : undefined
    readonly property string unit: kw ? "kW" : "%"
    readonly property var past: stage ? stage.past : null
    readonly property var charge: live.charge || null
    readonly property bool cable: charge !== null                                        // it charges, or has just done so
    readonly property var d: live.drive || ({})
    readonly property bool frost: live.temp !== undefined && live.temp <= 3
    readonly property bool fresh: !cable && !!past && past.since !== undefined && !(live.speed > 0)                       // not driven yet

    property var land: null                       // what is drawn: {up, down, engine}
    property real full: kw ? 10 : 50              // the scale's top; grows with the drive and never shrinks during it
    property real length: 0                       // of the drive in seconds, as drawn
    property int since: 0
    function measure() {
        if (!stage || !live.drive) return
        var now = live.drive.secs, l = Land.shape(stage.near, stage.drive, now, n)
        l.up = Land.smooth(l.up, 5); l.down = Land.smooth(l.down, 5)
        var highest = Math.max.apply(null, l.up.concat(l.down, [Math.abs(value)]))
        if (now < length) full = 0                // another drive has begun
        full = Math.max(full, Land.top(kw, highest))
        length = now
        land = l
        hills.requestPaint()
        since = 0
    }
    onNChanged: measure()
    onStageChanged: measure()
    Connections {
        target: art.stage
        ignoreUnknownSignals: true
        onTickChanged: if (++art.since >= 2 || !art.land) art.measure()
        onDriveChanged: art.measure()
        onNearChanged: art.measure()
        onBeforeChanged: far.requestPaint()
    }

    // ---- the sky: three finished pictures. It changes when a state has lasted five seconds, not with every start of the engine
    readonly property string wish: live.mode === 1 ? "sport" : engine ? "petrol" : "electric"
    property string mood: "electric"
    onWishChanged: if (length === 0) mood = wish; else turn.restart()
    Timer { id: turn; interval: 5000; onTriggered: art.mood = art.wish }
    Repeater {
        model: ["electric", "petrol", "sport"]
        Image {
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            property bool on: art.mood === modelData
            source: on || opacity > 0 ? modelData + ".jpg" : ""                          // only the one that is seen is in the memory
            opacity: on ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 700 } }
        }
    }
    Canvas {                                      // the last drives, once
        id: far
        visible: !art.cable
        y: art.line - height
        width: art.width; height: 150 * art.u
        opacity: 0.5
        onWidthChanged: requestPaint()
        onPaint: {
            var g = getContext("2d"), all = art.stage ? art.stage.before : [], n = Math.floor(width / 6) + 1
            g.clearRect(0, 0, width, height)
            for (var k = all.length - 1; k >= 0; k--) {
                var h = Land.smooth(Land.whole(all[k], n), 9), t = Math.max.apply(null, h.concat([1]))
                g.fillStyle = k ? "#1c4263" : "#255377"
                g.beginPath(); g.moveTo(0, height)
                for (var i = 0; i < n; i++) g.lineTo(i * 6, height - h[i] / t * height * (k ? 0.95 : 0.7))
                g.lineTo(width, height); g.closePath(); g.fill()
            }
        }
    }
    Canvas {
        id: hills
        visible: !art.cable
        readonly property real below: 110 * art.u
        y: art.line - art.high - 10 * art.u
        width: art.here; height: art.high + 10 * art.u + below
        onPaint: {
            var g = getContext("2d"), l = art.land, u = art.u, zero = art.high + 10 * u, w = width
            g.clearRect(0, 0, width, height)
            if (!l) return
            var n = l.up.length, dx = w / (n - 1), one = art.high / art.full, i
            var ridge = function(list, k, closed) {
                g.beginPath()
                if (closed) { g.moveTo(0, zero); g.lineTo(0, zero - k * list[0]) } else g.moveTo(0, zero - k * list[0])
                for (var i = 1; i < n; i++) g.lineTo(i * dx, zero - k * list[i])
                if (closed) { g.lineTo(w, zero); g.closePath() }
            }
            var body = function(clear) {          // blue, and orange where the petrol engine ran
                var c = g.createLinearGradient(0, 0, w, 0), a = function(x) { return Qt.rgba(x.r, x.g, x.b, clear) }, r = Land.runs(l.engine), soft = 0.004
                c.addColorStop(0, a(r.length && r[0][0] === 0 ? art.petrol : art.used))
                for (var i = 0; i < Math.min(r.length, 40); i++) {
                    var from = r[i][0] / n, to = r[i][1] / n
                    if (from > 0) { c.addColorStop(Math.max(0, from - soft), a(art.used)); c.addColorStop(from, a(art.petrol)) }
                    if (to < 1) { c.addColorStop(to, a(art.petrol)); c.addColorStop(Math.min(1, to + soft), a(art.used)) }
                }
                return c
            }
            var shade = g.createLinearGradient(0, zero - art.high, 0, zero)
            shade.addColorStop(0, "rgba(3,7,15,0)"); shade.addColorStop(1, "rgba(3,7,15,0.80)")
            ridge(l.up, one, true); g.fillStyle = body(0.62); g.fill(); g.fillStyle = shade; g.fill()
            g.lineWidth = Math.max(1, 1.2 * u); g.strokeStyle = body(0.30)
            for (i = 1; i < 4; i++) { ridge(l.up, one * (1 - i / 4), false); g.stroke() }
            var won = g.createLinearGradient(0, zero, 0, height), b = art.back
            won.addColorStop(0, Qt.rgba(b.r, b.g, b.b, 0.75)); won.addColorStop(1, Qt.rgba(b.r, b.g, b.b, 0.12))
            ridge(l.down, -one, true); g.fillStyle = won; g.fill()
            g.lineJoin = "round"
            ridge(l.down, -one, false); g.strokeStyle = Qt.rgba(b.r, b.g, b.b, 0.9); g.lineWidth = 2 * u; g.stroke()
            if (art.frost) {                      // snow on what is higher than most of it
                var from = zero - art.high * 0.42, snow = g.createLinearGradient(0, zero - art.high, 0, from)
                snow.addColorStop(0, "rgba(240,248,255,0.95)"); snow.addColorStop(0.75, "rgba(240,248,255,0.7)"); snow.addColorStop(1, "rgba(240,248,255,0)")
                g.save(); g.beginPath(); g.rect(0, 0, w, from); g.clip(); ridge(l.up, one, true); g.fillStyle = snow; g.fill(); g.restore()
            }
            ridge(l.up, one, false)
            g.strokeStyle = body(0.18); g.lineWidth = 9 * u; g.stroke()                   // a little light around the ridge
            g.strokeStyle = body(1); g.lineWidth = 2.8 * u; g.stroke()
        }
    }
    Item {
        id: scale
        anchors.fill: parent
        visible: !art.cable

        Rectangle { y: art.line - height / 2; width: art.here; height: Math.max(1, Math.round(1.5 * art.u)); color: "#d8f2ff"; opacity: 0.5 }

        // ---- the scale: a fine line at its top, and how far the drive went
        Rectangle { x: art.edge; y: art.line - art.high; width: art.here - art.edge; height: 1; color: "#d8f2ff"; opacity: 0.16 }
        Text1 { x: art.edge; y: art.line - art.high - height - 2 * art.u; size: 24 * art.u; color: art.soft; text: art.full + " " + art.unit }
        Text1 {
            anchors { right: bar.left; rightMargin: 16 * art.u }
            y: art.line - art.high - height - 2 * art.u
            size: 24 * art.u; color: art.soft
            readonly property var highest: art.kw ? art.live.max : art.live.nmax
            readonly property var lowest: art.kw ? art.live.min : art.live.nmin
            visible: art.known && highest !== undefined && x > art.edge + 110 * art.u
            text: "this drive: highest " + F.unit(highest, 0, art.unit) + (lowest < 0 ? ", lowest " + F.unit(lowest, 0, art.unit) : "")
        }

        // ---- now
        Rectangle {
            id: bar
            x: art.here - width / 2; y: 60 * art.u
            width: Math.max(1, Math.round(2 * art.u)); height: art.line + 30 * art.u
            opacity: 0.5
            gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 0.6; color: "white" } GradientStop { position: 1; color: "transparent" } }
        }
        Rectangle {
            visible: art.known
            width: 24 * art.u; height: width; radius: width / 2
            x: art.here - width / 2
            y: art.line - Math.max(-art.full, Math.min(art.full, art.value)) * art.high / art.full - height / 2
            color: "white"; border { width: 5 * art.u; color: art.mark }
        }
        Big {
            id: number
            x: art.here + (art.broad ? 58 : 34) * art.u; y: (art.broad ? 92 : 104) * art.u
            size: (art.broad ? 160 : 118) * art.u; small: (art.broad ? 58 : 44) * art.u
            value: art.electric ? F.fixed(art.range) : art.power
            unit: art.electric ? (art.range === undefined ? "" : "km") : art.powerUnit
        }
        Row {
            id: says
            x: number.x; y: (art.broad ? 276 : 256) * art.u
            spacing: 14 * art.u
            Rectangle { width: 20 * art.u; height: width; radius: width / 2; color: art.mark; anchors.verticalCenter: parent.verticalCenter; visible: art.known }
            Text1 {
                size: (art.broad ? 31 : 26) * art.u
                text: !art.known ? (art.stage ? art.stage.silent : "") : art.doing + (art.electric && art.value === 0 ? "" : art.electric ? "  " + art.power + " " + art.powerUnit : art.about !== undefined ? " \u00b7 needle " + F.unit(art.live.needle, 0, "%") : !art.kw ? " \u00b7 of the drive power" : "")
            }
        }
        Text1 {
            x: number.x; y: says.y + 40 * art.u
            size: (art.broad ? 31 : 26) * art.u; color: art.soft
            visible: art.known
            text: "Battery " + F.unit(art.live.soc, 0, "%")
        }

        // ---- the way that is left
        Item {
            id: ahead
            readonly property real room: art.width - art.here - (art.broad ? 150 : 90) * art.u
            readonly property bool there: art.range !== undefined
            readonly property var own: there && art.past ? art.past.reach : undefined         // at your own pace: from .. to
            readonly property real most: Math.max(1, there ? art.range : 1, own ? own[1] : 1)
            readonly property real one: Math.min((art.broad ? 26 : 16) * art.u, room / most)  // pixels for one km
            readonly property real end: there ? art.here + art.range * one : art.here
            readonly property int step: !there ? 1 : art.range <= 60 ? 5 : art.range <= 200 ? 25 : 50
            width: art.width
            Rectangle {                               // where your own pace ends it
                visible: ahead.own !== undefined && ahead.own[1] > 0
                x: visible ? art.here + ahead.own[0] * ahead.one : 0; y: art.line - height / 2
                width: visible ? Math.max(height, (ahead.own[1] - ahead.own[0]) * ahead.one) : 0; height: 15 * art.u; radius: height / 2
                color: art.used; opacity: 0.75
            }
            Rectangle { visible: ahead.there; x: art.here; y: art.line - height / 2; width: Math.max(0, ahead.end - art.here); height: Math.max(2, 3 * art.u); color: "#bfeaff" }
            Repeater {
                model: ahead.there ? Math.max(0, Math.ceil(art.range / ahead.step) - 1) : 0
                Item {
                    x: art.here + (index + 1) * ahead.step * ahead.one; y: art.line
                    Rectangle { width: 8 * art.u; height: width; radius: width / 2; x: -width / 2; y: -height / 2; color: "white" }
                    Text1 { visible: art.electric && ahead.step * ahead.one > 60 * art.u && ahead.end - parent.x > 40 * art.u; x: -width / 2; y: 14 * art.u; size: 24 * art.u; color: art.soft; text: (index + 1) * ahead.step }
                }
            }
            Rectangle { visible: ahead.there; x: ahead.end - width / 2; y: art.line - 26 * art.u; width: Math.max(2, 3 * art.u); height: 40 * art.u; color: "white" }
            Text1 {                                   // on the electric car this is the big number already
                visible: !art.electric
                x: Math.max(art.here + 14 * art.u, Math.min(art.width - art.edge - width, ahead.end - width / 2)); y: art.line - 74 * art.u - height / 2
                size: 38 * art.u
                text: ahead.there ? F.unit(art.range, 0, "km") : ""
            }
            Row {                                     // then petrol
                visible: !!art.has.engine
                x: Math.max(ahead.end, ahead.own ? art.here + ahead.own[1] * ahead.one : 0) + 14 * art.u; y: art.line - 2 * art.u
                spacing: 12 * art.u
                Repeater { model: art.has.engine ? Math.max(0, Math.floor((art.width - parent.x) / (16 * art.u))) : 0; Rectangle { width: 4 * art.u; height: width; radius: width / 2; color: art.petrol } }
            }
            Text1 {
                visible: ahead.own !== undefined
                x: number.x; y: art.line + (art.electric ? 52 : 20) * art.u
                size: (art.broad ? 28 : 24) * art.u
                text: visible ? "\u2248 " + ahead.own[0] + " to " + ahead.own[1] + " km at your own pace" : ""
            }
            Text1 {
                visible: !!art.has.engine
                anchors { right: parent.right; rightMargin: art.edge }
                y: art.line + (ahead.own ? 56 : 20) * art.u
                size: (art.broad ? 28 : 24) * art.u; color: art.soft
                text: (ahead.there && art.range > 0 ? "then petrol" : "on petrol") + (art.tank === undefined ? "" : " \u00b7 " + F.unit(art.tank, 0, "km"))
            }
        }
        Repeater {                                    // which moment of the drive stands where
            model: art.length > 0 && !art.fresh ? Land.times(art.length) : []
            Text1 {
                readonly property real at: Land.place(modelData[0], art.length) * art.here
                x: index === 0 ? art.edge : at - width / 2; y: 556 * art.u
                size: 22 * art.u; color: art.soft; text: modelData[1]
            }
        }
        Column {                                      // before the first metre
            visible: art.fresh
            x: art.edge; y: 176 * art.u
            Text1 { size: (art.broad ? 66 : 50) * art.u; text: art.stage ? Land.greeting(art.stage.clock) : "" }
            Text1 {
                size: (art.broad ? 34 : 28) * art.u; color: art.soft
                readonly property var s: art.fresh ? art.past.since : ({})
                text: s.plus === undefined ? "" : (s.plus > 0 ? "+" + s.plus + " % " : s.plus < 0 ? "\u2212" + -s.plus + " % " : "Nothing charged ") + (s.night ? "since last night" : "since the last drive") + ", when it was " + s.was + " %"
            }
        }
    }
    // what the power is, and what it does
    readonly property string power: !known ? F.NONE : about !== undefined ? "\u2248 " + F.fixed(about) : kw ? (live.edge && live.kw > 0 ? "\u2265 " : "") + F.fixed(live.kw) : F.fixed(live.needle)
    readonly property string powerUnit: !known ? "" : kw || about !== undefined ? "kW" : "%"
    readonly property string doing: kw ? (value < 0 ? (live.flow === 3 ? "Charged by the engine" : live.flow === 4 ? "Charging" : "Winning back") : value > 0 ? "Using" : "Nothing used") :
                                         value < 0 && live.speed > 0 ? (live.rate === 0 ? "Slowing down" : "Winning back") : live.flow === 3 ? "Engine is charging" : engine ? (live.motor === 1 ? "Engine and motor" : "Petrol engine") :
                                         live.speed > 0 ? (value > 0 ? "Electric" : "Rolling") : "Standing"

    // ---- at a cable: how full, how fast, how long still, and the curve
    Loader {
        anchors.fill: parent
        active: art.cable
        sourceComponent: Item {
            id: cable
            readonly property int target: art.has.engine || art.live.soc >= 80 ? 100 : 80
            readonly property var plan: art.cable && art.charge.steps.length ? T.charging(art.charge, art.past ? art.past.one : 0, art.past ? art.past.charges : [], target) : ({})
            readonly property bool said: art.live.kw < 0
            readonly property bool on: art.cable && art.charge.on === 1
            readonly property real big: (art.broad ? 160 : 118) * art.u
            Rectangle {                           // the water rises: no line behind the curve
                y: 230 * art.u; width: parent.width; height: parent.height - y
                gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 0.38; color: "#f0040b16" } GradientStop { position: 1; color: "#ff010307" } }
            }
            ChargeCurve {
                x: art.edge; y: 250 * art.u; width: parent.width - 2 * art.edge; height: 340 * art.u
                u: 1.3 * art.u; size: 26 * art.u; line: art.used; soft: art.soft
                charge: art.charge; plan: cable.plan; target: cable.target
            }
            Big { x: art.edge; y: 92 * art.u; size: cable.big; small: cable.big * 0.36; value: F.fixed(art.live.soc); unit: "%" }
            Column {
                x: (art.broad ? 520 : 370) * art.u; y: 116 * art.u
                visible: cable.on
                Text1 { size: (art.broad ? 62 : 48) * art.u; text: cable.said ? F.unit(-art.live.kw, 0, "kW") : F.about(cable.plan.kw, cable.plan.kw < 10 ? 1 : 0, "kW") }
                Text1 { size: 26 * art.u; color: art.soft; text: cable.said ? "as the car says it" : cable.plan.rate ? "worked out from the rising %" : "known after two more %" }
            }
            Column {
                anchors { right: parent.right; rightMargin: art.edge } y: 116 * art.u
                Text1 {
                    anchors.right: parent.right; size: (art.broad ? 62 : 48) * art.u
                    text: !art.cable ? "" : !cable.on ? "Ended after " + F.time(art.charge.secs) : T.until(cable.plan, cable.target) || F.NONE
                }
                Text1 {
                    anchors.right: parent.right; size: 26 * art.u; color: art.soft
                    readonly property var pace: art.past ? art.past.pace : undefined
                    text: cable.plan.least ? "a fast charger slows down on the way" : pace ? "enough for \u2248 " + F.fixed(cable.target * pace.one) + " km at your own pace" : ""
                }
            }
        }
    }

    // ---- the top line
    Text1 { id: clock; x: art.edge; y: 30 * art.u; size: 46 * art.u; text: art.stage ? art.stage.clock : "" }
    Text1 {
        id: outside
        anchors { left: clock.right; leftMargin: 30 * art.u; baseline: clock.baseline }
        size: 34 * art.u; color: art.soft
        text: art.live.temp === undefined ? "" : F.unit(art.live.temp, 0, "\u00b0C") + (art.frost ? " \u00b7 ice is possible" : "")
    }
    Text1 {
        id: mode
        anchors { right: parent.right; rightMargin: art.edge; baseline: clock.baseline }
        size: 34 * art.u; color: art.soft
        text: art.stage ? F.word(art.stage.car, 838).replace(F.NONE, "") : ""
    }
    Item {                                        // the song, if the phone plays one through Android Auto. A little note, its title, who sings it
        id: music
        readonly property var now: art.stage ? art.stage.song || null : null
        readonly property real room: (mode.text ? mode.x - 40 * art.u : art.width - art.edge) - x - 34 * art.u
        visible: now !== null && !badge.visible && room > 200 * art.u
        x: outside.x + outside.width + 50 * art.u; y: 0; width: 34 * art.u + room; height: 100 * art.u
        Item {
            x: parent.width - 34 * art.u - title.width - singer.width; y: 40 * art.u
            Rectangle { x: 0; y: 24 * art.u; width: 13 * art.u; height: 10 * art.u; radius: height / 2; rotation: -18; color: art.soft }
            Rectangle { x: 10 * art.u; y: 2 * art.u; width: Math.max(1, 3 * art.u); height: 26 * art.u; color: art.soft }
            Rectangle { x: 10 * art.u; y: 5 * art.u; width: 13 * art.u; height: Math.max(1, 4 * art.u); rotation: 28; color: art.soft }
        }
        Text1 {
            id: title
            anchors { right: singer.left }
            y: clock.y + clock.baselineOffset - baselineOffset
            width: Math.min(implicitWidth, music.room - (singer.text ? Math.min(singer.implicitWidth, music.room * 0.4) : 0)); elide: Text.ElideRight
            size: 32 * art.u; text: music.now ? music.now.song || music.now.artist : ""
        }
        Text1 {
            id: singer
            anchors { right: parent.right }
            y: clock.y + clock.baselineOffset - baselineOffset
            width: Math.min(implicitWidth, music.room * 0.4); elide: Text.ElideRight
            size: 28 * art.u; color: art.soft; text: music.now && music.now.song && music.now.artist ? "   " + music.now.artist : ""
        }
    }
    Rectangle {                                   // one thing to say: won back in one go, or "plug me in"
        id: badge
        readonly property string word: !art.stage ? "" : art.stage.plug ? "Plug me in \u00b7 " + F.unit(art.live.soc, 0, "%") : art.stage.won && !art.cable ? "Won back in one go: " + art.stage.won : ""
        visible: word !== ""
        x: Math.max(outside.x + outside.width + 30 * art.u, (parent.width - width) / 2); y: 22 * art.u
        width: note.width + 48 * art.u; height: 62 * art.u; radius: height / 2
        color: art.stage && art.stage.plug ? art.petrol : art.back
        Text1 { id: note; anchors.centerIn: parent; size: 32 * art.u; text: parent.word }
    }

    // ---- the bottom line: this drive in numbers, only what this car says
    readonly property string cost: d.moved && stage ? F.costText(F.cost([{start: Date.now() / 1000, used: d.used, back: d.back, byengine: d.byengine, litres: d.litres !== undefined ? d.litres : d.enginesecs > 0 ? undefined : 0, soc0: d.soc0, starts: d.starts}], stage.prices)) : ""
    readonly property int came: cable && charge.steps.length ? charge.steps[charge.steps.length - 1][1] - charge.steps[0][1] : 0          // up to its highest %, also when it has ended
    readonly property var facts: cable ? [
        ["Came in", "+" + F.unit(came, 0, "%")],
        ["Enough for", past && past.pace ? F.about(came * past.pace.one, 0, "km") : F.NONE],
        ["At the cable", F.time(charge.secs)],
        ["Outside", F.unit(live.temp, 0, "\u00b0C")],
        charge.left ? ["The car itself says", F.time(charge.left * 60) + " left"] : null
    ].filter(function(x) { return x }) : [
        ["This drive", F.unit(d.km, 1, "km")],
        has.engine ? ["Electric", F.unit(F.electric(d), 0, "%")] : ["kWh per 100 km", d.used === undefined || F.per100(d) === undefined ? F.NONE : F.least(d, 0) + F.fixed(F.per100(d), 1)],
        ["Won back", d.back !== undefined ? F.least(d, 1) + F.unit(d.back, 1, "kWh") : F.unit(d.won, 1, "km")],
        has.engine ? ["Petrol", F.unit(d.litres, d.litres < 1 ? 2 : 1, "l")] : ["Heating and climate", F.splitNow(live).heat !== undefined ? F.about(F.splitNow(live).heat, 1, "kW") : F.unit(live.gauge, 0, "%")],
        has.both ? ["Without petrol", past && past.free ? T.freeText(past.free) : F.NONE] : null,
        cost && (broad || !has.both) ? ["Cost, about", cost] : null
    ].filter(function(x) { return x })
    Row {
        x: art.edge; y: 606 * art.u
        Repeater {
            model: art.facts.length
            Column {
                readonly property var fact: art.facts[index] || ["", ""]
                width: (art.width - 2 * art.edge) / art.facts.length
                Text1 { size: 24 * art.u; color: art.soft; text: parent.fact[0] }
                Text1 { size: (art.broad ? 40 : 32) * art.u; text: parent.fact[1] }
            }
        }
    }
}
