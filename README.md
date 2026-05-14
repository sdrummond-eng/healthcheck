# healthcheck

A terminal system health summary script for Linux. Prints a color-coded snapshot of CPU, RAM, GPU, disk, VPN, and running services in a single glance.

## What it checks

| Section | What it reports |
|---|---|
| **Uptime** | How long the system has been running |
| **CPU & RAM** | Usage percentages; warns or fails at configurable thresholds |
| **NVIDIA GPU** | Temperature, utilization, and VRAM usage per GPU (skipped gracefully if absent) |
| **Disk (`/home`)** | Used / total space and percentage |
| **Mullvad VPN** | Connected or disconnected status (skipped gracefully if not installed) |
| **Ollama** | Whether the Ollama LLM server is running (user service, system service, or bare process) |
| **Open WebUI** | Whether something is listening on port 8080 |
| **Failed systemd services** | Any failed system or user-level systemd units |

Each item is prefixed with a colored symbol:

- `✔` green — healthy
- `⚠` yellow — warning threshold crossed
- `✘` red — critical threshold crossed or service down

## Dependencies

| Tool | Purpose | Required? |
|---|---|---|
| `bash` | Script runtime | Yes |
| `top`, `free`, `df`, `uptime` | CPU / RAM / disk stats | Yes (coreutils) |
| `awk`, `bc`, `grep`, `ss` | Parsing and math | Yes |
| `systemctl` | Service status checks | Yes (systemd systems) |
| `nvidia-smi` | GPU metrics | No — section skipped if absent |
| `mullvad` | VPN status | No — section skipped if absent |
| `ollama` | LLM server check | No — reported as not running if absent |

## Installation

```bash
git clone https://github.com/your-username/healthcheck.git
cd healthcheck
chmod +x healthcheck.sh
```

Optionally, put it on your PATH:

```bash
sudo ln -s "$(pwd)/healthcheck.sh" /usr/local/bin/healthcheck
```

Or add an alias in your shell config:

```bash
alias healthcheck='bash /path/to/healthcheck.sh'
```

## Usage

```bash
./healthcheck.sh
```

No arguments or flags — just run it.

## Example output

```
╔══════════════════════════════════════════╗
║         System Health Check              ║
║  2026-05-14 09:32:11                     ║
╚══════════════════════════════════════════╝

── Uptime
  ✔  up 3 days, 4 hours, 12 minutes

── CPU & RAM
  ✔  CPU usage: 12.4%
  ✔  RAM usage: 11.2G / 31.3G (35.8%)

── NVIDIA GPU
  ✔  GPU 0 temp: 42°C
  ✔  GPU 0 utilization: 0%
  ✔  GPU 0 VRAM: 1.2G / 24.0G (5.0%)

── Disk (/home)
  ✔  Disk usage: 214G / 468G (46%)

── Mullvad VPN
  ✔  VPN connected — Connected to se-sto-wg-101

── Ollama
  ✔  ollama.service is running (user)

── Open WebUI (port 8080)
  ✔  Something is listening on :8080 (process: "open-webui")

── Failed systemd services
  ✔  No failed services
```

## Customizing thresholds

Thresholds are defined as plain numeric comparisons near the top of each section in `healthcheck.sh`. Edit them directly:

**CPU usage** (lines ~30–36):
```bash
if (( $(echo "$cpu_used > 85" | bc -l) )); then   # fail above 85%
elif (( $(echo "$cpu_used > 60" | bc -l) )); then  # warn above 60%
```

**RAM usage** (lines ~42–47):
```bash
if (( $(echo "$mem_pct > 85" | bc -l) )); then    # fail above 85%
elif (( $(echo "$mem_pct > 65" | bc -l) )); then   # warn above 65%
```

**GPU temperature** (lines ~72–77):
```bash
if (( temp > 85 )); then   # fail above 85°C
elif (( temp > 75 )); then # warn above 75°C
```

**GPU utilization** (lines ~80–85):
```bash
if (( $(echo "$util > 95" | bc -l) )); then   # fail above 95%
elif (( $(echo "$util > 80" | bc -l) )); then  # warn above 80%
```

**Disk usage** (lines ~102–107):
```bash
if (( disk_pct > 90 )); then   # fail above 90%
elif (( disk_pct > 75 )); then # warn above 75%
```

## License

MIT — see [LICENSE](LICENSE).
