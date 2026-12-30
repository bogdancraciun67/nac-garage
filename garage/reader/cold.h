/*
 * cold.h - part of garaged: is the engine still cold? By its oil, or by its coolant if the car does not send the oil. Only to say so, on the page "Sport" and in
 * the header: nothing is done to the car. In the electric drive modes (Electric, Electric Eco) nothing is said: there the engine does not run.
 *
 * Cold below cold_oil (garage.conf, 60; 0 = never), warm again 3 degrees above it, so that it does not flicker. In live.json and sport.json only while it is cold:
 * "cold":1, "oil" or "coolant" (degrees), and "ran":1 once the engine has run since the ignition came on (a hybrid that has driven on its motor alone all the way
 * says nothing in the header). Beside it "turbo": the seconds the turbo should still have (engine.h).
 */
static int cold_limit = 60;
static struct { int is, degrees, water, ran; } cold;

static void cold_second(void) {
    int f = known(F_OIL) ? F_OIL : known(F_COOLANT) ? F_COOLANT : -1;
    if (switched) cold.ran = 0;
    else if (engine_runs()) cold.ran = 1;
    if (cold_limit < 1 || f < 0 || (kind != PETROL && kind != HYBRID && kind != DIESEL)) { cold.is = 0; return; }
    int t = (int)val[f] - 40;
    if (!cold.is && t < cold_limit) cold.is = 1;
    else if (cold.is && t >= cold_limit + 3) cold.is = 0;
    cold.degrees = t; cold.water = f == F_COOLANT;
}
static void cold_put(void) {
    if (heat.left) put(",\"turbo\":%d", heat.left);
    if (cold.is && !(seen[F_MODE] && (val[F_MODE] == 7 || val[F_MODE] == 10))) put(",\"cold\":1,\"%s\":%d%s", cold.water ? "coolant" : "oil", cold.degrees, cold.ran ? ",\"ran\":1" : "");
}
