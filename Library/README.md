# Fentoy Image Library

Boot the USB and choose **F5 → Image Library**, or press **F8** from the main menu. On a new USB with no images, choose **Download your first ISO**. The download tool runs in memory. It needs a 64-bit Intel or AMD PC, at least 3 GiB of RAM and Secure Boot off.

1. Connect Ethernet or choose **Wi-Fi**. Select a network, enter its password and choose **Connect**. Wi-Fi profiles last for this session. Open and personal WPA networks are the intended use case. Support depends on the adapter and firmware.
2. Select the destination USB. Only USB disks with a supported data filesystem on partition 1 and a FENTOYEFI label on partition 2 appear. The tool selects the only eligible USB automatically.
3. Choose **Download**. For Raye Linux, review the [publisher’s terms](https://www.rayelinux.com/en/download/) first. The built-in aria2c downloader shows progress and speed. **Pause** retains the partial download. Choose **Download** again to resume.
4. Wait for **Verified**, then **Restart**. The verified image is in the data partition’s `ISO/` folder. Choose it in the Fentoy menu. Downloading an image leaves OS installation to you.

## Troubleshooting

- If the tool is missing, copy the unopened `FentoyLibrary-1.1.23.tar` file from the extracted download to the top level of the USB data partition. This is also the fallback for unsupported mount helpers or older ARM and MIPS web installers. Check existing files before replacing them.
- Use exFAT, NTFS or ext4 for an image over 4 GiB. FAT32 cannot store one. Leave at least 320 MiB free for the tool itself plus the full size of each image.
- If an image is unavailable or verification fails, check the publisher page. The catalog deliberately pins versions and hashes. Never boot a partial or mismatched file.
- A custom search root or image filter may hide `ISO/`. Include that directory or move the verified file into your configured search root.

## Building the boot resource

The release uses a GRUB tar filesystem containing a kernel and initramfs. The tar file is independent of the ISO scanner. The [package inventory](packages-installed.txt) lists the versions included in the Alpine Linux base. See [Alpine packages and sources](https://pkgs.alpinelinux.org/packages?branch=v3.23) for package licenses and source references.

In a disposable x86-64 Linux builder, prepare a fresh Alpine 3.23 root at `/tmp/boot/root` with the packages in [packages.txt](packages.txt). Run the following from the repository root with Python 3.14 and GNU cpio available.

```sh
sudo bash Library/build-root.sh /tmp/boot/root
python3.14 Library/build-initrd.py /tmp/boot/root.zst /tmp/boot/initrd
python3.14 Library/pack-tool.py /tmp/boot/vmlinuz /tmp/boot/initrd FentoyLibrary-1.1.23.tar
```

The last command prints the byte count and SHA-256. A custom build needs matching values in the Windows installer and Linux copy helper. Keep the filename consistent with the boot configuration. Rebuild the GRUB normal module for both BIOS and x64 EFI to enable the shortcut. Use disposable virtual disks for release testing.
