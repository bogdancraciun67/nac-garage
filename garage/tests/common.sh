# common.sh - what script_test.sh and rescue_test.sh share: the checks, and the stand-ins that interrupt a script at any of its commands
SH=${TEST_SHELL:-sh} n=0 bad=0
ok() { n=$((n+1)); if [ "$2" != "$3" ]; then bad=$((bad+1)); echo "FAIL  $1: '$2' instead of '$3'"; fi; }
has() { n=$((n+1)); case $2 in *"$3"*) ;; *) bad=$((bad+1)); echo "FAIL  $1: no '$3' in: $2" ;; esac; }
sum() { md5sum <"$1" | cut -c1-32; }
all_parts() {   # SCRIPT PARTS: as many side by side as this PC has processors, or whatever waits for something may wait too long. The long ones first
    log=$(mktemp -d); printf '%s\n' $2 | xargs -P "$(nproc)" -I{} bash -c 'bash "$1" "$2" >"$3/$(printf %02d "$2")" 2>&1' x "$1" {} "$log"
    cat "$log"/*; good=$(cat "$log"/* | grep -c 'ALL PASSED'); rm -rf "${log:?}"; [ "$good" = $(echo $2 | wc -w) ]; exit
}
# Interrupted at every single command that is no part of the shell itself. "power": everything of the script ends at once.
# "fails": only this one command fails, all others go on
cutters() {
    mkdir -p "$top/kill"
    for c in awk cat chmod chown cp cut date dd df grep head ln md5sum mkdir mount mv pidof rm rmdir sed sync systemctl tail timeout tr umount usleep; do
        real=$here/stubs/$c; [ -e "$real" ] || real=/usr/bin/$c
        printf '#!/bin/bash\nk=$(($(<"%s")+1)); echo $k >"%s"\n[ $k != "$(<"%s")" ] || { [ ! -s "%s" ] || kill -9 -- -$(<"%s"); exit 1; }\nPATH="%s"; exec "%s" "$@"\n' "$top/k" "$top/k" "$top/at" "$top/pid" "$top/pid" "$PATH" "$real" >"$top/kill/$c"
        chmod +x "$top/kill/$c"
    done
}
cut_off() {     # power|fails AT SCRIPT WORDS ...     AT 0: not at all, only count
    echo 0 >"$top/k"; echo "$2" >"$top/at"; how=$1; shift 2
    ( set -m; ( [ $how = fails ] && : >"$top/pid" || echo $BASHPID >"$top/pid"; PATH="$top/kill:$PATH"; exec $SH "$@" ) >/dev/null 2>&1 </dev/null & wait $! ) 2>/dev/null
}
# SHARD="K OF": only each OF-th of these commands, from K on (0 ... OF-1). All shards together are the whole part
every() {       # NAME K OF HOW: calls try_it HOW AT for each command whose number leaves the rest K when divided by OF; try_it says what is wrong
    wrong=0 done_=0; try_it power 0; all=$(cat "$top/k")
    set -- "$1" "$2" "$3" "$4" ${SHARD:-0 1}
    for at in $(seq $(($2+1+$3*$5)) $(($3*$6)) $all); do out=$(try_it $4 $at); done_=$((done_+1)); [ -z "$out" ] || { wrong=$((wrong+1)); echo "      $1, $4 at command $at of $all: $out"; }; done
    ok "$1: $4 at $done_ of its $all commands" "$wrong" 0
}
