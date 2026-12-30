// games_test.js - the rules of the games (car/qml/Games.js).   node games_test.js
const fs = require('fs'), path = require('path'), Q = path.join(__dirname, '../car/qml')
const load = (name, use) => { const t = fs.readFileSync(path.join(Q, name), 'utf8').replace(/^\.(pragma|import).*$/gm, ''), n = [...t.matchAll(/^(?:function|var) (\w+)/gm)].map(m => m[1])
    return new Function(...Object.keys(use), t + '\nreturn {' + n.join(',') + '}')(...Object.values(use)) }
const F = load('Format.js', {Fields: load('Fields.js', {})}), T = load('Trips.js', {F}), G = load('Games.js', {F, T})
let checks = 0, bad = 0
const ok = (name, is, note) => { checks++; if (!is) { bad++; console.log('FAIL', name, note === undefined ? '' : JSON.stringify(note)) } }
const near = (name, a, b, off) => ok(name, Math.abs(a - b) <= off, [a, b])
let seed = 5; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647

// may it be open?
const may = (live, gear, alive) => G.barred({t: 1, ...live}, gear === undefined ? {} : {'439': gear}, alive !== false) === ''
ok('in P', may({speed: 0}, 0)); ok('no gear is known, it stands', may({speed: 0}))
ok('it moves', !may({speed: 1}, 0) && !may({speed: 60}, 3)); ok('it stands in D, at a red light', !may({speed: 0}, 3) && G.barred({t: 1, speed: 0}, {'439': 3}, true) === 'Put the car in P first')
ok('in N', !may({speed: 0}, 2)); ok('in R', !may({speed: 0}, 1) && !may({speed: 0, plug: 1}, 1)); ok('the speed is not known', !may({}, 0))
ok('at a cable, whatever else is not known', may({charge: {on: 1}}) && may({plug: 1}, 3) && may({plug: 2})); ok('a cable, but it moves: no', !may({plug: 1, speed: 3}) && !may({charge: {on: 1}, speed: 9}, 0))
ok('switched off', may({off: 1}) && !may({off: 0})); ok('nobody answers', !may({speed: 0}, 0, false) && G.barred({}, {}, true) !== '' && G.barred(undefined, {}, true) !== '')

// Night run
ok('the picture: near is big, far is small', G.scaleAt(0) > .9 && G.scaleAt(G.FAR) < .06 && G.scaleAt(G.FAR) > 0); near('there and back', G.depthAt(G.scaleAt(77)), 77, 1e-9)
const play = (drive, secs) => { const g = G.nightBegin(rnd); let t = 0; while (!g.over && t < secs) { drive(g); G.nightStep(g, 1 / 30, rnd); t += 1 / 30 } return {g, t} }
const eyes = g => {                               // a player who looks ahead
    const cars = g.things.filter(t => t.kind !== 'cell' && !t.done && t.z > -4 && t.z < 45), z = cars.length ? Math.min(...cars.map(c => c.z)) : 0, row = cars.filter(c => c.z < z + 8).map(c => c.lane), cell = g.things.find(t => t.kind === 'cell' && t.z < 60 && t.z > 0)
    const free = [0, 1, 2].filter(l => !row.includes(l)), want = cell && free.includes(cell.lane) ? cell.lane : free.includes(g.lane) ? g.lane : free.sort((a, b) => Math.abs(a - g.lane) - Math.abs(b - g.lane))[0]
    if (want !== undefined && want !== g.lane) G.nightTurn(g, Math.sign(want - g.lane)) }
let r = play(eyes, 600), idle = play(() => {}, 600)
ok('somebody who looks gets far', r.g.pos > 5000 && r.t > 100, [r.g.pos, r.t]); ok('somebody who does nothing does not', idle.g.over && idle.g.pos < r.g.pos / 2 && idle.t > 8, [idle.g.pos, idle.t])
let all = 0, shut = 0, cells = 0
for (let i = 0; i < 400; i++) { const g = {...G.nightBegin(), pos: i * 50, rows: i}; G.nightRow(g, rnd); const cars = g.things.filter(t => t.kind !== 'cell'); all += cars.length; if (new Set(cars.map(c => c.lane)).size > 2) shut++; if (g.things.some(t => t.kind === 'cell')) { cells++; if (cars.some(c => c.lane === g.things.find(t => t.kind === 'cell').lane)) shut++ } }
ok('there is always a way through, and the cell lies on it', shut === 0 && all > 400 && cells === 133, [shut, all, cells])
let g = G.nightBegin(); g.things = [{z: 1, lane: 1, kind: 'grey'}]; G.nightStep(g, .03, rnd); ok('a car is hit: slower, and it costs', g.hit > 0 && g.energy < .72 && g.v < 20, g)
g = G.nightBegin(); g.energy = .5; g.things = [{z: 1, lane: 1, kind: 'cell'}]; G.nightStep(g, .03, rnd); ok('a cell gives', g.energy > .78 && !g.things.length)
g = G.nightBegin(); G.nightTurn(g, -1); G.nightTurn(g, -1); ok('no lane beside the road', g.lane === 0); ok('the things do not pile up', r.g.things.length < 30)

// Beat yourself
const E = {fuelOnly: false, engine: false, mass: 1640}, P = {fuelOnly: true, engine: true, mass: 0, fuel: 'Petrol'}
const cols = Array.from({length: 20}, (x, i) => i === 7 ? 0 : 400 + 250 * Math.sin(i)), km = cols.reduce((a, b) => a + b) / 1000
const mine = more => ({start: 1766400000, zone: 0, km, secs: 1200, moving: 1140, used: 2, back: .3, byengine: 0, from: 'counter', sure: km, soc0: 80, soc1: 76, column: 60, cm: cols, cused: cols.map((x, i) => x * .2 + 20 * Math.cos(i)), cback: cols.map(() => 5), highkm: km, climb: 120, fall: 100, rise: 20, high: cols.map((x, i) => i === 4 ? null : Math.round(60 * Math.sin(i / 3))), ...more})
ok('which drives suit', G.suits(mine(), E) && !G.suits(mine({km: 1}), E) && !G.suits(mine({enginesecs: 9}), E) && !G.suits(mine({cm: []}), E) && !G.suits(mine({used: undefined}), E) && G.suits(mine({litres: .5, enginesecs: 900}), P))
ok('holes in the heights', JSON.stringify(G.filled([null, 2, null, null, 8, null])) === '[2,2,4,6,8,8]', G.filled([null, 2, null, null, 8, null]))
let t = G.track(mine(), E)
near('as long as it was', t.m, km * 1000, .001); near('as much time as it took, also standing', t.secs, 1200, 1); ok('its own hills', t.real && Math.max(...t.h) > 50 && Math.max(...t.h) < 61, Math.max(...t.h)); near('its own energy at the end', G.compare({x: t.m, wh: 0, secs: 0}, t).yours, 1.7, 1e-6)
ok('the way back in time', G.placeAt(t, 0) === 0 && G.placeAt(t, 1e9) === t.m && Math.abs(G.placeAt(t, 600) / 1000 - cols.slice(0, 10).reduce((a, b) => a + b) / 1000) < .03, G.placeAt(t, 600))
let flat = G.track(mine({high: undefined}), E); ok('without heights: from what it took', !flat.real && Math.max(...flat.h) - Math.min(...flat.h) > 20 && Math.abs(flat.h[599]) < 6, [Math.max(...flat.h), Math.min(...flat.h), flat.h[599]])
ok('a 508 with % only, a petrol car', G.track(mine({high: undefined, cused: [], cup: cols.map(x => x / 20), cdown: cols.map(() => 2)}), E).h.every(isFinite) && G.track(mine({high: undefined, cused: [], cback: [], litres: .5, cml: cols.map(x => x / 15)}), P).h.every(isFinite))
const go = (t, how) => { const r = G.runBegin(); let n = 0; while (!r.over && ++n < 30 * 400) { const h = how(r, t); G.runStep(r, t, 1 / 30, h > 0, h < 0) } return {r, n: n / 30, c: G.compare(r, t), won: G.won(r, t), points: G.points(r, t)} }
const even = (r, t) => { const want = t.m / t.secs * 1.04; return r.v < want ? 1 : r.v > want * 1.5 ? -1 : 0 }
for (const [name, tr] of [['with hills', t], ['without', flat]]) { const full = go(tr, () => 1), calm = go(tr, even), lazy = go(tr, () => 0)
    ok(name + ': full power is early and costs much', full.r.over && full.c.late < 0 && full.c.less < 0 && !full.won, [full.c, full.n]); ok(name + ': an even pace beats you', calm.won && calm.points > 5 && calm.points < 900, [calm.c, calm.points, calm.n]); ok(name + ': rolling only is late', !lazy.won && lazy.c.late > 0, lazy.c)
    ok(name + ': it takes a minute or two', calm.n > 35 && calm.n < 110, calm.n) }
ok('letting go brings something back', (() => { const a = {x: 0, v: 30, wh: 0, secs: 0}, b = {...a}; G.runStep(a, t, .1, false, true); G.runStep(b, t, .1, false, false); return a.wh < b.wh && a.v < b.v })())

// Duel
let d = G.duelBegin(1920); d.x = 800; d.vx = -3000; let goal = 0; d.a.y = 150; for (let i = 0; i < 90 && !goal; i++) goal = G.duelStep(d, 1 / 30); ok('a goal of the right one', goal === 1, d)
d = G.duelBegin(1920); d.y = 200; d.vx = 2000; d.b.y = 600; goal = 0; for (let i = 0; i < 60; i++) goal = goal || G.duelStep(d, 1 / 30); ok('beside the goal is a wall', goal === 0 && d.x < 1850, d)
d = G.duelBegin(1920); d.x = d.a.x + 90; G.pusher(d.a, d.a.x + 60, d.a.y, true, 1920, 1 / 30); G.duelStep(d, 1 / 30); ok('a push sends it away', d.vx > 800, d.vx)
d = G.duelBegin(1920); for (let i = 0; i < 40; i++) G.pusher(d.a, 1900, 5000, true, 1920, 1 / 30); ok('nobody leaves his half', d.a.x === 894 && d.a.y === 619, d.a)
let left = 0, right = 0; d = G.duelBegin(1920); for (let i = 0; i < 30 * 240; i++) { G.pusher(d.a, d.x < 990 ? d.x - 20 : 250, d.x < 990 ? d.y + 8 : 392, true, 1920, 1 / 30); G.robot(d, 1 / 30); const w = G.duelStep(d, 1 / 30); if (w) { w < 0 ? left++ : right++; d = G.duelBegin(1920, w) } if (![d.x, d.y, d.vx, d.vy].every(isFinite) || d.y < 100 || d.y > 685) { ok('the puck is lost', false, d); break } }
ok('the car plays along, and it can be beaten', left > 0, [left, right])

// Do you know your car?
const drives = Array.from({length: 30}, (x, i) => mine({start: 1766400000 - i * 40000, km: 3 + 17 * rnd(), secs: 600 + 1500 * rnd(), moving: 600 + 300 * rnd(), used: 1 + 3 * rnd(), back: .2 + rnd(), temp: 20 * rnd() - 4, soc1: 77 - 10 * rnd(), cm: cols, cml: cols.map(x => x / 15), litres: .3 + rnd(), high: undefined, highkm: undefined}))
for (const [name, has, list] of [['electric', E, drives], ['petrol', P, drives.map(d => ({...d, used: undefined, back: undefined, from: undefined, enginesecs: 800}))], ['hybrid', {...E, engine: true, both: true}, drives.map((d, i) => i % 3 ? d : {...d, enginesecs: 100 + 900 * rnd(), starts: 1})]]) {
    const q = G.questions(list, has, rnd); ok(name + ': ten questions', q.length === 10, q.length); ok(name + ': of more than one kind', new Set(q.map(x => x.ask)).size >= 3); ok(name + ': whole ones', q.every(x => x.cards.length === 2 && x.cards.every(c => c.title && c.note && c.line.length > 3) && !/--|undefined|NaN/.test(x.answer + x.cards.map(c => c.note).join())), q.map(x => x.answer))
    ok(name + ': the right answer is the bigger one', q.every(x => { const n = x.answer.replace(/[^\d. ]|(\d+) h (\d+) min/g, (m, h, i) => h ? String(h * 60 + Number(i)) : ' ').split(/\s+/).filter(Boolean).map(Number).filter(v => v !== 100); return n[0] >= n[1] }), q.map(x => x.answer))
    ok(name + ': the note does not say it', q.every(x => !/longer\?$/.test(x.ask) || /run longer/.test(x.ask) || x.cards.every(c => !/ km/.test(c.note)))); ok(name + ': both sides', new Set(q.map(x => x.right)).size === 2) }
ok('too few drives', G.questions(drives.slice(0, 5), E, rnd).length === 0 && G.questions([], E, rnd).length === 0); ok('all the same: none', G.questions(Array(20).fill(drives[0]), E, rnd).length === 0)

// the best so far
r = G.scores('# x\nnight=5120\nquiz=8\r\nyourself=77\nfire=3\nnight=x\n'); ok('scores', r.night === 5120 && r.quiz === 8 && r.yourself === 77 && !r.fire, r); ok('no file', Object.keys(G.scores('')).length === 0)
ok('in words', [G.bestText('night', 12345), G.bestText('quiz', 8), G.bestText('yourself', 77), G.bestText('night', 0)].join('|') === '12 345 m|8 of 10|7.7 % less|', [G.bestText('night', 12345), G.bestText('yourself', 77)])
console.log(checks + ' checks, ' + (bad ? bad + ' FAILED' : 'ALL PASSED')); process.exit(bad ? 1 : 0)
