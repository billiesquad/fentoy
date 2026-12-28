# Fentoy Library preview

Copy **Fentoy-Library-0.1.0.iso** onto an existing Fentoy USB. Start the PC from that USB with Secure Boot off, select the Library ISO and choose normal mode. Use an x64 PC with 3 GiB RAM or more.

1. Ethernet connects automatically. For a personal Wi-Fi network, select **Wi-Fi**, choose the network, enter its password and click **Connect**. Credentials are kept in the running session.
2. Select your USB under **Save to**. Library detects a USB data partition paired with a FENTOYEFI partition. Allow space for both Library and the ISO you choose.
3. Review the publisher terms for Raye. Click **Download** next to an image. The bundled aria2c downloader reports progress and transfer speed. **Pause** keeps the partial download. Choose **Download** again to resume.
4. Wait for **Verified**, then click **Restart**. The new image appears in the boot menu under the USB’s ISO folder.

On Windows, extract the ZIP and open **FentoyLibrary.exe**. On Linux, extract the archive and open **FentoyLibrary** as a program on an x86-64 desktop with Python 3 and Tk. Pick a destination folder and click Download. The HTML catalog also offers ordinary browser downloads. Open the app for aria2c and automatic SHA-256 checks.

The catalog pins checksums for Raye Linux 3.0.1, Alpine Linux 3.25.1 and the older Fentoy LiveCD installer. The boot environment includes selected wireless firmware. Hardware compatibility varies.

## Components

Fentoy is based on Ventoy by longpanda. GPLv3. The desktop packages use [aria2 1.37.0](https://github.com/aria2/aria2/releases/tag/release-1.37.0). Linux runtime packages come from [Alpine 3.23](https://pkgs.alpinelinux.org/packages?branch=v3.23&arch=x86_64). See packages.txt in the ISO for versions and the [distribution recipes](https://gitlab.alpinelinux.org/alpine/aports/-/tree/3.23-stable) for upstream sources and licenses.
