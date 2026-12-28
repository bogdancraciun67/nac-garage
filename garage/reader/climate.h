/*
 * climate.h - part of garaged: where the battery's energy goes. Made for the electric car.
 *
 * The car says the battery's power in whole kW (message 1E7, five times a second). For the gauge "Accessories consumption" of the
 * cluster it says what heating and air conditioning take, but only in % of a highest value that it does not name (3E1, once a second).
 * While the car stands ready to drive, its motor takes nothing: then   battery power = everything else + % x scale.
 * garaged collects such seconds in steps of 5 % and lays a straight line through them. The power comes in whole kW, so each step may be
 * half a kW wrong: from the number of steps and how far they are apart garaged also works out how sure the line is. Only when the
 * scale is known to +-20 % are there any kW for the pages; before, there is only the car's own %. The more levels it has seen, the
 * better it gets. What the pages show from it is worked out, not measured, and they say so.
 *
 *   DATA/climate.txt   the seconds collected so far, one line a step: step;seconds;sum of the %;sum of the kW
 */
enum { STEPS = 21, ENOUGH = 10, MOST = 600 };                    /* steps of 5 %, seconds in a step before it counts, and at most */
#define NO_VALUE 63                /* 0x3F: what the car sends while it has none. A real 63 % counts once another value was seen */
static struct {
    double n[STEPS], a[STEPS], b[STEPS];                         /* seconds, sum of %, sum of kW */
    double scale, base;                                          /* kW for 1 %, kW of everything else */
    double off, base_off;                                        /* how sure (in 19 of 20 cases): +-% of the scale, +-kW */
    int steps, ok, changed;
} cl;
static int gauge_moves;                                          /* the % had another value than NO_VALUE */

static double gauge(void) {                                      /* heating and climate in %, -1 = not known; only used for the electric car */
    if (kind != ELECTRIC || !seen[F_AUX] || val[F_AUX] > 100 || (val[F_AUX] == NO_VALUE && !gauge_moves)) return -1;
    return (double)val[F_AUX];
}
static void climate_line(void) {                                 /* the straight line through the steps that have enough seconds */
    double n = 0, sa = 0, sb = 0, saa = 0, sab = 0, off = 0;
    cl.ok = 0;
    for (int k = 0; k < STEPS; k++) if (cl.n[k] >= ENOUGH) {
        double a = cl.a[k] / cl.n[k], b = cl.b[k] / cl.n[k];
        n++; sa += a; sb += b; saa += a * a; sab += a * b;
    }
    cl.steps = (int)n;
    double wide = n ? saa - sa * sa / n : 0;                     /* how far the steps are apart */
    if (n < 3 || wide < 1000) return;
    double scale = (sab - sa * sb / n) / wide, base = (sb - scale * sa) / n;
    for (int k = 0; k < STEPS; k++) if (cl.n[k] >= ENOUGH) {
        double e = cl.b[k] / cl.n[k] - base - scale * cl.a[k] / cl.n[k];
        off += e * e;
    }
    if (scale < 0.02 || scale > 0.15 || base < -0.6 || base > 3 || sqrt(off / n) > 0.5) return;      /* 2 to 15 kW at 100 %, and a line it must be */
    cl.scale = scale; cl.base = base > 0 ? base : 0;
    cl.off = 100 * 2 * 0.29 / sqrt(wide) / scale;                /* 0.29: what cutting to whole numbers costs, as a standard deviation */
    cl.base_off = 2 * 0.29 * sqrt(1 / n + sa * sa / n / n / wide);
    cl.ok = cl.off <= 20;
}
static void climate_second(double t) {                           /* once a second: does the motor surely take nothing? */
    static double since = -1;
    double a = gauge(), kw = power_known() ? ((int)val[F_KW] - 50) * (using_sign() ? -1 : 1) : -1;
    int still = known(F_SPEED) && speed() == 0 && seen[F_READY] && val[F_READY] == 1
        && !(seen[F_CHARGE] && val[F_CHARGE] == 1) && !(seen[F_PLUG] && val[F_PLUG])
        && (known(F_NEEDLE) ? abs((int)val[F_NEEDLE] - 100) <= 2 : seen[F_GEAR] && val[F_GEAR] == 0);
    if (!still || a < 0 || kw < 0 || !(sign_set || learned || sign_evidence())) { since = -1; return; }
    if (since < 0 || since > t) since = t;
    if (t - since < 3) return;                                   /* the values come one after the other */
    int k = (int)((a + 2.5) / 5);
    if (cl.n[k] >= MOST) { cl.n[k] /= 2; cl.a[k] /= 2; cl.b[k] /= 2; }      /* newer seconds count more */
    cl.n[k]++; cl.a[k] += a; cl.b[k] += kw;
    cl.changed = 1;
    if (cl.n[k] == ENOUGH || (int)cl.n[k] % 20 == 0) climate_line();
}
static void climate_save(void) {
    if (!cl.changed) return;
    len = 0;
    put("# heating and climate: step of 5 %%;seconds;sum of the %%;sum of the kW (standing, ready to drive)\n");
    for (int k = 0; k < STEPS; k++) if (cl.n[k] > 0) put("%d;%.1f;%.1f;%.1f\n", k, cl.n[k], cl.a[k], cl.b[k]);
    if (!write_file(data_dir, "climate.txt", out, len, 1)) cl.changed = 0;
}
static void climate_load(void) {
    char line[120];
    FILE *f = fopen(path(data_dir, "climate.txt"), "rb");
    while (f && fgets(line, sizeof line, f)) {
        int k; double n, a, b;
        if (sscanf(line, "%d;%lf;%lf;%lf", &k, &n, &a, &b) != 4 || k < 0 || k >= STEPS || !(n >= 1 && n <= MOST + 1)) continue;
        if (!(a >= 0 && a <= 100 * n && fabs(a / n - 5 * k) <= 3 && b >= 0 && b <= 50 * n)) continue;      /* damaged */
        cl.n[k] = n; cl.a[k] = a; cl.b[k] = b;
    }
    if (f) fclose(f);
    climate_line();
}
