<h1 align="center"><img src="fentoy-brand/assets/fern_logo_512.png" width="38" alt=""> Fentoy</h1>

<p align="center">One USB drive for your operating systems, installers and recovery tools.</p>

<p align="center">
  <strong><a href="https://github.com/billiesquad/fentoy/releases/latest">Latest release · Fentoy 1.1.22</a></strong><br>
  <a href="https://github.com/billiesquad/fentoy/releases/download/1.1.22/fentoy-1.1.22-windows.zip"><strong>Download for Windows (.zip)</strong></a> &nbsp; · &nbsp;
  <a href="https://github.com/billiesquad/fentoy/releases/download/1.1.22/fentoy-1.1.22-linux.tar.gz"><strong>Download for Linux (.tar.gz)</strong></a> &nbsp; · &nbsp;
  <a href="https://github.com/billiesquad/fentoy/releases/download/1.1.22/sha256.txt">SHA-256 checksums</a>
</p>

Install Fentoy once, then copy ISO, WIM, IMG, VHD, VHDX or EFI files to the USB drive. Boot from it and choose an image. You can add or remove images later without rebuilding the drive.

## Choose a download

| I want to… | Start here |
| --- | --- |
| Create or update a multiboot USB | **[Fentoy 1.1.22](#set-up-a-usb)** · Stable Windows and Linux packages above |
| Download and verify ISOs over Wi-Fi or Ethernet | **[Fentoy Library](#download-isos-with-fentoy-library)** · Bootable ISO and desktop apps · Beta |
| Boot one Linux live ISO without a USB | **[Fentoy Side](#boot-without-a-usb)** · Windows and Linux · Preview |
| Check files or troubleshoot a Linux installation | **[Offline library and Linux Doctor](#manage-images-offline)** · Included in 1.1.22 |

> [!TIP]
> **Raye Linux is our recommended desktop for compatible PCs.** This free Linux desktop keeps familiar Windows controls, including a Start menu, a centered taskbar and a file manager you can open with **Win + E**. You can try it from a USB drive before installing.
>
> [Raye’s system requirements](https://www.rayelinux.com/en/download/) list a 64-bit Intel or AMD processor with at least two cores, 2 GB of RAM (8 GB recommended) and 25 GB of free disk space. The ISO supports both UEFI and legacy BIOS.
>
> [Visit rayelinux.com](https://www.rayelinux.com/en/) · **[Download Raye Linux](https://www.rayelinux.com/en/download/)** · [Installation guide](https://www.rayelinux.com/en/docs/installing/)

| Boot menu | Offline image library |
| :---: | :---: |
| [![Fentoy boot menu with two ISO files and keyboard shortcuts](DOC/screenshots/boot-menu.png)](DOC/screenshots/boot-menu.png) | [![Fentoy Library showing a verified LiveCD image](DOC/screenshots/image-library.png)](DOC/screenshots/image-library.png) |

## Set up a USB

> [!WARNING]
> **Install erases the selected drive.** Back up your files and check the drive name and capacity. Choose **Update** for an existing Fentoy drive. This release requires Secure Boot to be off.

1. **Verify the archive.** Save [sha256.txt](https://github.com/billiesquad/fentoy/releases/download/1.1.22/sha256.txt) next to it and [check the download](#check-the-download). Extract the entire archive.
2. **Prepare the USB.** On Windows, run `Fentoy2Disk.exe` as administrator. On Linux, run `./fentoyctl devices` to identify the drive, then `sudo ./fentoyctl webui` and open [the local installer](http://127.0.0.1:24680).
3. **Copy your images** to the USB data partition. Leave ISO files intact. If the publisher provides a SHA-256 digest, save it alongside the image as `filename.iso.sha256`.
4. **Boot from the USB.** Press **/** to search the current menu or **M** to check the highlighted image. Press **Enter** to open the selected entry.

## Download ISOs with Fentoy Library

**[Library 0.1.0 beta 1](https://github.com/billiesquad/fentoy/releases/tag/library-0.1.0-beta.1)** includes aria2c, download progress, pause and resume, and automatic SHA-256 checks. It runs from a Fentoy USB or your desktop. The stable USB installer is a separate download.

| Download | How to start |
| --- | --- |
| [Bootable ISO](https://github.com/billiesquad/fentoy/releases/download/library-0.1.0-beta.1/Fentoy-Library-0.1.0.iso) | Copy the ISO intact to an existing Fentoy USB. Boot it in **Normal mode** on an x64 PC with at least 3 GiB RAM and Secure Boot off. |
| [Windows ZIP](https://github.com/billiesquad/fentoy/releases/download/library-0.1.0-beta.1/Fentoy-Library-0.1.0-windows.zip) | Extract the archive and open `FentoyLibrary.exe`. |
| [Linux x86-64 archive](https://github.com/billiesquad/fentoy/releases/download/library-0.1.0-beta.1/Fentoy-Library-0.1.0-linux.tar.gz) | Extract the archive and launch `FentoyLibrary`. The desktop app needs Python 3 and Tk. |

**From the USB**, connect Ethernet or select **Wi-Fi** and join your network. Under **Save to**, choose a Fentoy USB with room for the new ISO. For Raye Linux, review and accept the [publisher’s terms](https://www.rayelinux.com/en/download/). Select **Download**. Once the file shows **Verified**, select **Restart** and open the USB’s `ISO` folder in the boot menu.

[![Fentoy Library running in QEMU with a USB destination, Wi-Fi controls and ISO downloads](DOC/screenshots/library-boot.png)](DOC/screenshots/library-boot.png)

[Library checksums](https://github.com/billiesquad/fentoy/releases/download/library-0.1.0-beta.1/Fentoy-Library-0.1.0-sha256.txt) · [Library guide](https://github.com/billiesquad/fentoy/tree/library-0.1.0-beta.1/Library)

## Boot without a USB

**[Fentoy Side 0.2.3 preview](https://github.com/billiesquad/fentoy/releases/tag/side-0.2.3-preview)** creates a boot partition for one Linux live ISO under 4 GiB. You need an internal GPT disk, x64 UEFI, Secure Boot off and firmware that can open files on a regular FAT32 partition.

[Windows EXE](https://github.com/billiesquad/fentoy/releases/download/side-0.2.3-preview/FentoySide.exe) · [Windows ZIP](https://github.com/billiesquad/fentoy/releases/download/side-0.2.3-preview/FentoySide-0.2.3-preview-windows.zip) · [Linux archive](https://github.com/billiesquad/fentoy/releases/download/side-0.2.3-preview/FentoySide-0.2.3-preview-linux.tar.gz) · [Checksums](https://github.com/billiesquad/fentoy/releases/download/side-0.2.3-preview/sha256.txt)

> [!WARNING]
> **Side changes the partition table.** Try it in a disposable VM first. Back up your files and recovery keys. Never erase the disk holding the ISO during installation.

1. Open Side and browse for your ISO while it finds disks. Windows requests administrator access.
2. Select a disk and choose **Review partition**. The space shown is the largest unallocated region. Free space inside a volume cannot be used until the volume shrinks.
3. Check the disk name, size and proposed changes. Side uses unallocated space first. If necessary, it can offer to shrink eligible fully decrypted NTFS volumes on Windows or unmounted ext4 volumes on Linux. BitLocker stays enabled.
4. After verification, save the removal receipt **outside this PC** and follow the boot instructions. To remove Side later, use the app or the removal script in the archive. Removal deletes the Side partition and leaves its space unallocated.

[Boot and removal guide](https://github.com/billiesquad/fentoy/blob/side-0.2.3-preview/Side/README.md) · [Windows removal script](https://github.com/billiesquad/fentoy/blob/side-0.2.3-preview/Side/Remove-FentoySide.ps1) · [Linux removal script](https://github.com/billiesquad/fentoy/blob/side-0.2.3-preview/Side/remove-fentoy-side.sh)

## Raye Linux edition

The standard USB installer uses the green theme. [Raye Linux edition](https://github.com/billiesquad/fentoy/releases/tag/1.1.22-raye) has the same boot engine, with a violet menu and matching offline library. It does not include an OS. The [Raye mark](https://www.rayelinux.com/assets/raye-mark.svg) belongs to its owners. This is a community theme.

[![Raye Linux edition boot menu in QEMU](DOC/screenshots/raye-menu.png)](https://github.com/billiesquad/fentoy/releases/tag/1.1.22-raye)

## Check the download

Use the checksum file from the same release as your download. These examples use the stable USB installer.

On Windows, run this in PowerShell and compare the result with the Windows entry in `sha256.txt`.

```powershell
(Get-FileHash .\fentoy-1.1.22-windows.zip -Algorithm SHA256).Hash
```

On Linux, run this in the download directory and confirm the archive is listed as **OK**.

```sh
sha256sum --ignore-missing -c sha256.txt
```

## Manage images offline

In the extracted **1.1.22** folder, open **FentoyLibrary.html** in a desktop browser. Keep the `library` folder next to it. Files stay on your computer, and you can use the library without administrator rights.

- **Open folder** includes subfolders. You can also drop images and their matching `.sha256` files into the window. Adding a file with the same path replaces its earlier entry.
- **Check all** processes images one at a time in 4 MiB chunks. You can stop the queue and keep completed results. **Duplicates** finds files with identical SHA-256 digests.
- **Verified** means the digest matches your reference. **Calculated** means no reference was supplied. Use a digest from a trusted source. **Save .sha256** creates a reference for future checks.

### Download, check and recover

| In the image library | What you can do |
| --- | --- |
| **Image catalog** | Compare pinned publisher hashes and copy a Windows or Linux download command. For a graphical downloader with aria2c included, use the [Library beta](#download-isos-with-fentoy-library). |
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

| Preview | Tested | Still unverified |
| --- | --- | --- |
| Library beta 1 | QEMU boot from a simulated USB. Separate tests covered simulated WPA2 and a verified LiveCD download over Ethernet. | Physical Wi-Fi adapters and full packaged desktop workflows |
| Side 0.2.3 | [Windows virtual disk tests](https://github.com/billiesquad/fentoy/actions/runs/52378738850) covered discovery, creation, verification and removal. Mock GUI tests covered refresh and cancellation. | Physical disk resizing and firmware support on your PC |

**Raye Linux 3.0.1 amd64** reached its [live welcome screen](DOC/screenshots/raye-live.png) in QEMU using normal USB boot. The test covered x64 UEFI with exFAT and legacy BIOS with FAT32. Use the original ISO and check its [published SHA-256](https://dl.rayelinux.com/iso/3.0.1/SHA256SUMS). The test stopped before installing an OS.

- **Firmware.** Search and checksum shortcuts target x64 UEFI and legacy BIOS. Both reached the graphical LiveCD installer in QEMU. Other EFI loaders are carried forward. The Windows USB installers are carried forward from 1.1.21. No physical disks were used for release tests.
- **Storage.** Fentoy supports MBR and GPT. The Linux VM tests covered a fresh GPT installation, cancellation and an MBR upgrade from 1.1.20. The data partition hash stayed the same during that upgrade.
- **Known limits.** Secure Boot and TempleOS over USB remain unsupported in this release. See the [release test results](https://github.com/billiesquad/fentoy/releases/tag/1.1.22).
- **LiveCD.** The [standalone LiveCD](https://github.com/billiesquad/fentoy/releases/download/v1.1.19/fentoy-1.1.19-livecd.iso) still contains installer 1.1.19. Use the Windows or Linux package above for 1.1.22.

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

The [CI workflow](.github/workflows/ci.yml) scans tracked source files, builds Windows executables and checks their manifests. It also builds Linux and LiveCD packages in a CentOS 7 container and scans the unpacked artifacts. The signing job runs on `v*` tags. Release 1.1.22 provides SHA-256 checksums without Sigstore bundles.

</details>

## License

Fentoy is based on Ventoy by longpanda. Distributed under the [GNU GPL v3](COPYING). Original copyright notices are preserved in the source files.
