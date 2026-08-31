DTC     ?= dtc
DTS_DIR := dts
DTB_DIR := dtb

KERNEL_DTS := $(DTS_DIR)/rk3326-r36s-linux.dts
UBOOT_DTS  := $(DTS_DIR)/rg351mp-uboot.dts
KERNEL_DTB := $(DTB_DIR)/rk3326-r36s-linux.dtb
UBOOT_DTB  := $(DTB_DIR)/rg351mp-uboot.dtb

.PHONY: all clean

all: $(KERNEL_DTB) $(UBOOT_DTB)

$(DTB_DIR):
	mkdir -p $(DTB_DIR)

$(KERNEL_DTB): $(KERNEL_DTS) | $(DTB_DIR)
	$(DTC) -I dts -O dtb -o $@ $<

$(UBOOT_DTB): $(UBOOT_DTS) | $(DTB_DIR)
	$(DTC) -I dts -O dtb -o $@ $<

clean:
	rm -f $(KERNEL_DTB) $(UBOOT_DTB)
