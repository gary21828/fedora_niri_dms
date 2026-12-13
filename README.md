# Fedora Minimal with Niri and Dux Modular Shell

[**fedora-niri-dux.sh**](fedora-niri-dux.sh) sets up Niri, DuxShell (formerly DankMaterialShell), Alacritty and Dux Greeter on a fresh Fedora Minimal installation. It uses the [upstream Dux installer v2.1.2](https://github.com/duxlabs-dev/dux-shell/releases/tag/v2.1.2) and verifies the compressed installer against a pinned SHA-256 checksum.

## Before you start

- Use DNF-based Fedora 43 or newer on x86_64 or aarch64. Atomic Fedora is unsupported.
- Sign in at a local text console with internet access and a regular account that can use `sudo`. The script refuses SSH and graphical sessions.
- Start without another display manager enabled. Back up existing desktop settings. The script saves a copy of an existing Niri configuration before running the upstream installer.

The script upgrades Fedora and installs firmware, Mesa graphics, XWayland Satellite, NetworkManager, Bluetooth, PipeWire, WirePlumber, desktop portals, GNOME Keyring and Nautilus. The upstream installer uses third-party repositories. The default installation automatically confirms package and installer prompts.

## Install

Download the script and review it before running it as your regular user.

```bash
curl -fL https://raw.githubusercontent.com/gary21828/fedora_niri_dms/main/fedora-niri-dux.sh -o fedora-niri-dux.sh
cat fedora-niri-dux.sh
bash fedora-niri-dux.sh
```

For a desktop with Flatpak, RPM Fusion and printer support, use this command in place of the last line above.

```bash
bash fedora-niri-dux.sh --daily --fusion --print
```

| Option | Effect |
| --- | --- |
| `--daily` | Install Flatpak, user-level Flathub, Sushi, Seahorse and GNOME Disks |
| `--fusion` | Enable RPM Fusion free and nonfree repositories |
| `--print` | Install and start CUPS with its PolicyKit helper |
| `--hp` | Include printing support and HP drivers |
| `--dev` | Install development utilities and libraries |
| `--wizard` | Open the interactive installer. Select Niri, Alacritty and Dux Greeter so the final checks pass |
| `--check` | Run read-only diagnostics without installing packages |
| `--help` | Show usage |

Enabling RPM Fusion alone does not install proprietary NVIDIA drivers. The script leaves fingerprint enrollment and hardware-specific driver selection to you.

## First boot and recovery

Wait for the script to report success before rebooting. It validates the Niri configuration, checks greetd and sets the graphical boot target. After signing in to Niri, run this from the download directory.

```bash
bash fedora-niri-dux.sh --check
```

If the greeter fails, press **Ctrl + Alt + F3**, sign in and inspect the session configuration and boot logs.

```bash
niri validate
systemctl get-default
systemctl status greetd.service
journalctl -b -u greetd.service --no-pager
```

If a previous Niri configuration existed, look for `config.kdl.before-dux.*` in `~/.config/niri/` or your custom XDG configuration directory. Review the backup before restoring it.

## Testing and reference

Bash syntax, ShellCheck and simulated installation and failure paths passed. A full Fedora installation and graphical login remain unverified.

Adapted from [Pizidavi’s Fedora Minimal and DuxShell guide](https://dev.to/pizidavi/minimal-fedora-install-with-niri-dankmaterialshell-34md).
