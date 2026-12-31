# Fentoy 1.1.27 Desktop diagnostics

This is a boot-menu update for a USB already set up with standard Fentoy 1.1.26.

1. Copy the included fentoy folder onto the USB partition where your ISOs live.
   If fentoy/fentoy_grub.cfg already exists, back it up before replacing it.
2. At the Fentoy boot menu, press F6 and choose Show startup messages.
3. If the screen goes black or the PC reboots, try Basic graphics test.
   The Kernel console test checks whether Linux starts before Desktop loads.

If the problem persists, share your PC model, the selected option and the last
line visible on screen. A short phone video can capture a fast reboot.
To remove this menu, remove the diagnostic file or restore your previous copy.

The menu and all three entries were tested in QEMU UEFI. The HP OMEN reboot
has not been reproduced and the basic graphics option is a workaround to try.

Fentoy is based on Ventoy by longpanda. GPLv3.
