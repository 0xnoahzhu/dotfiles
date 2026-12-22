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
    ncpu=$(/usr/sbin/sysctl -n hw.logicalcpu 2>/dev/null || echo 1)
    cpu=$(LC_ALL=C ps -A -o %cpu 2>/dev/null | awk -v n="$ncpu" '
      { s += $1 }
      END {
        v = int(s / (n > 0 ? n : 1) + 0.5)
        if (v > 100) v = 100
        if (v < 0) v = 0
        print v
      }
    ')

    if command -v memory_pressure >/dev/null 2>&1; then
      mem=$(LC_ALL=C memory_pressure 2>/dev/null | awk '
        /System-wide memory free percentage:/ {
          sub(/%/, "", $5)
          v = 100 - int($5 + 0.5)
          if (v > 100) v = 100
          if (v < 0) v = 0
          print v
          exit
        }
      ')
    fi
    if [ -z "$mem" ]; then
      total=$(/usr/sbin/sysctl -n hw.memsize 2>/dev/null || echo 1)
      mem=$(LC_ALL=C vm_stat 2>/dev/null | awk -v total="$total" '
        NR == 1 { gsub(/[^0-9]/, "", $8); ps = ($8 ? $8 : 16384) }
        /Pages active:|Pages wired down:|Pages occupied by compressor:/ {
          gsub(/\./, "", $NF)
          u += $NF
        }
        END {
          v = int((u * ps / (total > 0 ? total : 1)) * 100 + 0.5)
          if (v > 100) v = 100
          if (v < 0) v = 0
          print v
        }
      ')
    fi

    boot=$(/usr/sbin/sysctl -n kern.boottime 2>/dev/null | awk -F'[= ,]+' '
      { for (i = 1; i <= NF; i++) if ($i == "sec") { print $(i + 1); exit } }
    ')
    now=$(date +%s)
    if [ -n "$boot" ] && [ "$now" -ge "$boot" ] 2>/dev/null; then
      up_sec=$((now - boot))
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
