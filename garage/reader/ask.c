/*
 * garage-ask - the last value of a few signals, out of the NAC's own memory.
 *
 * Some values the car only sends when they change. The e-2008 sent its battery level for the first time almost six minutes after the start of a recording
 * (28 December 2026), and until then Garage had nothing to show. The NAC's sensor service hears everything from the start on and keeps the last value of
 * each signal for the NAC's own pages. Any program of the NAC may ask it, over the NAC's message bus (D-Bus), and that is what this program does:
 *
 *   com.contiautomotive.sensor, /com/contiautomotive/sensor: ISensorConnection.getSockAddress()       -> the address of a line of our own
 *   on that line, /com/contiautomotive/sensorserver:         ISensorServer.getSignals([number])       -> number, state, the bytes as the car sent them
 *
 * These two questions and "hello" are all it ever says. It sets nothing, wants no announcements, and starts no program. It asks for the first number every
 * five seconds until there is a value or its time is over, then once for each of the others, writes down what it heard and ends:
 *
 *   FILE    NUMBER VALUE STATE     one line each. Zero may also mean "not heard yet", and all ones "not valid": both are left out. A few signals begin with another
 *                                  value (range 511, days until the service 4095): garaged knows them
 *
 * garaged starts it after a start of the NAC, only for what the car has not said by itself (early.h).
 *
 *   garage-ask [-b SOCKET] [-t SECONDS] -o FILE NUMBER...           0: the first number has a value
 *
 * The questions and the shape of the answers: read in the NAC's own programs (44.07.33.32) and in nachmi (RWL-Dittrich), which asks the same way on an e-208.
 */
#include "bus.h"

#define SENSORS "com.contiautomotive.sensor"
enum { MOST = 40, PAUSE = 5, LINES = 2 };                       /* LINES: the service opens a new door for each time it is asked for one, so not more often than that */
static const char *bus = "/run/dbus/system_bus_socket";
struct line { int f; size_t have, used; unsigned char room[32768]; };
static struct line hall = {-1, 0, 0, {0}}, own = {-1, 0, 0, {0}};           /* the bus, and the line of our own */

static double now(void) {
#ifdef _WIN32
    return GetTickCount64() / 1000.0;
#else
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec + t.tv_nsec / 1e9;
#endif
}
static void hang(struct line *l) { if (l->f >= 0) hang_up(l->f); l->f = -1; l->have = l->used = 0; }
static int answer(struct line *l, struct message *m) {          /* to the last call: 1 there it is, 0 refused, -1 the line is dead. What else comes in is not for us */
    double until = now() + 10;
    for (;;) {
        memmove(l->room, l->room + l->used, l->have - l->used);
        l->have -= l->used; l->used = 0;
        size_t all = one_message(l->room, l->have, sizeof l->room, m);
        if (all == NO_MESSAGE || all > sizeof l->room) return -1;
        if (all) {
            l->used = all;
            if (m->answers == calls && (m->kind == ANSWER || m->kind == REFUSAL)) return m->kind == ANSWER;
            continue;
        }
        long n = now() > until ? 0 : (long)hear(l->f, l->room + l->have, sizeof l->room - l->have);
        if (n <= 0) return -1;
        l->have += (size_t)n;
    }
}
static int own_line(void) {                                     /* 1 open, 0 the service is not there (yet), -1 it is, but there is no way in */
    struct message m;
    char address[200];
    if (hall.f < 0) {
        hall.f = dial(bus);
        if (hall.f < 0 || !welcome(hall.f) || !hello(hall.f) || answer(&hall, &m) != 1) { hang(&hall); return 0; }
    }
    int is = call(hall.f, SENSORS, "/com/contiautomotive/sensor", SENSORS ".ISensorConnection", "getSockAddress", NOBODY, NULL, NULL, 0) ? answer(&hall, &m) : -1;
    if (is < 0) hang(&hall);
    if (is < 1 || strcmp(m.kinds, "s")) return 0;
    snprintf(address, sizeof address, "%s", text(&m.body));
    own.f = dial(address);                                      /* the bus stays open meanwhile: the service sees who asked */
    if (own.f >= 0 && welcome(own.f)) return 1;
    hang(&own);
    return -1;
}
static int signal_of(int wanted, unsigned long long *value, int *state) {      /* 1 a value, 0 none yet, -1 the service does not know this number, -2 the line is dead */
    unsigned char b[8];
    struct message m;
    size_t n = put_number(b, put_number(b, 0, 4), (uint32_t)wanted);            /* a list with one number: an unknown one would spoil the answer for the others */
    int is = call(own.f, NULL, "/com/contiautomotive/sensorserver", SENSORS ".ISensorServer", "getSignals", 0, "ai", b, n) ? answer(&own, &m) : -1;
    if (is < 0) { hang(&own); return -2; }
    if (!is || strcmp(m.kinds, "a(iiay)")) return -1;
    struct words w = m.body;
    if (number(&w) < 12) return 0;
    w.i = 8;                                                    /* an entry begins at a multiple of eight */
    uint32_t it = number(&w), how = number(&w), size = number(&w);
    if (w.bad || it != (uint32_t)wanted || size > 8 || size > w.n - w.i) return -1;
    *value = 0; *state = (int)how;
    for (uint32_t k = 0; k < size; k++) *value = *value << 8 | w.at[w.i + k];
    return *value && *value != ~0ULL >> (64 - 8 * size);        /* all ones: "not valid" */
}

int main(int argc, char **argv) {
    static unsigned long long value[MOST];
    static int which[MOST], state[MOST], is[MOST];
    const char *file = NULL;
    char temp[420];
    int n = 0, secs = 60, lines = 0;
    for (int i = 1; i < argc; i++) {
        if (argv[i][0] == '-' && i + 1 < argc) {
            if (!strcmp(argv[i], "-b")) bus = argv[++i];
            else if (!strcmp(argv[i], "-t")) secs = atoi(argv[++i]);
            else if (!strcmp(argv[i], "-o")) file = argv[++i];
            else { fprintf(stderr, "garage-ask: what is %s?\n", argv[i]); return 2; }
        } else if (n < MOST && atoi(argv[i]) > 0) which[n++] = atoi(argv[i]);
    }
    if (!file || !n || secs < 1 || secs > 600) { fprintf(stderr, "garage-ask -o FILE NUMBER...\n"); return 2; }
#ifndef _WIN32
    prctl(PR_SET_PDEATHSIG, SIGTERM);                           /* it ends together with garaged */
    signal(SIGPIPE, SIG_IGN);
    signal(SIGALRM, SIG_DFL);
    alarm((unsigned)secs + 60);                                 /* whatever happens: then it is over */
#endif
    double end = now() + secs;
    for (;;) {
        if (own.f < 0) {
            int way = lines < LINES ? own_line() : -1;
            if (way) lines++;                                   /* one was opened for us */
            if (way < 0 && lines >= LINES) break;
        }
        if (own.f >= 0) is[0] = signal_of(which[0], &value[0], &state[0]);
        if (is[0] == 1 || is[0] == -1 || now() + PAUSE > end) break;
        sleep(PAUSE);
    }
    for (int i = 1; i < n && own.f >= 0; i++) is[i] = signal_of(which[i], &value[i], &state[i]);
    hang(&own); hang(&hall);
    snprintf(temp, sizeof temp, "%s.new", file);
    FILE *f = fopen(temp, "wb");
    if (!f) { perror(temp); return 1; }
    for (int i = 0; i < n; i++) if (is[i] == 1) fprintf(f, "%d %llu %d\n", which[i], value[i], state[i]);
    int ok = !ferror(f);
    ok = !fclose(f) && ok;
#ifdef _WIN32
    remove(file);
#endif
    if (!ok || rename(temp, file)) { remove(temp); return 1; }
    return is[0] == 1 ? 0 : 1;
}
