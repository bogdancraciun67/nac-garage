// The stage for a design (/opt/garage/designs/NAME): a picture over the whole screen, 1920 wide, without the car's two climate bands. A design only draws. It gets its
// values from here and can do nothing else; what the screen does is decided on this page:
//   tap          the back arrow and the climate bands, for eight seconds
//   reverse      black beside the camera's picture, as the car has it
//   another screen of the car, Android Auto, the camera          the bands are given back at once (Bands.qml)
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Car.js" as Car
import "Near.js" as Near

Item {
    id: stage
    property var garage: null
    property var reader: null
    signal back()
    // all values of the car (range, gear) all the time, and once a minute also the recorder's file with a column for each minute
    property bool columns: true
    property string want: columns ? "b" : "c"
    property int every: 1000

    // ---- what a design may use ----
    readonly property string design: garage ? garage.design : ""
    readonly property var has: garage ? garage.has : Car.NOTHING
    readonly property var live: reader ? reader.live : ({})
    readonly property var car: reader ? reader.car : ({})
    property var drive: ({})                      // this drive, a column a minute (drive.json)
    property var near: Near.empty()               // the last minutes, second by second
    property int tick: 0                          // counts the seconds that brought something new
    property var before: []                       // the last drives, newest first, with their columns
    readonly property var past: garage ? garage.past : null     // what is worked out from the kept drives (Past.qml): pace, reach, seasons, free, since, charges
    readonly property var prices: garage ? garage.prices : []
    readonly property bool plug: !!garage && garage.plug        // switched off with little in the battery and no cable in: a design says so itself
    readonly property string won: garage ? garage.won : ""      // what one long way of slowing down has just brought
    property var song: null                       // {song, artist, album, secs} while the phone plays music through Android Auto (reader/song.c), else null
    readonly property bool kw: live.kw !== undefined
    readonly property bool known: !!reader && reader.on && (kw || live.needle !== undefined)
    readonly property string silent: reader ? reader.silent : ""
    readonly property bool wide: !beside || bands.can           // the whole screen, or only its middle
    property string clock: ""
    // --------------------------------

    readonly property bool shown: !!garage && garage.shown && !!reader && reader.guarded
    readonly property bool beside: ScreenInfo.displayCategory === ScreenInfo.WHD                    // only the wide screen has bands beside the pages
    readonly property bool reverse: F.value(car, 439) === 1
    readonly property int side: beside ? (ScreenInfo.width - stage.width) / 2 : 0
    property bool menu: false
    property bool kept: false                     // what was collected before has been looked at
    property string heard: ""                     // the words of the last look for a song

    Component.onCompleted: time()
    function time() { clock = Qt.formatTime(new Date(), "hh:mm") }
    function second() {
        if (!shown) return
        if (!kept) {
            if (!live.drive || !known) return
            kept = true
            reader.read("/tmp/garage/near", function(text) { if (stage) stage.near = Near.unpack(text, stage.live, stage.kw, Date.now()) })
            return
        }
        if (Near.add(near, live, kw)) tick++
    }
    function keep() { if (kept && near.t.length && reader) reader.write("/tmp/garage/near", Near.pack(near, kw, Date.now())) }
    Component.onDestruction: keep()
    Connections { target: stage.reader; ignoreUnknownSignals: true; onLiveChanged: stage.second() }
    onReaderChanged: if (reader) months(F.lastMonths("", new Date()).slice(0, 2))
    function months(keys) {                       // pale in the background, so two months have to do
        if (!keys.length || before.length >= 2) return
        reader.read("/opt/garage/data/drives-" + keys[0] + ".csv", function(text) {
            if (!stage) return
            stage.before = stage.before.concat(F.drives(text, true).filter(function(d) { return d.km > 1 && d.secs > 300 })).slice(0, 2)
            stage.months(keys.slice(1))
        })
    }
    Timer { interval: 60000; repeat: true; running: stage.shown; onTriggered: { stage.columns = true; stage.time() } }
    Timer { interval: 10000; repeat: true; running: stage.shown; onTriggered: stage.time() }
    Timer {
        interval: 3000; repeat: true; triggeredOnStart: true; running: stage.shown
        onTriggered: stage.reader.read("/tmp/garage/song", function(text) {
            if (!stage || text === stage.heard) return
            stage.heard = text
            var x = null
            try { x = JSON.parse(text) } catch (e) { }
            stage.song = x && x.on === 1 && (x.song || x.artist) ? x : null
        })
    }
    Timer {                                       // the file is there a second or two after it was asked for
        property int tries: 0
        interval: 1000; repeat: true; running: stage.shown && stage.columns
        onRunningChanged: tries = 0
        onTriggered: {
            var now = ++tries
            stage.reader.json("/tmp/garage/drive.json", function(x) {
                if (!stage || !stage.columns) return
                var there = x && x.secs !== undefined && stage.live.drive && Math.abs(x.secs - stage.live.drive.secs) < 10
                if (there) stage.drive = x
                if (there || now >= 8) stage.columns = false
            })
        }
    }
    onShownChanged: if (shown) { time(); columns = true } else { menu = false; keep() }

    Bands { id: bands; reader: stage.reader; wide: stage.shown && stage.beside; over: stage.menu && !stage.reverse }

    Item {
        id: whole
        x: stage.wide ? -stage.side : 0
        width: stage.wide ? stage.width + 2 * stage.side : stage.width
        height: stage.height
        Rectangle { anchors.fill: parent; color: "black" }
        Loader {
            id: art
            anchors.fill: parent
            source: stage.design ? Qt.resolvedUrl("../designs/" + stage.design + "/Main.qml") : ""
            onLoaded: item.stage = stage
            onStatusChanged: if (status === Loader.Error) gone.start()
        }
        Repeater {                                // reverse: the camera stands in the middle, and nothing else beside it
            model: 2
            Rectangle { visible: stage.reverse && stage.wide && stage.side > 0; x: index ? whole.width - width : 0; width: stage.side; height: whole.height; color: "black" }
        }
        MouseArea { anchors.fill: parent; onClicked: { stage.menu = !stage.menu; hint.visible = false } }
    }
    Timer { id: gone; interval: 1; onTriggered: stage.garage.broken(stage.design) }       // not from within its own handler
    Timer { interval: 8000; running: stage.menu; onTriggered: stage.menu = false }

    Item {                                        // after a tap: as on every other page
        visible: stage.menu
        width: parent.width; height: Style.ambiance.fcb_header_height
        Rectangle { anchors.fill: parent; color: "black"; opacity: 0.82 }
        BackButton {
            id: arrow
            width: ScreenInfo.dpiPx(80); height: parent.height
            onClicked: stage.back()
            VerticalSeparator { anchors.right: parent.right; visible: !arrow.pressed }
        }
        Text1 {
            anchors { left: arrow.right; leftMargin: Style.ambiance.global_margin_4; verticalCenter: parent.verticalCenter }
            size: Style.ambiance.global_header_font_size
            text: "Garage"
        }
        Text1 {
            anchors { right: parent.right; rightMargin: Style.ambiance.global_margin_4; verticalCenter: parent.verticalCenter }
            size: ScreenInfo.dpiPx(18)
            color: Style.ambiance.color_info
            text: stage.beside && !stage.wide ? "The whole width needs the mod \u201cTrue Fullscreen\u201d" : "Tap for the whole picture again"
        }
    }
    Text1 {
        id: hint
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: ScreenInfo.dpiPx(6) }
        size: ScreenInfo.dpiPx(16)
        color: Style.ambiance.color_info
        text: "Tap for the way back and the climate"
        Timer { interval: 6000; running: hint.visible && stage.shown; onTriggered: hint.visible = false }
    }
}
