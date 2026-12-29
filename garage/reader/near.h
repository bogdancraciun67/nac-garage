/*
 * near.h - part of garaged: the last quarter of an hour, second by second, for the pages that draw the drive as a landscape (car/qml/Hills.qml). So it is complete from the first
 * look on, no matter whether a page was open. Only in the memory: after a start of the NAC the drive's columns (drive.json, one a minute) have to do for the time before.
 *   RUN/near.json   {secs: which second of the drive the last value belongs to, kw: 1 = kW, 0 = % of the drive power, 2 = litres an hour (a car without a drive battery), used, back: at that second, gauge: heating and climate in %
 *                   (electric car), engine: 1 = the petrol engine ran}. Written together with drive.json while a page wants both.
 */
enum { NEAR = 900 };
static struct { short used[NEAR], back[NEAR]; signed char gauge[NEAR], engine[NEAR]; int n, kw; long at; } nr;             /* tenths; second s of the drive lies at s % NEAR; the last one is "at", n of them are there. kw: 0 = the needle's %, 1 = worked out, 2 = the car's own kW: raw, which side is using is only found on the way, 3 = litres an hour */

static void near_second(void) {
    int kw = fuel_only() ? 3 : power_known() ? 2 : energy_on() ? 1 : 0;
    double x = kw == 3 ? petrol_now(last_t) : kw == 2 ? (int)val[F_KW] - 50 : kw ? en.kw : needle(), back = kw == 1 ? en.down : fmax(0, -x);
    long now = (long)d.secs;
    if ((!kw && x < -98) || (kw == 3 && x < 0)) return;           /* not known */
    if (charging() || cable()) x = back = 0;                      /* what comes out of a cable is not won back */
    if (nr.n && (kw != nr.kw || now < nr.at || now - nr.at > 40)) nr.n = 0;                 /* another unit, another drive, or a hole: it begins anew */
    for (long s = nr.n ? nr.at + 1 : now; s <= now; s++) {
        int k = (int)(s % NEAR);
        nr.used[k] = (short)lround(10 * (x + back)); nr.back[k] = (short)lround(10 * back);
        nr.gauge[k] = (signed char)(kw == 1 && (switched || silent) ? 0 : fmax(0, gauge()));           /* off: what it said last does not count any more */
        nr.engine[k] = (signed char)(engine_runs() != 0);
        if (nr.n < NEAR) nr.n++;
        nr.at = s; nr.kw = kw;
    }
}
static void near_list(const char *name, int what) {
    if (nr.kw == 2 && using_sign()) what ^= what < 2;
    put(",\"%s\":[", name);
    for (long s = nr.at - nr.n + 1; s <= nr.at && nr.n; s++) {
        int k = (int)(s % NEAR), x = what == 0 ? nr.used[k] : what == 1 ? nr.back[k] : what == 2 ? nr.gauge[k] : nr.engine[k];
        if (s > nr.at - nr.n + 1) put(",");
        if (what > 1 || x % 10 == 0) put("%d", what > 1 ? x : x / 10); else put("%.1f", x / 10.0);
    }
    put("]");
}
static void near_file(void) {
    len = 0;
    put("{\"secs\":%ld,\"kw\":%d", nr.at, nr.kw == 3 ? 2 : nr.kw > 0);
    near_list("used", 0); near_list("back", 1);
    if (kind == ELECTRIC) near_list("gauge", 2); else near_list("engine", 3);
    put("}\n");
    write_file(run_dir, "near.json", out, len, 0);
}
