# Fentoy Secure Boot

Fentoy boots on Secure Boot systems through the Microsoft-signed **Rocky Linux shim**
(`EFI/BOOT/BOOTX64.EFI` and `EFI/BOOT/BOOTIA32.EFI`, signed for both the UEFI CA 2011 and
UEFI CA 2023). The shim verifies the next-stage loader (`EFI/BOOT/grubx64_real.efi` /
`grubia32_real.efi`) against the firmware `db` and the Machine Owner Key (**MOK**) list.

Fentoy cannot use Microsoft's UEFI CA for its own GRUB build: GRUB is GPLv3 and Microsoft
does not sign GPLv3 bootloaders for third parties. That is why Fentoy uses a vendor shim
(Rocky Linux) and lets **you** sign the Fentoy loaders with your own personal key, which you
enroll in the firmware's MOK list on first boot.

## Quick start

You need `openssl`, `sbsigntool` (`sbsign`/`sbverify`) and `mokutil`:

```sh
# Debian / Ubuntu
sudo apt install openssl sbsigntool mokutil
# Fedora / RHEL
sudo dnf install openssl sbsigntools mokutil
```

1. **Create your personal signing key** (once per machine/user):

   ```sh
   ./FentoySecureBoot.sh keygen
   ```

   Keys are stored in `~/.config/fentoy/secureboot/` (`fentoy-SB.key`, `fentoy-SB.crt`,
   `fentoy-SB.cer`). Keep the private key private; the `.cer` file is the public part.

2. **Install or upgrade Fentoy** on the USB disk as usual (`sudo sh Fentoy2Disk.sh -i /dev/sdX`
   or `sudo ./fentoyctl install /dev/sdX`), then **sign the Fentoy EFI files** in partition 2
   of the disk:

   ```sh
   sudo ./FentoySecureBoot.sh sign --disk /dev/sdX
   ```

   The helper signs `grubx64_real.efi`, `grubia32_real.efi`, `grubia32.efi`, `fentoy_*.efi`,
   `fentoyutil_*.efi`, the `iso9660_*.efi` / `udf_*.efi` file-system drivers and the
   `wimboot*.efi.xz` loaders. The Microsoft-signed shim (`BOOTX64.EFI`, `BOOTIA32.EFI`),
   `MokManager` (`mmx64.efi`, `mmia32.efi`) and `fbx64.efi` are left untouched.

   If the EFI partition is already mounted somewhere, use
   `sudo ./FentoySecureBoot.sh sign --dir /path/to/efi-partition` instead.

   > Re-run `sign` after every install or upgrade, because installing writes fresh
   > unsigned loaders to the disk. `./FentoySecureBoot.sh verify --disk /dev/sdX` checks
   > that every loader carries a signature from your key.

3. **Enroll your key** with MokManager (once per machine):

   ```sh
   sudo ./FentoySecureBoot.sh enroll
   ```

   Enter a one-time password when `mokutil` asks for it, then reboot. In the blue
   **MokManager** screen choose **Enroll MOK -> Continue -> Yes**, enter the password and
   **Reboot**. From then on the Rocky shim trusts the Fentoy loaders signed by your key.

4. **Boot Fentoy with Secure Boot enabled.** You can check the state at any time with
   `./FentoySecureBoot.sh status` (runs `mokutil --sb-state` and lists whether a Fentoy
   key is enrolled).

Everyday usage is easier with `fentoyctl`:

```sh
sudo ./fentoyctl secureboot keygen
sudo ./fentoyctl secureboot sign --disk /dev/sdX
sudo ./fentoyctl secureboot enroll
```

## Secure Boot policy

After enrollment, Fentoy can check or bypass Secure Boot verification for the images it
boots. The policy is controlled by `FENTOY_SECURE_BOOT_POLICY` in the Fentoy global
control plugin (`FentoyPlugson.sh`):

* **Policy 0** (default): Fentoy boots ISO/WIM/IMG/VHD(x)/EFI files without asking the
  firmware to verify each image. Every Fentoy feature works (including `grub2boot`,
  `insmod` and arbitrary EFI chainloading), at the cost of not validating the images you
  boot. Only boot images you trust.
* **Policy 1**: follow the UEFI firmware Secure Boot policy strictly. Every EFI binary must
  be signed by a key in `db` or in the MOK list (for example Windows `bootmgfw.efi` or
  another signed shim). This is the most secure mode, but some Fentoy features are
  disabled (such as `grub2boot` and loading unsigned GRUB modules).

To enable policy 1, add this to the Fentoy global control JSON (Plugson -> Global Control):

```json
{
    "control":[
        { "FENTOY_SECURE_BOOT_POLICY": "1" }
    ]
}
```

## Notes

* If you build Fentoy from source and want the generated files pre-signed, set
  `FENTOY_CERT_KEY` and `FENTOY_CERT_PEM` before running `INSTALL/fentoy_pack.sh`; the
  packaging script then calls `sbsign` on the same set of EFI files.
* Without signing and MOK enrollment the EFI binaries are unsigned; on Secure Boot systems
  disable Secure Boot in the firmware setup, or sign them with `FentoySecureBoot.sh` as
  described above.
* ARM64 UEFI has no Microsoft-signed shim for this layout; on ARM64 boards disable Secure
  Boot or enroll the Fentoy certificate into the firmware's own `db`/MOK mechanism, if the
  firmware supports it.
* `Fentoy2Disk.sh -S` disables the EFI system partition (legacy BIOS boot only), so
  Secure Boot and UEFI boot are not available on that disk; `-s` (default) installs the
  UEFI/shim layout used by this guide.
