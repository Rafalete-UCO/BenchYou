#!/usr/bin/env bash
# slc.sh - Prueba la hipotesis de la cache SLC: lee un fichero recien escrito y,
#          tras un rato sin tocar el disco, vuelve a leerlo.
# Uso:  cd ~/cesi && export MAQ=portatil && sudo -E scripts/slc.sh [minutos_espera] [lecturas]
#       (por defecto 20 minutos y 5 lecturas por fase; dura unos 25 min)
# Resultado: resultados/$MAQ/slc.csv  (fase, lectura, minutos desde la escritura, MB/s, temperatura)
set -u
ESPERA=${1:-20}; N=${2:-5}
: "${MAQ:?Define antes la maquina: export MAQ=portatil  (o torre)}"
DISCO=${DISCO:-/dev/nvme0n1}                                        # el SSD (sudo nvme list)
mkdir -p "resultados/$MAQ" fio_tmp
[ "$(findmnt -no FSTYPE -T fio_tmp)" = btrfs ] && chattr +C fio_tmp 2>/dev/null
F="$PWD/fio_tmp/slc.dat"; CSV="resultados/$MAQ/slc.csv"
COMUN="--filename=$F --bs=1M --iodepth=8 --size=8G --direct=1 --ioengine=libaio"

temp() { nvme log smart "$DISCO" 2>/dev/null | awk -F: '/^temperature/ {print $2+0; exit}'; }
leer() {   # una lectura secuencial de 15 s, devuelve MB/s
    sync; echo 3 > /proc/sys/vm/drop_caches
    fio --name=leer --rw=read --runtime=15 --time_based $COMUN --output-format=json 2>/dev/null \
      | python3 -c "import json,sys; print(round(json.load(sys.stdin)['jobs'][0]['read']['bw']*1.024/1000,1))"
}
fase() {   # $1 = nombre de la fase
    for i in $(seq 1 "$N"); do
        MIN=$(( ($(date +%s) - T0) / 60 ))
        V=$(leer); T=$(temp)
        echo "$MAQ,$1,$i,$MIN,$V,$T" >> "$CSV"
        echo "  [$1] lectura $i/$N: $V MB/s  (min $MIN desde la escritura, SSD a ${T:-?} °C)"
        sleep 5
    done
}

echo "Disco: $DISCO   Libre: $(df -h --output=avail fio_tmp | tail -n 1)"
echo "maquina,fase,lectura,minutos_desde_escritura,lectura_MBs,temp_ssd_C" > "$CSV"
echo "1) Escribiendo el fichero de prueba (8 GB)..."
fio --name=escribir --rw=write $COMUN >/dev/null 2>&1; sync
T0=$(date +%s)
echo "2) Fase FRESCO: el fichero se acaba de escribir"
fase fresco
echo "3) Esperando $ESPERA min sin usar el disco (no toqueis el portatil)..."
sleep $(( ESPERA * 60 ))
echo "4) Fase ASENTADO: el disco ya ha tenido tiempo de pasar los datos a TLC"
fase asentado
rm -f "$F"
echo "Hecho. Resultados en $CSV"
python3 - "$CSV" <<'PY'
import sys, pandas as pd
from scipy import stats
d = pd.read_csv(sys.argv[1]); a = d[d.fase=="fresco"].lectura_MBs; b = d[d.fase=="asentado"].lectura_MBs
print(f"\nFresco:   media {a.mean():.0f} MB/s   Asentado: media {b.mean():.0f} MB/s")
if len(a) > 1 and len(b) > 1:
    w = stats.ttest_ind(a, b, equal_var=False)
    print(f"Welch: p = {w.pvalue:.4f}  ->", "diferencia significativa" if w.pvalue < 0.05 else "sin diferencia significativa")
PY
