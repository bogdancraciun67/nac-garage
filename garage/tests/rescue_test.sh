#!/bin/bash
# rescue_test.sh [PART] - tests car/run/rescue.sh, the recovery, against a folder that stands for the NAC. No car, no root rights.
# A "start" runs: judge, then a stand-in for the mods' own boot script, then "would Garage start?". TEST_SHELL=dash uses another shell.
# How garage.sh and the recovery work together: part 13 of script_test.sh.
here=$(cd "$(dirname "$0")" && pwd); . "$here/common.sh"
[ -n "$1" ] || all_parts "$0" "20 21 22 23 1 2 3 4 5 6 7 8 9 10"
top=$(mktemp -d) && [ -n "$top" ] || exit 1
export GARAGE_ROOT=$top/nac GARAGE_PROC=$top/nac/proc STUB=$top/stub PATH="$here/stubs:$PATH"
R=$GARAGE_ROOT K=$R/opt/garage-rescue G=$R/opt/garage F=$R/opt/nac-unchained/features
L=$K/last-run
MODS="01-aa-autostart 03-fullscreen 05-speed-touch 06-aa-cluster-map 09-themes-menus"
rescue() { $SH "$K/rescue.sh" "$@" 2>&1; }
fresh() { rm -rf "${top:?}/nac/tmp" "${top:?}/nac/run"; mkdir -p "$R/tmp" "$R/run"; }              # what a restart forgets
nac() {      # MODE: a NAC with Garage and five mods, all on
    rm -rf "${top:?}/nac" "${top:?}/stub"; mkdir -p "$STUB" "$K" "$G/run" "$G/pages" "$G/state" "$G/data" "$R/proc" "$R/var/lib/systemd"; fresh
    cp "$here/../car/run/rescue.sh" "$K/"; cp "$here"/../car/run/*.sh "$G/run/"; echo x >"$G/installed"; echo "a drive" >"$G/data/drives-2026-12.csv"; : >"$R/var/lib/systemd/system_status.txt"
    printf '%s\n' "x y a/A.qml A.qml InternetApplication unit-a" "x y m/M.qml M.qml PpsApplication unit-m" >"$G/pages/pages.txt"
    for m in $MODS; do mkdir -p "$F/$m"; echo "# the mod's own script" >"$F/$m/feature-apply.sh"; echo "SETTING=1" >"$F/$m/config"; done
    echo "$1" >"$K/mode"; : >"$K/noted"                                                         # this NAC has noted the end of a run before
}
clock() { echo "$1.10 9.9" >"$R/proc/uptime"; }
boot() {     # [REASON]: the next start
    fresh; echo "root=/dev/x run_rsn=${1:-1} boot_inf=x0" >"$R/proc/cmdline"; clock 20
    said=$(rescue judge); active
}
active() {   # what is at work in this start: the mods look at DISABLED, garage.sh at its own "off" and, with mode on, at the mark of rescue.sh
    on=; for m in $MODS; do [ -e "$F/$m/DISABLED" ] || on="$on ${m%%-*}"; done
    [ -e "$G/state/off" ] || { [ "$(cat "$K/mode")" = on ] && [ ! -e "$R/run/garage-rescue.ok" ]; } || on="Garage$on"
    on=$(echo $on)
}
good() { rescue note good; }; quiet() { rescue note quiet; }; properly() { rescue note "" properly; }
acts() { echo "[  81.234] RECOVER: $1:3" >>"$R/var/lib/systemd/system_status.txt"; }         # the NAC's own recovery
count() { cut -d' ' -f1,2 <"$L" 2>/dev/null || echo none; }
sums() { ( cd "$R/opt" && find . -type f | sort | xargs md5sum ); }
ALLON="Garage 01 03 05 06 09"

part1() {
# ---- how each kind of run is counted: the count before it is 1 failed, 1 torn
for line in "quiet:open:1:0 0:half an hour or a page of Garage was opened" "good:properly:1:0 0:good, then asleep" "began:properly:1:1 1:too short to say, shut down properly" \
            "began:open:1:2 1:ended before the interface was up" "began:open:13:2 1:the same with the knob" "began:properly:13:2 1:the knob before the interface was up" \
            "began:open:12:2 1:the same, and it began again by itself" "began:properly:12:1 1:too short to say, shut down properly, and then the 12 V battery was off" \
            "failed:open:1:2 1:a start of 'test N', and the car was switched off as usual" "failed:open:13:2 1:a start of 'test N', and the knob" \
            "good:open:1:0 0:good, switched off as usual, only the note is missing" "good:open:7:0 0:the same, and the start button woke it up" "good:open:none:0 2:good, then torn off, and nobody says why it starts" \
            "good:open:12:2 1:good, then it began again by itself" "good:properly:12:0 0:good and shut down properly, then the 12 V battery was off" "good:open:13:0 2:good, then the knob" "good:properly:13:0 2:good, then the knob, properly"; do
    IFS=: read -r state end reason want name <<<"$line"
    nac on; boot; echo "1 1 $state 0 $end" >"$L"; boot "$reason"; ok "counted: $name" "$(count)" "$want"
done
# ---- a NAC that has never noted the end of a run
nac on; rm "$K/noted"; for i in 1 2 3 4 5 6; do boot; done; ok "no end was ever noted here: six short starts, and nothing happens" "$on $(count)" "$ALLON 0 0"; has "and it says why" "$(cat "$K/log")" "never noted its end yet: does not count"
boot 12; boot 12; ok "but a NAC that begins again by itself is counted here too" "$on" "01 03 05 06 09"
nac on; rm "$K/noted"; boot 13; boot 13; boot 13; ok "and one that somebody restarts with the knob, because the screen stays black" "$on" "01 03 05 06 09"
nac on; rm "$K/noted"; boot 13; has "the very first start: nothing to count, but the start reason is written down" "$(cat "$K/log")" "last run (start reason 13): no record of the last run. Failed in a row: 0, torn off in a row: 0"
nac on; rm "$K/noted"; boot; good; boot; ok "a good start alone proves nothing about the end" "$([ -e "$K/noted" ] && echo noted)" ""; properly; boot; ok "an end was noted: it can" "$([ -e "$K/noted" ] && echo noted)" noted
rescue mode watch >/dev/null; rescue mode on >/dev/null; rescue reset >/dev/null; ok "that stays when the count begins anew" "$([ -e "$K/noted" ] && echo noted)" noted
nac on; boot; good; acts ovip-sys-hmi-uifwkmasterprocess; properly; boot 10; ok "counted: the NAC's own recovery had to act" "$(count)" "1 0"
nac on; boot; good; acts ovip-sys-nav-app; acts ovip-sys-mirrorlink; properly; boot; ok "a program we have nothing to do with crashed, or the one that shows the phone: not counted" "$(count)" "0 0"
nac on; boot; quiet; acts wayland; properly; boot; ok "a crash after more than half an hour is no failed start" "$(count)" "0 0"
nac on; acts wayland; acts wayland; boot; good; : >"$R/var/lib/systemd/system_status.txt"; properly; boot; ok "the NAC began its list anew: no false alarm" "$(count)" "0 0"
}
part2() {
# ---- the steps: two failed starts, three, and then nothing more
nac on; boot; ok "first start" "$on" "$ALLON"; ok "first start: counted from zero" "$(count)" "0 0"
boot; ok "after 1 failed start: all on" "$on" "$ALLON"
boot; ok "after 2 failed starts: only Garage is off" "$on" "01 03 05 06 09"; has "it says so" "$said" "RECOVERY: Garage switched off (ended before its interface was up)"
has "the sentence for the laptop" "$(rescue acted)" ": the NAC did not start properly 2 times in a row. Garage was switched off. Nothing was deleted."; has "and the line for the start page" "$(cat "$G/state/news")" "rescue 20"
boot; ok "after 3 failed starts: everything of ours is off" "$on" ""; has "it says which mods" "$said" "Garage and the mods 01-aa-autostart,03-fullscreen,05-speed-touch,06-aa-cluster-map,09-themes-menus switched off"
has "the sentence names the mods" "$(rescue acted)" ": the NAC did not start properly 3 times in a row. Garage and the mods 01, 03, 05, 06, 09 were switched off. Nothing was deleted."; has "the report names them too" "$(cat "$K/report")" ";all;3;0;01-aa-autostart,03-fullscreen,05-speed-touch,06-aa-cluster-map,09-themes-menus;ended before its interface was up"
ok "each mod knows by whom" "$(cat "$F"/*/DISABLED | sort -u)" recovery; has "the line for the start page names them" "$(tail -n 1 "$G/state/news")" ";3;0;01-aa-autostart,03-fullscreen"
ok "settings of the mods and kept drives are untouched" "$(cat "$F/06-aa-cluster-map/config" "$G/data/drives-2026-12.csv" | tr '\n' ' ')" "SETTING=1 a drive "
echo "05: !! a file is not as expected" >"$R/tmp/nac-unchained.log"; has "what a mod could not change back" "$(rescue acted)" "a mod reports: 05: !! a file is not as expected"
boot; before=$(sums); for i in 1 2 3 4 5; do boot; done
ok "still failing: not ours, nothing is written any more, no loop" "$(sums)" "$before"; ok "and nothing switches itself on again" "$on" ""
sed -i 's/^[0-9-]* /1970-01-01 /' "$K/report"; has "the NAC did not know the date: no date in the sentence" "$(rescue acted)" "RECOVERY: the NAC"
}
part3() {
# ---- a good start in between begins anew
nac on; boot; boot; boot; ok "2 failed: Garage off" "$on" "01 03 05 06 09"; good; properly; boot; ok "then a good one: the mods stay" "$on" "01 03 05 06 09"; ok "counted from zero" "$(count)" "0 0"
nac on; for i in 1 2 3 4 5 6 7 8; do boot; boot; good; properly; done; boot; ok "one failed, one good, eight times over: nothing happens" "$on" "$ALLON"
}
part4() {
# ---- everyday life is never counted
nac on; for i in 1 2 3 4 5 6 7 8 9 10 11 12; do boot; properly; done; boot; ok "12 short starts, asleep again at once: nothing happens" "$on $(count)" "$ALLON 0 0"
nac on; for i in 1 2 3 4 5 6 7 8 9 10 11 12; do boot; good; properly; done; boot; ok "12 normal short drives" "$on $(count)" "$ALLON 0 0"
nac on; for i in 1 2 3 4 5 6 7 8 9 10 11 12; do boot; good; done; boot; ok "12 normal short drives, and the note of their end got lost each time" "$on $(count)" "$ALLON 0 0"
nac on; for i in 1 2 3 4 5 6 7 8 9 10 11 12; do boot; good; acts ovip-sys-mirrorlink; properly; done; boot; ok "12 drives in which the phone's program crashed" "$on $(count)" "$ALLON 0 0"
nac on; boot; good; for i in 1 2 3 4; do boot 13; good; done; ok "knob held 4 times in a row: nothing yet" "$on" "$ALLON"; boot 13; ok "a 5th time: everything off, as asked by hand" "$on" ""; has "and the sentence says so" "$(rescue acted)" "was torn off or restarted with the knob 5 times in a row"
# ---- a black screen, and the driver holds the knob
nac on; boot; good; properly; boot; boot 13; ok "a black screen, and the knob: nothing yet" "$on" "$ALLON"; properly; boot 13; ok "the second time: Garage is off" "$on" "01 03 05 06 09"; has "and it says why" "$said" "ended before its interface was up"
boot 13; ok "the third time: everything is off" "$on" ""
nac on; boot; good; for i in 1 2 3; do boot 11; good; done; ok "it begins again by itself, three times in a row: everything off" "$on" ""; has "and the sentence says so" "$(rescue acted)" "did not start properly 3 times in a row"
nac on; boot; good; for i in 1 2 3 4; do boot 13; good; done; quiet; boot 13; good; boot 13; ok "a page of Garage was opened in between: counted anew" "$on $(count)" "$ALLON 0 1"
}
part5() {
# ---- what can be wrong with the counter itself
for what in "" "rubbish" "-1 0 began 0 open" "99999999 0 began 0 open" "1" "1 x began 0 open" "$(printf '\001\002\377')"; do
    nac on; boot; printf '%s' "$what" >"$L"; boot; ok "counter file with '$(printf '%s' "$what" | tr -dc 'a-z0-9 -')': taken as the first start" "$on $(count)" "$ALLON 0 0"
done
nac on; boot; mkdir "$L.new"; boot; ok "cannot be counted: Garage stays away in this start" "$on" "01 03 05 06 09"; has "and it is said" "$said" "cannot be counted"
rmdir "$L.new"; boot; case $on in Garage*|"01 03"*) x=yes ;; *) x=no ;; esac; ok "can be counted again: goes on as usual" "$x $([ -e "$R/run/garage-rescue.ok" ] && echo counted)" "yes counted"
for what in "" "rubbish" ";;;;;" "2026-12-24 18:05;al"; do      # "" = no plan at all
    nac on; boot; good; properly; printf '%s\n' "$what" >"$K/todo"; [ -n "$what" ] || rm -f "${K:?}/todo"; boot
    [ -n "$what" ] && want="01 03 05 06 09" || want=$ALLON
    ok "a plan with '$what': the smaller step, never a loop" "$on $([ -e "$K/todo" ] && echo todo)" "$want "; good; properly; boot; ok "and then it is done" "$on" "$want"
done
nac on; echo "this is ( no script" >"$K/rescue.sh"; boot; ok "a broken rescue.sh: Garage stays away, the mods as they are today" "$on" "01 03 05 06 09"
}
part6() {
# ---- off and watch change nothing
nac off; before=$(sums); for i in 1 2 3 4 5 6; do boot; done; ok "mode off: not one file is written" "$(sums)" "$before"; ok "mode off: all on" "$on" "$ALLON"
nac watch; for i in 1 2 3 4; do boot; done; ok "mode watch: all on after 4 failed starts" "$on" "$ALLON"; has "mode watch: says what it would do" "$(cat "$K/log")" "would now switch off: garage"; has "mode watch: and later" "$(cat "$K/log")" "would now switch off: all (mods 01-aa-autostart,"
ok "mode watch: no report, no sentence, nothing in Garage's folder" "$([ -e "$K/report" ] && echo there)$(rescue acted)$(ls "$G/state")" ""; has "mode watch: status" "$(rescue status)" "only watches: it counts, and writes down what it would do"
rescue mode on >/dev/null; ok "switched on: counted from zero" "$(cat "$K/mode") $([ -e "$L" ] && echo there)" "on "; rescue mode maybe >/dev/null; ok "no other mode" "$(cat "$K/mode")" on
}
part7() {
# ---- a mod was changed on the screen and nobody has said "keep it" yet: the first step already takes it back
nac on; touch "$F/05-speed-touch/DISABLED"; echo "mod 05 on" >"$G/state/pending"; boot; boot; boot
ok "2 failed starts after a change: the mod is as before" "$on" "01 03 05 06 09"; ok "no question is left over" "$(cat "$G/state/pending" "$G/state/asking" 2>/dev/null)" ""
nac on; mkdir -p "$G/state/before"; echo "SETTING=old" >"$G/state/before/06.config"; echo "config 06" >"$G/state/asking"; boot; boot; boot; ok "the same with settings" "$(cat "$F/06-aa-cluster-map/config")" "SETTING=old"
nac on; mkdir -p "$G/state/before"; echo "SETTING=old" >"$G/state/before/06.config"; echo "SETTING=older" >"$G/state/before/06.next"; echo "next 06" >"$G/state/changing"; echo "mod 05 on" >"$G/state/pending"; touch "$F/05-speed-touch/DISABLED"; boot; boot; boot
ok "one change cut off, another one open: both as before" "$(cat "$F/06-aa-cluster-map/config") $on $(cd "$G/state" && ls changing pending asking 2>/dev/null)" "SETTING=older 01 03 05 06 09 "
nac on; touch "$F/05-speed-touch/DISABLED"; echo "mod 05 on" >"$G/state/pending"; boot; echo "2 0 began 0 open" >"$L"; boot
ok "everything off at once: the mod that was just taken back goes off too, and is on the list" "$on $(grep -c ';01-aa-autostart,.*05-speed-touch' "$K/report") $(cat "$F/05-speed-touch/DISABLED")" " 1 recovery"
nac on; mv "$G/run/garage.sh" "$top/away"; boot; boot; boot; boot; ok "without Garage the mods are still taken care of" "$(for m in $MODS; do [ -e "$F/$m/DISABLED" ] && echo x; done | wc -l | tr -d ' ')" 5
nac on; mv "$R/opt/nac-unchained" "$top/away2"; boot; boot; boot; ok "without mods Garage is still taken care of" "$([ -e "$G/state/off" ] && echo off)" off
}
part8() {
# ---- a mod that has switched itself off (its own guard, state/tripped): the culprit is found, so that run says nothing against Garage and the others
MODS="$MODS 28-vp2-camera"; ALL28="$ALLON 28"; C=$F/28-vp2-camera
trips() { mkdir -p "$F/$1/state"; echo "2026-12-26 18:05:11: 2 crashes in one run" >"$F/$1/state/tripped"; }
nac on; boot; good; acts ovip-parking-aid; acts ovip-parking-aid; trips 28-vp2-camera; properly; boot
ok "two crashes, and 28 switched itself off: that run does not count" "$(count) $on" "0 0 $ALL28"; has "it says so" "$said" "a mod has switched itself off (28-vp2-camera): does not count"
good; acts ovip-parking-aid; properly; boot; ok "only once: the next run counts" "$(count) $on" "1 0 $ALL28"
good; acts ovip-parking-aid; properly; boot; ok "and the one after that: it was not 28, Garage goes" "$(count) $on" "2 0 01 03 05 06 09 28"
nac on; boot; good; acts ovip-parking-aid; properly; boot; ok "one crash, 28 stays: it counts" "$(count) $on" "1 0 $ALL28"
good; acts ovip-parking-aid; trips 28-vp2-camera; properly; boot; ok "a crash in the next run, now 28 is off: Garage stays" "$(count) $on" "1 0 $ALL28"
good; properly; boot; ok "then a good run: from zero again" "$(count)" "0 0"
nac on; trips 09-themes-menus; boot; good; acts wayland; properly; boot; ok "a mod that was off for a long time is no excuse" "$(count)" "1 0"
nac on; trips 28-vp2-camera; boot; rm "$C/state/tripped"; good; acts wayland; properly; boot; ok "neither is one that got a new try" "$(count)" "1 0"
nac on; boot; good; acts wayland; properly; echo "0 0 good 0 properly" >"$L"; trips 28-vp2-camera; boot; ok "the count of an older version, without the names: as before" "$(count)" "1 0"
nac on; boot; trips 28-vp2-camera; boot 12; ok "the NAC began again by itself: that always counts" "$(count)" "1 0"
nac on; boot; good; quiet; ok "the names stay beside the count" "$(cat "$L")" "0 0 quiet 0 open -"
}
part9() {
# ---- watch: when is a start good?
runs() { mkdir -p "$R/proc/$2/fd"; echo "$1" >"$R/proc/$2/comm"; }
watch() { ( PATH=$top/early:$PATH; exec $SH "$K/rescue.sh" watch ) >/dev/null 2>&1 & w=$!; }; state() { cut -d' ' -f3 <"$L"; }
until_() { for i in $(seq 1 600); do [ "$(state)" = "$1" ] && return 0; sleep 0.05; done; return 1; }
over() { for i in $(seq 1 600); do kill -0 $w 2>/dev/null || return 0; sleep 0.05; done; kill -9 $w; return 1; }
mkdir -p "$top/early"; : >"$top/looks"; printf '#!/bin/sh\necho >>"%s"\nexec %s "$@"\n' "$top/looks" "$(which sleep)" >"$top/early/sleep"; chmod 755 "$top/early/sleep"        # it sleeps after each look: counted
looked() { n_=$(($(wc -l <"$top/looks")+2)); for i in $(seq 1 600); do [ "$(wc -l <"$top/looks")" -lt $n_ ] || return 0; sleep 0.05; done; echo "      the watcher does not look"; }      # a whole look has begun and ended since now, however busy this PC is
export GARAGE_SLEEP=0.05; I=$R/tmp/uifwk.internalapp.runup_complete
nac on; boot; watch; runs UIFwkMasterProcess 10; runs InternetApplication 11; runs PpsApplication 12; clock 65; looked; clock 100; looked; ok "watch: programs run, but the interface is not up: not good" "$(state)" began
: >"$I"; looked; ok "watch: interface up: not good before 20 s" "$(state)" began; clock 125; until_ good; ok "watch: good" "$(state)" good
kill -TERM $w; over; ok "watch: shut down properly" "$(cut -d' ' -f3,5 <"$L")" "good properly"
nac on; boot; watch; runs UIFwkMasterProcess 10; runs InternetApplication 11; runs PpsApplication 12; clock 900; looked; clock 1900; looked; kill -TERM $w; over; ok "watch: only unlocked, the display stays dark for half an hour, asleep again: not counted" "$(cut -d' ' -f3,5 <"$L")" "began properly"
boot; ok "and that is what the next start says" "$(count)" "0 0"
nac on; boot; watch; clock 30; looked; kill -TERM $w; over; ok "watch: asleep again after 30 s" "$(cut -d' ' -f3,5 <"$L")" "began properly"
nac on; boot; : >"$I"; runs UIFwkMasterProcess 10; runs InternetApplication 11; runs PpsApplication 12; clock 65; watch
looked; clock 75; looked; runs InternetApplication 21; mv "$R/proc/11" "$top/gone"; looked; clock 90; looked        # first the clock: a look that is under way must not join the old time and the new program
ok "watch: a program began again: another 20 s" "$(state)" began; clock 101; until_ good; ok "watch: then good" "$(state)" good
mkdir -p "$R/tmp/garage"; echo "l 1" >"$R/tmp/garage/watch"; until_ quiet; ok "watch: somebody opened Garage: certainly good" "$(state)" quiet; over; ok "watch: ends by itself" $? 0
nac on; boot; : >"$I"; clock 1900; runs UIFwkMasterProcess 10; runs InternetApplication 11; runs PpsApplication 12; watch; looked; clock 1925; until_ quiet; ok "watch: half an hour" "$(state)" quiet; over
nac on; sed -i '/PpsApplication/d' "$G/pages/pages.txt"; boot; : >"$I"; runs UIFwkMasterProcess 10; runs InternetApplication 11; clock 65; watch; looked; clock 90; until_ good; ok "watch: a car with only one of our pages (e-2008): only that program is waited for" "$(state)" good; kill -TERM $w; over
nac off; watch; over; ok "watch: mode off: ends at once" "$? $([ -e "$L" ] && echo there)" "0 "
}
part10() {
# ---- "test N": the next starts look as if they had failed
export GARAGE_SLEEP=0.05
nac on; ok "test: only 1 to 9" "$(for w in 0 10 x ""; do rescue test $w >/dev/null; echo $?; done | tr '\n' ' ')" "1 1 1 1 "
rescue test 3 >/dev/null; has "test: status" "$(rescue status)" "the next 3 starts will count as failed"
for i in 1 2 3; do boot; ok "test: start $i, the watcher notes nothing" "$($SH "$K/rescue.sh" watch; cut -d' ' -f3,5 <"$L") $([ -e "$R/run/garage-rescue.test" ] && echo test)" "failed open test"; done
ok "test: after two of them Garage is off" "$on" "01 03 05 06 09"; boot; ok "test: after three everything is off" "$on" ""; ok "test: over" "$([ -e "$K/test" ] && echo there)$([ -e "$R/run/garage-rescue.test" ] && echo test)" ""
nac watch; rescue test 2 >/dev/null; boot; boot; boot; ok "test in the mode watch: everything stays on" "$on" "$ALLON"; has "and it says what it would do" "$(cat "$K/log")" "would now switch off: garage"
rescue test 2 >/dev/null; rescue reset >/dev/null; ok "reset: count, plan, report and test are gone" "$(ls "$K" | tr '\n' ' ')" "log mode noted rescue.sh "
nac on; rm "$K/noted"; rescue test 3 >/dev/null; for i in 1 2 3 4; do boot; done; ok "test: also on a NAC that has shown nothing yet" "$on" ""
}
# ---- 20 to 23: at every single command: the power goes, or only this command fails
cut_judge() {   # STEP HOW: the next start is the one that acts
    nac on; for i in $(seq 1 $1); do boot; done; touch "$F/05-speed-touch/DISABLED"; echo "mod 05 on" >"$G/state/pending"; rm -rf "${top:?}/keep"; cp -r "$R" "$top/keep"; cutters; step=$1
    try_it() {
        rm -rf "${top:?}/nac"; cp -r "$top/keep" "$R"; fresh; cut_off $1 $2 "$K/rescue.sh" judge; [ $2 != 0 ] || return
        # power cut before the recovery was finished: the next start finishes it and does not count this one twice. After it (the report is
        # there): the start that was cut off is one more failed start, like any other, and the next step follows
        [ $step = 3 ] && want="" || { grep -q ";garage;" "$K/report" 2>/dev/null && want="" || want="01 03 05 06 09"; }
        boot
        # only one command failed: then the next step may come at once, but never less than Garage off
        [ "$on" = "$want" ] || { [ $1 = fails ] && [ -z "$on" ]; } || { [ $1 = fails ] && [ "$on" = "01 03 06 09" ] && [ -s "$G/state/pending$([ -s "$G/state/asking" ] && echo x)" ]; } || echo "on is '$on' instead of '$want'"
        [ ! -e "$K/todo" ] && [ -s "$K/report" ] || echo "something is left to do, or no report"
        [ $step = 2 ] || for m in 01-aa-autostart 03-fullscreen 06-aa-cluster-map 09-themes-menus; do grep -q "[;,]$m[;,]" "$K/report" || echo "report without $m: $(cat "$K/report")"; done
    }
    every "step $1" 0 1 $2
}
part20() { cut_judge 2 power; }; part21() { cut_judge 2 fails; }; part22() { cut_judge 3 power; }; part23() { cut_judge 3 fails; }
declare -F "part$1" >/dev/null || { rm -rf "${top:?}"; echo "there is no part $1"; exit 2; }
part$1
rm -rf "${top:?}"
echo "recovery, part $1: $n checks, $([ $bad = 0 ] && echo ALL PASSED || echo "$bad FAILED")"; [ $bad = 0 ]
