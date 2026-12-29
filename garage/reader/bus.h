/*
 * bus.h - as much of D-Bus, the language of the NAC's programs, as garage-song and garage-ask need: to get connected, to read what comes in, to write a
 * call. No library of the NAC is used, so nothing depends on its version. On the PC (tests) the same over TCP instead of the NAC's own sockets.
 */
#ifndef _GNU_SOURCE
#define _GNU_SOURCE                                             /* for struct ucred */
#endif
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#ifdef _WIN32
#include <winsock2.h>
#define hear(f, b, n) recv(f, (char *)(b), (int)(n), 0)
#define tell(f, b, n) send(f, (const char *)(b), (int)(n), 0)
#define hang_up(f) closesocket(f)
#else
#include <sys/prctl.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <sys/un.h>
#define hear(f, b, n) read(f, b, n)
#define tell(f, b, n) write(f, b, n)
#define hang_up(f) close(f)
#endif

enum { CALL = 1, ANSWER = 2, REFUSAL = 3, ANNOUNCEMENT = 4 };
#define NO_MESSAGE ((size_t)-1)

/* ---- reading. Everything in a message has a length in front; nothing is read beyond what has arrived ---- */
struct words { const unsigned char *at; size_t i, n; int bad; };
static uint32_t number(struct words *w) {
    w->i = (w->i + 3) & ~(size_t)3;
    if (w->bad || w->i + 4 > w->n) { w->bad = 1; return 0; }
    const unsigned char *p = w->at + w->i;
    w->i += 4;
    return p[0] | p[1] << 8 | p[2] << 16 | (uint32_t)p[3] << 24;
}
static const char *text(struct words *w) {
    uint32_t n = number(w);
    if (w->bad || n >= w->n - w->i || w->at[w->i + n]) { w->bad = 1; return ""; }
    const char *s = (const char *)w->at + w->i;
    w->i += n + 1;
    return s;
}
struct message { int kind; uint32_t answers; const char *who, *what, *kinds; struct words body; };        /* answers: the number of the call. kinds: of the values in the body, a letter each */
/* the first message in b -> its length. 0 = not all of it is there; more than there is: longer than there is room for; NO_MESSAGE. kind 0: there is one, but not one that can be read */
static size_t one_message(const unsigned char *b, size_t have, size_t room, struct message *m) {
    memset(m, 0, sizeof *m);
    m->who = m->what = m->kinds = "";
    if (have < 16) return 0;
    struct words w = {b, 4, 16, 0};
    uint32_t body = number(&w); number(&w);
    uint32_t fields = number(&w);
    if (b[0] != 'l' || body > 1 << 27 || fields > 1 << 26) return NO_MESSAGE;
    size_t head = 16 + (((size_t)fields + 7) & ~(size_t)7), all = head + body;
    if (all > room || have < all) return all > room ? all : 0;
    struct words f = {b, 16, 16 + fields, 0};
    while (!f.bad && f.i < f.n) {
        f.i = (f.i + 7) & ~(size_t)7;
        if (f.i + 4 > f.n) break;
        int field = b[f.i], size = b[f.i + 1], kind = b[f.i + 2];
        if (size != 1) return all;
        f.i += 4;
        if (kind == 'g') {                                      /* the kinds of the values: a short text */
            size_t n = f.i < f.n ? b[f.i] : 0;
            if (f.i + n + 2 > f.n || b[f.i + n + 1]) return all;
            if (field == 8) m->kinds = (const char *)b + f.i + 1;
            f.i += n + 2;
        } else if (kind == 's' || kind == 'o') {
            const char *s = text(&f);
            if (field == 2) m->who = s;
            if (field == 3) m->what = s;
        } else if (kind == 'u') { uint32_t x = number(&f); if (field == 5) m->answers = x; }
        else return all;
    }
    if (f.bad) return all;
    m->kind = b[1];
    m->body = (struct words){b + head, 0, body, 0};
    return all;
}

/* ---- writing ---- */
static size_t put_text(unsigned char *b, size_t i, const char *s) {
    size_t n = strlen(s);
    while (i & 3) b[i++] = 0;
    b[i] = (unsigned char)n; b[i + 1] = (unsigned char)(n >> 8); b[i + 2] = b[i + 3] = 0;
    memcpy(b + i + 4, s, n + 1);
    return i + 5 + n;
}
static size_t put_number(unsigned char *b, size_t i, uint32_t x) {
    while (i & 3) b[i++] = 0;
    for (int k = 0; k < 4; k++) b[i++] = (unsigned char)(x >> 8 * k);
    return i;
}
static size_t put_field(unsigned char *b, size_t i, int field, int kind, const char *s) {
    while (i & 7) b[i++] = 0;
    b[i++] = (unsigned char)field; b[i++] = 1; b[i++] = (unsigned char)kind; b[i++] = 0;
    if (kind != 'g') return put_text(b, i, s);
    b[i++] = (unsigned char)strlen(s);
    memcpy(b + i, s, strlen(s) + 1);
    return i + strlen(s) + 1;
}
static uint32_t calls;                                          /* the number of the last call */
enum { QUIET = 1, NOBODY = 2 };                                 /* flags: no answer is wanted; do not start the program that is called, if it does not run */
static int call(int to, const char *program, const char *path, const char *who, const char *what, int flags, const char *kinds, const unsigned char *body, size_t n) {
    unsigned char b[900] = {'l', CALL, (unsigned char)flags, 1};
    size_t i = 16;
    i = put_field(b, i, 1, 'o', path);
    if (program) i = put_field(b, i, 6, 's', program);          /* none: whoever is at the other end */
    i = put_field(b, i, 2, 's', who);
    i = put_field(b, i, 3, 's', what);
    if (kinds) i = put_field(b, i, 8, 'g', kinds);
    size_t fields = i - 16;
    while (i & 7) b[i++] = 0;
    if (i + n > sizeof b) return 0;
    if (n) memcpy(b + i, body, n);
    put_number(b, 4, (uint32_t)n); put_number(b, 8, ++calls); put_number(b, 12, (uint32_t)fields);
    return tell(to, b, i + n) == (long)(i + n);
}

/* ---- getting connected ---- */
static void patience(int f, int secs) {                         /* how long one read() or write() may take, 0 = for ever */
#ifdef _WIN32
    DWORD wait = (DWORD)secs * 1000;
#else
    struct timeval wait = {secs, 0};
#endif
    setsockopt(f, SOL_SOCKET, SO_RCVTIMEO, (const char *)&wait, sizeof wait);
    setsockopt(f, SOL_SOCKET, SO_SNDTIMEO, (const char *)&wait, sizeof wait);
}
static int part(const char *address, const char *name, char *to, size_t room) {      /* out of "unix:path=/tmp/x,guid=1f": the text behind name. %2d is a "-" */
    const char *p = strstr(address, name);
    size_t n = 0;
    if (!p) return 0;
    for (p += strlen(name); *p && *p != ',' && *p != ';' && n < room - 1; p++) {
        unsigned x;
        if (*p == '%' && sscanf(p + 1, "%2x", &x) == 1) { to[n++] = (char)x; p += 2; }
        else to[n++] = *p;
    }
    to[n] = 0;
    return n > 0;
}
static int dial(const char *address) {                          /* a path, or an address as D-Bus writes it -> a connection, or -1 */
    char name[108];
#ifdef _WIN32
    static int up; WSADATA w;
    struct sockaddr_in a = {.sin_family = AF_INET, .sin_addr.s_addr = htonl(INADDR_LOOPBACK)};
    if (!up++) WSAStartup(MAKEWORD(2, 2), &w);
    if (!part(address, "port=", name, sizeof name)) return -1;
    a.sin_port = htons((unsigned short)atoi(name));
    int f = (int)socket(AF_INET, SOCK_STREAM, 0), n = sizeof a;
#else
    struct sockaddr_un a;
    memset(&a, 0, sizeof a);
    a.sun_family = AF_UNIX;
    int hidden = part(address, "abstract=", name, sizeof name - 1);
    if (!hidden && !part(address, *address == '/' ? "" : "unix:path=", name, sizeof name)) return -1;
    strcpy(a.sun_path + hidden, name);
    int f = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0), n = hidden ? (int)(offsetof(struct sockaddr_un, sun_path) + 1 + strlen(name)) : (int)sizeof a;
#endif
    if (f < 0) return -1;
    patience(f, 10);
    if (connect(f, (struct sockaddr *)&a, n)) { hang_up(f); return -1; }
    return f;
}
static int first_byte(int f) {                                  /* the language begins with a zero, and with it the system confirms who we are */
    char zero = 0;
#ifdef _WIN32
    return tell(f, &zero, 1) == 1;
#else
    union { struct cmsghdr head; char room[CMSG_SPACE(sizeof(struct ucred))]; } us;
    struct ucred who = {getpid(), getuid(), getgid()};
    struct iovec what = {&zero, 1};
    struct msghdr m = {.msg_iov = &what, .msg_iovlen = 1, .msg_control = us.room, .msg_controllen = sizeof us.room};
    memset(&us, 0, sizeof us);
    us.head.cmsg_level = SOL_SOCKET; us.head.cmsg_type = SCM_CREDENTIALS; us.head.cmsg_len = CMSG_LEN(sizeof who);
    memcpy(CMSG_DATA(&us.head), &who, sizeof who);
    return sendmsg(f, &m, 0) == 1;
#endif
}
static int welcome(int f) {                                     /* who we are, by the number of the user; from "BEGIN" on there are messages */
    char line[200], uid[20], *p = line;
    int n = 0;
#ifdef _WIN32
    strcpy(uid, "0");
#else
    snprintf(uid, sizeof uid, "%u", (unsigned)getuid());
#endif
    p += sprintf(p, "AUTH EXTERNAL ");
    for (char *c = uid; *c; c++) p += sprintf(p, "%02x", (unsigned)*c);
    p += sprintf(p, "\r\n");
    int ok = first_byte(f) && tell(f, line, (size_t)(p - line)) == p - line;
    while (ok && n < (int)sizeof line - 1) {                    /* one line, letter by letter: what follows it belongs to the messages */
        if (hear(f, line + n, 1) != 1) ok = 0;
        else if (line[n++] == '\n') break;
    }
    line[n] = 0;
    return ok && !strncmp(line, "OK", 2) && tell(f, "BEGIN\r\n", 7) == 7;
}
static int hello(int f) { return call(f, "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "Hello", 0, NULL, NULL, 0); }       /* the bus itself wants this first */
