<h1 align="center">fentoy</h1>

<p align="center">
  <b>fentoy</b> â€” a modern, green-themed multiboot USB solution.<br/>
  <sub>Billie edition: <b>fent</b></sub>
</p>

Fentoy is an open source tool to create a bootable USB drive for ISO/WIM/IMG/VHD(x)/EFI files.
With Fentoy you don't need to format the disk over and over â€” just copy the image files to the USB
drive and boot them. You can copy many image files at a time and Fentoy gives you a boot menu to
select them. You can also browse ISO/WIM/IMG/VHD(x)/EFI files on local disks and boot them.

x86 Legacy BIOS, IA32 UEFI, x86_64 UEFI, ARM64 UEFI and MIPS64EL UEFI are supported in the same way.
Both MBR and GPT partition styles are supported in the same way.

## Editions

| Edition | Wordmark | Background |
|---------|----------|------------|
| **fentoy** | green *fent* + yellow *oy* | fentoy artwork |
| **fent** (Billie edition) | all-green *fent* | Billie Eilish artwork |

## What's new compared to classic upstream multiboot tools

* **Green UI** â€” modern emerald theme for the WebUI, Plugson configurator and the GRUB boot menu.
* **`fentoyctl`** â€” one unified CLI for the most common tasks (`fentoyctl doctor`, `fentoyctl help`).
* **`fentoyctl doctor`** â€” checks dependencies, device state, mount points and theme files before
  you install or upgrade.
* **Boot theme** â€” bundled fentoy GRUB theme (both editions) with clean layout and readable menus.
* **About page** in Plugson with edition and version information.

## Tested OS

**Windows**: Windows 7/8/8.1/10/11, Windows Server 2012â€“2025
**Linux**: Debian, Ubuntu, CentOS, RHEL, Fedora, Rocky Linux, AlmaLinux, openSUSE, MX Linux, â€¦
**Unix**: FreeBSD, pfSense, OPNsense, TrueNAS, GhostBSD, â€¦
**ChromeOS**: ChromeOS Flex, FydeOS, CloudReady, â€¦

## Features

* 100% open source
* Simple to use, fast (limited only by the speed of copying the ISO file)
* Can be installed on USB / Local Disk / SSD / NVMe / SD Card
* Directly boot from ISO/WIM/IMG/VHD(x)/EFI files, no extraction needed
* MBR and GPT partition style supported
* x86 Legacy BIOS, IA32 UEFI, x86_64 UEFI, ARM64 UEFI, MIPS64EL UEFI supported
* IA32/x86_64 UEFI Secure Boot supported
* Linux Persistence, Windows/Linux auto installation supported
* FAT32/exFAT/NTFS/UDF/XFS/Btrfs/Ext2(3)(4) supported for the main partition
* ISO files larger than 4 GB supported, menu alias, tip messages, password protection
* Plugin framework and GUI plugin configurator (Plugson)
* Highly customizable theme and menu, USB write-protected support
* Data is non-destructive during version upgrades â€” no need to update Fentoy when a distro is released

## Installation

* **Windows**: run `Fentoy2Disk.exe` (or `altexe\Fentoy2Disk_X64.exe`) as administrator.
* **Linux**: run `sudo sh Fentoy2Disk.sh -i /dev/sdX` from the Linux tarball, or
  `fentoyctl doctor` first to check dependencies. For a desktop GUI run `sudo ./FentoyWeb.sh`
  (or `sudo ./fentoyctl webui`) and open the green web UI in your browser.
* **LiveCD**: boot `fentoy-*-livecd.iso` and run the installer from the Live GUI.

## Releases

* **Windows** — `fentoy-1.1.19-windows.zip` (fentoy) and `fent-1.1.19-windows.zip` (Billie edition)
* **Linux** — `fentoy-1.1.19-linux.tar.gz` and `fent-1.1.19-linux.tar.gz` (x86_64, i386, aarch64, mips64el)
* **LiveCD** — `fentoy-1.1.19-livecd.iso` and `fent-1.1.19-livecd.iso`

macOS is not supported.

## Documentation

See the `DOC/` directory in this repository:

* `DOC/BuildFentoyFromSource.txt` â€” build instructions
* `INSTALL/README` â€” usage notes for the Linux/Windows packages
* `INSTALL/plugin/` â€” plugin documentation

## Compile Instructions

Please refer to [DOC/BuildFentoyFromSource.txt](DOC/BuildFentoyFromSource.txt).

## License

GPLv3 â€” see [COPYING](COPYING). Fentoy is based on open source software; original copyright
notices are preserved in the source files.
