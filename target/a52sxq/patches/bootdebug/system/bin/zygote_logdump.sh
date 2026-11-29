#!/system/bin/sh
#
# MintOS boot diagnostics
#
# Dumps the log buffers right after a zygote crash into /data/local/tmp so the
# failure can be read from TWRP after the device has been rebooted.
# Executed by init as u:r:shell:s0 (see zygote_logdump.rc).
#

OUT="/data/local/tmp/zygote_logcat.txt"
PREV="/data/local/tmp/zygote_logcat.prev.txt"

mkdir -p /data/local/tmp 2> /dev/null

# Keep the dump of the previous crash around as well.
[ -f "$OUT" ] && cp -f "$OUT" "$PREV" 2> /dev/null

{
    echo "=== uptime: $(cat /proc/uptime 2> /dev/null) ==="
    echo "=== init.svc.zygote: $(getprop init.svc.zygote) ==="
    echo "=== init.svc.zygote_secondary: $(getprop init.svc.zygote_secondary) ==="
    echo "=== ro.build.display.id: $(getprop ro.build.display.id) ==="
    echo ""
    echo "=== logcat -b all -d ==="
    logcat -b all -d
    echo ""
    echo "=== logcat -b crash -d ==="
    logcat -b crash -d
} > "$OUT" 2>&1

sync
