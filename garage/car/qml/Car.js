.pragma library
// What drives this car, and what belongs to it. The only place in the pages that decides it: they all ask "has" (Home.qml), and none
// of them asks for the car's name. The reader has the same rule (powertrain() in reader/garaged.c); tests/powertrain.csv holds both to it.
//
// garage.conf says it:  car=508 or car=e2008, written by the laptop tool, which first compares the NAC's own number with the backup of
// that car. Any other car would need  powertrain=petrol, hybrid or electric.  Nothing said, a word nobody knows, or two that do not
// fit together: "unknown". Then every page that depends on it stays away, and nothing is guessed. Drives are still kept, with all values.
// map: how fast its battery can be charged at which % and temperature is known (Charge.js), and the recorder says about how warm it is (reader/cell.h).
// reach: kWh in 1 % of the battery while driving at 1 degree; with it the range on each kind of road is worked out (Reach.js). Found on 29 December 2026: 11 % for 3.9 kWh, and the car's own
// range (86 km with 36 % at 15.9 kWh/100 km) says the same.
// scale: what the needle of the 508's own power gauge means in kW, because this car does not say its battery's power. The needle shows the share of the full
// power of the chosen drive mode, so 1 % is worth more in Hybrid (225 hp) than in Electric (110 hp). modes: [needle %, kW], straight lines between them;
// km: kWh in one km of range won. Worked out from two recorded drives (reports/508 - kW from the needle.md). Without heating, lights and computers.
var CARS = {
    "508":   {kind: "hybrid",   name: "508 Hybrid", massage: true,  carline: 30, percent: 0.10,      // carline: number of the car's own pictures; percent: kWh in 1 % of the battery, about
              scale: {modes: {7: [[0, 0], [100, 32], [200, 77]], 9: [[0, 0], [125, 81], [200, 81]]}, km: 0.18}},
    "e2008": {kind: "electric", name: "e-2008",     massage: false, carline: 25, percent: 0.45, map: true, reach: 0.38}
}
var NAMES = {petrol: "Petrol", hybrid: "Hybrid", electric: "Electric", unknown: "Car not known"}

function kind(conf) {
    var car = CARS[conf.car], said = conf.powertrain
    if (!said) return car ? car.kind : "unknown"
    return said !== "unknown" && NAMES[said] && (!car || car.kind === said) ? said : "unknown"
}
function of(conf) {
    var k = kind(conf), car = CARS[conf.car] || {}, known = k !== "unknown"
    return {
        kind: k,
        known: known,
        engine: k === "petrol" || k === "hybrid",      // a petrol engine: litres, engine speed, coolant, oil, starts
        battery: k === "hybrid" || k === "electric",   // a drive battery: kW, kWh, won back, range, the car's energy screen
        both: k === "hybrid",                          // electric share, eSave, charged by the engine
        stopStart: k === "petrol",                     // Stop & Start time. A hybrid switches its engine off all the time, an electric car has none
        climate: k === "electric",                     // what heating and climate take can be worked out (reader/climate.h)
        scale: known && car.scale || null,             // kW from the needle of the car's own power gauge
        percent: known && car.percent || 0,            // kWh in 1 % of the battery, until the drives say it
        map: known && !!car.map,                       // what a fast charger can give: the map of the battery
        reach: known && car.reach || 0,                // how far it goes on each kind of road
        massage: known && !!car.massage,
        carline: known && car.carline || 0,            // 0: no pictures of its drive
        name: known && car.name || NAMES[k]
    }
}
var NOTHING = of({})
