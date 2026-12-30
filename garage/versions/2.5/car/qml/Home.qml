// Garage's start page. Loaded by the tile on the car's Applications page, unloaded on close.
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Mods.js" as M
import "Car.js" as Car
import "Trips.js" as T

Item {
    id: garage
    signal closeRequested()
    property bool shown: true                     // set by the tile's page: false while the car shows another screen
    property var conf: ({})
    readonly property var has: Car.of(conf)       // what drives this car and what belongs to it; all pages ask here
    property var mods: []
    property var prices: []                       // one entry for each day a price began, see Format.js
    property var question: []                     // changed mods of this start that nobody said yes to yet
    property var news: null                       // what happened since Garage was open the last time (Mods.js), told once
    property string fault: ""                     // a page of Garage that cannot be opened
    property real massageAt: 0
    property bool read: false                     // garage.conf was read: only then it is clear which tiles there are
    property string design: ""                    // the design that is on the stage (Stage.qml)
    readonly property string design_: sub.item && sub.item.design !== undefined ? design : ""         // ... while it is there: then it says by itself what there is to say
    property string first: ""                     // the design that opens together with Garage, or "live": the page Live
    readonly property string warning: !reader.guarded ? "Garage's guard is not running. Please restart the NAC." :
                                      !reader.recorder ? "The drive recorder is not running. If it stays like this, restart the NAC." :
                                      reader.full ? "Drives can't be saved at the moment: no room on the NAC." : ""
    readonly property string won: T.wonNews(reader.live)                                   // a long way of slowing down: what came back
    property bool noted: false                    // "Plug me in" was read
    readonly property bool asks: reader.live.remind !== undefined
    readonly property bool plug: asks && !noted
    onAsksChanged: if (!asks) noted = false       // the next time it is said again
    function part(name) { return conf[name] === "on" }       // the parts of garage.conf: sport, settings, switches, adjust, designs, break

    Component.onCompleted: {
        reader.read("/opt/garage/garage.conf", function(text) {
            var c = {}
            text.split("\n").forEach(function(line) {
                var w = line.trim().split("=")
                if (w.length === 2 && line[0] !== "#") c[w[0]] = w[1]
            })
            garage.conf = c
            garage.read = true
            readPrices()
            begin()
        })
        readMods()
        reader.read("/tmp/garage/ask", function(text) { garage.question = M.asked(text) })
        reader.read("/opt/garage/state/news", function(text) { garage.news = M.news(text) })
    }
    function readMods() { reader.json("/tmp/garage/mods.json", function(x) { if (x) garage.mods = x }) }
    function readPrices() { reader.read("/opt/garage/data/prices.csv", function(text) { garage.prices = F.prices(text, garage.conf) }) }

    // The car's own massage screen: leave a mark, then open the car's Amplify page, which reads it and goes on to that screen.
    function massage(seat) {
        if (Date.now() - massageAt < 5000) return // a second tap would leave a second mark
        massageAt = Date.now()
        reader.write("/tmp/garage/open-massage", seat + " " + massageAt, function() { if (nac.item) nac.item.amplify() })
    }
    function open(page) {
        if (page === "energy" || page === "trip") { if (nac.item) nac.item[page]() }
        else sub.source = page + ".qml"
    }
    // The design that was chosen on the page "Designs", or Live as chosen on "Settings", opens by itself. If it did not get as far as its first picture the last time, it does not: then the
    // start page is there.
    function begin() {
        reader.read("/opt/garage/state/design", function(text) {
            var name = text.trim()
            if (name === "live" ? has.known : name && part("designs")) reader.read("/tmp/garage/designs", function(whole) {
                if (name !== "live" && whole.split("\n").indexOf(name) < 0) return       // a damaged one, or one that was taken away, is not in this list
                garage.first = name
                reader.read("/tmp/garage/opening", function(unfinished) {
                    if (unfinished.trim() === "" && !garage.question.length && !garage.news && sub.status === Loader.Null) garage.show(name)
                })
            })
        })
    }
    function show(name) {
        reader.write("/tmp/garage/opening", name + "\n")
        if (name !== "live") design = name
        sub.source = name === "live" ? "Live.qml" : "Stage.qml"
        opened.restart()
    }
    Timer { id: opened; interval: 5000; onTriggered: reader.write("/tmp/garage/opening", "") }
    onCloseRequested: if (opened.running) reader.write("/tmp/garage/opening", "")         // left at once: that was no fault
    function broken(page) {                       // said here, and noted for the laptop's "status"
        sub.source = ""
        fault = page
        reader.write("/tmp/garage/broken", page + "\n")
    }

    // Two minutes behind another screen: close, so that nothing of Garage stays in memory.
    Timer { interval: 120000; running: !garage.shown; onTriggered: garage.closeRequested() }
    Loader { id: nac; source: "Nac.qml" }
    Reader {
        id: reader
        running: garage.shown
        want: sub.item ? sub.item.want : "c"
        every: sub.item ? sub.item.every : 2000
    }

    property alias past: older
    Past { id: older; reader: garage.read ? reader : null; has: garage.has }                  // what the pages work out from the kept drives

    Page {
        anchors.fill: parent
        visible: sub.status !== Loader.Ready
        title: "Garage"
        taken: garage.taken
        note: garage.read && !garage.warning && !garage.won ? garage.has.name : ""
        onBack: garage.closeRequested()

        Grid {
            id: grid
            visible: garage.read
            anchors { fill: parent; topMargin: ScreenInfo.dpiPx(8); bottomMargin: ScreenInfo.dpiPx(8) }
            columns: Math.max(garage.part("designs") || garage.has.known ? 5 : 4, Math.ceil(visibleChildren.length / 2))        // two rows, however many tiles there are
            property int w: width / columns         // whole pixels: otherwise the thin line under an icon may be lost
            property int h: height / 2
            Tile {
                visible: garage.has.known
                width: grid.w; height: grid.h; icon: "car"; text: "My car"; onTapped: garage.open("MyCar")
                property string level: garage.has.battery ? F.percent(reader.live) : F.unit(F.value(reader.car, 487), 0, "%")       // of the battery, or of the tank
                property var range: F.value(reader.car, garage.has.battery ? 346 : 755)
                value: level === F.NONE ? "" : level + (range === undefined ? "" : " \u00b7 " + F.unit(range, 0, "km"))
            }
            Tile {
                visible: garage.has.known
                width: grid.w; height: grid.h; icon: "live"; text: "Live"; onTapped: garage.show("live")
                readonly property var now: reader.on && (reader.live.kw !== undefined || reader.live.needle !== undefined || F.fuelOnly(reader.live) && reader.live.lh !== undefined) ? F.powerNow(reader.live, garage.has.scale) : null
                value: now ? now.text + " " + now.unit : ""
            }
            Tile {
                visible: garage.has.known
                width: grid.w; height: grid.h; icon: "drives"; text: "Drives"; onTapped: garage.open("Drives")
                property var drive: reader.live.drive
                value: reader.live.record === 0 ? "not recorded" : !drive || !drive.moved ? (older.free && older.free.days ? T.freeText(older.free) + ", no petrol" : "") : (garage.has.climate ? F.per100(drive) !== undefined : garage.has.both && F.allElectric(drive)) ? F.perText(drive, "kWh/100 km") : garage.has.battery ? (drive.back !== undefined ? F.least(drive, 1) + F.unit(drive.back, 1, "kWh won back") : F.unit(drive.won, 1, "km won back").replace(F.NONE, "")) :
                       drive.litres !== undefined && drive.km > 1 ? F.unit(100 * drive.litres / drive.km, 1, "l/100 km") : ""
            }
            Tile {
                width: grid.w; height: grid.h; icon: "bolt"; text: "12 V & alerts"; onTapped: garage.open("Health")
                property var volt: F.value(reader.car, 399)
                value: volt === undefined ? "" : F.unit(volt, 1, "V")
            }
            Tile {
                width: grid.w; height: grid.h; icon: "mods"; text: "Mods"; onTapped: garage.open("Mods")
                value: garage.mods.length ? M.running(garage.mods) + " on" : ""
            }
            Tile { width: grid.w; height: grid.h; visible: garage.part("designs") && garage.has.known; icon: "designs"; text: "Designs"; value: garage.first && garage.first !== "live" ? garage.first.charAt(0).toUpperCase() + garage.first.slice(1) : ""; onTapped: garage.open("Designs") }
            Tile { width: grid.w; height: grid.h; visible: garage.has.massage; icon: "seat_left"; text: "Massage"; value: "driver"; onTapped: garage.massage("driver") }
            Tile { width: grid.w; height: grid.h; visible: garage.has.massage; icon: "seat_right"; text: "Massage"; value: "passenger"; onTapped: garage.massage("passenger") }
            Tile { width: grid.w; height: grid.h; icon: "garage"; text: "About"; onTapped: garage.open("About") }
            Tile { width: grid.w; height: grid.h; visible: garage.part("settings"); icon: "settings"; text: "Settings"; onTapped: garage.open("Settings") }
            Tile { width: grid.w; height: grid.h; visible: garage.part("sport"); icon: "sport"; text: "Sport"; onTapped: garage.open("Sport") }
            Tile { width: grid.w; height: grid.h; visible: garage.part("break"); icon: "break"; text: "Break"; onTapped: garage.open("Break") }
            // the car's own screens; beside the two massage tiles there is no room for them, they stay within reach on the page "My car". The electric car's trip computer has nothing to add (the page "Trips" has its numbers), so there is no way to it
            Tile { width: grid.w; height: grid.h; visible: garage.has.battery && !(garage.has.massage && garage.part("settings")); icon: "image://ambiance/PP_secondary/Hybride"; text: "Energy"; onTapped: garage.open("energy") }
            Tile { width: grid.w; height: grid.h; visible: !garage.has.climate && !(garage.has.massage && garage.part("sport")); icon: "image://ambiance/PP_secondary/ODB"; text: "Trip computer"; onTapped: garage.open("trip") }
        }
        Text1 {                                   // the safe way when nobody knows what drives this car
            visible: garage.read && !garage.has.known
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: ScreenInfo.dpiPx(10) }
            size: ScreenInfo.dpiPx(17)
            color: Style.ambiance.color_orange
            text: "Garage does not know what drives this car. My car and Drives stay away; drives are kept all the same."
        }
        Sheet {                                   // after a restart with a change: is it good?
            id: keep
            property bool done: false
            visible: garage.question.length > 0
            title: done ? "Done" : garage.question.length > 1 ? "Keep these changes?" : "Keep this change?"
            text: done ? said : garage.question.join("\n") + "\nIt counts since this start of the NAC. Without an answer everything is as before from the next start on."
            buttons: done ? ["Close"] : ["Keep", "Take back", "Later"]
            property string said
            onChosen: {
                if (done || number === 2) { garage.question = []; return }
                busy = true; warning = ""
                reader.ask(number ? "undo" : "keep", number ? 130 : 15, function(ok, text) {
                    keep.busy = false
                    if (!ok) keep.warning = text
                    else if (number === 0) garage.question = []
                    else { keep.said = text; keep.done = true; garage.readMods() }
                })
            }
        }
        Sheet {                                   // what happened while nobody looked
            visible: garage.news !== null && garage.question.length === 0
            title: garage.news ? garage.news.title : ""
            text: garage.news ? garage.news.text : ""
            buttons: garage.news && garage.news.mods ? ["Mods", "Close"] : ["Close"]
            onChosen: {
                var mods = garage.news.mods && number === 0
                garage.news = null
                reader.write("/tmp/garage/request", Date.now() + " told end\n")        // nobody waits for the answer: if it is lost, it is told once more
                if (mods) garage.open("Mods")
            }
        }
        Sheet {
            visible: garage.fault !== ""
            title: "This page can't be opened"
            text: "The rest of Garage works. Installing Garage again brings the page back."
            buttons: ["Close"]
            onChosen: garage.fault = ""
        }
    }

    Loader {
        id: sub
        anchors.fill: parent
        onStatusChanged: if (status === Loader.Error) garage.broken(String(source).replace(/^.*\//, ""))
        onLoaded: { item.garage = garage; item.reader = reader }
    }
    Connections { target: sub.item; ignoreUnknownSignals: true; onBack: sub.source = "" }
    // in the header, over whichever page is open: the battery, and what there is to say
    readonly property real taken: battery.visible ? battery.width + ScreenInfo.dpiPx(24) : 0
    Level {
        id: battery
        objectName: "battery level"
        anchors { right: parent.right; rightMargin: Style.ambiance.global_margin_4 }
        height: Style.ambiance.fcb_header_height
        visible: garage.read && garage.has.battery && garage.design_ === "" && !(sub.item && sub.item.level === true)
        live: reader.live
        range: F.value(reader.car, 346)
    }
    Text1 {
        anchors { right: parent.right; rightMargin: Style.ambiance.global_margin_4 + garage.taken }
        height: Style.ambiance.fcb_header_height
        width: parent.width * 0.42                // the longest title, "12 V & alerts", needs the rest
        horizontalAlignment: Text.AlignRight
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.WordWrap
        maximumLineCount: 2
        elide: Text.ElideRight
        size: ScreenInfo.dpiPx(18)
        color: garage.warning ? Style.ambiance.color_orange : Style.ambiance.color_charge
        text: garage.warning ? garage.warning : garage.won ? "Won back in one go: " + garage.won : ""
        visible: text !== "" && garage.design_ === ""
    }
    Sheet {                                       // switched off with less in the battery than the owner's limit, and no cable in: the recorder decides it (reader/moments.h)
        visible: garage.plug && garage.design_ === ""
        anchors.topMargin: Style.ambiance.fcb_header_height
        title: "Plug me in"
        text: "Battery " + F.unit(reader.live.soc, 0, "%") + (F.value(reader.car, 346) === undefined ? "" : ", enough for " + F.unit(F.value(reader.car, 346), 0, "km")) + ".\nYou get this below " + reader.live.remind + " %, see Settings."
        buttons: ["OK"]
        onChosen: garage.noted = true
    }
}
