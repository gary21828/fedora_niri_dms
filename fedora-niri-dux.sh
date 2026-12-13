#!/usr/bin/env bash
# Based on https://dev.to/pizidavi/minimal-fedora-install-with-niri-dankmaterialshell-34md
# Run from a local login after Fedora Everything minimal installation.
set -Eeuo pipefail
die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
usage() {
    cat <<'HELP'
bash fedora-niri-dux.sh [options]
Default: upgrade Fedora, install firmware, networking, Mesa, audio, Bluetooth,
portals, GNOME Keyring, Nautilus and DuxShell with Niri, Alacritty and Dux
Greeter. Uses the upstream installer and its third-party repositories.
Selects graphical boot. No partitioning, automatic reboot or PAM edits.
  --fusion     Enable RPM Fusion free and nonfree
  --daily      Add Flatpak, user Flathub, Sushi, Seahorse and GNOME Disks
  --print      Install and enable CUPS
  --hp         Include printing and HP drivers
  --dev        Add the tutorial's development tools
  --wizard     Choose options interactively (select Niri, Alacritty, Dux Greeter)
  --check      Read-only checks, also useful after reboot
  --help       Show this message
HELP
}
fusion=0 daily=0 printing=0 hp=0 dev=0 wizard=0 check=0
for arg in "$@"; do
    case $arg in
        --fusion) fusion=1 ;;
        --daily) daily=1 ;;
        --print) printing=1 ;;
        --hp) printing=1; hp=1 ;;
        --dev) dev=1 ;;
        --wizard) wizard=1 ;;
        --check) check=1 ;;
        -h|--help) usage; exit 0 ;;
        *) die "Unknown option $arg. See --help." ;;
    esac
done

verify() {
    local cmd
    for cmd in niri niri-session alacritty greetd xwayland-satellite; do
        command -v "$cmd" >/dev/null || die "Missing $cmd"
    done
    command -v dms >/dev/null || command -v dux >/dev/null || die "Missing DuxShell CLI"
    [[ -s /usr/share/wayland-sessions/niri.desktop ]] || die "Missing Niri session"
    [[ -s $config ]] || die "Missing $config"
    niri validate --config "$config" || die "Invalid Niri configuration"
    systemctl is-enabled --quiet greetd.service || die "greetd is disabled. Check the Dux Greeter setup."
}
export PATH="$HOME/.local/bin:$PATH"
config="${XDG_CONFIG_HOME:-$HOME/.config}/niri/config.kdl"
if (( check )); then
    verify
    [[ $(systemctl get-default) == graphical.target ]] || die "Graphical boot is disabled"
    systemctl is-active greetd.service || echo 'Check greetd with journalctl -b -u greetd'
    nmcli device status || echo 'Check NetworkManager'
    wpctl status || echo 'Check PipeWire and WirePlumber in your graphical session'
    exit 0
fi
(( EUID != 0 )) || die "Run as your normal user without sudo."
# shellcheck disable=SC1091
source /etc/os-release
if [[ ${ID:-} != fedora || ! ${VERSION_ID:-} =~ ^[0-9]+$ ]] || (( VERSION_ID < 43 )); then
    die "Requires Fedora Linux 43+ with DNF."
fi
[[ ! -e /run/ostree-booted ]] || die "Atomic Fedora is unsupported."
[[ -z ${SSH_CONNECTION:-} && -z ${WAYLAND_DISPLAY:-} && -z ${DISPLAY:-} ]] ||
    die "Use a local text console."
for cmd in sudo dnf systemctl; do command -v "$cmd" >/dev/null || die "Missing $cmd"; done
for dm in gdm sddm lightdm ly; do
    if systemctl is-enabled --quiet "$dm.service"; then
        die "$dm is enabled. This installer targets a minimal system without another display manager."
    fi
done
# SHA-256 of the compressed release assets, checked against GitHub release metadata.
release=v2.1.2
case $(uname -m) in
    x86_64) arch=amd64; digest=568f88302416426c0be0e4dc3b02336058548d0ecd44106be3eb33c017b0122f ;;
    aarch64) arch=arm64; digest=53a8a3cfbac0c2c2d1e9b01526f18a45d460e7165517c52fd4c27eccd257f083 ;;
    *) die "Dux installer requires x86_64 or aarch64." ;;
esac
trap 'printf "Stopped at line %s. Review the error before rebooting.\\n" "$LINENO" >&2' ERR
sudo -v
dnf_run() { sudo dnf -y --setopt=max_parallel_downloads=10 "$@"; }
dnf_run upgrade --refresh
if (( fusion )); then
    dnf_run install "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$VERSION_ID.noarch.rpm" \
        "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$VERSION_ID.noarch.rpm"
fi
packages=(/usr/bin/curl gzip dnf5-plugins which wget pciutils usbutils linux-firmware
    xdg-user-dirs xdg-utils NetworkManager NetworkManager-wifi NetworkManager-tui
    mesa-dri-drivers mesa-vulkan-drivers mesa-libGL xwayland-satellite
    xdg-desktop-portal xdg-desktop-portal-gnome xdg-desktop-portal-gtk
    gnome-keyring gnome-keyring-pam polkit pipewire pipewire-pulseaudio
    pipewire-alsa wireplumber alsa-sof-firmware bluez brightnessctl nautilus gvfs)
if (( daily )); then packages+=(flatpak sushi seahorse gnome-disk-utility); fi
if (( printing )); then packages+=(cups cups-pk-helper); fi
if (( hp )); then packages+=(hplip); fi
if (( dev )); then packages+=(plocate autoconf bison re2c libxml2-devel sqlite-devel
    oniguruma-devel libcurl-devel gd-devel libpq-devel libzip-devel); fi
dnf_run install "${packages[@]}"
xdg-user-dirs-update
if (( daily )); then
    flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
fi
if systemctl is-active --quiet systemd-networkd || systemctl is-enabled --quiet systemd-networkd; then
    echo 'Leaving systemd-networkd in control of networking.'
else
    sudo systemctl enable --now NetworkManager.service
fi
sudo systemctl enable bluetooth.service
if (( printing )); then sudo systemctl enable --now cups.service; fi

tmp=$(mktemp -d)
trap 'rm -f -- "$tmp/dux.gz" "$tmp/duxinstall"; rmdir "$tmp"' EXIT
curl --proto '=https' --proto-redir '=https' -fsSL --retry 3 \
    "https://github.com/duxlabs-dev/dux-shell/releases/download/$release/duxinstall-$arch.gz" -o "$tmp/dux.gz"
printf '%s  %s\n' "$digest" "$tmp/dux.gz" | sha256sum --check -
gzip -dc "$tmp/dux.gz" > "$tmp/duxinstall"
chmod 700 "$tmp/duxinstall"
if [[ -f $config ]]; then
    backup=$(mktemp "$config.before-dux.XXXXXXXX")
    cp -- "$config" "$backup"
    printf 'Saved existing Niri configuration to %s\n' "$backup"
fi
args=(--compositor niri --term alacritty --dux-greeter --privesc sudo --yes)
if (( wizard )); then
    echo 'Choose Niri, Alacritty and Dux Greeter. Defer reboot until this script finishes.'
    args=()
fi
sudo -v
"$tmp/duxinstall" "${args[@]}"
verify
sudo test -s /etc/greetd/config.toml || die "Missing greetd configuration."
sudo systemctl set-default graphical.target
echo 'Setup finished. Reboot when ready, sign in to Niri and run this script with --check.'
echo 'If login fails, use Ctrl+Alt+F3 and inspect journalctl -b -u greetd.'
