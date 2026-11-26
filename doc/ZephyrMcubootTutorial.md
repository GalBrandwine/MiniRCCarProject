# Zephyr With MCU boot

I followed this [tutorial](https://docs.mcuboot.com/readme-zephyr.html) for setting up things

## Mcuboot

[MCUboot design](https://docs.mcuboot.com/design.html)

Secure boot for 32-bit Microcontrollers!

MCUboot comprises two packages:

- The bootutil library (boot/bootutil)
- The boot application (each port has its own at boot/)

The bootutil library performs most of the functions of a bootloader. In particular, the piece that is missing is the final step of actually jumping to the main image. This last step is instead implemented by the boot application.



