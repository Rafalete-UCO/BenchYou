<div align="center">

# cesi_benchmark

**Benchmark reproducible para comparar dos PCs Linux (CPU, memoria, disco, red, IA y energia) con analisis estadistico riguroso.**

![C](https://img.shields.io/badge/C-OpenMP-00599C?logo=c&logoColor=white)
![Python](https://img.shields.io/badge/Python-SciPy%20%7C%20pandas-3776AB?logo=python&logoColor=white)
![Linux](https://img.shields.io/badge/Linux-perf%20%7C%20RAPL-FCC624?logo=linux&logoColor=black)
[![Licencia: GPL v3](https://img.shields.io/badge/Licencia-GPLv3-blue.svg)](LICENSE)

![Latencia de memoria frente al tamano del bloque: escalones de L1, L2, L3 y RAM](docs/img/latencia.png)

</div>

Proyecto de la asignatura **CESI** (Universidad de Cordoba). Compara un portatil (AMD Ryzen 7 250) con una torre de sobremesa, repitiendo cada prueba 30 veces y midiendo ademas del rendimiento la **energia** (RAPL), los **ciclos e instrucciones** (`perf`) y el **throttling termico**. Cada ejecucion se valida a si misma: un resultado incorrecto se marca `INVALID` y no entra en las estadisticas.

## How to run

Un solo comando compila el benchmark y lanza los tres kernels con tamanos pequenos (sin root, menos de 5 segundos):

```bash
git clone https://github.com/Rafalete-UCO/cesi_benchmark.git && cd cesi_benchmark && make
```

```text
prueba,parametro,tiempo_s,valor,unidad,estado
dgemm,512,0.011360,23.630,GFLOPS,VALID
triad,64,0.056843,40298.920,MB/s,VALID
latency,16384,0.625579,33.144,ns,VALID
```

Requisitos: `gcc` con OpenMP y `make`. Para las mediciones completas hacen falta ademas `perf`, `sysstat`, `fio`, `iperf3`, `llama-bench` y Python 3 con `numpy`, `pandas`, `scipy`, `matplotlib` y `openpyxl`.

### Campana completa

```bash
make medir MAQ=portatil      # P1-P3 en esta maquina (sudo, ~30 min). Repetir en la otra con MAQ=torre
make analisis                # con resultados/portatil y resultados/torre juntos -> analisis/
```

Pruebas opcionales, cada una con su script:

| Prueba | Comando | Mide |
|---|---|---|
| P3 sostenido | `sudo -E scripts/sostenido.sh 1536 900` | GFLOPS, frecuencia, temperatura y potencia durante 15 min |
| P4 disco | `sudo -E scripts/disco.sh 10` | Lectura/escritura secuencial y aleatoria 4K (fio, perfil tipo CrystalDiskMark) |
| P5 red | `scripts/red.sh <ip_servidor> 30` | Ancho de banda (iperf3) y latencia (ping) |
| P5 IA | `sudo -E scripts/ia.sh modelo.gguf 30` | Tokens/s de inferencia LLM (llama-bench) |

Variables utiles: `N` (repeticiones, 30 por defecto), `CALENTAMIENTO` (ejecuciones descartadas, 3), `PAUSA` (segundos entre ejecuciones, 2), `LIMITE` (timeout por ejecucion, 600 s).

## Resultados

Torre frente a portatil, 30 ejecuciones validas por maquina. Todas las diferencias son significativas (Welch y Mann-Whitney, p < 0,05).

| Metrica | Portatil | Torre | Speedup torre (IC 95 % bootstrap) |
|---|---:|---:|---:|
| DGEMM 2048, multihilo (s) | 0,382 | 0,295 | **1,29x** (1,27-1,34) |
| DGEMM 2048, 1 hilo (s) | 1,119 | 0,805 | **1,39x** (1,38-1,43) |
| Ancho de banda triada (MB/s) | 40 996 | 45 268 | **1,10x** (1,10-1,11) |
| Latencia de RAM (ns) | 92,3 | 70,4 | **1,31x** (1,31-1,31) |
| Energia por DGEMM (J) | 20,4 | 32,1 | 0,64x (el portatil gasta menos) |
| Caida de GFLOPS en carga sostenida | 5,0 % | 0,6 % | |

![Distribucion de tiempo, energia e IPC de DGEMM en ambas maquinas](docs/img/p1_cpu_cajas.png)

## Como funciona

```text
src/bench.c  ->  scripts/*.sh  ->  resultados/<maquina>/*.csv  ->  scripts/analiza.py  ->  analisis/
 (kernels)       (runners: perf,         (una fila por              (IC 95 %, CV, Shapiro,      (CSV, PNG,
                  RAPL, monitor)          ejecucion)                 Welch, bootstrap)           Excel)
```

1. **Kernels** (`src/bench.c`): un binario OpenMP con tres subcomandos. `dgemm` multiplica matrices n x n, `triad` es la triada de STREAM y `latency` recorre una cadena de punteros aleatoria (ciclo de Sattolo). Cada uno comprueba su resultado e imprime una linea CSV con estado `VALID`, `INVALID` o `NO_RESULT`.
2. **Runners** (`scripts/`): `prueba.sh` repite un kernel N veces con calentamiento, envuelve cada ejecucion con `perf stat` y lecturas RAPL (corrigiendo el desbordamiento del contador) y escribe `resultados/$MAQ/<prueba>.csv`. `disco.sh`, `red.sh` e `ia.sh` hacen lo mismo con fio, iperf3 y llama-bench.
3. **Analisis** (`scripts/analiza.py`): media, IC 95 % t, CV y Shapiro por maquina; Welch, Mann-Whitney y speedup bootstrap entre maquinas; test t pareado entre cargas (Tema 5); curva de la jerarquia de memoria y analisis del throttling. Genera tambien un anexo Excel con los datos en bruto.

## Licencia

[GPL-3.0](LICENSE). Software libre: puedes usarlo, estudiarlo, modificarlo y compartirlo, siempre que las versiones derivadas mantengan la misma licencia.
