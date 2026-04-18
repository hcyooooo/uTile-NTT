# Copyright 2023 David Mallasén Quintana
# SPDX-License-Identifier: Apache-2.0
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
# http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
# Author: David Mallasén <dmallase@ucm.es>
# Description: F-HEEP top-level makefile

MAKE = make
#.PHONY: custom

# Path relative from the location of sw/Makefile from which to fetch source files. The directory of that file is the default value.
#SOURCE ?= $(".")

PROJECT_PYTHON := $(if $(CONDA_PREFIX),$(CONDA_PREFIX)/bin/python,$(shell command -v python3 2>/dev/null || printf python3))
PROJECT_PYTHON_DIR := $(dir $(PROJECT_PYTHON))
PROJECT_FUSESOC := $(if $(CONDA_PREFIX),$(CONDA_PREFIX)/bin/fusesoc,$(shell command -v fusesoc 2>/dev/null || printf fusesoc))

custom:
	@echo Nothing is executed from X-HEEP, as custom is not a target inside X-HEEP.

all: help

vendor-xheep:
	./util/vendor.py hw/vendor/esl_epfl_x_heep.vendor.hjson -v --update

sim:
	PATH="$(PROJECT_PYTHON_DIR):$$PATH" $(PROJECT_FUSESOC) --cores-root . run --no-export --target=sim $(FUSESOC_FLAGS) --setup --build xheep:cvxif:pqc:1.0.0 2>&1 | tee build_sim.log

sim-opt: sim
	$(MAKE) -C build/xheep_cvxif_pqc_1.0.0/sim-modelsim opt

mcu-gen app:
	@echo Your relative sources path is $(SOURCE)
	$(MAKE) -C $(HEEP_DIR) $@ SOURCE=$(SOURCE) PYTHON=$(PROJECT_PYTHON)

help:
	@echo "[WIP] See the Makefile for options"

clean:
	rm -rf build

# Include X-HEEP targets
export HEEP_DIR = hw/vendor/esl_epfl_x_heep/
XHEEP_MAKE = $(HEEP_DIR)/external.mk
include $(XHEEP_MAKE)
