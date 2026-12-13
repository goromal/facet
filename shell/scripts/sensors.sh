#!/usr/bin/env bash
# Print one JSON line of system readings every INTERVAL seconds (default 5).
# Sensors.qml runs this for the bar's vitals and the sensor panel. Rates
# (CPU usage, network) come from the difference between consecutive samples.
set -u

interval="${1:-5}"
wallpaper="${HOME}/.background-image"

read_cpu() { awk '/^cpu /{ idle = $5 + $6; total = 0; for (i = 2; i <= NF; i++) total += $i; print total, idle }' /proc/stat; }
read_net() {
    awk 'NR > 2 {
        split($0, a, ":"); gsub(/ /, "", a[1]); if (a[1] == "lo") next
        gsub(/^ +| +$/, "", a[2]); split(a[2], f, / +/); rx += f[1]; tx += f[9]
    } END { print rx + 0, tx + 0 }' /proc/net/dev
}

# One "label value" pair per line for each hwmon reading of the given kind, e.g.
# "CPU Package id 0 52.0". The label prefers the driver's own label file.
hwmon() {
    local kind="$1" scale="$2" f base name label
    for f in /sys/class/hwmon/hwmon*/"$kind"*_input; do
        [[ -r "$f" ]] || continue
        base="${f%_input}"
        name="$(cat "$(dirname "$f")/name" 2>/dev/null)"
        label="$(cat "${base}_label" 2>/dev/null || basename "$base")"
        awk -v n="$name" -v l="$label" -v s="$scale" '{ printf "%s\t%s\t%.1f\n", n, l, $1 / s }' "$f" 2>/dev/null
    done
}

json_list() {
    # stdin: device<TAB>label<TAB>value lines -> [{"device":..,"label":..,"value":..},...]
    awk -F'\t' 'BEGIN { printf "[" } { gsub(/"/, "", $1); gsub(/"/, "", $2); printf "%s{\"device\":\"%s\",\"label\":\"%s\",\"value\":%s}", (NR > 1 ? "," : ""), $1, $2, $3 } END { printf "]" }'
}

read -r cpu_total cpu_idle < <(read_cpu)
read -r net_rx net_tx < <(read_net)

while true; do
    sleep "$interval"

    read -r t i < <(read_cpu)
    dt=$((t - cpu_total)); di=$((i - cpu_idle))
    cpu=$(awk -v dt="$dt" -v di="$di" 'BEGIN { printf "%.1f", (dt > 0 ? 100 * (dt - di) / dt : 0) }')
    cpu_total=$t; cpu_idle=$i

    read -r rx tx < <(read_net)
    rx_rate=$(( (rx - net_rx) / interval )); tx_rate=$(( (tx - net_tx) / interval ))
    net_rx=$rx; net_tx=$tx

    mem=$(awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} /^SwapTotal:/{st=$2} /^SwapFree:/{sf=$2}
        END { printf "{\"total\":%d,\"used\":%d,\"swapTotal\":%d,\"swapUsed\":%d}", t*1024, (t-a)*1024, st*1024, (st-sf)*1024 }' /proc/meminfo)
    read -r l1 l5 l15 procs _ < /proc/loadavg
    uptime=$(awk '{ printf "%d", $1 }' /proc/uptime)
    freq=$(awk '/^cpu MHz/{ s += $4; n++ } END { printf "%d", n ? s / n : 0 }' /proc/cpuinfo)
    disk=$(df -B1 --output=size,used / 2>/dev/null | awk 'NR == 2 { printf "{\"size\":%s,\"used\":%s}", $1, $2 }')

    backlight="null"
    for b in /sys/class/backlight/*; do
        [[ -r "$b/brightness" ]] || continue
        backlight="{\"current\":$(cat "$b/brightness"),\"max\":$(cat "$b/max_brightness")}"
        break
    done

    bg_mtime=$(stat -c %Y "$wallpaper" 2>/dev/null || echo 0)

    printf '{"cpu":%s,"freq":%s,"load":[%s,%s,%s],"procs":"%s","uptime":%s,"mem":%s,"disk":%s,"net":{"rx":%d,"tx":%d,"rxTotal":%d,"txTotal":%d},"temps":%s,"fans":%s,"volts":%s,"backlight":%s,"wallpaper":{"path":"%s","mtime":%s}}\n' \
        "$cpu" "$freq" "$l1" "$l5" "$l15" "$procs" "$uptime" "$mem" "${disk:-null}" \
        "$rx_rate" "$tx_rate" "$rx" "$tx" \
        "$(hwmon temp 1000 | json_list)" "$(hwmon fan 1 | json_list)" "$(hwmon in 1000 | json_list)" \
        "$backlight" "$wallpaper" "$bg_mtime"
done
