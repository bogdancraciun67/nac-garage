// The pictures of the games on the page "Break", drawn here and nowhere copied from. make_games_art.py takes them with the invisible Edge of this PC.
const x = document.getElementById('c').getContext('2d'), S = {}
let seed = 11; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647
const grad = (y0, y1, ...k) => { const g = x.createLinearGradient(0, y0, 0, y1); k.forEach((c, i) => g.addColorStop(i / (k.length - 1), c)); return g }
const fill = (c, f) => { x.fillStyle = c; x.beginPath(); f(); x.fill() }
const ridge = (c, f, step = 6) => fill(c, () => { x.moveTo(0, 720); for (let i = 0; i <= 1920; i += step) x.lineTo(i, f(i)); x.lineTo(1920, 720) })

S.night = () => { const H = 330                                    // the sky over the road, 330 high
  x.fillStyle = grad(0, H, '#080420', '#2c0f4d', '#7a1f6a', '#ff6a5c'); x.fillRect(0, 0, 1920, H)
  for (let i = 0; i < 170; i++) { const y = 190 * rnd() ** 1.6; x.fillStyle = `rgba(255,255,255,${(.2 + .7 * rnd()) * (1 - y / 230)})`; x.beginPath(); x.arc(1920 * rnd(), y, .6 + 1.3 * rnd(), 0, 7); x.fill() }
  const g = x.createRadialGradient(960, H - 40, 120, 960, H - 40, 520); g.addColorStop(0, 'rgba(255,120,120,.5)'); g.addColorStop(1, 'rgba(255,90,140,0)'); x.fillStyle = g; x.fillRect(0, 0, 1920, H)
  x.save(); x.beginPath(); x.arc(960, H - 40, 170, 0, 7); x.clip(); x.fillStyle = grad(90, H, '#ffe88a', '#ff9a6a', '#ff4f86'); x.fillRect(700, 90, 520, H); x.globalCompositeOperation = 'source-atop'
  x.fillStyle = '#6a1c66'; for (let i = 0; i < 7; i++) x.fillRect(700, 216 + i * 17, 520, 2 + i * 1.1); x.restore()
  for (const [c, a, b, s] of [['#3a1250', 62, 34, 5], ['#1b0a35', 40, 26, 9]]) { let y = 0; seed = s; fill(c, () => { x.moveTo(0, H); for (let i = 0; i <= 1920; i += 40) { y = H - 8 - Math.min(1, Math.abs(i - 960) / 620) * a - rnd() * b * Math.min(1, Math.abs(i - 960) / 300 + .15); x.lineTo(i, y) } x.lineTo(1920, H) }) }
  x.clearRect(0, H, 1920, 400) }

const behind = (cx, by, c, dark) => { x.save(); x.translate(cx, by); x.scale(1.5, 1.5)                                       // a car from behind, 184 x 134 before the scale
  x.fillStyle = 'rgba(0,0,0,.45)'; x.beginPath(); x.ellipse(0, 2, 98, 9, 0, 0, 7); x.fill()
  x.fillStyle = '#05070a'; for (const o of [-84, 50]) { x.beginPath(); x.roundRect(o, -30, 34, 32, 6); x.fill() }
  const b = x.createLinearGradient(0, -124, 0, -14); b.addColorStop(0, c); b.addColorStop(.55, c); b.addColorStop(1, dark); x.fillStyle = b
  x.beginPath(); x.moveTo(-74, -74); x.quadraticCurveTo(-60, -124, -46, -126); x.quadraticCurveTo(0, -132, 46, -126); x.quadraticCurveTo(60, -124, 74, -74); x.fill()
  x.beginPath(); x.roundRect(-91, -82, 182, 66, 17); x.fill()
  x.fillStyle = '#0a121b'; x.beginPath(); x.moveTo(-61, -80); x.quadraticCurveTo(-52, -112, -42, -117); x.quadraticCurveTo(0, -122, 42, -117); x.quadraticCurveTo(52, -112, 61, -80); x.fill()
  x.fillStyle = 'rgba(255,255,255,.13)'; x.beginPath(); x.moveTo(-50, -84); x.lineTo(-38, -114); x.lineTo(-10, -118); x.lineTo(-30, -84); x.fill()
  x.fillStyle = '#0b0e14'; x.beginPath(); x.roundRect(-84, -70, 168, 17, 6); x.fill()
  x.shadowColor = '#ff2030'; x.shadowBlur = 14; x.fillStyle = '#ff3444'; for (const o of [-79, -67, -55, 47, 59, 71]) { x.save(); x.translate(o, -67); x.transform(1, 0, -.25, 1, 3, 0); x.fillRect(0, 0, 7, 12); x.restore() } x.shadowBlur = 0
  x.fillStyle = 'rgba(255,255,255,.75)'; x.fillRect(-25, -44, 50, 14); x.fillStyle = '#10151d'; x.beginPath(); x.roundRect(-70, -26, 140, 10, 4); x.fill(); x.restore() }
const side = (cx, by, c, dark) => { x.save(); x.translate(cx, by); x.scale(1.4, 1.4)                                         // a car from the side, 170 x 86 before the scale
  const b = x.createLinearGradient(0, -84, 0, -14); b.addColorStop(0, c); b.addColorStop(.6, c); b.addColorStop(1, dark); x.fillStyle = b
  x.beginPath(); x.moveTo(-84, -20); x.quadraticCurveTo(-88, -48, -68, -54); x.quadraticCurveTo(-50, -84, -16, -84); x.quadraticCurveTo(24, -84, 46, -54); x.quadraticCurveTo(80, -50, 85, -30); x.quadraticCurveTo(86, -16, 78, -15); x.lineTo(-78, -15); x.quadraticCurveTo(-84, -15, -84, -20); x.fill()
  x.fillStyle = '#0a121b'; x.beginPath(); x.moveTo(-57, -54); x.quadraticCurveTo(-42, -75, -16, -76); x.lineTo(-11, -76); x.lineTo(-11, -54); x.fill(); x.beginPath(); x.moveTo(-5, -76); x.quadraticCurveTo(18, -75, 35, -54); x.lineTo(-5, -54); x.fill()
  x.fillStyle = '#ffe9b0'; x.beginPath(); x.ellipse(78, -36, 7, 4, .3, 0, 7); x.fill(); x.fillStyle = '#ff3444'; x.beginPath(); x.roundRect(-85, -42, 8, 9, 3); x.fill()
  for (const w of [-50, 50]) { x.fillStyle = '#05080c'; x.beginPath(); x.arc(w, -17, 19, 0, 7); x.fill(); x.fillStyle = '#a9b6c2'; x.beginPath(); x.arc(w, -17, 11, 0, 7); x.fill(); x.fillStyle = '#05080c'; for (let k = 0; k < 5; k++) { x.beginPath(); x.arc(w + 6.5 * Math.cos(k * 1.257), -17 + 6.5 * Math.sin(k * 1.257), 2.2, 0, 7); x.fill() } } x.restore() }
const flame = (cx, by, w, h, a, b, d = 0) => { const g = x.createLinearGradient(0, by - h, 0, by); g.addColorStop(0, a); g.addColorStop(1, b); x.fillStyle = g; x.beginPath(); x.moveTo(cx - w, by); x.bezierCurveTo(cx - w * 1.5, by - h * .42, cx - w * .1, by - h * .5, cx + d, by - h); x.bezierCurveTo(cx + w * .3, by - h * .55, cx + w * 1.5, by - h * .4, cx + w, by); x.quadraticCurveTo(cx, by + w * .3, cx - w, by); x.fill() }
S.sprites = () => {                                                // six cells of 300 x 220, then the flames below
  behind(150, 205, '#4fb8ff', '#1f6fb0'); behind(450, 205, '#a4afba', '#5b6671'); behind(750, 205, '#f0c75a', '#a37a1e'); behind(1050, 205, '#e2566a', '#8a2436')
  side(1350, 205, '#4fb8ff', '#1f6fb0'); side(1650, 205, '#e6eef5', '#9fb0bf')
  x.save(); x.translate(100, 360); x.shadowColor = '#7fe08a'; x.shadowBlur = 26; x.fillStyle = '#123a20'; x.strokeStyle = '#7fe08a'; x.lineWidth = 6; x.beginPath(); x.roundRect(-44, -56, 88, 112, 18); x.fill(); x.stroke(); x.beginPath(); x.roundRect(-16, -70, 32, 12, 4); x.fillStyle = '#7fe08a'; x.fill()
  x.beginPath(); x.moveTo(8, -38); x.lineTo(-22, 8); x.lineTo(-2, 8); x.lineTo(-9, 40); x.lineTo(23, -8); x.lineTo(3, -8); x.closePath(); x.fill(); x.restore()
  flame(400, 680, 92, 330, '#ff5a1f', '#ff7a2a', -20); flame(700, 680, 78, 270, '#ff9a3a', '#ffb04a', 16); flame(1000, 680, 52, 190, '#ffd25e', '#ffe08a', -8); flame(1240, 680, 30, 110, '#fff3c4', '#fffbe8', 4) }
S.hill = () => { x.fillStyle = grad(0, 720, '#0a1630', '#1d3a60', '#5a5f80', '#e39a6a'); x.fillRect(0, 0, 1920, 720)
  for (let i = 0; i < 120; i++) { const y = 260 * rnd() ** 1.4; x.fillStyle = `rgba(255,255,255,${(.15 + .6 * rnd()) * (1 - y / 300)})`; x.beginPath(); x.arc(1920 * rnd(), y, .6 + 1.2 * rnd(), 0, 7); x.fill() }
  const g = x.createRadialGradient(1380, 470, 10, 1380, 470, 520); g.addColorStop(0, 'rgba(255,220,170,.75)'); g.addColorStop(.12, 'rgba(255,190,130,.4)'); g.addColorStop(1, 'rgba(255,150,100,0)'); x.fillStyle = g; x.fillRect(0, 0, 1920, 720)
  const w = (i, a, p) => a * (Math.sin(i / 1920 * 6.2832 * 2 + p) * .6 + Math.sin(i / 1920 * 6.2832 * 5 + p * 2) * .3 + Math.sin(i / 1920 * 6.2832 * 11 + p) * .12)
  ridge('#4d5878', i => 455 - w(i, 60, 1)); ridge('#2c4265', i => 515 - w(i, 55, 3)); ridge('#1a2c48', i => 580 - w(i, 42, 5)) }
S.fire = () => { x.fillStyle = grad(0, 720, '#030612', '#0a1730', '#1a2740'); x.fillRect(0, 0, 1920, 720)
  x.save(); x.translate(960, 200); x.rotate(-.35); for (let i = 0; i < 900; i++) { const r = (rnd() + rnd() + rnd() - 1.5) * 95; x.fillStyle = `rgba(190,205,255,${.05 + .16 * rnd()})`; x.fillRect((rnd() - .5) * 2300, r, 1.6, 1.6) } x.restore()
  for (let i = 0; i < 420; i++) { x.fillStyle = `rgba(255,255,255,${.15 + .75 * rnd()})`; x.beginPath(); x.arc(1920 * rnd(), 470 * rnd() ** 1.2, .5 + 1.5 * rnd() ** 3, 0, 7); x.fill() }
  for (const [b, a, c] of [[470, 95, '#0d1a2d'], [545, 60, '#081321']]) ridge(c, i => b - a * Math.sin(i / 270 + b) - a * .4 * Math.sin(i / 97), 8)
  x.fillStyle = '#04080e'; x.fillRect(0, 612, 1920, 108)
  const g = x.createRadialGradient(960, 610, 0, 960, 610, 560); g.addColorStop(0, 'rgba(255,150,60,.42)'); g.addColorStop(.4, 'rgba(255,120,40,.15)'); g.addColorStop(1, 'rgba(255,120,40,0)'); x.fillStyle = g; x.fillRect(300, 60, 1320, 660)
  for (let i = 0; i < 50; i++) { const p = i * 40 + 18 * rnd(), h = 70 + 150 * rnd(), d = Math.abs(p - 960); if (d < 330) continue; const l = Math.max(0, 1 - d / 900); x.fillStyle = `rgb(${4 + 34 * l},${8 + 14 * l},${14 + 2 * l})`
    for (let k = 0; k < 4; k++) { x.beginPath(); x.moveTo(p, 620 - h + k * h * .2); x.lineTo(p - h * (.1 + k * .06), 620 - h + (k + 1.5) * h * .24); x.lineTo(p + h * (.1 + k * .06), 620 - h + (k + 1.5) * h * .24); x.fill() } }
  x.save(); x.beginPath(); x.ellipse(960, 655, 260, 30, 0, 0, 7); const s = x.createRadialGradient(960, 655, 0, 960, 655, 260); s.addColorStop(0, 'rgba(255,140,60,.5)'); s.addColorStop(1, 'rgba(255,120,40,0)'); x.fillStyle = s; x.fill(); x.restore()
  for (let i = 0; i < 13; i++) { const a = i / 13 * 6.2832; x.fillStyle = i % 2 ? '#2a3038' : '#363d47'; x.beginPath(); x.ellipse(960 + 178 * Math.cos(a), 658 + 26 * Math.sin(a), 26, 17, 0, 0, 7); x.fill() }
  x.lineCap = 'round'; x.lineWidth = 28; x.strokeStyle = '#3a2214'; x.beginPath(); x.moveTo(845, 662); x.lineTo(1075, 634); x.moveTo(845, 634); x.lineTo(1075, 662); x.stroke(); x.lineWidth = 6; x.strokeStyle = '#7a3a18'; x.beginPath(); x.moveTo(850, 656); x.lineTo(1068, 629); x.stroke() }
S[new URLSearchParams(location.search).get('scene')]()
