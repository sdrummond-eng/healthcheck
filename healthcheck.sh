#!/usr/bin/env bash

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
RESET='\033[0m'

ok()   { echo -e "  ${GREEN}✔${RESET}  $*"; }
warn() { echo -e "  ${YELLOW}⚠${RESET}  $*"; }
fail() { echo -e "  ${RED}✘${RESET}  $*"; }
section() { echo -e "\n${BOLD}${CYAN}── $* ${RESET}"; }

echo -e "${BOLD}╔══════════════════════════════════════════╗${RESET}"
echo -e "${BOLD}║         System Health Check              ║${RESET}"
echo -e "${BOLD}║  $(date '+%Y-%m-%d %H:%M:%S')                  ║${RESET}"
echo -e "${BOLD}╚══════════════════════════════════════════╝${RESET}"

# ── Uptime ──────────────────────────────────────────────────────────────────
section "Uptime"
ok "$(uptime -p)"

# ── CPU & RAM ────────────────────────────────────────────────────────────────
section "CPU & RAM"

cpu_idle=$(top -bn1 | grep "Cpu(s)" | awk '{print $8}' | tr -d '%,')
cpu_used=$(awk "BEGIN {printf \"%.1f\", 100 - ${cpu_idle}}")
if (( $(echo "$cpu_used > 85" | bc -l) )); then
    fail "CPU usage: ${cpu_used}%"
elif (( $(echo "$cpu_used > 60" | bc -l) )); then
    warn "CPU usage: ${cpu_used}%"
else
    ok "CPU usage: ${cpu_used}%"
fi

read mem_total mem_used mem_free <<< $(free -m | awk '/^Mem:/ {print $2, $3, $4}')
mem_pct=$(awk "BEGIN {printf \"%.1f\", ($mem_used/$mem_total)*100}")
mem_total_g=$(awk "BEGIN {printf \"%.1f\", $mem_total/1024}")
mem_used_g=$(awk "BEGIN {printf \"%.1f\", $mem_used/1024}")
if (( $(echo "$mem_pct > 85" | bc -l) )); then
    fail "RAM usage: ${mem_used_g}G / ${mem_total_g}G (${mem_pct}%)"
elif (( $(echo "$mem_pct > 65" | bc -l) )); then
    warn "RAM usage: ${mem_used_g}G / ${mem_total_g}G (${mem_pct}%)"
else
    ok "RAM usage: ${mem_used_g}G / ${mem_total_g}G (${mem_pct}%)"
fi

# ── NVIDIA GPU ───────────────────────────────────────────────────────────────
section "NVIDIA GPU"

if ! command -v nvidia-smi &>/dev/null; then
    warn "nvidia-smi not found — skipping GPU check"
else
    gpu_data=$(nvidia-smi --query-gpu=temperature.gpu,utilization.gpu,memory.used,memory.total \
        --format=csv,noheader,nounits 2>/dev/null)
    if [[ $? -ne 0 || -z "$gpu_data" ]]; then
        warn "nvidia-smi failed — driver not loaded or no GPU present"
    else
        gpu_index=0
        while IFS=',' read -r temp util mem_used mem_total; do
            temp=$(echo "$temp" | xargs)
            util=$(echo "$util" | xargs)
            mem_used=$(echo "$mem_used" | xargs)
            mem_total=$(echo "$mem_total" | xargs)
            mem_pct=$(awk "BEGIN {printf \"%.1f\", ($mem_used/$mem_total)*100}")
            mem_used_g=$(awk "BEGIN {printf \"%.1f\", $mem_used/1024}")
            mem_total_g=$(awk "BEGIN {printf \"%.1f\", $mem_total/1024}")
            label="GPU ${gpu_index}"

            if (( temp > 85 )); then
                fail "${label} temp: ${temp}°C"
            elif (( temp > 75 )); then
                warn "${label} temp: ${temp}°C"
            else
                ok   "${label} temp: ${temp}°C"
            fi

            if (( $(echo "$util > 95" | bc -l) )); then
                fail "${label} utilization: ${util}%"
            elif (( $(echo "$util > 80" | bc -l) )); then
                warn "${label} utilization: ${util}%"
            else
                ok   "${label} utilization: ${util}%"
            fi

            ok "${label} VRAM: ${mem_used_g}G / ${mem_total_g}G (${mem_pct}%)"

            (( gpu_index++ ))
        done <<< "$gpu_data"
    fi
fi

# ── Disk ─────────────────────────────────────────────────────────────────────
section "Disk (/home)"

disk_info=$(df -h /home | awk 'NR==2 {print $3, $2, $5}')
disk_used=$(echo "$disk_info" | awk '{print $1}')
disk_total=$(echo "$disk_info" | awk '{print $2}')
disk_pct=$(echo "$disk_info" | awk '{print $3}' | tr -d '%')
if (( disk_pct > 90 )); then
    fail "Disk usage: ${disk_used} / ${disk_total} (${disk_pct}%)"
elif (( disk_pct > 75 )); then
    warn "Disk usage: ${disk_used} / ${disk_total} (${disk_pct}%)"
else
    ok "Disk usage: ${disk_used} / ${disk_total} (${disk_pct}%)"
fi

# ── Mullvad VPN ───────────────────────────────────────────────────────────────
section "Mullvad VPN"

if command -v mullvad &>/dev/null; then
    vpn_status=$(mullvad status 2>/dev/null)
    if echo "$vpn_status" | grep -qi "connected"; then
        ok "VPN connected — $(echo "$vpn_status" | head -1)"
    else
        fail "VPN disconnected — $(echo "$vpn_status" | head -1)"
    fi
else
    warn "mullvad command not found"
fi

# ── Ollama ────────────────────────────────────────────────────────────────────
section "Ollama"

if systemctl --user is-active --quiet ollama 2>/dev/null; then
    ok "ollama.service is running (user)"
elif systemctl is-active --quiet ollama 2>/dev/null; then
    ok "ollama.service is running (system)"
elif pgrep -x ollama &>/dev/null; then
    ok "Ollama process is running"
else
    fail "Ollama is not running"
fi

# ── Open WebUI (port 8080) ────────────────────────────────────────────────────
section "Open WebUI (port 8080)"

if ss -tlnp 2>/dev/null | grep -q ':8080 '; then
    listener=$(ss -tlnp | awk '/:8080 /{print $NF}' | grep -oP '"[^"]+"' | head -1)
    ok "Something is listening on :8080 ${listener:+(process: $listener)}"
else
    fail "Nothing is listening on port 8080"
fi

# ── Failed systemd services ───────────────────────────────────────────────────
section "Failed systemd services"

failed=$(systemctl --failed --no-legend --no-pager 2>/dev/null | grep -v "^$")
failed_user=$(systemctl --user --failed --no-legend --no-pager 2>/dev/null | grep -v "^$")

if [[ -z "$failed" && -z "$failed_user" ]]; then
    ok "No failed services"
else
    [[ -n "$failed" ]] && while IFS= read -r line; do
        fail "System: $(echo "$line" | awk '{print $1}')"
    done <<< "$failed"
    [[ -n "$failed_user" ]] && while IFS= read -r line; do
        fail "User:   $(echo "$line" | awk '{print $1}')"
    done <<< "$failed_user"
fi

echo ""
