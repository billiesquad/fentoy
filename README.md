<h1 align="center">fentoy</h1>

<p align="center">
  <b>fentoy</b> — a modern, green-themed multiboot USB solution.<br/>
</p>

Fentoy is an open source tool to create a bootable USB drive for ISO/WIM/IMG/VHD(x)/EFI files.
With Fentoy you don't need to format the disk over and over — just copy the image files to the USB
drive and boot them. You can copy many image files at a time and Fentoy gives you a boot menu to
select them. You can also browse ISO/WIM/IMG/VHD(x)/EFI files on local disks and boot them.

x86 Legacy BIOS, IA32 UEFI, x86_64 UEFI, ARM64 UEFI and MIPS64EL UEFI are supported in the same way.
Both MBR and GPT partition styles are supported in the same way.

Fentoy is based on Ventoy by longpanda.

## What's new compared to classic upstream multiboot tools

* **Green UI** — modern emerald theme for the WebUI, Plugson configurator and the GRUB boot menu.
* **`fentoyctl`** — one unified CLI for the most common tasks: `fentoyctl help`.
  * `fentoyctl install / force-install / update / info / devices` for day-to-day disk work.
  * `--dry-run` prints the underlying command without touching any disk.
  * `--json` gives machine-readable output (`devices --json`, `info --json`, `doctor --json`,
    `version --json`, `about --json`, `self-update --json`).
  * Configuration files and profiles: `fentoyctl config init`, `config show`,
    `config profiles`, `--profile <name>` (defaults in `~/.config/fentoy/profiles/<name>.conf`).
  * Diagnostics: `fentoyctl doctor` (environment, package files, tools) and
    `fentoyctl diag` (full diagnostic report that can be attached to bug reports).
  * Self-update: `fentoyctl self-update --check` / `fentoyctl self-update` downloads the latest
    release from GitHub and updates the package in place.
  * Secure Boot helper: `fentoyctl secureboot keygen | sign | verify | enroll | status`
    (same as `INSTALL/FentoySecureBoot.sh`).
* **Secure Boot** — `INSTALL/FentoySecureBoot.sh` and [SecureBoot.md](SecureBoot.md) explain how to
  create your own keys, sign all Fentoy EFI files with them and enroll the keys into firmware.
* **Boot theme** — bundled fentoy GRUB theme with clean layout and readable menus.
* **About page** in Plugson with version and build information.

## Tested OS

**Windows**: Windows 7/8/8.1/10/11, Windows Server 2012–2025  
**Linux**: Debian, Ubuntu, CentOS, RHEL, Fedora, Rocky Linux, AlmaLinux, openSUSE, MX Linux, …  
**Unix**: FreeBSD, pfSense, OPNsense, TrueNAS, GhostBSD, …  
**ChromeOS**: ChromeOS Flex, FydeOS, CloudReady, …  

## Features

* 100% open source
* Simple to use, fast (limited only by the speed of copying the ISO file)
* Can be installed on USB / Local Disk / SSD / NVMe / SD Card
* Directly boot from ISO/WIM/IMG/VHD(x)/EFI files, no extraction needed
* MBR and GPT partition style supported
* x86 Legacy BIOS, IA32 UEFI, x86_64 UEFI, ARM64 UEFI, MIPS64EL UEFI supported
* IA32/x86_64 UEFI supported (EFI binaries are unsigned; disable Secure Boot or sign them yourself —
  see [SecureBoot.md](SecureBoot.md))
* Linux Persistence, Windows/Linux auto installation supported
* FAT32/exFAT/NTFS/UDF/XFS/Btrfs/Ext2(3)(4) supported for the main partition
* ISO files larger than 4 GB supported, menu alias, tip messages, password protection
* Plugin framework and GUI plugin configurator (Plugson)
* Highly customizable theme and menu, USB write-protected support
* Data is non-destructive during version upgrades — no need to update Fentoy when a distro is released

## Installation

* **Windows**: extract the zip and run `Fentoy2Disk.exe` (or `altexe\Fentoy2Disk_X64.exe`,
  `altexe\Fentoy2Disk_ARM.exe`, `altexe\Fentoy2Disk_ARM64.exe`) as administrator.
* **Linux**: extract the tarball, run `sudo ./fentoyctl doctor` first to check dependencies, then
  `sudo ./fentoyctl install /dev/sdX` (or `sudo sh Fentoy2Disk.sh -i /dev/sdX`). A native Linux
  desktop GUI is not shipped in the tarball; for a browser-based installer run `sudo ./FentoyWeb.sh`
  (or `sudo ./fentoyctl webui`) and open the green web UI at `http://127.0.0.1:24680`.
* **LiveCD**: boot `fentoy-*-livecd.iso` from a USB drive or VM. It starts the GTK3 Fentoy installer
  in kiosk mode with the green boot theme.

## Releases

* **Windows** — `fentoy-1.1.19-windows.zip`
* **Linux** — `fentoy-1.1.19-linux.tar.gz` (x86_64, i386, aarch64, mips64el)
* **LiveCD** — `fentoy-1.1.19-livecd.iso`
* **`sha256.txt`** — SHA-256 checksums for the three assets
* **`*.sigstore.json`** — keyless Sigstore (cosign) signatures for every asset (see below)

macOS is not supported.

### Verifying a download

```sh
sha256sum -c sha256.txt
cosign verify-blob --bundle fentoy-1.1.19-linux.tar.gz.sigstore.json \
  --certificate-identity-regexp 'https://github.com/billiesquad/fentoy/' \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  fentoy-1.1.19-linux.tar.gz
```

## Continuous integration

Every push and pull request runs `.github/workflows/ci.yml`:

1. **Source scan** — `scripts/scan_tree.py` checks every tracked text source file for leftover
   upstream product strings (GPL headers, upstream toolchain URLs and the internal magic/GUID
   constants are allowed).
2. **Windows** — `Fentoy2Disk`, `FentoyPlugson` and `FentoyVlnk` are compiled from source with
   MinGW-w64 GCC (x86/x64) and llvm-mingw (ARM/ARM64) via `scripts/windows/build_*.sh`; the
   embedded manifests (`requireAdministrator` + Common-Controls v6) are verified and the binaries
   are scanned.
3. **Linux + LiveCD** — the full build runs in a CentOS 7 container (vault repositories, driven by
   `docker run --privileged` because current GitHub JS actions do not run on CentOS 7). Every built
   artifact is then completely unpacked (tarball, zip, ISO, cpio initrd, squashfs modules, EFI
   image, xz members) and scanned with zero tolerance (`scripts/scan_artifacts.sh`), and
   `sha256.txt` is generated.
4. **Release** — on `v*` tags only, every asset is signed keylessly with Sigstore cosign and
   published with `gh release`.

Reproducing the Windows build locally:

```sh
bash scripts/windows/build_fentoy2disk.sh all
bash scripts/windows/build_plugson.sh all
bash scripts/windows/build_vlnk.sh x64
python3 scripts/scan_tree.py --git-tracked --text-only
```

## Documentation

See the `DOC/` directory in this repository:

* `DOC/BuildFentoyFromSource.txt` — build instructions
* `SecureBoot.md` — Secure Boot signing and key enrollment
* `INSTALL/README` — usage notes for the Linux/Windows packages
* `INSTALL/plugin/` — plugin documentation

## Compile Instructions

Please refer to [DOC/BuildFentoyFromSource.txt](DOC/BuildFentoyFromSource.txt).

## License

GPLv3 — see [COPYING](COPYING). Fentoy is based on Ventoy by longpanda. Original copyright
notices are preserved in the source files.
