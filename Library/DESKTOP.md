# Fentoy Desktop preview

Fentoy2Disk installs or updates the multiboot USB. **Install erases the selected drive.** Use **Update** for an existing Fentoy USB and keep a backup.

To add the optional desktop, copy the unopened `FentoyDesktop.tar` file to the top level of the USB data partition. The same file works with the green and Raye Linux editions. Choose **F5 → Fentoy Desktop** or press **F8**. **Image Library**, **Recover downloads**, and **USB Doctor** also have direct F5 entries. Boot on an x86-64 PC with Secure Boot off.

- **Firefox** runs Firefox ESR. Use its tabs, address bar, and regular download manager. When the boot USB’s ISO folder is writable by the live user, Firefox defaults to that folder. If it cannot write there, it uses the temporary Downloads folder and shows a notice. Files in that folder disappear at restart.
- **Image Library** uses aria2c and verifies catalog image checksums. Use this tool to resume its partial transfers or download an ISO with a supplied SHA-256. Files downloaded through Firefox can be checked in USB Doctor.
- **Ultramarine 45** includes **Ultramarine Surface** for supported x86-64 Microsoft Surface models. The download is 4.47 GB and exceeds the FAT32 file size limit. Check your model in the [Ultramarine Surface guide](https://wiki.ultramarine-linux.org/en/anywhere/surface/). [See the catalog in QEMU](../DOC/screenshots/desktop-surface.png).
- **USB Doctor** checks the layout, free space, and boot files without repairing the drive. It can verify ISO checksums and export a report. **Terminal** opens an unprivileged shell.
- **Raye Linux edition** applies the violet theme and opens the Raye download page by default. Download the Raye ISO separately.

The desktop supplies its own Linux kernel and runs independently of the ISO you intend to boot. GRUB reads the kernel and small bootstrap from the archive and Linux reads the compressed root directly from the USB. Keep the USB attached throughout the session. With two Fentoy Desktop drives attached, disconnect one before booting.

## Preview testing

| Green launcher | Raye Linux launcher |
| --- | --- |
| ![Fentoy Desktop in QEMU](../DOC/screenshots/desktop-green.png) | ![Raye Linux edition in QEMU](../DOC/screenshots/desktop-raye.png) |

In a development build, Firefox rendered a local JavaScript test page and downloaded a 128 KiB fixture directly to the USB’s ISO folder. The SHA-256 matched after reboot. The terminal ran as UID 1000. In the packaged preview, the Raye build opened USB Doctor directly from F5, identified a mismatched fixture checksum, and exported its report. [Firefox test](../DOC/screenshots/desktop-firefox.png) · [USB Doctor test](../DOC/screenshots/desktop-doctor.png)

The green Windows ZIP is about 17 MB and the Linux archive is about 19 MB. The optional desktop is about 569 MB with Firefox and Wi-Fi firmware. The USB-backed root reduces the data GRUB has to preload to about 23 MB of kernel and bootstrap. In one comparable QEMU run at 3 GiB, the desktop appeared in about 54 seconds and the old Library appeared in about 80 seconds. These timings are from software emulation. Firefox’s first launch was slow in that VM. Physical USB installation, physical Wi-Fi and Secure Boot are outside this preview’s test coverage.

## Build in a disposable Linux VM

Install the packages listed in `packages.txt` and `packages-desktop.txt` into an Alpine 3.23 x86-64 root. The host needs Bash, GNU cpio, gzip and Python 3. The root must include its package database and kernel modules. Place the build directory outside the Alpine root.

```sh
sudo bash Library/build-desktop.sh /tmp/fentoy-alpine /tmp/fentoy-desktop
```

The build produces `FentoyDesktop.tar`, a package inventory, and the kernel configuration. An installer that copies the archive automatically needs its matching file length and SHA-256. Firefox ESR comes from Alpine’s community repository. [Package and source information](https://pkgs.alpinelinux.org/packages?branch=v3.23&name=firefox-esr) · [Firefox download controls](https://support.mozilla.org/en-US/kb/manage-downloads-preferences-using-downloads-menu)
