.pragma library
.import "Format.js" as F
// What Garage works out from the kept drives and from the time at the cable. The car says none of it, so the pages show it with "\u2248" (days and km are counted).
// drives = F.drives(...): the newest first. Not enough to go by: undefined, and the page shows "--".
var DAY = 86400000
function dayAt(d, secs) { var c = F.clock({start: d.start + secs, zone: d.zone}); return Math.round(Date.UTC(c.getUTCFullYear(), c.getUTCMonth(), c.getUTCDate()) / DAY) }
function today(now) { return Math.round(Date.UTC(now.getFullYear(), now.getMonth(), now.getDate()) / DAY) }
function ran(d) { return d.enginesecs > 0 || d.litres > 0 }                       // the petrol engine, in this drive

// ---- days without petrol (hybrid) ----
// The day the engine ran the last time is 0, the next one is 1. all: it never ran in the kept drives, so it may be more. best: the longest so far
function petrolFree(drives, now) {
    if (!drives.length) return undefined
    var out = {days: 0, km: 0, all: false, best: 0}, before = dayAt(drives[drives.length - 1], 0) - 1, i
    for (i = drives.length - 1; i >= 0; i--) if (ran(drives[i])) { out.best = Math.max(out.best, dayAt(drives[i], 0) - before - 1); before = dayAt(drives[i], drives[i].secs) }
    for (i = 0; i < drives.length && !ran(drives[i]); i++) out.km += drives[i].km
    out.all = i === drives.length
    out.days = Math.max(0, today(now) - before)
    out.best = Math.max(out.best, out.days)
    return out
}
function freeNow(free, live) {                    // the same, with the drive that is under way
    var d = live && live.drive || {}
    if (!free) return undefined
    if (live && live.engine === 1 || d.enginesecs > 0) return {days: 0, km: 0, all: false, best: free.best}
    return {days: free.days, km: free.km + (d.moved ? d.km || 0 : 0), all: free.all, best: free.best}
}
function days(n) { return n + (n === 1 ? " day" : " days") }
function freeText(free) { return (free.all && free.days ? "\u2265 " : "") + days(free.days) }

// ---- how far one % of the battery takes you ----
function clean(d) { return !ran(d) && d.km >= 2 && d.soc0 !== undefined && d.soc1 !== undefined && d.soc0 - d.soc1 >= 3 }       // whole %, so not from too few of them
function pace(drives) {                           // {one: km for 1 %, off: how much the drives differ, km: from how many} of the last 100 km
    var km = 0, pct = 0, list = [], i, v = 0
    for (i = 0; i < drives.length && km < 100; i++) if (clean(drives[i])) { list.push(drives[i]); km += drives[i].km; pct += drives[i].soc0 - drives[i].soc1 }
    if (km < 20 || pct < 10) return undefined
    var one = km / pct
    list.forEach(function(d) { var p = d.soc0 - d.soc1; v += p / pct * Math.pow(d.km / p - one, 2) })
    return {one: one, off: Math.max(0.04, Math.min(0.2, Math.sqrt(v) / one)), km: km}
}
function reach(p, soc) { return !p || soc === undefined ? undefined : [Math.floor(soc * p.one * (1 - p.off)), Math.ceil(soc * p.one * (1 + p.off))] }       // from .. to km

// ---- winter and summer ----
// How far an electric car usually gets, as a part of what it does in mild weather: about 60 % at -12 degrees, 74 % at 0, all of it at 21 (Geotab, 14 million drives of 116
// kinds of cars, geotab.com/blog/ev-heat-pump-range-efficiency). In between a straight line. It only stands in for temperatures at which this car has not been driven yet.
var USUAL = [[-12, 0.60], [0, 0.74], [21, 1]]
function usual(temp) {
    if (temp >= 21) return 1
    var a = USUAL[temp < 0 ? 0 : 1], b = USUAL[temp < 0 ? 1 : 2]
    return Math.max(0.5, a[1] + (b[1] - a[1]) * (temp - a[0]) / (b[0] - a[0]))
}
function seasons(drives, temps) {                 // [{temp, km: of a full battery, own: from drives at about that temperature}], [] = not enough to go by
    var km = 0, pct = 0, mild = 0, some = drives.filter(function(d) { return clean(d) && d.temp !== undefined })
    some.forEach(function(d) { var p = d.soc0 - d.soc1; km += d.km; pct += p; mild += d.km / usual(d.temp) })
    if (km < 20 || pct < 10) return []
    return temps.map(function(temp) {
        var k = 0, p = 0
        some.forEach(function(d) { if (Math.abs(d.temp - temp) <= 5) { k += d.km; p += d.soc0 - d.soc1 } })
        var own = k >= 30 && p >= 20
        return {temp: temp, km: Math.round(own ? 100 * k / p : 100 * mild / pct * usual(temp)), own: own}
    })
}

// ---- won back on one long way of slowing down (live.stretch of the recorder) ----
function wonText(s) { return [F.unit(s.kwh, 2, "kWh"), F.unit(s.km, 1, "km")].filter(function(x) { return x !== F.NONE }).join(" \u00b7 ") }
function wonNews(live) { var s = live && live.stretch; return s && s.ago < 45 ? wonText(s) : "" }        // while it lasts, and for a moment after it

// ---- at the cable ----
function charges(text) {                          // charges.csv, the newest first
    var all = []
    text.split("\n").forEach(function(line) {
        var w = line.split(";")
        if (line[0] === "#" || w.length < 7 || !Number(w[0])) return
        var steps = w[6].split(",").map(function(x) { return x.split(":").map(Number) })
        if (steps.every(function(x) { return x.length === 2 && !isNaN(x[0] + x[1]) }) && steps[steps.length - 1][1] === Number(w[3]))     // the last one tells whether the line is whole
            all.push({start: Number(w[0]), secs: Number(w[1]), soc0: Number(w[2]), soc1: Number(w[3]), temp: w[4] === "" ? undefined : Number(w[4]), kw: Number(w[5]) || undefined, steps: steps})
    })
    return all.reverse().slice(0, 100)
}
function onePercent(drives, otherwise) {          // kWh in 1 % of the battery: from this car's own drives, else the known size
    var kwh = 0, pct = 0
    drives.forEach(function(d) { if (clean(d) && d.from === "power" && d.soc0 - d.soc1 >= 5) { kwh += F.net(d); pct += d.soc0 - d.soc1 } })
    return pct >= 30 ? kwh / pct : otherwise
}
function rateAt(steps, k) {                       // % a minute up to step k. The first % was met somewhere in its middle, so it does not count
    var i = k - 1
    while (i > 1 && steps[k][0] - steps[i][0] < 120) i--
    return i < 1 || steps[k][0] <= steps[i][0] ? undefined : 60 * (steps[k][1] - steps[i][1]) / (steps[k][0] - steps[i][0])
}
function placeOf(steps, soc) { for (var i = 0; i < steps.length; i++) if (steps[i][1] >= soc) return i; return -1 }
// {from, now, rate: % a minute, kw, minutes until target, least: it slows down by an amount nobody knows yet, own: as this car did it before}
function charging(c, one, older, target) {
    var s = c.steps, n = s.length, out = {from: s[0][1], now: s[n - 1][1]}, rate = c.on && n > 2 ? rateAt(s, n - 1) : undefined
    if (!rate) return out
    var wait = Math.max(0, c.secs - s[n - 1][0]) / 60
    if (wait * rate > 1) rate = 1 / wait          // the next % is late: it charges more slowly by now
    out.rate = rate
    if (one) out.kw = 60 * rate * one
    if (out.now >= target) { out.minutes = 0; return out }
    var alike = []
    ;(older || []).forEach(function(o) {
        if (alike.length >= 5) return             // the five newest ones that were like this
        var a = placeOf(o.steps, out.now), b = placeOf(o.steps, target), r = a > 1 && b > a ? rateAt(o.steps, a) : undefined
        if (r && r / rate < 1.6 && rate / r < 1.6) alike.push((o.steps[b][0] - o.steps[a][0]) / 60 * r / rate)
    })
    out.own = alike.length > 0
    if (out.own) { alike.sort(function(a, b) { return a - b }); out.minutes = Math.max(0, alike[Math.floor(alike.length / 2)] - wait) }
    else { out.minutes = Math.max(0, (target - out.now) / rate - wait); out.least = one ? out.kw > 15 : rate > 0.5 }       // a fast charger gives less and less
    return out
}
// how long still, in words: "80 % in \u2248 25 min", "Full", or undefined while nobody knows
function until(plan, target) { return plan.minutes === undefined ? undefined : plan.now >= 100 ? "Full" : target + " % in " + (plan.least ? "\u2265 " : "\u2248 ") + F.time(Math.max(1, plan.minutes) * 60) }
function sinceLast(drives, live, now) {           // {was, plus, night}: what came into the battery while the car stood
    var d = drives[0]
    if (!d || d.soc1 === undefined || live.soc === undefined || live.drive && live.drive.moved) return undefined
    return {was: d.soc1, plus: live.soc - d.soc1, night: dayAt(d, d.secs) === today(now) - 1 && now.getHours() < 12}
}
