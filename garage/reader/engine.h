/*
 * engine.h - part of garaged: what a petrol or diesel engine says beside its litres. All of it is only read and shown, nothing is done to the car.
 *
 * Power: the torque and the speed of the engine (message 3F0), power = torque x speed. A 1.5 diesel fills the torque in; the 508 Hybrid and the PSE send 0 for it,
 * which would be -100 Nm: not there. So the page "Power" is only for a car that has said a torque once.
 *
 * Coasting and standing (cars without a drive battery only): metres rolled with the foot off the pedal while the fuel counter stood, and time and litres with the car
 * standing and the engine running. From a recording of a diesel: foot off in gear 0.08 litres an hour, standing 0.38.
 *
 * Turbo (the same cars): after five minutes in which the engine burnt 0.6 litres or more (about 7 litres an hour), a stop with the engine running gives the advice to
 * leave it running for a minute. It is a rule of thumb: the car says nothing about its turbo. turbo_hint=off in garage.conf switches it off.
 */
#define HOT_SECS 300
#define HOT_ML 600.0
#define COOL_SECS 60
#define CUT_ML 0.17                 /* up to two steps of 0.08 ml in three seconds still count as no fuel (idling takes four) */
static int turbo_on = 1;            /* turbo_hint= in garage.conf */
static struct { float ml[HOT_SECS]; int at, armed, left; double sum, was; } heat;
static int torque_seen;

static int torque_there(void) { return seen[F_TORQUE] && val[F_TORQUE] > 0 && val[F_TORQUE] < 0xFF; }
static double torque_nm(void) { return (double)val[F_TORQUE] * 2 - 100; }
static double engine_rpm(void) { return num(known(F_RPM) ? F_RPM : F_RPM2, 0) * 0.125; }
static double engine_kw(void) { return torque_nm() * engine_rpm() / 9549.3; }

static void torque_message(void) {          /* every message with the torque: the highest of the drive is not missed */
    if (kind == ELECTRIC || !torque_there() || !engine_runs()) return;
    torque_seen = 1;
    if (torque_nm() > d.top_nm) d.top_nm = (float)torque_nm();
    if (engine_kw() > d.top_kw) d.top_kw = (float)engine_kw();
}
static double heat_back(int n) { return heat.ml[(heat.at + HOT_SECS - n) % HOT_SECS]; }          /* 1 = the last second */
static void engine_second(void) {
    double drank = d.ml - heat.was;
    heat.was = d.ml;
    if (drank < 0 || drank > 100) drank = 0;          /* another drive: its counter began anew, or an earlier one came back */
    heat.sum += (float)drank - heat.ml[heat.at];
    heat.ml[heat.at] = (float)drank;
    heat.at = (heat.at + 1) % HOT_SECS;
    int heard = known(F_SPEED) && silent < 3, runs = engine_runs();
    double v = speed();
    if (fuel_only() && heard && runs) {
        if (v == 0) { d.idle_s += 1; d.idle_ml += (float)drank; }
        else if (v > 20 && seen_petrol && seen[F_PEDAL] && val[F_PEDAL] == 0 && heat_back(1) + heat_back(2) + heat_back(3) <= CUT_ML) d.coast_m += (float)(v / 3.6);
    }
    if (!turbo_on || !fuel_only() || !heard) { heat.left = 0; return; }
    if (v > 5) { heat.armed = 1; heat.left = 0; return; }
    if (v > 0 || !runs) { heat.left = 0; return; }
    if (heat.armed && heat.sum >= HOT_ML) { heat.armed = 0; heat.left = COOL_SECS; }
    else if (heat.left && !--heat.left) { memset(heat.ml, 0, sizeof heat.ml); heat.sum = 0; }          /* it had its minute */
}
