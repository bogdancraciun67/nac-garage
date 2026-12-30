/*
 * garage-height - how high the car is, out of the NAC's own positioning. It asks, once every two seconds, and writes one line into RUN/height for the recorder:
 *
 *   NUMBER HEIGHT SPEED SOURCE      1, 2, 3 ...; metres above the sea; km/h as the satellites see it, -1 = not said; s = satellites, n = navigation
 *
 * A program of its own, so that the recorder never waits for an answer. It reads the place too, because it stands in the same answer, but it keeps none, writes none and shows none.
 *
 * Asked over the NAC's message bus (D-Bus), first the one, and if that has no height the other:
 *   org.genivi.positioning.EnhancedPosition, /org/genivi/enhancedpositionservice: GetPosition()        -> {34: height, 49: metres a second ...}; GetStatus() -> {112: 3 = height is good}
 *   org.genivi.navigationcore.MapMatchedPosition, /org/genivi/navigationcore:     GetPosition([162])   -> {162: height}
 * The numbers: the open GENIVI standard of both (0x22, 0x31, 0x70, 0xA2), and nachmi (RWL-Dittrich), which recorded the first one's answers in a car.
 *
 * It sets nothing and starts no program: a service that does not run is left alone (NOBODY). After ten minutes without any answer it ends, until the next start of the NAC.
 *
 *   garage-height [-b SOCKET] [-n TIMES] -o FILE
 */
#include "line.h"

static const char *bus = "/run/dbus/system_bus_socket";
static struct line hall = {-1, 0, 0, {0}};
enum { EVERY = 2, REST = 10, PATIENCE = 60 };                    /* s between two questions; after one without an answer; so many of these in a row, then it ends */

static double real(struct words *w) {                           /* eight bytes, at a multiple of eight */
    uint32_t half[2];
    double x = 0;
    w->i = (w->i + 7) & ~(size_t)7;
    half[0] = number(w); half[1] = number(w);
    if (!w->bad) memcpy(&x, half, 8);
    return x;
}
/* out of an a{qv}: the values with these numbers -> how many were there. Nothing is taken from an answer that does not look as it should */
static int values(struct message *m, const int *which, double *is, int n) {
    struct words w = m->body;
    int found = 0;
    if (strcmp(m->kinds, "a{qv}")) return 0;
    uint32_t size = number(&w);
    w.i = (w.i + 7) & ~(size_t)7;
    if (w.bad || size > w.n - (w.i < w.n ? w.i : w.n)) return 0;
    size_t end = w.i + size;
    w.n = end;
    while (!w.bad && w.i < end) {
        w.i = (w.i + 7) & ~(size_t)7;                           /* an entry begins at a multiple of eight: number (2 bytes), kind of the value (length, letter, zero), value */
        if (w.i + 5 > end) return 0;
        const unsigned char *b = w.at + w.i;
        int key = b[0] | b[1] << 8, kind = b[3];
        double x = 0;
        if (b[2] != 1 || b[4]) return 0;                        /* a value made of several: none of ours */
        w.i += 5;
        if (kind == 'd') x = real(&w);
        else if (kind == 't' || kind == 'x') { w.i = (w.i + 7) & ~(size_t)7; x = number(&w); number(&w); }
        else if (kind == 'u' || kind == 'b') x = number(&w);
        else if (kind == 'i') x = (int32_t)number(&w);
        else if (kind == 'q' || kind == 'n') { w.i = (w.i + 1) & ~(size_t)1; if (w.i + 2 > end) return 0; x = w.at[w.i] | w.at[w.i + 1] << 8; if (kind == 'n') x = (int16_t)(int)x; w.i += 2; }
        else if (kind == 'y') { if (w.i + 1 > end) return 0; x = w.at[w.i++]; }
        else if (kind == 's' || kind == 'o') text(&w);
        else return 0;
        if (w.bad) return 0;
        for (int k = 0; k < n; k++) if (which[k] == key && x == x) { is[k] = x; found++; }
    }
    return w.bad ? 0 : found;
}
static int ask(const char *who, const char *path, const char *what, const char *kinds, const unsigned char *body, size_t n, struct message *m) {      /* 1 answered, 0 not, -1 the bus is gone */
    int is = call(hall.f, who, path, who, what, NOBODY, kinds, body, n) ? answer(&hall, m) : -1;
    if (is < 0) hang(&hall);
    return is;
}
#define SKY "org.genivi.positioning.EnhancedPosition"
#define SKY_AT "/org/genivi/enhancedpositionservice"
#define MAP "org.genivi.navigationcore.MapMatchedPosition"
static int look(double *height, double *speed, char *from) {     /* 1 a height, 0 none now, -1 nobody answers */
    static const int sky[] = {34, 49}, good[] = {112}, map[] = {162};
    double x[2] = {-9999, -1}, fix[1] = {-1};
    struct message m;
    int is = ask(SKY, SKY_AT, "GetPosition", NULL, NULL, 0, &m), heard = is == 1;
    if (is < 0) return -1;
    if (is) values(&m, sky, x, 2);
    if (x[0] > -9999) {
        if ((is = ask(SKY, SKY_AT, "GetStatus", NULL, NULL, 0, &m)) < 0) return -1;
        if (is) values(&m, good, fix, 1);
        if (fix[0] < 0 || fix[0] >= 3) { *height = x[0]; *speed = x[1] < 0 ? -1 : x[1] * 3.6; *from = 's'; return 1; }
        return 0;                                               /* too few satellites for a height: the navigation has no better one */
    }
    unsigned char list[8];                                      /* a list with one number of two bytes */
    size_t n = put_number(list, 0, 2);
    list[n++] = 162; list[n++] = 0;
    if ((is = ask(MAP, "/org/genivi/navigationcore", "GetPosition", "aq", list, n, &m)) < 0) return -1;
    heard |= is == 1;
    x[0] = -9999;
    if (is && values(&m, map, x, 1)) { *height = x[0]; *speed = -1; *from = 'n'; return 1; }
    return heard ? 0 : -1;
}

int main(int argc, char **argv) {
    const char *file = NULL;
    char temp[420];
    long times = 0, number_ = 0;
    int silent = 0;
    for (int i = 1; i + 1 < argc; i += 2) {
        if (!strcmp(argv[i], "-b")) bus = argv[i + 1];
        else if (!strcmp(argv[i], "-n")) times = atol(argv[i + 1]);
        else if (!strcmp(argv[i], "-o")) file = argv[i + 1];
        else file = NULL, i = argc;
    }
    if (!file) { fprintf(stderr, "garage-height [-n TIMES] -o FILE\n"); return 2; }
#ifndef _WIN32
    prctl(PR_SET_PDEATHSIG, SIGTERM);                           /* it ends together with the recorder's script */
    signal(SIGPIPE, SIG_IGN);
#endif
    snprintf(temp, sizeof temp, "%s.new", file);
    remove(file);
    for (long k = 0; !times || k < times; k++) {
        double height = 0, speed = -1;
        char from = 's';
        struct message m;
        int is = -1;
        if (k) sleep(silent ? REST : EVERY);
        if (hall.f < 0) {
            hall.f = dial(bus);
            if (hall.f >= 0 && (!welcome(hall.f) || !hello(hall.f) || answer(&hall, &m) != 1)) hang(&hall);
        }
        if (hall.f >= 0) is = look(&height, &speed, &from);
        silent = is < 0 ? silent + 1 : 0;
        if (silent >= PATIENCE) { remove(file); return 1; }
        if (is != 1 || height < -450 || height > 6000) continue;                    /* no road is lower or higher */
        FILE *f = fopen(temp, "wb");
        if (!f) return 1;
        fprintf(f, "%ld %.1f %.1f %c\n", ++number_, height, speed, from);
        int ok = !fclose(f);
#ifdef _WIN32
        remove(file);
#endif
        if (!ok || rename(temp, file)) remove(temp);
    }
    hang(&hall);
    return 0;
}
