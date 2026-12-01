# Makefile for the Luleå algorithm
#
#   make          build everything
#   make test     unit tests (tests.adb)
#   make check    randomised comparison with a brute-force longest prefix match
#   make clean

GNATMAKE = gnatmake
FLAGS    = -gnat2022 -gnatwa -gnata -O2 -D obj -o

.PHONY: all test check clean

all: bin/tests bin/check_lpm

obj bin:
	mkdir -p $@

bin/tests: tests.adb test_support.adb lulea_algorithm.adb lulea_algorithm-dynamic_lulea.adb | obj bin
	$(GNATMAKE) $(FLAGS) $@ tests.adb

bin/check_lpm: check_lpm.adb test_support.adb lulea_algorithm.adb lulea_algorithm-dynamic_lulea.adb | obj bin
	$(GNATMAKE) $(FLAGS) $@ check_lpm.adb

test: bin/tests
	./bin/tests

check: bin/check_lpm
	./bin/check_lpm

clean:
	rm -rf obj bin *.ali *.o
