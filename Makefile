SHELL := /bin/bash
CPP := cpp
DTC ?= dtc

SRC     := src
VENDOR  := src/vendor
BUILD   := build
BOARD   := rk3326-r36s-v30-2603
PRE     := $(BUILD)/$(BOARD).pre.dts
DTB     := $(BUILD)/rk3326-r36s-linux.dtb

CPPFLAGS := -nostdinc -I$(VENDOR) -I$(VENDOR)/include -undef -D__DTS__ -x assembler-with-cpp

VENDOR_FILES := $(wildcard $(VENDOR)/*.dtsi) \
	$(shell [ -d $(VENDOR)/include ] && find $(VENDOR)/include -type f)

.PHONY: all dtb check diff patcher-dryrun install bootini-check install-bootini validate clean

all: check

$(BUILD):
	mkdir -p $@

$(PRE): $(SRC)/$(BOARD).dts $(VENDOR_FILES) | $(BUILD)
	$(CPP) $(CPPFLAGS) $< -o $@

$(DTB): $(PRE)
	$(DTC) -I dts -O dtb -o $@ $<

dtb: $(DTB)

check: $(DTB)
	./scripts/check.sh $(DTB)

diff: $(DTB)
	@test -n "$(REF)" || { echo "usage: make diff REF=/path/to/reference.dtb"; exit 2; }
	./scripts/diff.sh "$(REF)" $(DTB)

patcher-dryrun: $(DTB)
	./scripts/patcher-dryrun.sh $(DTB)

install: check
	./scripts/install.sh $(DTB)

bootini-check:
	./scripts/check-bootini.sh /boot/boot.ini rk3326-r36s-linux.dtb

install-bootini:
	./scripts/install-bootini.sh boot/boot.ini

validate:
	./scripts/validate-runtime.sh

clean:
	rm -rf $(BUILD)
