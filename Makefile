# Makefile - atajos del benchmark CESI
#   make              compila y lanza una prueba rapida de los tres kernels (sin root, < 5 s)
#   make medir MAQ=portatil   pruebas obligatorias P1-P3 (necesita sudo, ~30 min)
#   make analisis     estadisticas, graficas y anexo Excel en analisis/

CC      ?= gcc
CFLAGS  ?= -O2 -fopenmp
MAQ     ?=

.PHONY: all demo medir analisis clean

all: demo

bin/bench: src/bench.c
	@mkdir -p bin
	$(CC) $(CFLAGS) $< -o $@ -lm

demo: bin/bench
	@echo "prueba,parametro,tiempo_s,valor,unidad,estado"
	@bin/bench dgemm 512
	@bin/bench triad 64
	@bin/bench latency 16384

medir: bin/bench
	@test -n "$(MAQ)" || { echo "Indica la maquina: make medir MAQ=portatil  (o torre)"; exit 1; }
	sudo -E MAQ=$(MAQ) scripts/todo.sh

analisis:
	python3 scripts/analiza.py

clean:
	rm -rf bin
