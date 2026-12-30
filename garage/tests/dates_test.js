// dates_test.js - tests car/qml/Dates.js (papers and their reminders) with node, without the NAC.
const fs = require("fs"), path = require("path"), vm = require("vm")
process.env.TZ = "Europe/Bucharest"
const box = {}
vm.runInNewContext(fs.readFileSync(path.join(__dirname, "..", "car", "qml", "Dates.js"), "utf8").replace(/^\.pragma.*$/m, ""), box)
const D = box
let checks = 0, bad = 0
function ok(name, got, want) {
    checks++
    got = JSON.stringify(got); want = JSON.stringify(want === undefined ? true : want)
    if (got !== want) { bad++; console.log(`FAIL  ${name}: ${got} instead of ${want}`) }
}
const at = (y, m, d, h) => new Date(y, m - 1, d, h === undefined ? 12 : h)
const NOW = at(2027, 1, 10)
const paper = (kind, last, more) => Object.assign({id: 1, kind, name: "", first: D.parse("2026-01-29"), last: D.parse(last), km0: null, km1: null, seen: "", seenKm: ""}, more)
const inDays = (n, more) => paper("rca", D.iso(D.addDays(D.today(NOW), n)), more)

// ---- days
ok("a day that exists", [D.parse("2027-01-28"), D.parse("2028-02-29"), D.parse("2027-02-29"), D.parse("2027-13-01"), D.parse("2027-04-31"), D.parse("1999-01-01"), D.parse("")].map(x => !!x), [true, true, false, false, false, false, false])
ok("a month is added: 31 January gives the last of February", [D.addMonths(D.parse("2027-01-31"), 1), D.addMonths(D.parse("2028-01-31"), 1), D.addMonths(D.parse("2027-11-15"), 3)].map(D.iso), ["2027-02-28", "2028-02-29", "2028-02-15"])
const night = [D.left(paper("rca", "2027-03-29"), at(2027, 3, 27, 23)), D.left(paper("rca", "2027-03-29"), at(2027, 3, 28, 1)), D.left(paper("rca", "2027-04-20"), at(2027, 3, 20))]
ok("the night summer time begins: still whole days", night, [2, 1, 31])
ok("on the last day: 0, the day after: -1", [D.left(paper("rca", "2027-01-10"), NOW), D.left(paper("rca", "2027-01-09"), NOW)], [0, -1])

// ---- the table of days, each border
const steps = [31, 30, 24, 23, 17, 16, 10, 9, 8, 7, 1, 0, -1, -7, -8, -14, -15].map(n => D.step(inDays(n), NOW))
ok("days: every border", steps, ["", "w30", "w30", "w23", "w23", "w16", "w16", "w9", "w9", "d7", "d1", "d0", "x1", "x7", "xw2", "xw2", "xw3"])
const short_ = n => paper("vignette", D.iso(D.addDays(D.today(NOW), n)), {first: D.addDays(D.today(NOW), n - 9)})
ok("a paper of up to 31 days: only from 3 days before", [9, 4, 3, 1, 0, -1].map(n => D.step(short_(n), NOW)), ["", "", "d3", "d1", "d0", "x1"])
ok("a paper of 32 days is not short", D.step(paper("vignette", D.iso(D.addDays(D.today(NOW), 30)), {first: D.addDays(D.today(NOW), -1)}), NOW), "w30")

// ---- the table of km, each border
const atKm = left => D.kmStep({km1: 57000}, 57000 - left)
ok("km: every border", [1001, 1000, 501, 500, 101, 100, 0, -1, -500, -501, -1000, -1001].map(atKm), ["", "k1000", "k1000", "k500", "k500", "k100", "k100", "kx0", "kx0", "kx500", "kx500", "kx1000"])
ok("km: unknown distance", D.kmStep({km1: 57000}, undefined), "")

// ---- order of the steps, a step that was missed, a clock that is behind
const order = ["w30", "w23", "w16", "w9", "d7", "d0", "x1", "x7", "xw2", "xw3"].map(D.rank), kms = ["k1000", "k500", "k100", "kx0", "kx500"].map(D.rank)
ok("steps of days rise", order.every((r, i) => !i || r > order[i - 1]))
ok("steps of km rise", kms.every((r, i) => !i || r > kms[i - 1]))
ok("missed: from w30 to 5 days before, said once", D.due([inDays(5, {seen: "w30"})], NOW).map(x => x.date), ["d5"])
ok("said: not again the same day", D.due([inDays(5, {seen: "d5"})], NOW), [])
ok("the next day it is said again", D.due([inDays(4, {seen: "d5"})], NOW).map(x => x.date), ["d4"])
ok("the clock is behind: nothing older comes back", D.due([inDays(9, {seen: "d5"})], NOW), [])
ok("orange also when it was said", D.orange(inDays(5, {seen: "d5"}), NOW), true)
ok("said by a clock that ran ahead: it does not count", ["x1", "xw40", "d0"].map(s => D.due([inDays(20, {seen: s})], NOW).map(x => x.date)), [["w23"], ["w23"], ["w23"]])
ok("a paper that has run out stays quiet between its weeks", D.due([inDays(-20, {seen: "xw3"})], NOW), [])

// ---- a clock in 1970, date and km together
const old = at(1970, 1, 1), both = paper("other", "2027-01-12", {name: "Turn_the_tyres", first: D.parse("2026-06-01"), km0: 47000, km1: 57000})
ok("1970: no days, no reminder by date", [D.left(inDays(1), old), D.step(inDays(1), old), D.due([inDays(1)], old), D.next([inDays(1)], old).text], [null, "", [], ""])
ok("1970: km still counts", D.due([both], old, 56600).map(x => [x.date, x.km]), [["", "k500"]])
ok("date and km due together", D.due([both], NOW, 56950).map(x => [x.date, x.km]), [["d2", "k100"]])
ok("date and km in words", D.sentence(D.due([both], NOW, 56950)[0], NOW, 56950), "Turn the tyres is due in 2 days, on 12 January.\nTurn the tyres is due in 50 km, at 57 000 km.")
ok("run out, in words", D.sentence({paper: paper("itp", "2027-01-05"), date: "x5", km: ""}, NOW), "Inspection (ITP) has run out, on 5 January.")
ok("over the km, in words", D.sentence({paper: both, date: "", km: "kx0"}, NOW, 57300), "Turn the tyres is due: 300 km over 57 000 km.")
ok("today and tomorrow", [D.sentence({paper: inDays(0), date: "d0"}, NOW), D.sentence({paper: inDays(1), date: "d1"}, NOW)], ["Insurance (RCA) ends today.", "Insurance (RCA) ends tomorrow, on 11 January."])

// ---- how long papers are good for
const itp = D.parse("2027-03-14")
ok("inspection: 1, 2, 3 years", D.SPANS.itp.map(s => D.iso(D.lastDay("itp", itp, s))), ["2028-03-14", "2029-03-14", "2030-03-14"])
ok("a leap year: the 29th of February", [D.iso(D.lastDay("itp", D.parse("2028-02-29"), {months: 12})), D.iso(D.lastDay("rca", D.parse("2028-02-29"), {months: 12}))], ["2029-02-28", "2029-02-28"])
ok("insurance: from 5 March for a year ends on 4 March", D.iso(D.lastDay("rca", D.parse("2027-03-05"), {months: 12})), "2028-03-04")
ok("one month from 31 January, from 1 January, a year from 1 January", [D.iso(D.lastDay("rca", D.parse("2027-01-31"), {months: 1})), D.iso(D.lastDay("rca", D.parse("2027-01-01"), {months: 1})), D.iso(D.lastDay("rca", D.parse("2027-01-01"), {months: 12}))], ["2027-02-28", "2027-01-31", "2027-12-31"])
ok("vignette: 1 and 7 days", [D.iso(D.lastDay("vignette", D.parse("2027-04-01"), {days: 1})), D.iso(D.lastDay("vignette", D.parse("2027-04-01"), {days: 7}))], ["2027-04-01", "2027-04-07"])
ok("which span a paper had", [D.spanOf(paper("rca", "2027-01-28")).months, D.spanOf(paper("itp", "2028-01-29")).months, D.spanOf(paper("rca", "2027-02-15"))], [12, 24, null])

// ---- renewing
const rca = paper("rca", "2027-01-28")
const again = D.renewed(rca, at(2027, 1, 20))
ok("renewed early: it goes on where the old one ends", [D.iso(again.first), D.iso(again.last)], ["2027-01-29", "2028-01-28"])
const late = D.renewed(rca, at(2027, 6, 1))
ok("run out long ago: from today", [D.iso(late.first), D.iso(late.last)], ["2027-06-01", "2028-05-31"])
const two = D.renewed(paper("itp", "2027-03-14", {first: D.parse("2025-03-14")}), at(2027, 3, 10))
ok("inspection renewed: passed today, the same 2 years", [D.iso(two.first), D.iso(two.last)], ["2027-03-10", "2029-03-10"])
const km = D.renewed(Object.assign({}, both, {last: null, first: null}), NOW, 57100)
ok("by km: the same distance again", [km.every, km.byDate, km.byKm, D.words(km, 57100, both)], [10000, false, true, "- - 57100 67100 Turn_the_tyres"])

// ---- what goes to the helper
const neu = D.start("itp", at(2027, 3, 14))
ok("a new inspection", D.words(neu, 12345), "2027-03-14 2028-03-14 - - -")
const tyres = Object.assign(D.start("other", NOW), {name: "Tyres", byDate: false, byKm: true})
ok("by km, the car has not said its distance", D.words(tyres, undefined), null)
ok("by km from today", D.words(tyres, 47000), "- - 47000 57000 Tyres")
ok("changed, the same distance: it keeps its start", D.words(Object.assign(D.editing(both, NOW), {}), 56000, both), "2026-06-01 2027-01-12 47000 57000 Turn_the_tyres")

// ---- the file, the list and the tile
const file = "# id;kind;name;first day;last day;km at the start;km when due;reminded by date;reminded by km\r\n1;itp;;2025-03-14;2027-03-14;;;;\r\n2;rca;;2026-01-29;2027-01-28;;;w30;\n" +
             "3;vignette;Romania;2026-12-04;2027-01-02;;;d3;\n4;other;Turn_the_tyres;2026-12-30;;47000;57000;;k1000\n13;rca;;;;;;;\n5;plane;;;;;;;\nrubbish\n"
const all = D.read(file)
ok("the file: four papers, the rest is left out", all.map(p => [p.id, p.kind, p.name]), [[1, "itp", ""], [2, "rca", ""], [3, "vignette", "Romania"], [4, "other", "Turn_the_tyres"]])
ok("titles", all.map(D.title), ["Inspection (ITP)", "Insurance (RCA)", "Vignette Romania", "Turn the tyres"])
ok("list: middle and right", [D.about(all[1]), D.ahead(all[1], NOW), D.about(all[3]), D.ahead(all[3], NOW, 54650)], ["valid to 28 Jan 2027", "18 days", "at 57 000 km", "2 350 km"])
ok("tile: what is due comes first", D.next(all, NOW, 54650), {text: "Vignette \u00b7 run out", orange: true})
ok("tile: the sooner of the rest", D.next(all.slice(0, 2), at(2026, 11, 1), 54650), {text: "RCA \u00b7 88 days", orange: false})
ok("tile: km before dates when it is due", D.next([all[3]], NOW, 56950), {text: "Turn the tyres \u00b7 50 km", orange: true})
ok("the car's service", [D.service(184, 28260), D.service(1, undefined), D.service(undefined, undefined)], ["184 days or 28 260 km", "1 day", ""])

console.log(bad ? `${checks} checks, ${bad} FAILED` : `${checks} checks, ALL PASSED`)
process.exit(bad ? 1 : 0)
