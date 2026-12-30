/*
 * line.h - a connection to a program of the NAC, and the answer to the last question asked on it. For garage-ask and garage-height; the language itself is in bus.h.
 */
#include "bus.h"

struct line { int f; size_t have, used; unsigned char room[32768]; };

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
