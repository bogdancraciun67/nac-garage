// What the pages work out from the kept drives (Trips.js). The files are read once, month by month with a pause between them, so that the pages stay quick.
import QtQuick 2.0
import "Format.js" as F
import "Trips.js" as T

Item {
    id: past
    property var reader: null
    property var has: null
    property var drives: []                       // of the last thirteen months, the newest first
    property var charges: []                      // the times at the cable, the newest first
    property var keys: []                         // months still to be read
    property var now: new Date()
    property bool ready: false
    readonly property var live: reader ? reader.live : ({})
    readonly property bool battery: !!has && has.battery
    readonly property var pace: battery ? T.pace(drives) : undefined
    readonly property var reach: T.reach(pace, live.soc)
    readonly property var seasons: battery && ready ? T.seasons(drives, [-10, 0, 10, 20, 30]) : []
    property real from: 0                         // recording was switched on again then: what was driven before that, nobody knows
    readonly property bool recorded: live.record !== 0
    readonly property var whole: ready && recorded ? drives.filter(function(d) { return d.start >= past.from }) : []         // without a hole up to now
    readonly property var kept: !!has && has.both ? T.petrolFree(whole, now) : undefined
    readonly property var free: T.freeNow(kept, live)                                      // days without petrol
    readonly property var since: T.sinceLast(whole, live, now)                              // what came into the battery since the last drive
    readonly property real one: battery ? T.onePercent(drives, has.percent) : 0             // kWh in 1 % of the battery

    function begin() {
        if (!reader || !battery) return
        drives = []; ready = false; now = new Date()
        reader.read("/opt/garage/data/settings.txt", function(text) { if (!past) return; var m = /(?:^|\n)from=(\d+)/.exec(text); past.from = m ? Number(m[1]) : 0 })
        reader.read("/opt/garage/data/charges.csv", function(text) { if (!past) return; past.charges = T.charges(text) })
        reader.read("/opt/garage/data/months.csv", function(text) { if (!past) return; past.keys = F.lastMonths(text, new Date()).slice(0, 13); next.restart() })
    }
    onReaderChanged: begin()
    onBatteryChanged: begin()
    Timer {
        id: next
        interval: 150
        onTriggered: {
            if (!past.keys.length) { past.ready = true; return }
            var key = past.keys[0]
            past.keys = past.keys.slice(1)
            past.reader.read("/opt/garage/data/drives-" + key + ".csv", function(text) {
                if (!past) return
                past.drives = past.drives.concat(F.drives(text))
                next.restart()
            })
        }
    }
    property real secs: 0
    onLiveChanged: {                              // a drive has ended, or a day: read again
        var s = live.drive ? live.drive.secs : 0
        if (ready && (s < secs || new Date().getDate() !== now.getDate())) begin()
        secs = s
    }
}
