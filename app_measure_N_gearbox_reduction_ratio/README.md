# Measuring Gearbox Reduction Ratio

This is minimal app is using the measure_digital_Hall_effect exmaple-app, to calculate what is the Gearbox Reduction Ratio

1. practice accessing single GPIO directly from main()
2. Measuring a Hall effect sensor
3. Calculate N (Gearbox Reduction Ratio)
4. Use twister tests for it.

## Building, Flashing and Debugging

Following [ZephyrWorkspaceTutorial](../doc/ZephyrWorkspaceTutorial.md#) documentaion, with minor adjustments:

```bash
# Building
west build -d build_app_measure_N_gearbox_reduction_ratio -b esp32_devkitc/esp32/procpu app_measure_N_gearbox_reduction_ratio

# Flashing
west flash --esp-device /dev/ttyUSB0 -d ./build_app_measure_N_gearbox_reduction_ratio
west flash --rebuild --esp-device /dev/ttyUSB0 -d ./build_app_measure_N_gearbox_reduction_ratio
```

### Investigating a FATAL EXCEPTION

A crash notices in Serial Monitor:

```bash
---- Opened the serial port /dev/ttyUSB0 ----
ets Jul 29 2019 12:21:46

rst:0x1 (POWERON_RESET),boot:0x13 (SPI_FAST_FLASH_BOOT)
configsip: 0, SPIWP:0xee
clk_drv:0x00,q_drv:0x00,d_drv:0x00,cs0_drv:0x00,hd_drv:0x00,wp_drv:0x00
mode:DIO, clock div:2
load:0x3ffe8000,len:6772
load:0x40078000,len:2860
load:0x400a0000,len:28712
entry 0x400a19f0
I (soc_init): MCUboot 2nd stage bootloader
I (soc_init): compile time Jul 18 2026 19:20:35
W (soc_init): Unicore bootloader
I (soc_init): chip revision: v3.0
I (flash_init): SPI Speed      : 40MHz
I (flash_init): SPI Mode       : DIO
I (flash_init): SPI Flash Size : 4MB
I (boot): Loading image 0 - slot 0 from flash, area id: 2
I (boot): Application start=40083130h
I (boot): DRAM  : lma=000269c4h vma=3ffb0000h size=01208h (  4616) load
I (boot): IRAM  : lma=000200a8h vma=40080000h size=0691ch ( 26908) load
I (boot): IROM  : lma=00040000h vma=400d0000h size=0356Ch ( 13676) map
I (boot): DROM  : lma=00030000h vma=3f400000h size=00F84h (  3972) map
I (boot): libc heap size 175 kB.
I (spi_flash): detected chip: generic
I (spi_flash): flash io: dio
*** Booting Zephyr OS build v4.4.0 ***
Zephyr Measure Hall Effect Application 0.1.1
 ** FATAL EXCEPTION
 ** CPU 0 EXCCAUSE 28 (load prohibited)
 **  PC 0x400d0279 VADDR 0x10
 **  PS 0x60920
 **    (INTLEVEL:0 EXCM: 0 UM:1 RING:0 WOE:1 OWB:9 CALLINC:2)
 **  A0 0x80081ae9  SP 0x3ffb3da0  A2 0x3ffb2250  A3 0
 **  A4 0  A5 0x60720  A6 0x3ffb25b8  A7 0x3ffb2358
 **  A8 0  A9 0x3ffb3d50 A10 0x3f40095a A11 0x3f400954
 ** A12 0x3ffb29c4 A13 0x400d166c A14 0x60723 A15 0x3ffb25b8
 ** LBEG 0x4000c46c LEND 0x4000c477 LCOUNT 0
 ** SAR 0x20
 **  THREADPTR 0x3ffb3d60


Backtrace:0x400d0276:0x3ffb3da0 0x40081ae6:0x3ffb3dc0 0x400d0597:0x3ffb3df0
```

The last line, referring to which address caused the crash:

```text
Backtrace:0x400d0276:0x3ffb3da0 0x40081ae6:0x3ffb3dc0 0x400d0597:0x3ffb3df0
```

The zpehyr SDK comes with toolings to translate addreses to source lines,
In my usecase its the xtensa-espressif tool:

```bash
# Call the tools with the relevant BUIL, and the given addresses:

/home/zephyr/zephyr-sdk-1.0.1/gnu/xtensa-espressif_esp32_zephyr-elf/bin/xtensa-espressif_esp32_zephyr-elf-addr2line -pfiaC -e /home/zephyr/workspace/app/build_app_measure_digital_Hall_effect/zephyr/zephyr.elf 0x400d0276:0x3ffb3da0 0x40081ae6:0x3ffb3dc0 0x400d0597:0x3ffb3df0                                           

/home/zephyr/zephyr-sdk-1.0.1/gnu/xtensa-espressif_esp32_zephyr-elf/bin/xtensa-espressif_esp32_zephyr-elf-addr2line -pfiaC -e /home/zephyr/workspace/app/build_app_measure_digital_Hall_effect/zephyr/zephyr.elf 0x400d0276 0x40081ae6 0x400d0597

# The result:
0x400d0276: gpio_port_get at /home/zephyr/workspace/zephyr/include/zephyr/drivers/gpio.h:1317
 (inlined by) gpio_pin_get at /home/zephyr/workspace/zephyr/include/zephyr/drivers/gpio.h:1612
 (inlined by) gpio_pin_get_dt at /home/zephyr/workspace/zephyr/include/zephyr/drivers/gpio.h:1632
 (inlined by) main at /home/zephyr/workspace/app/app_measure_digital_Hall_effect/src/main.c:49
0x40081ae6: bg_thread_main at /home/zephyr/workspace/zephyr/kernel/init.c:347
0x400d0597: z_thread_entry at /home/zephyr/workspace/zephyr/lib/os/thread_entry.c:60
```
