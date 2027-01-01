# usrkrnl

The UsrsideOS kernel: **built for exactly one machine**, minimal, fast to boot,
a little more responsive, without bootloader and, on a plain root partition, without initramfs.

usrkrnl is upstream Linux stable (version: `KVER` in [`setup`](setup)) plus:

| Change | Effect |
|---|---|
| [BORE](https://github.com/CachyOS/kernel-patches) scheduler ([`patches/`](patches/)) | interactive tasks win over background load (desktop stays smooth while compiling) |
| clang + ThinLTO, `-march=native` | a few percent faster in kernel-heavy work |
| `HZ_1000`, full preemption, `NO_HZ_IDLE` | low latency without the overhead of `NO_HZ_FULL` |
| no debug info, no BTF (and so no sched_ext) | faster build, far less memory (pahole was OOM-killed on 8 GB), smaller tree |
| localmodconfig per machine | only the drivers your hardware actually uses |
| root disk + filesystem drivers built in, microcode embedded, command line compiled in | boots directly from UEFI (EFI stub), no bootloader, no initramfs (except for root on [LUKS, LVM or RAID](#encrypted-root-luks-lvm-raid)) |

There is no generic binary and no kernel fork: this folder only holds the config
fragment ([`usrkrnl.config`](usrkrnl.config)), the patches and the `setup` script.

## Requirements

- x86_64 with UEFI, root filesystem on a plain GPT partition, or on LUKS, LVM or RAID together with
  mkinitcpio, dracut or mkinitfs ([details and what was tested](#encrypted-root-luks-lvm-raid))
- Any distribution (package hints for Arch, Void and Gentoo built in; sudo or doas):
  `clang lld llvm make bc flex bison perl python3 cpio`, openssl + libelf headers, `zstd curl efibootmgr`,
  optionally `dkms` for out-of-tree drivers (nvidia, ...); on Gentoo `emerge @module-rebuild` is run instead

## Install usrkrnl on a plain Arch Linux

usrkrnl does not need the UsrsideOS installer: clone the repository and run `setup` on the Arch system
you already have. Check the [requirements](#requirements) first (UEFI; an
[encrypted root](#encrypted-root-luks-lvm-raid) works too). The image is unsigned, so **Secure Boot has to be off**. The EFI partition has to be mounted
at `/efi`, `/boot` or `/boot/efi`.

1. Install the tools:

   ```sh
   sudo pacman -Syu --needed git base-devel clang lld llvm bc cpio perl python openssl libelf zstd curl efibootmgr
   sudo pacman -S --needed intel-ucode   # AMD CPU: amd-ucode
   ```

   **NVIDIA:** the driver has to be a DKMS package, because the prebuilt ones only fit Arch's kernel:

   ```sh
   sudo pacman -S --needed dkms linux-headers nvidia-open-dkms   # older GPUs: the legacy *-dkms from the AUR
   ```

   If pacman asks to replace `nvidia-open` with `nvidia-open-dkms`, accept; `linux-headers` keeps the
   driver working on the Arch kernel. `setup` then builds the module for usrkrnl too.
2. Clone (run everything as your normal user, `setup` refuses root and calls `sudo` itself):

   ```sh
   git clone https://github.com/Lord3n20/usrsideos ~/usrsideos
   ```

3. **Plug in and use every device you need** (USB sticks, dock, eGPU, webcam, headset, Wi-Fi,
   Bluetooth ...). Drivers of hardware that was never used are left out.
4. Build and install, then reboot (10-40 minutes; stay on AC power, `setup` does not check the battery):

   ```sh
   ~/usrsideos/usrkrnl/setup --bootnext
   reboot
   ```

5. Check:

   ```sh
   uname -r                                # ends in -usr
   cat /var/log/usrkrnl-confirm.log        # "... is now the default", about 30 s after the boot
   ```

**Keep the `linux` package.** Its kernel and boot entry are your fallback and it keeps being updated by
pacman as usual.

**Fallback:** the new entry is only tried once (BootNext). If usrkrnl does not come up, reboot (hold the
power button if it hangs) and the firmware starts what you booted before. Your old entry stays right
behind usrkrnl in the boot order; to start it once: `efibootmgr` lists the entries, then
`sudo efibootmgr -n XXXX && reboot`. `usrkrnl-confirm` only promotes a kernel on which all DKMS modules
(e.g. NVIDIA) are loadable. Later updates keep the previous usrkrnl as an additional fallback.

## Usage

```sh
# plug in and use every device you need first (USB sticks, dock, eGPU, webcam ...)
usrkrnl/setup --bootnext
reboot
```

`setup` downloads Linux `KVER` from kernel.org (checked against the checksum `KSUM`
pinned in the script), applies `patches/*.patch` and keeps the tree in
`~/.local/src/usrkrnl/linux-KVER` (`USRKRNL_SRC` changes the place, `--tree DIR`
uses an existing patched tree). Then it takes the config of the running kernel,
reduces it to the modules in use, applies `usrkrnl.config`, builds the drivers of
your root disk into the kernel, embeds the CPU microcode and your current kernel
command line, builds (one job per thread, at most one per GiB of available memory), installs modules (+ DKMS) and copies the image to
`ESP/EFI/usrkrnl/vmlinuz-usr.efi`.

It also copies the image to `ESP/EFI/BOOT/BOOTX64.EFI`, the path the firmware
starts when its boot entries are gone (BIOS reset), but only if nothing else is
there or the file is an earlier copy of its own (checksum in
`ESP/EFI/usrkrnl/bootx64.sha256`).

A UEFI boot entry is created but **not** added to the boot order.
`--bootnext` (the default when an older usrkrnl is replaced) boots it once; if that
fails, the next reboot uses your old kernel. When it works, `usrkrnl-confirm` makes it
the default. `setup` installs that script and, on UsrsideOS and systemd, its call at
boot; elsewhere run `sudo usrkrnl-confirm` after the reboot (`--dry-run` shows what it
would do). The previous image stays as `vmlinuz-usr-fallback.efi`, second in the boot
order; its modules in `/lib/modules` are not removed.

Other options: `--config-only`, `--no-install`, `--base FILE`, `--modules FILE`,
`--extra FRAGMENT`, `--label NAME`, `--cmdline "ARGS"`, `--reminimize`, `--tree DIR`
(see `usrkrnl/setup --help`).

### Modules you need later

Every run remembers all loaded modules in `~/.config/usrkrnl/modules`
(and reads `~/.config/modprobed.db` if you use modprobed-db), so a device that
was used once stays supported. Missing something? Boot your old kernel, use the
device, run `usrkrnl/setup --reminimize` again.

Some drivers are always kept, even if nothing used them while `setup` ran
(`usrkrnl/keep-modules`): graphics (DRM, simpledrm, i915, xe, amdgpu, nouveau,
virtio-gpu, bochs, qxl, vmwgfx), Bluetooth, WLAN (cfg80211 for iwd, common Intel,
MediaTek, Realtek, Qualcomm chips), USB/I2C input, sound (HDA, SOF, USB,
virtio) and Thunderbolt/USB4. They can only be kept if the base config has them,
so `--base` should be a distribution kernel config, not a stripped one.

## Encrypted root (LUKS, LVM, RAID)

`setup` looks at what is below `/`. On a plain partition nothing changes: no initramfs. If there is LUKS,
LVM or RAID, it also builds an initramfs with the tool of the system (mkinitcpio, dracut or mkinitfs;
`--initramfs TOOL` chooses another) and copies it to `ESP/EFI/usrkrnl/initramfs-VERSION-TIME.img`.

- The tool has to be able to open your root disk already. For mkinitcpio, `HOOKS` in `/etc/mkinitcpio.conf`
  needs `encrypt` or `sd-encrypt` (and `lvm2`, `mdadm_udev`); `setup` stops if one is missing. The keyboard
  layout of the passphrase prompt comes from there as well (`keymap` or `sd-vconsole`, `/etc/vconsole.conf`).
- The name of the initramfs is compiled into the kernel image (`initrd=`), and every run uses a new name. So
  the previous kernel, the fallback and `BOOTX64.EFI` keep the initramfs that belongs to them.
  `usrkrnl-confirm` deletes those that no image names any more.
- `setup` checks the free space on the EFI partition first and stops if it is too small.
- The EFI partition is not encrypted: kernel and initramfs are readable and can be replaced by anyone with
  access to the disk. `setup` refuses to put a LUKS key file into the initramfs.
- The initramfs is only rebuilt by `setup`, not by pacman hooks. After changing `mkinitcpio.conf`, the
  keyboard layout or the LUKS setup, run `setup` again.

**Tested so far** (one Arch VM with UEFI firmware): root on LUKS with btrfs, mkinitcpio with the `encrypt` hook:
the first boot through `--bootnext`, and `usrkrnl-confirm` making it the default afterwards. **Not booted yet:** on LUKS
an update, the fallback after a broken kernel or initramfs, and `BOOTX64.EFI` after a lost NVRAM (in a VM without
encryption and initramfs, an update, the fallback after a broken kernel and the lost NVRAM work); `sd-encrypt`, dracut, mkinitfs, LVM, RAID and other distributions.

## Updating to a new kernel

Raise `KVER` in `setup`, check that `patches/` still apply (new BORE version from
CachyOS if not), commit. On each machine: `git pull && usrkrnl/setup`.
Old trees in `~/.local/src/usrkrnl` can be deleted once the new kernel boots.

## Automatic updates

New kernel versions arrive **only when `KVER` in [`setup`](setup) is raised in this repository**; a timer
does not fetch newer kernels from kernel.org by itself. Changes to patches or config without a new `KVER`
are not picked up either (run `setup` by hand for those).

> **Trust:** automatic building runs whatever is in the repository, as a user with passwordless root.
> Whoever can push to it (or to the fork you pull from) effectively has root on your machine. The pinned
> checksum `KSUM` comes from the same repository and does not protect against that. If you do not want
> that, run `git pull && usrkrnl/setup --bootnext` by hand.

What matters when `setup` runs unattended:

- It **always** rebuilds and reinstalls, even for an unchanged `KVER`, so a wrapper has to compare `KVER`
  with `/var/lib/usrkrnl/version` (written by `setup` after an install).
- Without a terminal `sudo` cannot ask for a password; `setup` then stops before the build. It runs
  `sudo sh`, `make`, `install` ..., so a list of allowed commands would be root access anyway. The example
  therefore uses a separate user that nobody logs in as, instead of passwordless sudo for your account.
- It does not reboot. The next reboot you do yourself tries the new kernel once, as after a manual run.
- If the download, patching, the build or DKMS fails, the unit fails, the installed kernel image stays
  and the next timer run tries again.
- On a running usrkrnl the module selection is kept (read from `/proc/config.gz`, which Arch's config
  provides), so devices do not have to be plugged in during the update. New hardware still needs a manual
  `setup --reminimize`.

The following is an example for systemd. The wrapper logic and the unit syntax were tested; a complete
unattended build as this separate user **has not been tested yet**, so watch the first one.

Do the [manual installation](#install-usrkrnl-on-a-plain-arch-linux) first. Then create the user and its
own clone:

```sh
sudo useradd --system --create-home --home-dir /var/lib/usrkrnl-build --shell /usr/bin/nologin usrkrnl-build
echo 'usrkrnl-build ALL=(ALL:ALL) NOPASSWD: ALL' | sudo tee /etc/sudoers.d/20-usrkrnl-build
sudo chmod 440 /etc/sudoers.d/20-usrkrnl-build && sudo visudo -c
sudo -u usrkrnl-build -H git clone https://github.com/Lord3n20/usrsideos /var/lib/usrkrnl-build/usrsideos
```

`/usr/local/bin/usrkrnl-update` (`sudo chmod 755` it):

```sh
#!/bin/sh
# pull the repository and build usrkrnl only if KVER changed
set -eu
repo=${USRKRNL_REPO:-$HOME/usrsideos}
run=$(uname -r)
case $run in *-usr) ;; *) echo "running $run, not usrkrnl: nothing done"; exit 0 ;; esac
git -C "$repo" pull --ff-only --quiet
new=$(sed -n 's/^KVER=\([0-9.]*\).*/\1/p' "$repo/usrkrnl/setup")
[ -n "$new" ] || { echo "no KVER in $repo/usrkrnl/setup" >&2; exit 1; }
have=$(cat "${USRKRNL_VERSION:-/var/lib/usrkrnl/version}" 2>/dev/null || true)
if [ "$new" = "$have" ] || [ "$run" = "$new-usr" ]; then
	echo "Linux $new is already installed"
	exit 0
fi
exec "$repo/usrkrnl/setup" --bootnext
```

`/etc/systemd/system/usrkrnl-update.service`:

```ini
[Unit]
Description=Update usrkrnl if KVER was raised
Wants=network-online.target
After=network-online.target
# skipped on battery, the next timer run tries again
ConditionACPower=true

[Service]
Type=oneshot
User=usrkrnl-build
ExecStart=/usr/local/bin/usrkrnl-update
Nice=19
IOSchedulingClass=idle
```

`/etc/systemd/system/usrkrnl-update.timer` (daily, because a run without a new version takes seconds):

```ini
[Unit]
Description=Daily usrkrnl update check

[Timer]
OnCalendar=daily
Persistent=true
RandomizedDelaySec=1h

[Install]
WantedBy=timers.target
```

```sh
sudo systemctl daemon-reload
sudo systemctl enable --now usrkrnl-update.timer
sudo systemctl start usrkrnl-update.service      # test run
journalctl -u usrkrnl-update.service             # result; systemctl --failed shows failures
```

Nothing notifies you about a new or a failed build, so look at the journal now and then. The source trees
pile up in `/var/lib/usrkrnl-build/.local/src/usrkrnl`; keep the one of the running kernel (DKMS builds
against it) and delete older ones.

## Battery and performance

Measured expectations, not guarantees: BORE gives the most noticeable gain
(responsiveness under load). Native + ThinLTO add a few percent in kernel-heavy
workloads. `NO_HZ_IDLE` instead of `NO_HZ_FULL` saves a little overhead. Battery
life stays the same or gets slightly better. `HZ_1000` costs well under 1 %.

## Credits

- Linux kernel: Linus Torvalds and all contributors (GPL-2.0)
- BORE: Masahito Suzuki, packaged by CachyOS (Piotr Gorski, Peter Jung)
