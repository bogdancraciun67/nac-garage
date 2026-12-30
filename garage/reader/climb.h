/*
 * climb.h - part of garaged: how many metres a drive goes up and down. The heights come from garage-height (height.c), a line every two seconds in RUN/height; without it, or
 * without satellites, there is simply nothing here. "height=on" in garage.conf starts that program (garage.sh).
 *
 *   - Only while the car drives: a height wanders by some metres while it stands.
 *   - The middle one of the last five counts, so a single wrong one does nothing.
 *   - Up or down counts from STEP metres on, all of them then: the wandering of a flat road does not add up.
 *   - No road is steeper than STEEP. A jump beyond that is an error of the satellites: it goes on from there, and the jump counts for nothing. So does a height
 *     that comes with a speed that is not the car's: one owner saw the position run away while the car was parked (psa-nac-toolbox).
 *
 * A drive keeps its heights measured from its own beginning, never above the sea and never a place.
 */
enum { STEP = 8, FIVE = 5, FLAT = 100000 };                      /* FLAT: added to a height in a column, so that 0 stays "not known" */
#define STEEP 0.2
static struct { double last[FIVE]; int n; double last_km, at_km, ref, now, first; int on; long number; double came; } hi;
static FILE *heights;                                            /* --replay with -h: the heights beside a log, "SECONDS HEIGHT SPEED" a line */

static double middle5(void) {
    double x[FIVE];
    memcpy(x, hi.last, sizeof x);
    for (int i = 1; i < FIVE; i++) for (int k = i; k > 0 && x[k] < x[k - 1]; k--) { double y = x[k]; x[k] = x[k - 1]; x[k - 1] = y; }
    return x[FIVE / 2];
}
static void climb_new(void) { hi.n = 0; hi.on = 0; }              /* another drive: it begins at its own height */
static void climb_height(double t, double height, double by_sky) {
    double v = speed();
    if (v < 5 || (by_sky >= 0 && fabs(by_sky - v) > 15 + 0.15 * v)) return;
    if (hi.n && d.km - hi.last_km > 0.3) hi.n = 0;               /* a tunnel: the heights from before it are not mixed with those behind it */
    hi.last_km = d.km;
    if (hi.n == FIVE) memmove(hi.last, hi.last + 1, (FIVE - 1) * sizeof *hi.last); else hi.n++;
    hi.last[hi.n - 1] = height;
    if (hi.n < FIVE) return;
    double x = middle5(), way = (d.km - hi.at_km) * 1000;
    if (!hi.on) {                                                /* the first one of this drive, or since the start of this program */
        hi.on = 1; hi.ref = hi.now = x; hi.first = x - d.rise;
    } else if (fabs(x - hi.now) > STEEP * way + STEP) {          /* a jump: the drive goes on at the height it had */
        hi.first += x - hi.now; hi.ref += x - hi.now; hi.now = x;
    } else {
        d.high_km += way / 1000;
        hi.now = x;
        if (x - hi.ref >= STEP) { d.climb += x - hi.ref; hi.ref = x; }
        if (hi.ref - x >= STEP) { d.fall += hi.ref - x; hi.ref = x; }
        d.rise = x - hi.first;
    }
    hi.at_km = d.km; hi.came = t;
    column()->high = (float)(d.rise + FLAT);
}
static void climb_second(double t) {
    double height, sky, when;
    long number, at;
    if (heights) {
        while (at = ftell(heights), fscanf(heights, "%lf %lf %lf", &when, &height, &sky) == 3) {
            if (when > t) { fseek(heights, at, SEEK_SET); break; }
            climb_height(t, height, sky);
        }
        return;
    }
    if (!stamp_of(run_dir, "height")) return;
    FILE *f = fopen(path(run_dir, "height"), "rb");
    if (!f) return;
    if (fscanf(f, "%ld %lf %lf", &number, &height, &sky) == 3 && number != hi.number) { hi.number = number; climb_height(t, height, sky); }
    fclose(f);
}
static int climbed(void) { return d.high_km >= 0.3; }
static void climb_live(double t) {                               /* the metres above the sea only here, on the page, for the moment */
    if (hi.on && t - hi.came < 120) put(",\"height\":%.0f", hi.now);
}
static void climb_drive(void) { if (climbed()) put(",\"climb\":%.0f,\"fall\":%.0f,\"rise\":%.0f,\"highkm\":%.2f", d.climb, d.fall, d.rise, d.high_km); }
static void climb_row(const char *open, const char *none, const char *close) {      /* metres above or below the beginning, one a column */
    put("%s", open);
    for (int i = 0; i < d.cols; i++) if (d.col[i].high > 0) put("%s%.0f", i ? "," : "", d.col[i].high - FLAT); else put("%s%s", i ? "," : "", none);
    put("%s", close);
}
