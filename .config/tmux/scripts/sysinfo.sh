#!/bin/sh
# Localized cross-platform (macOS & Linux) system metrics for tmux status-right.
# Outputs seamless square blocks: CPU, Memory, and Uptime (reads active theme from ~/.config/themes/current.sh).
# Uses U+10482..U+10484 mapped to TmuxStatusIcons.ttf for uniform centered icons.

CRUST="#141413"
SURFACE_0="#2b2a29"
FG="#e5e5e3"
BLUE="#82a4c2"
YELLOW="#ccb382"
TEAL="#88b3a8"
RED="#d07c7c"

if [ -f "$HOME/.config/themes/current.sh" ]; then
  . "$HOME/.config/themes/current.sh"
fi

os_name=$(uname -s)
cpu=0
mem=0
up_sec=0

case "$os_name" in
  Darwin)
    # Query XNU Mach kernel counters directly via libSystem.B.dylib:
    #   - CPU : HOST_CPU_LOAD_INFO hardware tick deltas (user + sys + nice vs idle),
    #           cached across tmux intervals (with uint32 wraparound safety).
    #   - RAM : Exact macOS Activity Monitor "Memory Used" formula:
    #           (App [internal - purgeable] + Wired + Occupied by compressor) / hw.memsize.
    metrics=""
    if [ -x /usr/bin/python3 ]; then
      metrics=$(/usr/bin/python3 - <<'PY' 2>/dev/null
import ctypes, os, time

libc = ctypes.CDLL("/usr/lib/libSystem.B.dylib")
host = libc.mach_host_self()

class host_cpu_load_info(ctypes.Structure):
    _fields_ = [("cpu_ticks", ctypes.c_uint32 * 4)]  # USER=0, SYS=1, IDLE=2, NICE=3

class vm_statistics64(ctypes.Structure):
    _fields_ = [
        ("free_count", ctypes.c_uint32),
        ("active_count", ctypes.c_uint32),
        ("inactive_count", ctypes.c_uint32),
        ("wire_count", ctypes.c_uint32),
        ("zero_fill_count", ctypes.c_uint64),
        ("reactivations", ctypes.c_uint64),
        ("pageins", ctypes.c_uint64),
        ("pageouts", ctypes.c_uint64),
        ("faults", ctypes.c_uint64),
        ("cow_faults", ctypes.c_uint64),
        ("lookups", ctypes.c_uint64),
        ("hits", ctypes.c_uint64),
        ("purges", ctypes.c_uint64),
        ("purgeable_count", ctypes.c_uint32),
        ("speculative_count", ctypes.c_uint32),
        ("decompressions", ctypes.c_uint64),
        ("compressions", ctypes.c_uint64),
        ("swapins", ctypes.c_uint64),
        ("swapouts", ctypes.c_uint64),
        ("compressor_page_count", ctypes.c_uint32),
        ("throttled_count", ctypes.c_uint32),
        ("external_page_count", ctypes.c_uint32),
        ("internal_page_count", ctypes.c_uint32),
        ("total_uncompressed_pages_in_compressor", ctypes.c_uint64),
    ]

class timeval(ctypes.Structure):
    _fields_ = [("tv_sec", ctypes.c_long), ("tv_usec", ctypes.c_int32)]

def read_ticks():
    ci = host_cpu_load_info()
    cnt = ctypes.c_uint32(4)
    if libc.host_statistics(host, 3, ctypes.byref(ci), ctypes.byref(cnt)) != 0:
        return None
    return tuple(int(ci.cpu_ticks[i]) for i in range(4))

cache_path = f"/tmp/tmux-sysinfo-mach-{os.getuid()}"
now = time.time()
cur = read_ticks()
cpu_pct = 0

if cur is not None:
    prev = None
    try:
        parts = open(cache_path, "r").read().split()
        if len(parts) == 5 and (now - float(parts[4])) < 30.0:
            prev = tuple(int(parts[i]) for i in range(4))
    except Exception:
        prev = None

    if prev is None:
        time.sleep(0.15)
        nxt = read_ticks()
        if nxt is not None:
            prev, cur = cur, nxt

    if prev is not None:
        du = (cur[0] - prev[0]) & 0xFFFFFFFF
        ds = (cur[1] - prev[1]) & 0xFFFFFFFF
        di = (cur[2] - prev[2]) & 0xFFFFFFFF
        dn = (cur[3] - prev[3]) & 0xFFFFFFFF
        dt = du + ds + di + dn
        if dt > 0:
            cpu_pct = int((100.0 * (dt - di) / dt) + 0.5)

    try:
        with open(cache_path, "w") as f:
            f.write(f"{cur[0]} {cur[1]} {cur[2]} {cur[3]} {now:.3f}\n")
    except Exception:
        pass

vm = vm_statistics64()
vm_cnt = ctypes.c_uint32(ctypes.sizeof(vm) // 4)
ps = ctypes.c_size_t(16384)
libc.host_page_size(host, ctypes.byref(ps))
memsize = ctypes.c_uint64(0)
msz = ctypes.c_size_t(8)
libc.sysctlbyname(b"hw.memsize", ctypes.byref(memsize), ctypes.byref(msz), None, 0)

mem_pct = 0
if libc.host_statistics64(host, 4, ctypes.byref(vm), ctypes.byref(vm_cnt)) == 0 and memsize.value > 0:
    app_pages = max(0, int(vm.internal_page_count) - int(vm.purgeable_count))
    used_pages = app_pages + int(vm.wire_count) + int(vm.compressor_page_count)
    mem_pct = int((used_pages * int(ps.value) * 100.0 / float(memsize.value)) + 0.5)

bt = timeval()
bsz = ctypes.c_size_t(ctypes.sizeof(bt))
up_s = 0
if libc.sysctlbyname(b"kern.boottime", ctypes.byref(bt), ctypes.byref(bsz), None, 0) == 0 and bt.tv_sec > 0:
    up_s = max(0, int(now) - int(bt.tv_sec))

cpu_pct = max(0, min(100, cpu_pct))
mem_pct = max(0, min(100, mem_pct))
print(f"{cpu_pct} {mem_pct} {up_s}")
PY
)
    fi
    if [ -n "$metrics" ]; then
      set -- $metrics
      cpu=$1
      mem=$2
      up_sec=$3
    else
      # Fallback on Darwin if /usr/bin/python3 is unavailable
      total=$(/usr/sbin/sysctl -n hw.memsize 2>/dev/null || echo 1)
      internal=$(/usr/sbin/sysctl -n vm.page_pageable_internal_count 2>/dev/null || echo 0)
      mem=$(LC_ALL=C /usr/bin/vm_stat 2>/dev/null | awk -v total="$total" -v internal="$internal" '
        NR == 1 { gsub(/[^0-9]/, "", $8); ps = ($8 ? $8 : 16384) }
        /Pages purgeable:/ { gsub(/\./, "", $NF); purg = $NF }
        /Pages wired down:/ { gsub(/\./, "", $NF); wired = $NF }
        /Pages occupied by compressor:/ { gsub(/\./, "", $NF); comp = $NF }
        END {
          app = (internal > purg) ? (internal - purg) : 0
          v = int(((app + wired + comp) * ps / (total > 0 ? total : 1)) * 100 + 0.5)
          if (v > 100) v = 100
          if (v < 0) v = 0
          print v
        }
      ')
    fi
    ;;

  Linux)
    uid=$(id -u 2>/dev/null || echo 0)
    cache="/tmp/tmux-sysinfo-cpu-${uid}"
    if [ -r /proc/stat ]; then
      read -r _ u n s i io irq sirq st _ < /proc/stat
      idle=$((i + io))
      total=$((u + n + s + i + io + irq + sirq + st))
      if [ -r "$cache" ]; then
        read -r prev_total prev_idle < "$cache"
        dt=$((total - prev_total))
        di=$((idle - prev_idle))
        if [ "$dt" -gt 0 ]; then
          cpu=$(( (100 * (dt - di) + dt / 2) / dt ))
        fi
      elif [ "$total" -gt 0 ]; then
        cpu=$(( (100 * (total - idle)) / total ))
      fi
      printf '%s %s\n' "$total" "$idle" > "$cache" 2>/dev/null
    fi

    if [ -r /proc/meminfo ]; then
      mem=$(awk '
        /^MemTotal:/ { t = $2 }
        /^MemAvailable:/ { a = $2 }
        END {
          if (t > 0) printf "%d", ((t - a) * 100 + t / 2) / t
          else print 0
        }
      ' /proc/meminfo)
    fi

    if [ -r /proc/uptime ]; then
      up_sec=$(awk '{ print int($1) }' /proc/uptime)
    fi
    ;;

  *)
    cpu=0
    mem=0
    up_sec=0
    ;;
esac

: "${cpu:=0}"
: "${mem:=0}"
: "${up_sec:=0}"

days=$((up_sec / 86400))
hours=$(( (up_sec % 86400) / 3600 ))
mins=$(( (up_sec % 3600) / 60 ))
if [ "$days" -gt 0 ]; then
  uptime_str="${days}d ${hours}h"
elif [ "$hours" -gt 0 ]; then
  uptime_str="${hours}h ${mins}m"
else
  uptime_str="${mins}m"
fi

if [ "$cpu" -ge 80 ] 2>/dev/null; then
  cpu_style="fg=${CRUST},bg=${RED},bold"
else
  cpu_style="fg=${FG},bg=${SURFACE_0},none"
fi

if [ "$mem" -ge 80 ] 2>/dev/null; then
  mem_style="fg=${CRUST},bg=${RED},bold"
else
  mem_style="fg=${FG},bg=${SURFACE_0},none"
fi

ICON_CPU=$(printf '\360\220\222\202')
ICON_RAM=$(printf '\360\220\222\203')
ICON_UP=$(printf '\360\220\222\204')

printf '#[fg=%s,bg=%s,none] %s #[%s] %s%% #[fg=%s,bg=%s,none] %s #[%s] %s%% #[fg=%s,bg=%s,none] %s #[fg=%s,bg=%s,none] %s #[default]' \
  "$CRUST" "$BLUE" "$ICON_CPU" "$cpu_style" "$cpu" \
  "$CRUST" "$YELLOW" "$ICON_RAM" "$mem_style" "$mem" \
  "$CRUST" "$TEAL" "$ICON_UP" "$FG" "$SURFACE_0" "$uptime_str"
