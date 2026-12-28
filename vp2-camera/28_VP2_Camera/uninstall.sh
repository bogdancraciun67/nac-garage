#!/bin/sh
# uninstall.sh [--no-reboot] - takes mod 28 away: its units, links and lines in the shared list, and its folder in /opt. It never wrote a file of the
# NAC, so there is nothing to restore. Until the restart the camera looks as it did. Afterwards: sh 28_VP2_Camera/check-clean.sh
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=${HERE%/*}; PL=$HERE/payload
say() { echo "[NAC UNCHAINED/28] $*"; }
[ -f "$PL/common.sh" ] || { say "ERROR: payload/common.sh is missing here: copy the whole folder. Nothing was changed." >&2; exit 1; }
. "$PL/common.sh"
[ -n "$R" ] || [ "$(id -u)" = 0 ] || { say "run it as root" >&2; exit 1; }
mount -o remount,rw /
# DISABLED first: with it feature-apply.sh takes everything out of /etc. A damaged installation gets the two scripts from here
mkdir -p "$D" && touch "$D/DISABLED" || { say "!! cannot write in $D (no room in /opt?). Nothing was changed"; exit 1; }
for f in common.sh feature-apply.sh; do
    cmp -s "$PL/$f" "$D/$f" && continue
    cp "$PL/$f" "$D/$f.new" && cmp -s "$PL/$f" "$D/$f.new" && mv -f "$D/$f.new" "$D/$f" ||
        { rm -f "${D:?}/$f.new"; say "!! cannot copy $f (no room in /opt?). The mod is switched off, not removed"; exit 1; }
done
# only the framework takes our lines out of the shared list: if it is gone, it comes back for that
if [ ! -f "$R/opt/nac-unchained/preload-sync.sh" ] && grep -qs /run/nacu28/ "$SYSD"/*.service.d/zz-nacu-preload.conf; then sh "$ROOT/_framework/install-framework.sh"; fi
if ! sh "$D/feature-apply.sh"; then
    systemctl daemon-reload; sync
    say "!! NOT everything could be removed: see the lines with !! above. The mod is switched off, and the NAC tries again at every start. Or run this again"
    exit 1
fi
rm -f "${RUN:?}"/libbetter_camera*.so            # a program that starts before the restart is the NAC's own
rm -rf "${D:?}"; [ ! -e "$D" ] || { say "!! cannot remove $D: run this again"; exit 1; }
[ ! -f "$ROOT/_framework/uninstall-framework.sh" ] || sh "$ROOT/_framework/uninstall-framework.sh"
systemctl daemon-reload; sync
say "removed. From the next restart the camera is the NAC's own"
[ "$1" != --no-reboot ] || exit 0
printf '[NAC UNCHAINED/28] Restart the NAC now? [y/N] '; read -r a
case $a in [yY]*) sync; reboot ;; esac
exit 0
