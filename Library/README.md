# Fentoy Image Library

For the Firefox-based live desktop, see the [Fentoy Desktop preview](DESKTOP.md). This guide describes the 1.1.25 Library.

Boot the USB and choose **F5 → Image Library**, or press **F8** from the main menu. On a new USB with no images, choose **Download your first ISO**. The download tool runs in memory. It needs a 64-bit Intel or AMD PC, at least 3 GiB of RAM and Secure Boot off.

1. Connect Ethernet or choose **Wi-Fi**. Select a network, enter its password and choose **Connect**. Wi-Fi profiles last for this session. Open and personal WPA networks are the intended use case. Support depends on the adapter and firmware.
2. Select the destination USB. Only USB disks with a supported data filesystem on partition 1 and a FENTOYEFI label on partition 2 appear. The tool selects the only eligible USB automatically.
3. Choose **Download**. For Raye Linux, review the [publisher’s terms](https://www.rayelinux.com/en/download/) first. The built-in aria2c downloader shows progress and speed. **Pause** retains the partial download. Choose **Download** again to resume.
4. Wait for **Verified**, then **Restart**. The verified image is in the data partition’s `ISO/` folder. Choose it in the Fentoy menu. Downloading an image leaves OS installation to you.

## Recover downloads

Open **F5 → Recover downloads**, choose a USB if more than one is present, and select an incomplete transfer and choose **Resume**. The Recovery list recognizes existing catalog partials. For new custom HTTPS downloads, it stores the URL, expected length and optional SHA-256 on the USB. Links containing query strings are kept out of the list. Re-enter such links and older custom links through **Download by link**. Review the Raye Linux terms before resuming that image.

## USB Doctor

Open **F5 → USB Doctor** for a quick check of the selected Fentoy USB’s partition layout, free space and x64 EFI files. The check reads the disk without repairing or formatting it. **Verify ISO checksums** reads the images and compares them against pinned catalog hashes or nearby checksum files. An image without a reference gets a warning. **Save report to USB** writes a timestamped JSON file to the ISO folder when requested. Review filenames and checksums before sharing a report. A drive with an unreadable partition table or missing FENTOYEFI label may need external diagnostics before it can appear here.

| Recover downloads | USB Doctor |
| :---: | :---: |
| [![Catalog partial in QEMU](../DOC/screenshots/recover-downloads.png)](../DOC/screenshots/recover-downloads.png) | [![Quick USB scan in QEMU](../DOC/screenshots/usb-doctor.png)](../DOC/screenshots/usb-doctor.png) |

## Download from a link

Select **Download by link**. Use a public HTTPS address whose path ends in a simple `.iso` filename. Query strings are allowed. The server must report the size. Sign-ins, cookies and file-sharing pages are unsupported. Avoid links containing secrets.

Paste the publisher’s SHA-256 if available. A matching catalog filename keeps its pinned hash. A custom ISO without a reference needs confirmation and appears as **Downloaded without a trusted checksum**. Its ISO header and length are checked, but its authenticity is unknown. A failed transfer remains a `.part` file. Resume with the same link and checksum. Existing files are never replaced.

## Ultramarine and web browsing

**Ultramarine 45** opens four x86-64 editions from the [publisher’s downloads](https://ultramarine-linux.org/download/). Choose Plasma, GNOME, niri or Xfce. Plasma exceeds the FAT32 file size limit.

**Browse web** opens a lightweight text reader. The Rust component extracts headings, paragraphs and links. The Library handles HTTPS and displays the results. Follow a direct ISO link to open the download dialog. The reader processes up to 2 MiB of each page and lists up to 500 entries. Scripts, sign-ins, media and forms are unavailable. Use the catalog for sites that need JavaScript.

## Inside the boot Library

| Featured images | Ultramarine editions |
| :---: | :---: |
| [![Featured images in QEMU](../DOC/screenshots/library-boot.png)](../DOC/screenshots/library-boot.png) | [![Ultramarine 45 editions in QEMU](../DOC/screenshots/library-ultramarine.png)](../DOC/screenshots/library-ultramarine.png) |

| Direct ISO download | Text browser |
| :---: | :---: |
| [![HTTPS address and optional publisher checksum](../DOC/screenshots/library-link.png)](../DOC/screenshots/library-link.png) | [![Ultramarine download page opened over virtual Ethernet](../DOC/screenshots/library-reader.png)](../DOC/screenshots/library-reader.png) |

## Troubleshooting

- If the tool is missing, copy the unopened `FentoyLibrary-1.1.25.tar` file from the extracted download to the top level of the USB data partition. This is also the fallback for unsupported mount helpers or older ARM and MIPS web installers. Check existing files before replacing them.
- Use exFAT, NTFS or ext4 for an image over 4 GiB. FAT32 cannot store one. Leave at least 320 MiB free for the tool itself plus the full size of each image.
- If an image is unavailable or verification fails, check the publisher page. The catalog deliberately pins versions and hashes. Never boot a partial or mismatched file.
- A custom search root or image filter may hide `ISO/`. Include that directory or move the verified file into your configured search root.

## Building the boot resource

The release uses a GRUB tar filesystem containing a kernel and initramfs. The tar file is independent of the ISO scanner. The [package inventory](packages-installed.txt) lists the versions included in the Alpine Linux base. See [Alpine packages and sources](https://pkgs.alpinelinux.org/packages?branch=v3.23) for package licenses and source references.

Check out tag `1.1.25` for the legacy source. In a disposable x86-64 Linux builder, prepare a fresh Alpine 3.23 root at `/tmp/boot/root` with the packages in [packages.txt](packages.txt). Run the following from the repository root with Python 3.14, Rust, Cargo and GNU cpio available.

```sh
sudo bash Library/build-root.sh /tmp/boot/root
rustup target add x86_64-unknown-linux-musl
cargo build --manifest-path Library/reader/Cargo.toml --release --locked --target x86_64-unknown-linux-musl
python3.14 Library/build-initrd.py /tmp/boot/root.zst /tmp/boot/initrd Library/reader/target/x86_64-unknown-linux-musl/release/fentoy-reader
python3.14 Library/pack-tool.py /tmp/boot/vmlinuz /tmp/boot/initrd FentoyLibrary-1.1.25.tar
```

The last command prints the byte count and SHA-256. A custom build needs matching values in the Windows installer and Linux copy helper. Keep the filename consistent with the boot configuration. Rebuild the GRUB normal module for both BIOS and x64 EFI to enable the shortcut. Use disposable virtual disks for release testing.
