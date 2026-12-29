/*
 * moments.h - part of garaged: three things worth telling, for the designs and the pages. Everything here is read or counted, nothing is sent.
 *
 *   stretch    how much came back on one long way of slowing down. Pulling away now and then belongs to it; it ends when nothing came back for PAUSE seconds
 *   charging   the battery's % while the car stands at a cable, with the second at which each % was reached. Only as long as the NAC is awake
 *   reminder   switched off after a drive, with the battery below the owner's own limit, and no cable in: "plug me in"
 *
 *   DATA/charges.csv   one line for each time at the cable that brought at least 1 %
 *   RUN/remind         there while the reminder counts: "BATTERY% LIMIT%"
 *   DATA/settings.txt  plug=35 is that limit, plug=0 no reminder; without the line 35
 */
enum { PAUSE = 30, LONG = 20, CALM = 10, OVER = 120, CSTEPS = 101 };      /* seconds; CALM: so long it must charge before it counts, OVER: so long not, before it is over */
#define WON_KM 0.2                 /* a stretch is told from here on ... */
#define WON_KWH 0.1                /* ... or from here on */
#define MOSTLY 0.4                 /* and only if something came back for so much of its time: braking at every light is no such stretch */

struct won { double km, kwh, secs, all; };                       /* secs: with something coming back; all: with the pauses between */
static struct { struct won now, good, last, most; double gap, at; int number; } st;           /* good: the present one, as it was when it was worth telling */
static void stretch_new(void) { memset(&st, 0, sizeof st); }
static int worth(const struct won *w) { return w->secs >= LONG && w->secs >= MOSTLY * w->all && (w->km >= WON_KM || w->kwh >= WON_KWH); }
static void stretch_end(void) {
    if (st.good.secs > 0) {
        st.number++; st.last = st.good;
        st.most.km = fmax(st.most.km, st.good.km); st.most.kwh = fmax(st.most.kwh, st.good.kwh);
    }
    st.gap = 0; memset(&st.now, 0, sizeof st.now); memset(&st.good, 0, sizeof st.good);
}
static void stretch(double t, double dt, double v) {             /* dt seconds passed with the values as they were; after d.secs has grown */
    double kw = power_known() ? ((int)val[F_KW] - 50) * (using_sign() ? -1 : 1) : 0;
    double rate = known(F_WON) && v > 0 && !won_by() ? 2.0 * val[F_WON] : 0;                /* km of range an hour */
    int back = v > 0 && (power_known() ? kw < 0 && !(engine_runs() && !slowing(t)) : rate > 0);
    if (back) {
        st.now.all += st.gap + dt; st.gap = 0;
        st.now.secs += dt; st.now.km += rate * dt / 3600; st.now.kwh += (energy_on() ? en.down : -kw) * dt / 3600;
        if (worth(&st.now)) { st.good = st.now; st.at = d.secs; }
    } else if (st.now.secs > 0 && (st.gap += dt) > PAUSE) stretch_end();
}
static void stretch_live(void) {
    int now = st.good.secs > 0;                                  /* 1: it may still grow */
    const struct won *w = now ? &st.good : &st.last;
    if (!now && !st.number) return;
    put(",\"stretch\":{\"now\":%d,\"number\":%d,\"secs\":%.0f,\"ago\":%.0f", now, st.number + now, w->secs, d.secs - st.at);
    if (w->km > 0) put(",\"km\":%.2f,\"mostkm\":%.2f", w->km, fmax(st.most.km, w->km));
    if (w->kwh > 0) put(",\"kwh\":%.3f,\"mostkwh\":%.3f", w->kwh, fmax(st.most.kwh, w->kwh));
    put("}");
}

/* ---- at the cable ---- */
static struct { double t0, t, quiet, calm, soc_t[CSTEPS]; int on, n, soc[CSTEPS], kw; double temp; } ch;
static int charging(void) {                                      /* at this moment: it stands, no engine runs, and the car says so itself */
    return kind != PETROL && !silent && known(F_SOC) && speed() == 0 && !engine_runs() && ((seen[F_CHARGE] && val[F_CHARGE] == 1) || (known(F_WON) && val[F_WON]));
}
static double cable_kw(void) {                                   /* what goes into the battery of the e-2008 (energy.h), worked out. 0: not known */
    if (known(F_WON) && val[F_WON]) return 2 * PER_KM * (double)val[F_WON];                /* the range that comes in per hour, as the car says it */
    double secs = ch.n > 2 ? ch.soc_t[ch.n - 1] - ch.soc_t[ch.n - 2] : 0;                  /* or how long the last whole % took */
    return secs > 0 ? FULL_KWH * 36 * (ch.soc[ch.n - 1] - ch.soc[ch.n - 2]) / secs : 0;
}
static int append(const char *name, long end);                   /* garaged.c */
static long lines_end(const char *name) {                        /* where the last whole line of a file ends: a line can be cut off by a power cut */
    static char b[8192];                                         /* longer than any line here */
    FILE *f = fopen(path(data_dir, name), "rb");
    if (!f) return 0;
    long size = fseek(f, 0, SEEK_END) ? 0 : ftell(f), from = size > (long)sizeof b ? size - (long)sizeof b : 0;
    long n = fseek(f, from, SEEK_SET) ? 0 : (long)fread(b, 1, sizeof b, f);
    fclose(f);
    while (n && b[n - 1] != '\n') n--;
    return n ? from + n : from ? size : 0;
}
static void charge_end(void) {                                   /* one line, if it brought anything */
    if (!ch.on) return;
    ch.on = 0; ch.calm = 0;
    double start = wall() - (last_t - ch.t0);
    int gained = ch.soc[ch.n - 1] - ch.soc[0];
    if (!record || gained < 1 || start < DATE || epoch_closes()) return;
    long end = lines_end("charges.csv");
    len = 0;
    if (!end) put("# start;seconds;battery %% at start;at end;outside;highest kW;when each %% was reached (seconds:%%)\n");
    put("%.0f;%.0f;%d;%d;", start, ch.t - ch.t0, ch.soc[0], ch.soc[ch.n - 1]);
    if (ch.temp > -99) put("%.1f", ch.temp);
    put(";"); if (ch.kw) put("%d", ch.kw);
    put(";");
    for (int i = 0; i < ch.n; i++) put("%s%.0f:%d", i ? "," : "", ch.soc_t[i] - ch.t0, ch.soc[i]);
    put("\n");
    append("charges.csv", end);                                  /* the whole line or nothing */
}
static void charge_second(double t) {
    if (charging()) {
        int soc = (int)val[F_SOC];
        ch.quiet = 0;
        if (!ch.on) {
            if (!ch.calm || ch.calm > t) ch.calm = t;
            if (t - ch.calm < CALM) return;
            double since = ch.calm;
            memset(&ch, 0, sizeof ch);
            ch.on = ch.n = 1; ch.t0 = ch.soc_t[0] = since; ch.soc[0] = soc; ch.temp = -99;
        }
        ch.t = t;
        if (known(F_TEMP)) ch.temp = val[F_TEMP] * 0.5 - 40;
        if (power_known()) { int kw = abs((int)val[F_KW] - 50); if (kw > ch.kw) ch.kw = kw; }
        if (soc > ch.soc[ch.n - 1] && ch.n < CSTEPS) { ch.soc_t[ch.n] = t; ch.soc[ch.n++] = soc; }
        return;
    }
    ch.calm = 0;
    if (speed() > 3) { charge_end(); ch.n = 0; }                 /* driven off: what was at the cable is over */
    else if (ch.on && ++ch.quiet >= OVER) charge_end();
}
static void charge_live(double t) {
    if (!ch.n) return;
    put(",\"charge\":{\"on\":%d,\"secs\":%.0f", ch.on, (ch.on ? t : ch.t) - ch.t0);
    if (ch.on && known(F_LEFT)) put(",\"left\":%d", 5 * (int)val[F_LEFT]);                  /* minutes, as the car says them */
    put(",\"steps\":[");
    for (int i = 0; i < ch.n; i++) put("%s[%.0f,%d]", i ? "," : "", ch.soc_t[i] - ch.t0, ch.soc[i]);
    put("]}");
}

/* ---- plug me in ---- */
static int limit = 35, reminding, went;                          /* went: it moved since the ignition came on */
static void remind(int yes) {
    if (yes == reminding) return;
    reminding = yes;
    if (!yes) { remove(path(run_dir, "remind")); return; }
    char line[24];
    int n = snprintf(line, sizeof line, "%d %d\n", (int)val[F_SOC], limit);
    write_file(run_dir, "remind", line, n, 0);
}
static int cable(void) { return seen[F_PLUG] && val[F_PLUG]; }   /* the cluster's cable lamp: on or flashing */
static void switched_off(void) {                                 /* the ignition has just gone off */
    int was = went;
    went = 0;
    if ((kind == HYBRID || kind == ELECTRIC) && limit > 0 && was && known(F_SOC) && (int)val[F_SOC] < limit && !cable() && !charging()) remind(1);
}
