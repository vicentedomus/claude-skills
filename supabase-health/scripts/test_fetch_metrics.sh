#!/usr/bin/env bash
# Prueba de fetch_metrics.sh sin red: un curl falso sirve dos muestras fijas y se
# revisan las tasas de ráfaga. Uso: bash scripts/test_fetch_metrics.sh
set -euo pipefail
cd "$(dirname "$0")/.."
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT

muestra() {  # $1 archivo, $2 segundos de cpu0 por modo idle, $3 steal, $4 iowait, $5 ops, $6 bytes, $7 tx
  cat > "$1" <<M
node_cpu_seconds_total{cpu="0",mode="idle"} $2
node_cpu_seconds_total{cpu="0",mode="user"} 100
node_cpu_seconds_total{cpu="0",mode="steal"} $3
node_cpu_seconds_total{cpu="0",mode="iowait"} $4
node_cpu_seconds_total{cpu="1",mode="idle"} $2
node_cpu_seconds_total{cpu="1",mode="user"} 100
node_cpu_seconds_total{cpu="1",mode="steal"} $3
node_cpu_seconds_total{cpu="1",mode="iowait"} $4
node_disk_reads_completed_total{device="nvme0n1"} $5
node_disk_writes_completed_total{device="nvme1n1"} $5
node_disk_reads_completed_total{device="loop0"} 999999999
node_disk_read_bytes_total{device="nvme0n1"} $6
node_disk_written_bytes_total{device="nvme1n1"} $6
node_network_transmit_bytes_total{device="ens5"} $7
M
}
# 100 s reales por cpu: idle +70, steal +25, iowait +5 => steal 25 %, iowait 5 %.
# Disco: +60,000 ops y +1,000 MB en 100 s => 600 IOPS (120 % de 500), 10 MB/s.
muestra "$T/1" 1000 10 10 1000 1000000000 5000000
muestra "$T/2" 1070 35 15 31000 1500000000 6000000

mkdir "$T/bin"
cat > "$T/bin/curl" <<C
#!/usr/bin/env bash
out=""; while [[ \$# -gt 0 ]]; do [[ \$1 == -o ]] && out=\$2; shift; done
n=\$(cat "$T/n" 2>/dev/null || echo 1); cp "$T/\$n" "\$out"; echo \$((n+1)) > "$T/n"; printf 200
C
chmod +x "$T/bin/curl"

out="$(PATH="$T/bin:$PATH" SUPABASE_SERVICE_ROLE_KEY=x METRICS_INTERVAL=0 bash scripts/fetch_metrics.sh)"
falla=0
revisa() { grep -qE "$1" <<<"$out" || { echo "FALTA: $1"; falla=1; }; }
revisa 'CPU steal +25\.0 %.*CRIT'
revisa 'CPU iowait +5\.0 %.*ok'
revisa 'disco +600 IOPS, 10\.0 MB/s'
revisa 'disco vs base +120 %.*WARN'
if [[ $falla == 1 || -n "${VER:-}" ]]; then echo "$out"; fi; [[ $falla == 0 ]] || exit 1
echo "ok: ráfagas"
