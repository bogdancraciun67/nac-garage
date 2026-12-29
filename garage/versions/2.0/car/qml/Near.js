.pragma library
// The last minutes of the drive, second by second, for the designs. The recorder keeps one column a minute; what is finer than that is collected here
// while a design is open: t = seconds since the drive began, v = the value (kW, or % of the drive power), e = 1 while the petrol engine runs.
var MOST = 900                                    // 15 minutes of seconds
function empty() { return {t: [], v: [], e: []} }
function add(near, live, kw) {                    // -> true if something was added
    var d = live.drive, v = kw ? live.kw : live.needle
    if (!d || v === undefined) return false
    var n = near.t.length, t = d.secs
    if (n && t < near.t[n - 1]) near.t.length = near.v.length = near.e.length = n = 0     // another drive has begun
    if (n && t < near.t[n - 1] + 0.5) return false
    near.t.push(t); near.v.push(v); near.e.push(live.engine ? 1 : 0)
    if (n >= MOST + 60) { near.t.splice(0, 60); near.v.splice(0, 60); near.e.splice(0, 60) }
    return true
}
function pack(near, kw, at) { return JSON.stringify({at: at, kw: !!kw, t: near.t.map(Math.round), v: near.v.map(function(x) { return Math.round(10 * x) / 10 }), e: near.e}) }
// What was kept when the design was closed (at: the NAC's clock then), only if it belongs to this drive: since then as much time has gone by as this drive has gone on. A drive ends
// after ten minutes of standing, and a short stop with the ignition off does not count in its seconds: so up to ten minutes may be missing.
function unpack(text, live, kw, now) {
    var x
    try { x = JSON.parse(text) } catch (e) { }
    var n = x && x.t && x.v && x.e ? x.t.length : 0
    if (!n || x.kw !== !!kw || x.v.length !== n || x.e.length !== n || !live.drive || x.t[n - 1] > live.drive.secs + 1) return empty()
    var gone = (now - x.at) / 1000 - (live.drive.secs - x.t[n - 1])
    if (!(gone > -60 && gone < 590)) return empty()
    return {t: x.t, v: x.v, e: x.e}
}
