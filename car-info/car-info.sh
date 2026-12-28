#!/bin/sh
# car-info.sh - READ-ONLY: what does the NAC of this car get to know? For Garage on petrol and diesel cars.
#   car-info.sh start     records one drive in the background, also when the laptop is gone (2 hours at most)
#   car-info.sh fetch     ends it and prints everything as text
#   car-info.sh stop      only ends it
#
# The NAC's driver keeps a copy of everything its second processor passes on, made for Peugeot's own tracing program.
# This reads those copies from /dev/vuc_spy. Nothing is sent, and the NAC's sensor service is not asked anything.
# Only the messages in LIST are kept (energy, engine, drive mode, trip, forces, service, the car's clock, the cluster's themes and what it
# offers in Personal mode, eco coaching, parking), and of those the NAC itself sends only the ones in SENT: which of its buttons was
# touched. They are written with a > in front. The ones with the VIN or phone data are not in it. Of every other message only its number
# is counted, so that it is known which ones there are at all: nothing of its contents is saved.
# A message is saved when it changed, at most once a second; battery power and engine data at most 5 times a second; a touch and the
# parking computer's answer always. Two more things show how exact times can be measured: how often each message comes (notes at the end of
# messages.txt), and every speed message in the first 20 seconds after moving off (starts.txt, at most 12 times).
# Each message goes to one reader only, so nothing is recorded while Garage's own reader runs.
# Once a minute it also notes how busy the NAC is and how much memory is left (busy.txt, read from /proc).
# Writes only into its own folder below /tmp. It ends by itself: when the time is over, or when the car has stood
# still for 10 minutes after a drive.
R=${NACPROBE_ROOT:-}
PATH=${NACPROBE_PATH:-/bin:/usr/bin:/sbin:/usr/sbin}
export PATH
umask 077
K=$(dirname "$0")
OUT=$K/out
DEV=$R/dev/vuc_spy
LIST="0036 0068 00a8 00b6 00e6 00e8 00f6 0120 0128 0160 0161 0168 019c 01dc 01e1 01e7 01e8 0217 0221 0227 0236 025c 0261 0268 0276 02a1 02d7 02e1 02e7 02e8 031a 0320 0350 0368 039a 03a3 03a8 03e0 03e1 03e7 03e8 03f0 00a1 00e1 010b 0126 0166 01a1 0260 0361"
SENT="01a9 0329"
TAKEN="Garage is running and reads the car's messages itself. Nothing recorded, nothing changed."
mkdir -p "$OUT" || exit 1

if [ "$1" = fetch ]; then
    sh "$0" stop || exit 1
    grep -qs '^[0-9]' "$OUT/messages.txt" || { echo "NOTHING RECORDED: it was not started, or the NAC has restarted since." 1>&2; exit 1; }
    echo "# car-info 1"
    sed -n 's/^BUILD_ID=/# firmware: /p' "$R/etc/os-release" 2>/dev/null
    echo "# screen: $(cat "$R/sys/class/graphics/fb0/virtual_size" 2>/dev/null)"
    for f in messages starts busy; do echo; echo "===== $f"; cat "$OUT/$f.txt" 2>/dev/null; done
    echo "===== end"
    : > "$OUT/fetched"
    echo "Saved. Please check that the last line of the file is: ===== end" 1>&2
    exit 0
fi
if [ "$1" = start ] && [ -e "$OUT/pid" ] && kill -0 "$(cat "$OUT/pid")" 2>/dev/null; then echo "It is recording already. Just drive." 1>&2; exit 0; fi
if [ "$1" = start ] && [ ! -e "$OUT/fetched" ] && grep -qs '^[0-9]' "$OUT/messages.txt"; then echo "There is a drive that was not fetched yet. First: fetch" 1>&2; exit 1; fi
[ "$1" != start ] || rm -f "$OUT/fetched"
case "$1" in start|stop|check|[0-9]*) ;; '') [ -n "$NACPROBE_QUIET" ] || { echo "car-info.sh start | fetch | stop" 1>&2; exit 2; } ;; *) echo "car-info.sh start | fetch | stop" 1>&2; exit 2 ;; esac

case "$1" in
check)
    if [ -e "$OUT/pid" ] && kill -0 "$(cat "$OUT/pid")" 2>/dev/null; then echo "Checked: it goes on after the connection has closed." 1>&2; exit 0; fi
    echo "THE RECORDING STOPPED when the connection closed." 1>&2
    exit 1 ;;
stop)
    [ -e "$OUT/pid" ] || { echo "No recording is running." 1>&2; exit 0; }
    kill "$(cat "$OUT/pid")" 2>/dev/null
    n=0; while [ -e "$OUT/pid" ] && [ $n -lt 10 ]; do sleep 1; n=$((n + 1)); done
    if [ -e "$OUT/pid" ] && kill -0 "$(cat "$OUT/pid")" 2>/dev/null; then echo "The recording has not ended yet. Try again in a moment." 1>&2; exit 1; fi
    echo "The recording has ended." 1>&2
    exit 0 ;;
start)
    shift
    rm -f "$OUT/first" "$OUT/pid"
    [ -e "$DEV" ] || { echo "This NAC does not offer its raw messages. Nothing recorded." 1>&2; exit 1; }
    if pidof garaged >/dev/null 2>&1; then echo "$TAKEN" 1>&2; exit 1; fi
    own=; type setsid >/dev/null 2>&1 && own=setsid          # a session of its own
    NACPROBE_QUIET=1 $own sh "$0" "$@" </dev/null >/dev/null 2>&1 &
    n=0; while [ ! -e "$OUT/first" ] && [ $n -lt 25 ]; do sleep 1; n=$((n + 1)); done
    if [ -e "$OUT/first" ]; then echo "RECORDING. It runs in the car now, without the laptop." 1>&2; exit 0; fi
    sh "$0" stop 2>/dev/null
    echo "No message has come in. Is the ignition on?" 1>&2
    exit 1 ;;
esac

SECS=${1:-7200}
case "$SECS" in ''|*[!0-9]*) SECS=3600 ;; esac
[ "$SECS" -lt 20 ] && [ -z "$R" ] && SECS=20
[ "$SECS" -gt 10800 ] && SECS=10800
if [ ! -e "$DEV" ]; then
    echo "# nac-listen: this NAC has no /dev/vuc_spy" > "$OUT/messages.txt"
    exit 0
fi
if pidof garaged >/dev/null 2>&1; then
    echo "# nac-listen: $TAKEN" > "$OUT/messages.txt"
    [ -n "$NACPROBE_QUIET" ] || echo "$TAKEN" 1>&2
    exit 0
fi
trap '' PIPE HUP          # a lost connection must not end the recording

# hexdump gives 32 bytes a line; awk puts the copies together again:
#   1 = from the car side, link, 0, 0, time in ms (4 bytes, lowest first), aa aa, number, length, content, check byte
#   content: 02 03|04 <4 bytes time> <id> <size> <data>   or   02 01 <id> <size> <data>
# What the NAC sends begins with 0 instead of 1; content: 42 01 <id> <size> <data>
sh -c 'echo $$ > "$1"; exec hexdump -v -e "32/1 \"%02x\" \"\\n\"" "$2"' sh "$OUT/pid" "$DEV" 2>"$OUT/messages-errors.txt" | awk -v list="$LIST" -v sent="$SENT" -v secs="$SECS" -v begun="$OUT/first" -v starts="$OUT/starts.txt" '
function hex(s,   n, i) { n = 0; for (i = 1; i <= length(s); i++) n = n * 16 + index("0123456789abcdef", substr(s, i, 1)) - 1; return n }
function save(i) {
    printf "%.3f %s %s\n", when[i], i, now[i]
    shown[i] = now[i]; at[i] = when[i]; delete due[i]
    if (++saved == 1) { print "yes" > begun; close(begun) }
}
function speed(t, own, d,   v, g, line) {              # every speed message: how long since the last one, and is this a start?
    v = substr(d, 5, 4) == "ffff" ? 0 : hex(substr(d, 5, 4))                                     # 0.01 km/h
    if (v > 500) {
        moved = t
        if (v0 > 500) { g = int((t - t0) * 100 + 0.5); wait[g > 300 ? 300 : g]++; waits++; if (g > longest) longest = g }
    }
    line = sprintf("%.3f %s %s", t, own, d)
    if (v == 0) { if (v0 != 0) still = t }
    else if (v0 == 0 && t - still >= 1 && begins < 12) { begins++; until = t + 20; print "# start " begins > starts; print line0 > starts }
    if (t < until) print line > starts
    v0 = v; t0 = t; line0 = line
}
function within(share,   n, i) { n = 0; for (i = 0; i < 300; i++) { n += wait[i]; if (n >= share * waits) break } return i * 10 }
BEGIN {
    ids = split(list, a, " "); for (k = 1; k <= ids; k++) gap[a[k]] = 1
    gap["01e7"] = gap["03f0"] = 0.19
    gap["00a1"] = gap["00e1"] = 0; for (k = split(sent, a2, " "); k > 0; k--) gap[">" a2[k]] = 0
    b = ""; first = v0 = -1
}
{
    b = b $1
    while (length(b) >= 26) {
        if (substr(b, 17, 4) != "aaaa" || substr(b, 5, 4) != "0000") { b = substr(b, 3); lost++; continue }
        n = hex(substr(b, 23, 2)) + 5; if (n > 150) n = 150
        n = 16 + 2 * n
        if (length(b) < n) break
        f = substr(b, 1, n); b = substr(b, n + 1); copies++
        t = hex(substr(f, 15, 2) substr(f, 13, 2) substr(f, 11, 2) substr(f, 9, 2)) / 1000
        if (first < 0) first = t
        if (t >= look) {                      # what had to wait its turn
            look = t + 0.2
            for (i in due) if (t - at[i] >= gap[i]) save(i)
            if (t - first > secs || (moved && t - moved > 600)) exit
        }
        nac = (substr(f, 1, 2) == "00")
        if ((substr(f, 25, 2) != (nac ? "42" : "02")) || (!nac && substr(f, 1, 2) != "01")) continue
        k = substr(f, 27, 2)
        if (!nac && (k == "03" || k == "04")) p = 37; else if (k == "01") p = 29; else continue
        id = substr(f, p, 4); k = hex(substr(f, p + 4, 2))
        if (k > 8 || n < p + 7 + 2 * k) continue
        if (nac) { id = ">" id; mine++ } else messages++
        if (!(id in gap)) { others++; other[id]++; continue }
        d = substr(f, p + 6, 2 * k); many[id]++
        if (id == "00b6") speed(t, p == 37 ? substr(f, 29, 8) : "-", d)                          # with the own time of the second processor
        if (id in shown && d == shown[id]) { delete due[id]; continue }
        now[id] = d; when[id] = t
        if (!(id in at) || t - at[id] >= gap[id]) save(id); else due[id] = 1
    }
}
END {
    for (i in due) save(i)
    printf "# %d copies in %d s, %d car messages and %d of the NAC, %d of them not kept, %d saved, %d bytes skipped\n", copies, t - first, messages, mine, others, saved, lost
    line = "# only counted, not kept (number=how many in all):"; for (i in other) line = line " " i "=" other[i]
    if (others) print line
    if (t - first < 1) exit
    line = "# messages a minute:"; for (k = 1; k <= ids; k++) if (a[k] in many) line = line " " a[k] "=" int(many[a[k]] * 60 / (t - first) + 0.5)
    print line
    if (waits > 9) printf "# speed while driving, %d messages: half of them within %d ms of the last one, 95 %% within %d ms, the longest wait %d ms; %d starts in starts.txt\n", waits, within(0.5), within(0.95), longest * 10, begins
}' > "$OUT/messages.txt" &
reader=$!
busy() { { cut -d' ' -f1 "$R/proc/uptime"; grep '^cpu ' "$R/proc/stat"; grep -E '^(MemFree|Buffers|Cached):' "$R/proc/meminfo"; } 2>/dev/null | tr -s ' \n' ' '; echo; }
: > "$OUT/busy.txt"
n=0; dump=                                                                                        # our own hexdump: never end another one
while kill -0 "$reader" 2>/dev/null && [ "$n" -lt "$SECS" ]; do
    [ -n "$dump" ] || dump=$(cat "$OUT/pid" 2>/dev/null)
    [ $((n % 60)) = 0 ] && busy >> "$OUT/busy.txt"
    sleep 1; n=$((n + 1))                                                                         # no long sleep is left behind
done
busy >> "$OUT/busy.txt"
[ -n "$dump" ] || dump=$(cat "$OUT/pid" 2>/dev/null)
for p in "$dump" "$reader" $$; do                                                                 # what this script itself has used
    [ -n "$p" ] && [ -r "$R/proc/$p/stat" ] && echo "own $(sed 's/^.*) //' "$R/proc/$p/stat" | cut -d' ' -f12-15)"
done >> "$OUT/busy.txt"
[ -z "$dump" ] || kill "$dump" 2>/dev/null
wait "$reader" 2>/dev/null
[ "$(cat "$OUT/pid" 2>/dev/null)" != "$dump" ] || rm -f "$OUT/first" "$OUT/pid"
[ -s "$OUT/messages-errors.txt" ] || rm -f "$OUT/messages-errors.txt"
[ -n "$NACPROBE_QUIET" ] || echo "Done: $(grep -vc '^#' "$OUT/messages.txt") car messages saved." 1>&2
exit 0
