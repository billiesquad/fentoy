# Fentoy Side 0.1 · No-USB preview

[Windows and Linux downloads](https://github.com/billiesquad/fentoy/releases/tag/side-0.1.0) · [Windows removal script](Remove-FentoySide.ps1) · [Linux removal script](remove-fentoy-side.sh)

Boot one Linux live ISO from a new FAT32 partition on an internal GPT disk. Side is a separate app. It does not install Fentoy2Disk, move existing partitions, change the boot order, write to the system EFI partition or shrink the OS.

> [!WARNING]
> **This preview writes the partition table. Use a disposable VM first.** Back up files and recovery keys to another device. A power loss, changing device or failed write can leave a partial partition. Stop and inspect the disk after any error. Never choose an installer’s whole-disk erase option on the disk that supplies the ISO. Use a different installation disk, or keep the source partition and the existing EFI system partition intact. Some installers require the entire source disk to be idle.

## Requirements

- An x64 UEFI PC with Secure Boot off and a firmware file picker that can browse ordinary internal FAT32 partitions. Some firmware shows only EFI system partitions. Check before creating anything. There is no automatic firmware entry.
- An existing, healthy, writable GPT disk with a free partition slot and contiguous **unallocated** space. Free space inside C: or a Linux filesystem does not count. Side reserves at least 512 MiB or the ISO size rounded up plus 96 MiB, whichever is larger. Allow 3.2 GiB for Raye 3.0.1.
- One local ISO smaller than 4 GiB. Keep its publisher filename. Raye Linux 3.0.1 amd64 and the Fentoy LiveCD have direct boot paths. Other Linux live images can use GRUB loopback.cfg, Casper or Debian live layouts if their initramfs can rediscover the ISO. Windows is supported as a host. Windows installer ISOs, legacy BIOS, Secure Boot and arbitrary disc images are outside this preview.
- Windows x64 requires Windows PowerShell and the Storage module. Linux requires Python 3.6+, util-linux, GNU Parted, dosfstools and mtools. The optional Linux file picker uses Tk. Run from a trusted local folder.

## Create and boot

1. Verify the archive using sha256.txt. Verify your ISO against its publisher. The exact filename `raye-3.0.1-amd64.iso` also triggers the pinned SHA-256 check before partition creation.
2. On Windows, use Disk Management to identify the disk number, then run **FentoySide.exe** as administrator. On Linux, run `lsblk -f`, then `sudo ./FentoySide`. Use the CLI below if the desktop session blocks privileged graphical apps.
3. Enter the disk number or whole disk path and browse to the ISO. Check the disk model, capacity, ID and new partition size. Type the displayed confirmation only if they match. The source and copied ISO hashes must agree.
4. **Save the receipt outside this PC before reinstalling.** Copy the indicated JSON file from `%LOCALAPPDATA%\FentoySide` or `/var/lib/FentoySide`. It identifies the original disk, partition, byte range and a random marker. Keep it separate from the Side partition.
5. Restart into UEFI and choose **Boot from file** on **FENTOYSIDE**. Open `EFI/BOOT/BOOTX64.EFI` and choose **Start live ISO**. Raye opens a nonpersistent trial session. **Safe graphics** adds `nomodeset` for supported images. You can later replace `/ISO/boot.iso` manually while running from another disk. Verify the replacement first and keep the path and file size limit.

## Remove after installation

Start the installed OS or a separate live environment. Check that the installed OS starts independently. Close any files on FENTOYSIDE. On Linux unmount that partition first. After reinstalling, restore the saved JSON to its original receipt folder on the current system, retaining the filename. Verify the actual target again because disk numbers can change.

Use **Remove an existing Side partition** in the standalone app or run the included removal script beside it. Windows also accepts `FentoySide.exe --remove`. **Deletion destroys every file on the Side partition.** The app checks disk and partition IDs, offset, length, filesystem label and marker before removing it. If the receipt is missing, a check fails or the layout changed, stop. The space becomes unallocated. Resizing other filesystems is a separate operation.

### Linux terminal

Replace the example device with the whole disk you identified. Each command below only previews the operation. Repeat with the exact `--confirm` phrase shown in your own preview to proceed.

```sh
sudo ./FentoySide create /dev/nvme0n1 /path/to/raye-3.0.1-amd64.iso
sudo ./remove-fentoy-side.sh /dev/nvme0n1
```

### Build and test

Build the EFI loader with the matching x86_64 GRUB modules. Keep the module source and license with distributions. From the repository root on Linux, set `GRUB_MODULES` to that directory, then run `sh Side/build-efi.sh` and `python3 Side/build.py dist Side/side.efi`. Set `GRUB_MKIMAGE` and `GRUB_CHECK` if the corresponding tools are outside PATH.

For Windows copy the built side.efi to Side, install PyInstaller and run `py Side/build.py dist Side/side.efi` with x64 Python and Tk. Run `dist\FentoySide.exe check` for the packaged resource check and `Side\test-storage.ps1` in PowerShell for in-memory mock tests. Neither opens a disk. The [Windows virtual disk test](https://github.com/billiesquad/fentoy/actions/runs/52318392762) exercised the Python storage workflow with inert file fixtures on a temporary VHDX. It did not automate the graphical file picker. No physical-drive results are claimed.

GPLv3. See [COPYING](../COPYING).
