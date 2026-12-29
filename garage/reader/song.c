/*
 * garage-song - which song does the phone play through Android Auto? For the designs only.
 *
 * The NAC's Android Auto service announces every new song on the NAC's own message bus (D-Bus), for the cluster and the media page. This
 * program listens for three of its announcements and one of the bus, all of them rare, and writes what they say into one small file for the open design:
 *
 *   newPlaybackMetadata   once per song: song, artist, album, length
 *   newAudioStatus        music begins or ends
 *   newConnectionState    the phone is there or gone
 *   NameOwnerChanged      the Android Auto service itself has ended (from the bus)
 *
 *   RUN/song   {"song":"...","artist":"...","album":"...","secs":291,"on":1}      gone when nothing plays any more
 *
 * It asks nobody anything and calls no program of the NAC: the only words it says are "hello" and "tell me these four", to the bus itself. It
 * sleeps in between. The songs are kept nowhere: the file lies in the memory (/tmp) and is gone with the phone.
 *
 * A program of its own, not a part of garaged: if it ever ends, the drives are recorded as before and the design only shows no song.
 * garage.sh starts it beside garaged, only with "designs=on" in garage.conf, and it ends together with garaged.
 *
 *   garage-song [-r RUN-FOLDER] [-b SOCKET]
 *   garage-song [-r RUN-FOLDER] -f FILE      what the bus would send, out of a file (tests)
 *
 * The announcements and their contents: psa-nac-toolbox (docs/research/ANDROID_AUTO.md), seen there on a NAC. Not seen in our cars yet.
 */
#include "bus.h"

#define FROM "com.contiautomotive.AAPService"
enum { ROOM = 32768, TEXT = 160, MEDIA = 3, GONE = 4 };         /* TEXT: longer than any line of a design. MEDIA: the stream with the music */

static const char *run_dir = "/tmp/garage", *bus = "/run/dbus/system_bus_socket";
static char song[TEXT], artist[TEXT], album[TEXT];
static unsigned secs;
static int on = 1;                                              /* until it is said otherwise: a new song is announced while it plays */

/* ---- the file for the design ---- */
static char *quoted(char *p, const char *name, const char *text) {      /* one word of the file; p has room for it */
    p += sprintf(p, "\"%s\":\"", name);
    for (; *text; text++) {
        unsigned char c = (unsigned char)*text;
        if (c == '"' || c == '\\') *p++ = '\\';
        *p++ = c < 32 ? ' ' : (char)c;
    }
    return p + sprintf(p, "\",");
}
static void write_song(void) {
    char name[300], temp[310], line[6 * TEXT + 200], *p = line;
    snprintf(name, sizeof name, "%s/song", run_dir);
    snprintf(temp, sizeof temp, "%s.new", name);
    if (!song[0] && !artist[0]) { remove(name); return; }
    *p++ = '{';
    p = quoted(p, "song", song); p = quoted(p, "artist", artist); p = quoted(p, "album", album);
    p += sprintf(p, "\"secs\":%u,\"on\":%d}\n", secs, on);
    int f = open(temp, O_WRONLY | O_CREAT | O_TRUNC
#ifdef _WIN32
                 | O_BINARY
#endif
                 , 0644);
    if (f < 0) return;
    int ok = write(f, line, (size_t)(p - line)) == p - line;
    ok = !close(f) && ok;
#ifdef _WIN32
    remove(name);
#endif
    if (!ok || rename(temp, name)) remove(temp);
}

/* ---- what the announcements say ---- */
static void keep(char *to, const char *s) {                     /* as much as there is room for, and no half letter at the end */
    size_t n = strlen(s);
    if (n > TEXT - 1) for (n = TEXT - 1; n && ((unsigned char)s[n] & 0xc0) == 0x80; ) n--;
    memcpy(to, s, n);
    to[n] = 0;
}
static void nothing(void) { song[0] = artist[0] = album[0] = 0; secs = 0; on = 1; }
static void heard(const char *who, const char *what, const char *kinds, struct words w) {
    if (!strcmp(who, FROM ".Media") && !strcmp(what, "newPlaybackMetadata") && !strncmp(kinds, "ssssssu", 7)) {
        text(&w);                                               /* which phone: not kept */
        const char *a = text(&w), *b = text(&w), *c = text(&w);
        text(&w); text(&w);                                     /* its picture, its list */
        uint32_t s = number(&w);
        if (w.bad) return;
        keep(song, a); keep(album, b); keep(artist, c);
        secs = s < 86400 ? s : 0;
        on = 1;
    } else if (!strcmp(who, FROM ".ResourceSynchronization") && !strcmp(what, "newAudioStatus") && !strcmp(kinds, "siii")) {
        text(&w);
        uint32_t stream = number(&w); number(&w);
        uint32_t state = number(&w);
        if (w.bad || stream != MEDIA || (state != 1 && state != 2) || on == (state == 1)) return;
        on = state == 1;
    } else if (!strcmp(who, FROM ".CEDevice") && !strcmp(what, "newConnectionState") && !strncmp(kinds, "sii", 3)) {
        text(&w); number(&w);
        if (number(&w) != GONE || w.bad) return;
        nothing();
    } else if (!strcmp(who, "org.freedesktop.DBus") && !strcmp(what, "NameOwnerChanged") && !strcmp(kinds, "sss")) {
        const char *name = text(&w);
        text(&w);
        const char *owner = text(&w);
        if (w.bad || strcmp(name, FROM) || owner[0]) return;
        nothing();
    } else return;
    write_song();
}
static unsigned char room[ROOM];
static size_t have, skip;
static int feed(const unsigned char *p, size_t n) {             /* what came in, in pieces of any size. 0 = the bus speaks another language */
    while (n || have) {
        if (skip) { size_t k = skip < n ? skip : n; skip -= k; p += k; n -= k; if (skip || !n) return 1; }
        size_t k = n < ROOM - have ? n : ROOM - have;
        memcpy(room + have, p, k); have += k; p += k; n -= k;
        struct message m;
        size_t all = one_message(room, have, ROOM, &m);
        if (all == NO_MESSAGE) return 0;
        if (!all) { if (n) continue; return 1; }
        if (all > have) { skip = all - have; have = 0; continue; }                 /* a very long one: not for us */
        if (m.kind == ANNOUNCEMENT) heard(m.who, m.what, m.kinds, m.body);
        memmove(room, room + all, have - all); have -= all;
    }
    return 1;
}

/* ---- the bus ---- */
#ifndef _WIN32
static volatile sig_atomic_t stop;
static void on_signal(int s) { (void)s; stop = 1; }
static int tell_me(int to, const char *which) {                 /* the only wish it ever has, and only to the bus itself */
    unsigned char b[300];
    return call(to, "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "AddMatch", QUIET, "s", b, put_text(b, 0, which));
}
static int bus_opened(void) {
    int f = dial(bus);
    if (f < 0) return -1;
    if (!welcome(f) || !hello(f)
        || !tell_me(f, "type='signal',interface='" FROM ".Media',member='newPlaybackMetadata'")
        || !tell_me(f, "type='signal',interface='" FROM ".ResourceSynchronization',member='newAudioStatus'")
        || !tell_me(f, "type='signal',interface='" FROM ".CEDevice',member='newConnectionState'")
        || !tell_me(f, "type='signal',sender='org.freedesktop.DBus',member='NameOwnerChanged',arg0='" FROM "'")) { close(f); return -1; }
    patience(f, 0);
    return f;
}
static int listen_on(void) {
    struct sigaction a;
    int tries = 0;
    memset(&a, 0, sizeof a);
    a.sa_handler = on_signal;                                   /* no SA_RESTART: a waiting read() comes back */
    sigaction(SIGTERM, &a, 0); sigaction(SIGINT, &a, 0);
    signal(SIGPIPE, SIG_IGN);
    prctl(PR_SET_PDEATHSIG, SIGTERM);                           /* it ends together with garaged */
    if (getppid() == 1) return 0;
    write_song();                                               /* one from before counts for nothing */
    while (!stop && tries++ < 20) {                             /* the bus may not be there yet; and it never comes back in a NAC that is going down */
        int f = bus_opened();
        while (f >= 0 && !stop) {
            unsigned char b[4096];
            ssize_t n = read(f, b, sizeof b);
            if (n < 0 && errno == EINTR) continue;
            if (n <= 0 || !feed(b, (size_t)n)) break;
        }
        if (f >= 0) close(f);
        have = skip = 0; nothing(); write_song();
        if (!stop) sleep(10);
    }
    return 0;
}
#endif

int main(int argc, char **argv) {
    const char *file = NULL;
    for (int i = 1; i + 1 < argc; i += 2) {
        if (!strcmp(argv[i], "-r")) run_dir = argv[i + 1];
        else if (!strcmp(argv[i], "-b")) bus = argv[i + 1];
        else if (!strcmp(argv[i], "-f")) file = argv[i + 1];
        else { fprintf(stderr, "garage-song: what is %s?\n", argv[i]); return 2; }
    }
    if (file) {
        unsigned char b[777];
        FILE *f = fopen(file, "rb");
        if (!f) { perror(file); return 1; }
        int ok = 1;
        for (size_t n; ok && (n = fread(b, 1, sizeof b, f)) > 0; ) ok = feed(b, n);
        fclose(f);
        return ok ? 0 : 3;
    }
#ifdef _WIN32
    return 2;
#else
    return listen_on();
#endif
}
