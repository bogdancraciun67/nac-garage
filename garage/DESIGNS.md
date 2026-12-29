# Designs: pictures over the whole screen

A design draws the car's values over the full width of the screen, 1920 × 720, without the two climate bands. The first one is
**Horizon**: one dashboard with the drive as a landscape, the battery, the range, what was won back, the time and temperature, and the
song from Android Auto. Designs are part of Garage since version 2.0 and **off** until you say so. In 2.0 the car cut Horizon off at the sides; since 2.1 it fills the screen.

The same landscape is also there within the normal screen: Garage › **Live**. That is a page of Garage, no design, and always there.

**All designs** (the nine after Horizon were made on 29 December 2026; which cars have which: `.\garage.cmd CAR design`)

| Folder | Name | What it looks like |
|---|---|---|
| `horizon` | Horizon | One dashboard over the whole screen: your drive as a landscape, battery or tank, range and music |
| `gti` | GTI 1984 | Black dash, red stripe, orange needles: a hot hatch of the eighties |
| `digital` | Digital 80s | Glowing green segments and bar graphs, like the first digital dashboards |
| `chrome` | Chrome | Cream dials, chrome rings and wood, for calm driving |
| `rally` | Rally | A co-driver's road book: your drive in stages of five minutes |
| `oxia` | Oxia | A wireframe car with the energy flowing to its wheels, as show cars had it |
| `orbit` | Orbit | Your battery, or your tank, as a planet, and rings that show how far it takes you |
| `claws` | Claws | Three light claws on each side: power on the left, battery or tank on the right |
| `night` | Night | Almost black: only the battery or the tank, the range and the time |
| `paper` | Paper | A poster of your drive that draws itself, minute by minute. Dark at night |

All ten come with Garage 2.3. In the two cars with a battery, the nine also run on 2.2: `design add` puts them on the NAC without a restart.

**A petrol or diesel car** (needs 2.3) gets the same ten with other contents: the tank instead of the battery, litres instead of kWh. *GTI*, *Digital* and *Chrome* show the engine speed on their dials (up to 7,000 rpm, a diesel up to 5,000),
*Rally* the litres of each stage, *Horizon* the litres an hour as a landscape. Below 60 °C of coolant they say that the engine is still cold.

**What Horizon shows when**

| When | What |
|---|---|
| before the first metre | a greeting, and how the battery changed since the last drive |
| while driving | e-2008: battery % and km as the big numbers, the power below. 508: the drive's power, with the battery beside it. Right of the bright line the way that is left, and where your own pace ends it. Along the bottom: this drive, kWh per 100 km or electric share, won back, heating and climate, about how warm the battery is, what a fast charger could give now (e-2008), cost |
| 3 °C and less | snow on the peaks, "ice is possible" |
| after a long way of slowing down | "Won back in one go" |
| at a cable | the charging curve, kW, time to 80 or 100 % |
| switched off with little in the battery | "Plug me in" |
| the phone plays music through Android Auto | the song at the top right. **Not seen in a car yet.** For the radio and other sources the line stays empty |

## Using them in the car

- Garage › **Designs** shows every design with its picture. A tap on the picture opens it.
- **Opens with Garage**, OFF or ON: then this design comes at once when you press the Garage tile. Only one can be ON. *Settings*, "Garage opens with" is the same choice: it also has the start page and *Live*.
- A tap on an open design brings the back arrow and the climate bands for eight seconds.
- When reversing, the camera's picture stands in the middle and both sides are black.
- Any other screen of the car, Android Auto, CarPlay: the climate bands are back within a second.

Switching them on for the first time: `designs=on` in `508\garage.conf`, then `.\garage.cmd 508 settings`.

## Adding and taking away, from the laptop

| Command | What it does |
|---|---|
| `.\garage.cmd 508 design` | which designs are on this PC, and which on the NAC (changes nothing) |
| `.\garage.cmd 508 design add NAME` | puts one on the NAC, without a restart. One that was opened before in the same run counts in its new form after a restart |
| `.\garage.cmd 508 design remove NAME` | takes it off the NAC; it stays on this PC |

`install` sends all designs of this PC along.

## Making a new one

A design is a folder in `car\designs`, named with small letters (not `none` or `live`, these have a meaning of their own):

| File | What |
|---|---|
| `about.json` | `name`, `line` (one sentence for the list), `version`, `cars`: a list out of `petrol`, `diesel`, `hybrid`, `electric` |
| `Main.qml` | the picture. An `Item` with `property var stage: null` |
| `preview.jpg` | 432 × 162, for the list. Made by `desk.py`, see below |
| more `.qml`, `.js`, `.png`, `.jpg` | what it needs, up to 4 MB together, no folders in it |

It gets everything from `stage`:

| `stage.` | What |
|---|---|
| `live` | the recorder's values of this second: `kw` (with `about` if it is worked out) or `needle`, in a petrol or diesel car `lh` (litres an hour) and `l100` (l/100 km now, above 5 km/h), `flow`, `speed`, `soc` (or `socabout` until the car has said it: `F.levelText(stage.live)` does both), `per100` (kWh/100 km now), `cell` (about how warm the battery is), `engine`, `temp`, `max`/`min` or `nmax`/`nmin`, `drive` (this drive), `charge` (at a cable), `off` |
| `car` | all values of the car by their number; read them with `F.value(stage.car, 346)` (`import "../../qml/Format.js" as F`) |
| `drive` | this drive, a column for each minute (`drive.m`: the metres of each) |
| `near`, `tick` | the last 15 minutes second by second: `t` (which second of the drive), `used` and `back` (kW, % of the drive power, or litres an hour: see `unit`), `gauge` (heating and climate in %, electric car) or `engine` (1 = the petrol engine ran). `tick` counts up when a second is added |
| `before` | the last two drives with their columns |
| `past` | what your kept drives say, or `null`: `pace`, `reach` (from, to km), `seasons`, `free` (days without petrol), `since` (the battery since the last drive), `charges`, `one` (kWh of 1 %), `look.roads` (e-2008: a list of `name`, `on`, `off`: km with the battery as it is now, with heating and climate on and off) |
| `won` | what one long way of slowing down has just brought, "" after 45 seconds |
| `plug` | true: switched off with little in the battery and no cable in |
| `song` | `song`, `artist`, `album`, `secs` while the phone plays music through Android Auto, else `null` |
| `prices` | your prices, for `F.cost` |
| `has` | what belongs to this car: `battery`, `engine`, `fuelOnly` (no drive battery at all), `fuel` ("Petrol" or "Diesel"), `kind`, `scale` … |
| `known`, `silent` | are there values, and if not, the words for it |
| `kw` | true if the car says real kW |
| `unit` | of the landscape and of `near`: 0 = %, 1 = kW, 2 = litres an hour |
| `wide`, `clock` | the whole width or only the middle; the time |

Drawing pieces of Garage that a design may use, with `import "../../qml"`:

| Piece | What it draws |
|---|---|
| `Hills` | the drive as a landscape: `course: art.stage`, `high` and `below` the line, `frost` for snow. Its `Land.js` says which moment stands where: `Land.times(length)`, `Land.place(second, length)` |
| `Strip` | one more value under it, over the same time, with a scale of its own (heating and climate) |
| `PowerMap` | how fast the e-2008 can be charged, by % and temperature (`Charge.js`) |
| `ChargeCurve` | % over the time at the cable |
| `Cell`, `Big`, `Named`, `Text1` | a small battery, a big number with its unit, a small title with a coloured dot, a text |

`F.powerNow(stage.live, stage.has.scale)` says what the motor does at this moment, in the words and units of Garage's own pages.

**Shared parts of the nine designs** are in `design\shared`. Change them only there, then run `python tools\make_designs.py`: it copies each part into every design that uses it (a
design must be complete by itself). `make_designs.py pictures` also paints the wood, the chrome ring and the planets again (needs Pillow and numpy).

| Part | What |
|---|---|
| `Facts` | every value as finished words or as a share from 0 to 1, with "--" and "≈" already right |
| `Board` | a picture of 1,920 × 720 that shrinks as a whole when only the middle is free |
| `Dial`, `Digits`, `Value` | a round dial with a needle, seven-segment numbers, a text that stands on a line |

Rules, checked by `tools\designs.py` before anything goes to a car: it only draws. It reads and sends nothing itself, starts nothing, moves
nothing all the time (redraw every two seconds, or when a value changes), and uses only what Qt 5.5 knows. A missing value is "--", a
calculated one has "≈". Garage's own pages keep the car's look; designs are the place for something new.

To look at it without a car (needs PySide6: `python -m venv X`, `X\Scripts\pip install PySide6-Essentials`):

```
X\Scripts\python -X utf8 tests\desk\desk.py NAME C:\pictures            seven moments of two recorded drives, and one as an electric car
X\Scripts\python -X utf8 tests\desk\desk.py NAME preview                makes preview.jpg
X\Scripts\python -X utf8 tests\desk\gallery.py C:\pictures NAME        twelve moments: driving, winning back, fast charger, before the start, 508, petrol, "plug me in", a petrol car, a cold diesel, an empty tank, no values, without mod 03
python tools\designs.py                                                 may it go to a car?
```

## How a design gets the whole width

A page's window is exactly as big as the page says: 1,280 dots, beginning at 320. While a design is open, Garage makes its own page 1,920 wide, and the car's window follows. As soon as another screen comes in
front or the design is closed, it is 1,280 again. If the car does not follow within two seconds, the design stays in the middle, complete and between the bands, instead of being cut off.

## How the climate bands go away, and why they come back

The bands are windows of their own that the car lays over every page. Mod 03 (True Fullscreen) of nac_unchained has taught them to look into one
small file: 1 = hidden, 2 = there with a background of their own, 0 = as always. Garage writes that file while a design is open, and changes no file of
the car for it. **Without mod 03 a design stays in the middle**, between the bands.

They come back, as mod 03 wants them at that moment, when

- the design is closed, or another screen comes in front of it: the page does it itself, twice,
- the page ends or hangs without a word: Garage's guard does it, after about 8 seconds,
- its program crashes, or Garage is switched off: the guard does it at once,
- everything else fails: the file lies in the memory, a restart of the NAC brings the bands back.

A design with a fault opens the start page, which says so. One that did not get as far as five seconds the last time does not open by itself.
A damaged one is not shown, and Garage goes on.
