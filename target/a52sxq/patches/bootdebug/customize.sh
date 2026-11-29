LOG_STEP_IN "- Enabling boot diagnostics"

SYSTEM_DIR="$WORK_DIR/system/system"
INIT_RC="$SYSTEM_DIR/etc/init/hw/init.rc"
TASK_PROFILES="$SYSTEM_DIR/etc/task_profiles.json"
BOOTCHECKER_RC="$SYSTEM_DIR/etc/init/bootchecker.rc"

# /system/etc/task_profiles.json (Android 16) references a "foreground-boost"
# cpuset, but the init.rc imported by this device never creates it, so init
# fails to apply the SystemServiceCapacityHigh profile used by both zygote
# services:
#
#   libprocessgroup: SetCgroup::ExecuteForTask: failed to open
#       /dev/cpuset/foreground-boost/tasks: No such file or directory
#   libprocessgroup: Failed to apply SystemServiceCapacityHigh task profile
#   init: failed to set task profiles
#
# Create the cgroup the same way init.rc creates the other cpusets.
if grep -q "foreground-boost" "$TASK_PROFILES" 2> /dev/null; then
    if ! grep -q "/dev/cpuset/foreground-boost" "$INIT_RC"; then
        LOG "- Creating /dev/cpuset/foreground-boost in init.rc"
        sed -i \
            "s|^\( *\)mkdir /dev/cpuset/audio-app$|\1mkdir /dev/cpuset/foreground-boost\n\1copy /dev/cpuset/cpus /dev/cpuset/foreground-boost/cpus\n\1copy /dev/cpuset/mems /dev/cpuset/foreground-boost/mems\n\1mkdir /dev/cpuset/audio-app|" \
            "$INIT_RC"
        sed -i \
            "s|^\( *\)chmod 0664 /dev/cpuset/background/cpus$|\1chmod 0664 /dev/cpuset/background/cpus\n\1chown system system /dev/cpuset/foreground-boost\n\1chown system system /dev/cpuset/foreground-boost/tasks\n\1chown system system /dev/cpuset/foreground-boost/cgroup.procs\n\1chown system system /dev/cpuset/foreground-boost/cpus\n\1chown system system /dev/cpuset/foreground-boost/mems\n\1chmod 0664 /dev/cpuset/foreground-boost/tasks\n\1chmod 0664 /dev/cpuset/foreground-boost/cgroup.procs\n\1chmod 0664 /dev/cpuset/foreground-boost/cpus\n\1chmod 0664 /dev/cpuset/foreground-boost/mems|" \
            "$INIT_RC"
    fi
fi

# zygote exits with status 1 a few hundred milliseconds after being started and
# its only output goes to logd. Mirror its stdio on the kernel log so the reason
# shows up in /sys/fs/pstore/console-ramoops-0 after the reboot.
for f in "$SYSTEM_DIR/etc/init/hw/init.zygote64.rc" \
         "$SYSTEM_DIR/etc/init/hw/init.zygote64_32.rc" \
         "$SYSTEM_DIR/etc/init/hw/init.zygote32.rc"; do
    [ -f "$f" ] || continue
    if grep -q "stdio_to_kmsg" "$f"; then
        continue
    fi

    LOG "- Enabling stdio_to_kmsg in $(basename "$f")"
    sed -i "/^service zygote/s/$/\n    stdio_to_kmsg/" "$f"
done

# bootchecker restarts itself every time zygote dies and, once its counter
# reaches the factory reset level, wipes /data (which is where the log dump
# above is stored). Keep it out of the way until the ROM boots.
if [ -f "$BOOTCHECKER_RC" ]; then
    if grep -q "^    restart bootchecker$" "$BOOTCHECKER_RC"; then
        LOG "- Disabling bootchecker rescue loop"
        sed -i "/^    restart bootchecker$/d" "$BOOTCHECKER_RC"
        sed -i "/^service bootchecker \/system\/bin\/bootchecker$/,/^$/ s/^    oneshot$/    oneshot\n    disabled/" "$BOOTCHECKER_RC"
    fi
fi

SET_METADATA "system" "system/bin/zygote_logdump.sh" 0 0 755 "u:object_r:system_file:s0"

LOG_STEP_OUT
