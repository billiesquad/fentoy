<h1 align="center"><img src="fentoy-brand/assets/fern_logo_512.png" width="38" alt=""> Fentoy</h1>

<p align="center">Boot a USB, connect to Wi-Fi and download your next operating system.</p>

<p align="center">
  <strong><a href="https://github.com/billiesquad/fentoy/releases/latest">Latest release · Fentoy 1.1.25</a></strong><br>
  <a href="https://github.com/billiesquad/fentoy/releases/download/1.1.25/fentoy-1.1.25-windows.zip"><strong>Download for Windows (.zip)</strong></a> &nbsp; · &nbsp;
  <a href="https://github.com/billiesquad/fentoy/releases/download/1.1.25/fentoy-1.1.25-linux.tar.gz"><strong>Download for Linux (.tar.gz)</strong></a> &nbsp; · &nbsp;
  <a href="https://github.com/billiesquad/fentoy/releases/download/1.1.25/sha256.txt">SHA-256 checksums</a>
</p>

Install Fentoy once, then copy ISO, WIM, IMG, VHD, VHDX or EFI files to the USB drive. Boot from it and choose an image. You can add or remove images later without rebuilding the drive.

## Choose a download

| I want to… | Start here |
| --- | --- |
| Create or update a multiboot USB | **[Fentoy 1.1.25](#set-up-a-usb)** · Stable Windows and Linux packages above |
| Download and verify ISOs over Wi-Fi or Ethernet | **[Fentoy Library](#download-isos-with-fentoy-library)** · Built into F5 Tools · F8 shortcut · Download recovery |
| Boot one Linux live ISO without a USB | **[Fentoy Side](#boot-without-a-usb)** · Standalone Windows and Linux app · 0.3.0 |
| Check files or troubleshoot a Linux installation | **[Offline library and Linux Doctor](#manage-images-offline)** · Included in 1.1.25 |

> [!TIP]
> **Raye Linux is our recommended desktop for compatible PCs.** This free Linux desktop keeps familiar Windows controls, including a Start menu, a centered taskbar and a file manager you can open with **Win + E**. You can try it from a USB drive before installing.
>
> [Raye’s system requirements](https://www.rayelinux.com/en/download/) list a 64-bit Intel or AMD processor with at least two cores, 2 GB of RAM (8 GB recommended) and 25 GB of free disk space. The ISO supports both UEFI and legacy BIOS.
>
> [Visit rayelinux.com](https://www.rayelinux.com/en/) · **[Download Raye Linux](https://www.rayelinux.com/en/download/)** · [Installation guide](https://www.rayelinux.com/en/docs/installing/)

| Boot menu | Image Library in F5 Tools |
| :---: | :---: |
| [![Alpine Linux in the boot menu after download](DOC/screenshots/boot-menu.png)](DOC/screenshots/boot-menu.png) | [![Bootable image catalog with Wi-Fi and download controls](DOC/screenshots/library-boot.png)](DOC/screenshots/library-boot.png) |

## Set up a USB

> [!WARNING]
> **Install erases the selected drive.** Back up your files and check the drive name and capacity. Choose **Update** for an existing Fentoy drive. This release requires Secure Boot to be off.

1. **Verify the archive.** Save [sha256.txt](https://github.com/billiesquad/fentoy/releases/download/1.1.25/sha256.txt) next to it and [check the download](#check-the-download). Extract the entire archive. Leave the included `FentoyLibrary-1.1.25.tar` file intact beside the installer.
2. **Prepare the USB.** On Windows, run `Fentoy2Disk.exe` as administrator. On Linux, run `./fentoyctl devices` to identify the drive, then `sudo ./fentoyctl webui` and open [the local installer](http://127.0.0.1:24680).
3. **Copy your images** to the USB data partition. Leave ISO files intact. If the publisher provides a SHA-256 digest, save it alongside the image as `filename.iso.sha256`.
4. **Boot from the USB.** Press **/** to search the current menu or **M** to check the highlighted image. Press **Enter** to open the selected entry.

## Download ISOs with Fentoy Library

Boot your USB and open **F5 → Image Library** or press **F8**. An empty USB also offers **Download your first ISO**. The installer includes the tool and aria2c. You need a 64-bit Intel or AMD PC, at least 3 GiB RAM and Secure Boot off.

1. Choose **Wi-Fi** to join a network or use Ethernet.
2. Select your USB data partition. **Featured** includes Raye Linux, Ubuntu Desktop, Debian, Arch Linux and Alpine Linux. **[Ultramarine 45](https://ultramarine-linux.org/download/)** offers Plasma, GNOME, niri and Xfce. Review [Raye’s download terms](https://www.rayelinux.com/en/download/) before accepting them.
3. Choose **Download** to see speed and progress. To resume a paused transfer, choose **Download** again.
4. Wait for **Verified**, then select **Restart**. Your new image appears in the boot menu. The file is in the USB’s `ISO/` folder.

**Have a direct ISO URL?** Select **Download by link** and enter the HTTPS address and optional publisher SHA-256. With no trusted hash, a custom image is marked unverified. **Browse web** opens a small Rust-powered text reader for finding download links on pages that work without JavaScript.

| Boot menu | Image Library |
| :---: | :---: |
| [![F5 Tools](DOC/screenshots/library-tools.png)](DOC/screenshots/library-tools.png) | [![Featured images](DOC/screenshots/library-boot.png)](DOC/screenshots/library-boot.png) |

[See Ultramarine editions, the download dialog and the browser](Library/README.md#inside-the-boot-library)

Allow **320 MiB** on the USB for the tool plus space for your images. If setup cannot copy the tool, place `FentoyLibrary-1.1.25.tar` at the top level of the USB data partition yourself. Leave it packed. See the [Library guide](Library/README.md) for Wi-Fi, filesystem and installer limitations.

### Recover downloads and check your USB

- **F5 → Recover downloads** finds interrupted transfers in the selected USB’s ISO folder. Pick an image and choose **Resume**. Older custom links and links containing query strings can be resumed by re-entering the same address and checksum under **Download by link**.
- **F5 → USB Doctor** checks the partition layout, free space and x64 boot files. Choose **Verify ISO checksums** to compare images against the catalog and any local checksum files. Choose **Save report to USB** to export JSON to the ISO folder.

## Boot without a USB

**[Fentoy Side 0.3.0](https://github.com/billiesquad/fentoy/releases/tag/1.1.25)** creates a boot partition for one Linux live ISO under 4 GiB. You need an internal GPT disk, x64 UEFI, Secure Boot off and firmware that can open files on a regular FAT32 partition.

[Windows EXE](https://github.com/billiesquad/fentoy/releases/download/1.1.25/FentoySide.exe) · [Windows ZIP](https://github.com/billiesquad/fentoy/releases/download/1.1.25/FentoySide-0.3.0-windows.zip) · [Linux archive](https://github.com/billiesquad/fentoy/releases/download/1.1.25/FentoySide-0.3.0-linux.tar.gz) · [Checksums](https://github.com/billiesquad/fentoy/releases/download/1.1.25/sha256.txt)

> [!WARNING]
> **Side changes the partition table.** Try it in a disposable VM first. Back up your files and recovery keys. Never erase the disk holding the ISO during installation.

1. Open Side and browse for your ISO while it finds disks. Windows requests administrator access.
2. Select a disk and choose **Review partition**. The space shown is the largest unallocated region. Free space inside a volume cannot be used until the volume shrinks.
3. Check the disk name, size and proposed changes. Side uses unallocated space first. If necessary, it can offer to shrink eligible fully decrypted NTFS volumes on Windows or unmounted ext4 volumes on Linux. BitLocker stays enabled.
4. Side checks for source changes and verifies the copy. Save the removal receipt **outside this PC** and follow the boot instructions. To remove Side later, use the app or the removal script in the archive. Removal deletes the Side partition and leaves its space unallocated.

[Boot and removal guide](https://github.com/billiesquad/fentoy/blob/1.1.25/Side/README.md) · [Windows removal script](https://github.com/billiesquad/fentoy/blob/1.1.25/Side/Remove-FentoySide.ps1) · [Linux removal script](https://github.com/billiesquad/fentoy/blob/1.1.25/Side/remove-fentoy-side.sh)

## Raye Linux edition

The standard USB installer uses the green theme. The separate community edition is still on 1.1.22. [Raye Linux edition](https://github.com/billiesquad/fentoy/releases/tag/1.1.22-raye) has a violet menu and matching offline library. Use 1.1.25 for F5 downloads. It does not include an OS. The [Raye mark](https://www.rayelinux.com/assets/raye-mark.svg) belongs to its owners. This is a community theme.

[![Raye Linux edition boot menu in QEMU](DOC/screenshots/raye-menu.png)](https://github.com/billiesquad/fentoy/releases/tag/1.1.22-raye)

## Check the download

Use the checksum file from the same release as your download. These examples use the stable USB installer.

On Windows, run this in PowerShell and compare the result with the Windows entry in `sha256.txt`.

```powershell
(Get-FileHash .\fentoy-1.1.25-windows.zip -Algorithm SHA256).Hash
```

On Linux, run this in the download directory and confirm the archive is listed as **OK**.

```sh
sha256sum --ignore-missing -c sha256.txt
```

## Manage images offline

In the extracted **1.1.25** folder, open **FentoyLibrary.html** in a desktop browser. Keep the `library` folder next to it. Files stay on your computer, and you can use the library without administrator rights.

- **Open folder** includes subfolders. You can also drop images and their matching `.sha256` files into the window. Adding a file with the same path replaces its earlier entry.
- **Check all** processes images one at a time in 4 MiB chunks. You can stop the queue and keep completed results. **Duplicates** finds files with identical SHA-256 digests.
- **Verified** means the digest matches your reference. **Calculated** means no reference was supplied. Use a digest from a trusted source. **Save .sha256** creates a reference for future checks.

### Download, check and recover

| In the image library | What you can do |
| --- | --- |
| **Image catalog** | Compare pinned publisher hashes or download an ISO in your browser. For a graphical downloader with aria2c included, use the [built-in Library](#download-isos-with-fentoy-library). |
| **USB health** | Read all selected images, flag mismatches and duplicates, and open a JSON report. The optional CLI checks free space and x64 EFI files. |
| **Linux Doctor** | Diagnose an offline system from a Linux live session. Inspect mount references, boot files, initramfs pairs and common log errors before attempting repairs. |

Read the [download and recovery guide](DOC/Recovery.md) for examples. To fetch Raye Linux 3.0.1 after accepting the [publisher’s terms](https://www.rayelinux.com/en/download/), run `./fentoyctl fetch raye . --accept-raye-terms` on Linux or `py fentoy-tools.py fetch raye . --accept-raye-terms` on Windows. The helper verifies the finished ISO and writes a checksum file.

## Boot menu shortcuts

| Key | Action |
| --- | --- |
| **/** | Search titles and aliases in the current menu. ASCII matching ignores case. |
| **↑** or **↓** | Move through results. |
| **Page Up** or **Page Down** | Move five matches at a time. |
| **Home** or **End** | Jump to the first or last match. |
| **Enter** | Highlight the search result. Press again to open the entry. |
| **Esc** | Cancel search and keep your previous selection. |
| **M** | Open the checksum menu for the selected image. |
| **F7** | Switch between the graphical and text menus. |

For `rescue.iso`, place a trusted digest in `rescue.iso.sha256` in the same folder. Select **Calculate and check sha256sum**. If the digest differs, stop and check the download. Verification is optional and does not block booting.

## Linux tools

Run `./fentoyctl help` in the extracted folder for all options. These checks do not install anything.

```sh
./fentoyctl devices
./fentoyctl doctor
./fentoyctl verify "/media/USB/rescue.iso"
./fentoyctl self-update --check
```

For scripts, use `./fentoyctl --json verify "/media/USB/rescue.iso" "$EXPECTED_SHA256"`. Exit codes are 0 for a match, 1 for a mismatch and 2 for an invalid reference or a read error.

<details>
<summary>Installation, configuration and diagnostics</summary>

- Preview an installation with `sudo ./fentoyctl --dry-run install /dev/sdX`. Replace the placeholder with the whole USB device. Use `update` for an existing Fentoy drive.
- Use `./fentoyctl config init`, `config show` and `config profiles` to manage defaults. Select a saved profile with `--profile <name>`.
- Run `./fentoyctl diag` to collect diagnostics. Review the report for personal information before sharing it.
- Run `./fentoyctl self-update` to update the extracted Linux package. Updating the USB itself is a separate step.
- Use `./fentoyctl plugson` to configure plugins. See the [plugin examples](INSTALL/plugin/).

</details>

## Compatibility and testing

| Component | Tested | Limits |
| --- | --- | --- |
| Boot menu | QEMU x64 UEFI opened the Library through F5. Legacy BIOS opened it with F8 in 1.1.23. | Secure Boot and TempleOS over USB remain unsupported. |
| New downloads | Four Ultramarine endpoints responded to short connection checks. Offline tests covered custom links, checksum conflicts, incomplete files and filename collisions. | No full Ultramarine download or OS installation was attempted. |
| Networking in 1.1.23 | A simulated WPA2 connection succeeded. Alpine downloaded over Ethernet, verified and appeared in the boot menu after restart. | Physical Wi-Fi adapters remain untested. Ubuntu, Debian and Arch passed brief download-start checks only. |
| Fentoy2Disk in 1.1.23 | A disposable Linux GPT disk passed install, Library verification and update with a preserved test file. The Windows copy helper passed a file-based integrity test. | The Windows USB install path and physical drives were not tested for this version. |
| Side 0.3.0 | [Windows virtual disk tests](https://github.com/billiesquad/fentoy/actions/runs/52499171673) covered discovery, resizing, copy, verification, removal and file preservation. | Physical disk resizing and firmware file selection remain hardware dependent. |

**Raye Linux 3.0.1 amd64** reached its [live welcome screen](DOC/screenshots/raye-live.png) in previous QEMU tests using UEFI with exFAT and legacy BIOS with FAT32. Check the [publisher’s SHA-256](https://dl.rayelinux.com/iso/3.0.1/SHA256SUMS). Those tests stopped before installation.

## Build and contribute

[Build from source](DOC/BuildFentoyFromSource.txt) · [Package notes](INSTALL/README) · [Secure Boot notes](SecureBoot.md) · [CI runs](https://github.com/billiesquad/fentoy/actions/workflows/ci.yml) · [Report an issue](https://github.com/billiesquad/fentoy/issues/new)

<details>
<summary>Windows builds and source checks</summary>

```sh
bash scripts/windows/build_fentoy2disk.sh all
bash scripts/windows/build_plugson.sh all
bash scripts/windows/build_vlnk.sh x64
python3 scripts/scan_tree.py --git-tracked --text-only
```

The [CI workflow](.github/workflows/ci.yml) scans tracked source files, builds Windows executables and checks their manifests. It also builds Linux and LiveCD packages in a CentOS 7 container and scans the unpacked artifacts. The signing job runs on `v*` tags. Release 1.1.25 provides SHA-256 checksums without Sigstore bundles.

</details>

## License

Fentoy is based on Ventoy by longpanda. Distributed under the [GNU GPL v3](COPYING). Original copyright notices are preserved in the source files.
