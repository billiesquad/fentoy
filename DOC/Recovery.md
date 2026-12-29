# Fentoy tools

For graphical downloads, boot Fentoy and choose **F5 → Image Library**. See the [Library guide](../Library/README.md). The commands below are optional.

Extract the entire Windows or Linux archive. **FentoyLibrary.html** runs offline in a desktop browser. It never writes to the selected USB or starts an executable. Use the commands below for downloads and disk reports. Linux commands assume a shell in the package folder. Use Python 3.6 or newer. No Python packages are needed.

## Image catalog and aria2c

Install [aria2](https://aria2.github.io/) separately and check `aria2c --version`. On Debian or Ubuntu, use `sudo apt install aria2`. On Windows, put the directory containing aria2c.exe on PATH. The image catalog shows the selected version, size, publisher page and SHA-256. Review [Raye's download terms](https://www.rayelinux.com/en/download/) before requesting Raye Linux.

```sh
./fentoyctl catalog
./fentoyctl fetch raye . --accept-raye-terms
./fentoyctl fetch alpine .
./fentoyctl fetch debian .
```

```powershell
py fentoy-tools.py catalog
py fentoy-tools.py fetch raye . --accept-raye-terms
```

Substitute an existing destination folder for `.` to download elsewhere. The downloader asks aria2c for up to four connections. The server and network determine actual speed. Run the same command after an interruption to resume. Keep the .part and .aria2 files together. The helper validates the size and pinned hash before naming the ISO and creates a .sha256 file beside it. It refuses to overwrite a different ISO or conflicting checksum. Download to a directory you control. No administrative rights are needed.

The **aria2c only** menu also offers a command that needs no Python. Run that command in an empty staging directory, wait for a successful integrity check and copy the finished file yourself. It does not generate a checksum sidecar.

The catalog pins specific versions from [Raye](https://dl.rayelinux.com/iso/3.0.1/SHA256SUMS), [Alpine](https://dl-cdn.alpinelinux.org/alpine/v3.25/releases/x86_64/alpine-standard-3.25.1-x86_64.iso.sha256), [Ubuntu](https://releases.ubuntu.com/24.04/SHA256SUMS), [Debian](https://cdimage.debian.org/debian-cd/13.8.0/amd64/iso-cd/SHA256SUMS) and [Arch Linux](https://geo.mirror.pkgbuild.com/iso/2026.12.01/sha256sums.txt). It does not follow a changing “latest” URL. A checksum identifies the expected bytes. Verify the source of the package containing those checksums.

## Check a USB

In the browser, choose **USB health → Check USB folder**. It reads supported images, compares catalog or local references and finds duplicates. The browser only sees files you select. For free space, unreadable files and optional x64 EFI checks, use the commands below. Replace example mount points and drive letters. Omit `--efi` if the boot partition is unavailable.

```sh
./fentoyctl health /mnt/data --efi /mnt/efi
./fentoyctl health /mnt/data --efi /mnt/efi --json > health.json
```

```powershell
py fentoy-tools.py health E:\ --efi F:\
py fentoy-tools.py health E:\ --efi F:\ --json | Set-Content -Encoding utf8 health.json
```

**USB health** can open the exported JSON report. Save it outside the checked drive. A missing checksum is an unchecked image. A mismatch or read error needs attention before booting. These are read-only file and header checks. They do not measure flash lifetime, confirm capacity, validate signatures or establish Secure Boot trust.

## Linux Doctor

Start a working Linux live system and use `lsblk -f` to identify the installed root filesystem. Mount that filesystem read-only below the live system using options appropriate to its filesystem. Mount separate boot and EFI filesystems read-only beneath it when available. Skip a failing device until you have a backup or recovery image. Do not mount unknown or damaged filesystems on a privileged production machine.

```sh
./fentoyctl doctor --root /mnt/system
./fentoyctl doctor --root /mnt/system --json > doctor.json
```

Open the report under **Linux Doctor**. The report checks available space and inodes, static mount records, boot files, kernel and initramfs pairs, and the last 512 KiB of common text logs. It reports categories instead of log contents. File names and mount points can still be private.

- **Missing UUID** — compare the entry with `lsblk -f`. Check whether a volume is encrypted, disconnected or behind LVM before editing anything.
- **Missing kernel or initramfs** — check separate boot mounts and unified kernel images first. Consult the installed distribution’s recovery instructions before rebuilding anything.
- **I/O or filesystem errors** — prioritize a backup. Never run filesystem repairs on a mounted volume.
- **Empty text logs** — for systems using persistent journals, inspect `journalctl --root=/mnt/system -b -1 -p err`.

The tool does not run programs from the installed OS or automatically repair it. Use `./fentoyctl doctor` without `--root` for the existing Fentoy package diagnostic. Health and offline Doctor return 0 for no errors, including reports with warnings, 1 for reported errors and 2 for unsuccessful checks.
