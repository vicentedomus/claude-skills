#!/usr/bin/env bash
# Trae las métricas de infraestructura del proyecto Supabase de Domus desde la
# Metrics API (Prometheus) y extrae las series clave a un resumen compacto.
#
# Auth: HTTP Basic  service_role : $SUPABASE_SERVICE_ROLE_KEY
# El key NUNCA se commitea; viene como variable de entorno del entorno cloud.
#
# Uso:   bash scripts/fetch_metrics.sh          (toma 2 muestras, tarda ~60s)
#        METRICS_INTERVAL=30 bash scripts/...   (intervalo más corto)
# Salida: resumen filtrado en stdout; respuesta cruda completa en $RAW (tmp).
#
# Toma DOS muestras separadas por $METRICS_INTERVAL segundos porque las series que
# de verdad indican salud son CONTADORES (swap-out, egress, major faults): su valor
# absoluto es residuo acumulado desde el arranque y no dice nada. Lo accionable es
# la TASA. Con una sola muestra, 380 MB de swap residual de hace semanas se leen
# igual que presión de memoria activa (falso WARN del 2026-08-03).

set -uo pipefail

PROJECT_REF="ifqwrtheakkvgezewxqx"
URL="https://${PROJECT_REF}.supabase.co/customer/v1/privileged/metrics"
# 90s y no 60: el endpoint refresca los contadores cada ~60s, así que un intervalo
# más corto devuelve DOS VECES LA MISMA MUESTRA y todas las tasas salen 0.00 — un
# cero falso que se lee como "sin presión". El bloque de tasas lo detecta y avisa.
INTERVAL="${METRICS_INTERVAL:-90}"
# Egress incluido del plan, en GB/día. Domus está en **Pro** (250 GB/mes,
# verificado 2026-08-05 con get_organization) => 250/30 = 8.33. Si el plan cambia,
# este es el único número que se toca. Free serían 5 GB/mes = 0.17.
EGRESS_QUOTA_GB_DIA="${EGRESS_QUOTA_GB_DIA:-8.33}"
# Base SOSTENIDA del disco del compute actual (Micro, docs "Compute and Disk",
# verificado 2026-12-10): 11 MB/s y 500 IOPS; por ráfaga sube a 261 MB/s y 11,800
# IOPS mientras dura el saldo. Small = 22 MB/s y 1,000 IOPS. Si cambia el compute,
# estos dos son los números que se tocan.
DISK_BASE_MBS="${DISK_BASE_MBS:-11}"
DISK_BASE_IOPS="${DISK_BASE_IOPS:-500}"
RAW_PREV="$(mktemp -t supabase-metrics-prev.XXXXXX)"
RAW="$(mktemp -t supabase-metrics.XXXXXX)"

if [[ -z "${SUPABASE_SERVICE_ROLE_KEY:-}" ]]; then
  echo "⚠️  SUPABASE_SERVICE_ROLE_KEY no está definido en el entorno." >&2
  echo "    Omite la sección de métricas de infra y reporta solo introspección de BD." >&2
  exit 3
fi

scrape() {  # $1 = archivo destino
  local code
  code=$(curl -sS -o "$1" -w '%{http_code}' \
    --user "service_role:${SUPABASE_SERVICE_ROLE_KEY}" \
    "$URL")
  if [[ "$code" != "200" ]]; then
    # "No API key found" = el header Authorization NO llegó (no es llave mala): pasa cuando
    # el entorno cloud tiene un secreto de red sobre este host y el proxy lo intercepta
    # (2026-11-16/17). Con llave mala Supabase responde "Invalid API key".
    if grep -q "No API key found" "$1" 2>/dev/null; then
      echo "⚠️  Metrics API devolvió HTTP $code \"No API key found\": la llave NO llegó a Supabase." >&2
      echo "    No es la llave (no la rotes): el entorno cloud probablemente tiene un secreto de red" >&2
      echo "    sobre ${PROJECT_REF}.supabase.co y el proxy descarta el header Authorization." >&2
      echo "    Corre el chequeo en un entorno sin secretos de red sobre ese host." >&2
    else
      echo "⚠️  Metrics API devolvió HTTP $code (¿key inválido/rotado?)." >&2
    fi
    echo "    Respuesta cruda en: $1" >&2
    exit 4
  fi
}

scrape "$RAW_PREV"
sleep "$INTERVAL"
scrape "$RAW"

echo "# Resumen de métricas de infra — $(date -u +%Y-%m-%dT%H:%M:%SZ)"
echo "# Respuesta cruda completa (todas las series): $RAW"
echo

# Series de interés (ver references/metrics.md). grep -E tolerante: si Supabase
# renombró algo, inspecciona $RAW y ajusta el patrón / la tabla del reference.
PATTERN='node_cpu_seconds_total|node_load1|node_load5'
PATTERN+='|node_disk_(reads|writes)_completed_total|node_disk_(read|written)_bytes_total'
PATTERN+='|node_filesystem_(avail|size)_bytes'
PATTERN+='|node_memory_(MemAvailable|MemTotal|SwapFree|SwapTotal)_bytes'
PATTERN+='|node_vmstat_(pswpin|pswpout|pgmajfault|oom_kill)'
PATTERN+='|node_network_transmit_bytes_total'
PATTERN+='|pg_stat_database_(num_backends|blks_hit|blks_read)'
PATTERN+='|max_connections|burst|balance'

# Excluye comentarios HELP/TYPE para reducir ruido.
grep -E "$PATTERN" "$RAW" | grep -vE '^#' || {
  echo "(no se encontraron las series esperadas; revisa $RAW y ajusta el patrón)"
}

# --- Disco por mountpoint (derivado) ---------------------------------------
# La instancia tiene DOS discos (ver references/metrics.md): `/` (OS+WAL, imagen
# base de Supabase, alto ~74% por diseño) y `/data` (datos de Postgres). El status
# de disco se evalúa SOLO contra `/data`; `/` es informativo. Esto evita la falsa
# alarma de reportar el 74% del SO como si fuera la data (que pesa ~22 MB).
echo
echo "# Disco usado por mountpoint (derivado de node_filesystem_*):"
# awk portable (mawk/busybox/gawk): extrae el mountpoint sin la extensión
# match(...,arr) que solo trae gawk.
awk '
  function mp_of(s,   b) {
    b = index(s, "mountpoint=\"")
    if (b == 0) return ""
    s = substr(s, b + 12)
    return substr(s, 1, index(s, "\"") - 1)
  }
  /^node_filesystem_avail_bytes/ { mp = mp_of($0); if (mp != "") avail[mp] = $NF }
  /^node_filesystem_size_bytes/  { mp = mp_of($0); if (mp != "") size[mp]  = $NF }
  END {
    n = split("/ /data", want, " ")
    for (i = 1; i <= n; i++) {
      mp = want[i]
      if (size[mp] > 0) {
        usedpct = 100.0 * (1 - avail[mp] / size[mp])
        if (mp == "/data") label = "Postgres data  -> ACCIONABLE: umbral 75/90"
        else               label = "OS+WAL         -> informativo: alto por diseño"
        printf "  %-7s %5.1f%% usado   (%s)\n", mp, usedpct, label
      }
    }
  }
' "$RAW"

# --- Tasas (delta entre las dos muestras) ----------------------------------
# Lo ACCIONABLE. Los absolutos de arriba son residuo acumulado desde el arranque.
echo
echo "# Tasas — delta en ${INTERVAL}s (esto decide el status, no los absolutos):"
awk -v secs="$INTERVAL" -v quota="$EGRESS_QUOTA_GB_DIA" \
    -v base_mbs="$DISK_BASE_MBS" -v base_iops="$DISK_BASE_IOPS" '
  function lbl(s, k,   b) {
    b = index(s, k "=\"")
    if (b == 0) return ""
    s = substr(s, b + length(k) + 2)
    return substr(s, 1, index(s, "\"") - 1)
  }
  /^#/ { next }
  # Saldo de ráfagas (CPU y disco): Supabase NO lo expone a automatización (solo el
  # panel, "Disk IO % consumed"). Se infiere de sus efectos: CPU "steal" = el
  # hipervisor le quita CPU a la instancia (créditos agotados en una CPU compartida)
  # e IO por encima de la base sostenida = se está gastando el saldo de disco.
  /^node_cpu_seconds_total\{/ {
    m = lbl($0, "mode")
    if (FNR == NR) ca[m] += $NF; else cb[m] += $NF
    if (lbl($0, "cpu") == "0") { if (FNR == NR) c0a += $NF; else c0b += $NF }
  }
  /^node_disk_(reads|writes)_completed_total\{/ && $0 !~ /device="(loop|ram)/ {
    if (FNR == NR) a["ops"] += $NF; else b["ops"] += $NF; next
  }
  /^node_disk_(read|written)_bytes_total\{/ && $0 !~ /device="(loop|ram)/ {
    if (FNR == NR) a["dbytes"] += $NF; else b["dbytes"] += $NF; next
  }
  # La suma de node_cpu_seconds_total de UN cpu sobre todos sus modos ES el uptime
  # en segundos (cada cpu acumula 1 s por segundo). No hay serie node_boot_time en
  # este endpoint; esto la sustituye sin pedir nada extra, y con ella el egress se
  # auto-calibra contra su propio promedio de vida en vez de un número fijo.
  /^node_cpu_seconds_total\{.*cpu="0"/ { if (FNR != NR) uptime_s += $NF; next }
  {
    if      ($0 ~ /^node_vmstat_pswpin\{/)               k = "pswpin"
    else if ($0 ~ /^node_vmstat_pswpout\{/)              k = "pswpout"
    else if ($0 ~ /^node_vmstat_pgmajfault\{/)           k = "majfault"
    else if ($0 ~ /^node_vmstat_oom_kill\{/)             k = "oom"
    else if ($0 ~ /^node_memory_SwapFree_bytes\{/)       k = "swapfree"
    else if ($0 ~ /^node_memory_SwapTotal_bytes\{/)      k = "swaptotal"
    else if ($0 ~ /^node_network_transmit_bytes_total\{/ && $0 ~ /device="ens5"/) k = "tx"
    else next
    if (FNR == NR) a[k] = $NF + 0; else b[k] = $NF + 0
  }
  END {
    MB = 1048576; per_min = 60.0 / secs
    # El egress siempre avanza en una instancia viva (replicación, exporters). Si
    # no se movió, el endpoint sirvió la misma muestra cacheada y TODAS las tasas
    # serían 0.00 falsos: mejor avisar que reportar salud inventada.
    if (b["tx"] == a["tx"]) {
      print "  ⚠️  las dos muestras son idénticas (el endpoint no refrescó en " secs "s)."
      print "      Tasas NO disponibles — repite con METRICS_INTERVAL=120. NO las leas como 0."
      exit
    }
    spo = (b["pswpout"] - a["pswpout"]) * 4096 / MB * per_min
    spi = (b["pswpin"]  - a["pswpin"])  * 4096 / MB * per_min
    u1  = (a["swaptotal"] - a["swapfree"]) / MB
    u2  = (b["swaptotal"] - b["swapfree"]) / MB

    # Una tasa de swap-out por si sola es CHURN, no presion: el kernel puede estar
    # paginando de ida y vuelta sin que falte memoria. Solo hay presion real si
    # ADEMAS la residencia crece. El 2026-08-05 se mando un WARN por 8.9 MB/min
    # mientras la residencia venia BAJANDO (379->336->304 MB en dos dias).
    # ponytail: heuristica de dos senales sobre una ventana; no distingue un
    # thrashing en equilibrio (residencia tope, swap-in y swap-out altos a la vez).
    # Para eso estan oom_kill y los major faults, que se imprimen abajo.
    crece = (u2 > u1)
    if      (b["oom"] > 0)          sw = "CRIT (oom_kill > 0)"
    else if (spo > 10 && crece)     sw = "CRIT (>10 MB/min y la residencia crece)"
    else if (spo >  1 && crece)     sw = "WARN (>1 MB/min y la residencia crece)"
    else if (spo >  1)              sw = "NO (churn: sale, pero la residencia no crece)"
    else                            sw = "NO"

    # Egress: el dato de status es el PROMEDIO DE VIDA contra la cuota del plan,
    # no la muestra de 90s. La muestra es ruidosa (el 2026-08-05 dio 0.5, 1.1 y
    # 2.3 GB/dia segun el momento) y un umbral absoluto elegido a ojo sobre una
    # sola muestra dispara WARN todos los dias. El promedio de vida se deriva del
    # contador acumulado / uptime: cero estado que guardar y estable por
    # construccion.
    #
    # La muestra de 90s se imprime como CONTEXTO y NO dispara status: se midio su
    # varianza el 2026-08-05 en tres momentos igual de tranquilos y dio 0.52, 1.14
    # y 11.77 GB/dia (20x de dispersion, hasta 12x el promedio de vida). Cualquier
    # umbral de "salto" sobre esa ventana es un generador de falsos WARN. Un
    # re-fetch en loop se detecta donde si se ve —el mismo endpoint repetido en
    # segundos en los api logs, ver queries.md #9b— no en un delta de 90s.
    tx_now  = (b["tx"] - a["tx"]) / MB * per_min * 60 * 24 / 1024
    tx_life = (uptime_s > 0) ? b["tx"] / 1073741824 / (uptime_s / 86400) : 0
    pct     = (quota > 0 && tx_life > 0) ? 100 * tx_life / quota : 0
    if      (pct > 70) eg = "CRIT (>70% de la cuota)"
    else if (pct > 40) eg = "WARN (>40% de la cuota)"
    else               eg = "ok"
    salto = (tx_life > 0) ? tx_now / tx_life : 0

    printf "  swap-out     %7.2f MB/min  -> presion de memoria: %s\n", spo, sw
    printf "  swap-in      %7.2f MB/min  (paginas regresando a RAM)\n", spi
    printf "  swap en uso  %7.0f -> %.0f MB  (%s)  [informativo, NO dispara status]\n", \
      u1, u2, (crece ? "creciendo" : "drenando/estable")
    printf "  major faults %7.1f /s\n", (b["majfault"] - a["majfault"]) / secs
    printf "  oom_kill     %7d       -> %s\n", b["oom"], (b["oom"] > 0 ? "CRIT" : "ok")
    printf "  egress vida  %7.2f GB/dia  -> %.0f%% de la cuota (%.2f GB/dia): %s   <- STATUS\n", \
      tx_life, pct, quota, eg
    printf "  egress ahora %7.2f GB/dia  (%.1fx el promedio) [CONTEXTO: muestra de %ds, varianza ~20x, NO dispara status]\n", \
      tx_now, salto, secs

    # --- Ráfagas -----------------------------------------------------------
    # Segundos reales entre muestras = lo que avanzó cpu0 (1 s por segundo), no
    # $INTERVAL: el endpoint cachea ~60s y el intervalo nominal miente.
    el = c0b - c0a
    tot = 0; for (k in cb) tot += cb[k] - ca[k]
    if (el <= 0 || tot <= 0) { print "  ráfagas      sin datos de CPU (¿cambió el nombre de la serie?)"; exit }
    steal = 100 * (cb["steal"]  - ca["steal"])  / tot
    iow   = 100 * (cb["iowait"] - ca["iowait"]) / tot
    busy  = 100 - 100 * (cb["idle"] - ca["idle"]) / tot - iow - steal
    iops  = (b["ops"] - a["ops"]) / el
    mbs   = (b["dbytes"] - a["dbytes"]) / el / 1000000
    io_pct = 100 * ((iops / base_iops > mbs / base_mbs) ? iops / base_iops : mbs / base_mbs)

    # Umbrales en references/thresholds.md. Con poca carga un saldo agotado NO se
    # ve (sin demanda no hay steal): un OK de madrugada no prueba que haya saldo.
    if      (steal >= 20) st = "CRIT (la CPU está frenada: sin créditos)"
    else if (steal >=  5) st = "WARN (la CPU empieza a frenarse)"
    else                  st = "ok"
    if      (iow >= 40)   iw = "CRIT"
    else if (iow >= 20)   iw = "WARN"
    else                  iw = "ok"
    io = (io_pct > 100) ? "WARN (sobre la base: gastando saldo de disco)" : "ok (dentro de la base)"

    printf "  CPU busy     %7.1f %%\n", busy
    printf "  CPU steal    %7.1f %%       -> saldo de CPU: %s   <- STATUS\n", steal, st
    printf "  CPU iowait   %7.1f %%       -> %s\n", iow, iw
    printf "  disco        %7.0f IOPS, %.1f MB/s  (base %d IOPS / %d MB/s)\n", iops, mbs, base_iops, base_mbs
    printf "  disco vs base%7.0f %%       -> saldo de disco: %s   <- STATUS (disk_io_burst_pct)\n", io_pct, io
  }
' "$RAW_PREV" "$RAW"

echo
echo "# Total de series en la respuesta: $(grep -vcE '^#' "$RAW")"
