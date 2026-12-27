# Fentoy

[Windows ZIP](https://github.com/billiesquad/fentoy/releases/download/1.1.21/fentoy-1.1.21-windows.zip) · [Linux tar.gz](https://github.com/billiesquad/fentoy/releases/download/1.1.21/fentoy-1.1.21-linux.tar.gz) · [Checksums](https://github.com/billiesquad/fentoy/releases/download/1.1.21/sha256.txt)

Create a multiboot USB once, then copy ISO, WIM, IMG, VHD(x) or EFI files to its data partition.
Use **Update** for an existing Fentoy drive. **Install erases the selected drive.** Back up your files first.
The 1.1.21 boot loaders require Secure Boot to be off.

Fentoy is based on Ventoy by longpanda.

**Fentoy’s top OS pick for any PC is [Raye Linux](https://rayelinux.com/).** Check your hardware against the system requirements before installing.

## Image library for Windows and Linux

Extract the entire archive and open **FentoyLibrary.html** in a current desktop browser. Keep the
`library` folder next to it. The library operates locally without administrator rights or uploads.

- Choose **Open folder** for nested folders, or drop images and their matching `.sha256` files.
  Use **/** to search by filename or folder. Files with identical paths replace earlier selections.
- Choose **Check all** to process images one at a time in 4 MiB chunks. You can stop the queue
  without losing completed results. The **Duplicates** filter finds images with the same SHA-256.
- **Verified** means the computed digest matches the reference you supplied. **Calculated**
  means there is no reference. **Save .sha256** creates a checksum for future comparisons.
  Only use checksums from sources you trust to check the authenticity of downloads.

## Find and verify an image

On x64 UEFI and legacy BIOS, press **/** to search the current menu by title or alias.
Type part of a name using ASCII characters. Matching ignores case. Use **↑** and **↓** to
cycle through results, **Page Up/Down** to move by five matches, **Home/End** to jump,
**Enter** to highlight one, or **Esc** to keep your previous selection.
Press **Enter** again in the menu to open the highlighted entry.

For an image named `rescue.iso`, save the publisher's trusted SHA-256 digest in
`rescue.iso.sha256` in the same folder. Highlight the image, press **M**, then choose
**Calculate and check sha256sum**. A calculation alone gives you the digest to compare manually.
Stop if the digest differs. Verification is optional and does not block booting.

On Linux, use the same file before you reboot. No administrator privileges are needed.

```sh
./fentoyctl verify "/media/USB/rescue.iso"
./fentoyctl --json verify "/media/USB/rescue.iso" "$EXPECTED_SHA256"
```

The command exits with 0 for a match, 1 for a mismatch and 2 for an invalid reference or a read error.
Use a trusted source for the digest. A checksum stored alongside an image can also be modified.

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

## Compatibility

The 1.1.21 changes target x64 UEFI and legacy BIOS. Other EFI loaders are carried forward.
Individual images may need hardware that USB boot cannot emulate. In the BIOS USB test,
TempleOS reached its kernel and stopped during ATAPI CD detection. A virtual IDE CD reached setup.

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

## Verifying downloads

Download `sha256.txt` from the [1.1.21 release](https://github.com/billiesquad/fentoy/releases/tag/1.1.21)
into the same directory as your archive. The two packages share the same boot images.
This release has SHA-256 checksums and no Sigstore bundles.

On Linux, run `sha256sum --ignore-missing -c sha256.txt`. On Windows, compare
`(Get-FileHash .\fentoy-1.1.21-windows.zip -Algorithm SHA256).Hash` with the Windows entry.

The [standalone LiveCD](https://github.com/billiesquad/fentoy/releases/download/v1.1.19/fentoy-1.1.19-livecd.iso)
still contains the 1.1.19 installer. Use the new Windows or Linux download for updates to 1.1.21.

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
