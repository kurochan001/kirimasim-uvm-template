# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Optional GNU Make shortcuts. dv.py owns the builds, results and verdicts.

PYTHON ?= python3
.DEFAULT_GOAL := help
.PHONY: help doctor fetch-uvm build run sim regress cov-report perf

help:
	@printf '%s\n' \
	  'Run from the repository root. Set PYTHON to the interpreter if needed.' \
	  'Use UVM=accellera (default), kirima or kirima-fix for doctor, fetch-uvm, build, run and regress.' \
	  'make doctor' \
	  'make fetch-uvm [ARCHIVE=path]' \
	  'make build [BUILD=name] [COV=1] [FILE=path]' \
	  'make run TEST=name [SYNC_RANDOM=1] [SEED=n] [WAVES=1] [COV=1] [OUT=dir]' \
	  '         [BUILD=name] [FILE=path] [TIMEOUT=seconds]  (sim is an alias)' \
	  'make regress [TAG=smoke] [SYNC_RANDOM=1] [JOBS=n] [OUT=new-dir] [MASTER_SEED=n]' \
	  '             [EVIDENCE=1] [FORMAL=1] [WAVE_RERUN=1]  (LIST is an alias for TAG)' \
	  'make cov-report DIR=run-dir [OUT=dir] [FILE=path]' \
	  'make perf DIR=run-dir [COMMANDS=n]' \
	  'Defaults: seed 1 (fresh with SYNC_RANDOM=1), flags 0, regression output work/regress/<tag>.' \
	  'Use make -n to preview a command, or python3 scripts/dv.py --help for the full CLI.'

# Quote each value as one argument, including paths with spaces or apostrophes.
quote = '$(subst ','"'"',$(1))'
dv = $(call quote,$(PYTHON)) scripts/dv.py
required = $(if $(strip $($(1))),$(call quote,$($(1))),$(error $@ requires $(1)))
option = $(if $(strip $($(1))),--$(2) $(call quote,$($(1))))
flag = $(if $(filter-out 0 1,$($(1)))$(word 2,$($(1))),$(error $(1) must be 0 or 1),$(if $(filter 1,$($(1))),--$(2)))

doctor:
	$(dv) doctor $(call option,UVM,uvm)

fetch-uvm:
	$(dv) fetch-uvm $(call option,ARCHIVE,archive) $(call option,UVM,uvm)

build:
	$(dv) build $(call option,BUILD,name) $(call flag,COV,cov) $(call option,FILE,file) $(call option,UVM,uvm)

sim_args = --test $(call required,TEST) $(call option,SEED,seed) \
           $(call flag,WAVES,waves) $(call flag,COV,cov) $(call option,OUT,out) \
           $(call option,BUILD,build) $(call option,FILE,file) $(call option,TIMEOUT,timeout)
run sim:
	$(dv) sim $(sim_args) $(call option,UVM,uvm) $(call flag,SYNC_RANDOM,sync-random)

tag = $(if $(TAG),$(if $(LIST),$(error Choose either TAG or LIST),$(TAG)),$(if $(LIST),$(LIST),smoke))
regress_args = --tag $(call quote,$(tag)) $(call option,JOBS,jobs) \
               --out $(call quote,$(if $(OUT),$(OUT),work/regress/$(tag))) \
               $(call option,MASTER_SEED,master-seed) $(call flag,EVIDENCE,evidence) $(call flag,FORMAL,formal) \
               $(call flag,WAVE_RERUN,wave-rerun)
regress:
	$(dv) regress $(regress_args) $(call option,UVM,uvm) $(call flag,SYNC_RANDOM,sync-random)

cov-report:
	$(dv) cov-report $(call required,DIR) $(call option,OUT,out) $(call option,FILE,file)

perf:
	$(dv) perf $(call required,DIR) $(call option,COMMANDS,commands)
