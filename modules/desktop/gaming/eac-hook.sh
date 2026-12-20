#!/usr/bin/env bash
# Bootloader-time hook for the EAC setup. Invoked by
# boot.loader.grub.extraInstallCommands with four arguments:
#   $1 ESP                 (mountpoint of the EFI System Partition)
#   $2 GRUB_IMG            (path of the active grubx64.efi)
#   $3 CA                  (path of the CachyOS EAC CA, for signature checks)
#   $4 SBCTL_DIR           (sbctl's key directory)
#
# Phase A: sign the daily boot chain (grub image, daily kernels, netboot
#          EFIs), skipping anything that already verifies against the
#          CachyOS EAC CA — the EAC kernel must keep exactly one signature.
# Phase B: write the systemd-boot loader entry for the `eac` specialisation
#          and make sure the "CachyOS EAC" firmware entry exists.

set -euo pipefail

ESP="${1:?missing ESP argument}"
GRUB_IMG="${2:?missing grub image argument}"
CA="${3:?missing CA argument}"
SBCTL_DIR="${4:?missing sbctl dir argument}"
PARAMS="${5:?missing kernel params argument}"

# Skip anything that already verifies against the CachyOS CA.
signOne() {
    local f="$1"
    if sbverify --cert "$CA" "$f" >/dev/null 2>&1; then
        echo "sign-hook: skipping $f (already CachyOS-signed)"
        return 0
    fi
    sbctl sign -s "$f" || {
        echo "sign-hook: FAILED to sign $f" >&2
        echo "sign-hook: Secure Boot would refuse it. Fix before enabling Secure Boot." >&2
        exit 1
    }
    echo "sign-hook: signed $f"
}

if [ ! -f "$SBCTL_DIR/keys/db/db.pem" ]; then
    echo "sign-hook: no sbctl keys in $SBCTL_DIR, skipping"
    exit 0
fi

# --- Phase A: signing ---
[ -f "$GRUB_IMG" ] && signOne "$GRUB_IMG"
for k in "$ESP"/kernels/*-bzImage; do
    [ -e "$k" ] && signOne "$k"
done
for k in "$ESP"/netboot*.efi; do
    [ -e "$k" ] && signOne "$k"
done

# --- Phase B: EAC boot plumbing ---
# The system profile is already switched to the generation this rebuild
# installs, so readlink yields that generation's eac specialisation.
spec=$(readlink -f /nix/var/nix/profiles/system/specialisation/eac)
if [ ! -e "$spec/init" ]; then
    echo "sign-hook: no eac specialisation in profile, skipping loader entry"
    exit 0
fi

kernel=""
for k in "$ESP"/kernels/*cachyos-eac*bzImage; do
    [ -e "$k" ] && kernel="$k" && break
done
if [ -z "$kernel" ]; then
    echo "sign-hook: FAILED: no eac kernel in $ESP/kernels" >&2
    exit 1
fi
sbverify --cert "$CA" "$kernel" >/dev/null 2>&1 || {
    echo "sign-hook: FAILED: $kernel is not CachyOS-signed" >&2
    exit 1
}
initrd=""
for k in "$ESP"/kernels/*cachyos-eac*initrd; do
    [ -e "$k" ] && initrd="$k" && break
done

gen=$(basename "$(readlink /nix/var/nix/profiles/system)" | sed 's/^system-//;s/link$//')
mkdir -p "$ESP/loader/entries"
{
    printf '%s\n' \
        'title NixOS (eac)' \
        "version Generation $gen" \
        "linux ${kernel#"$ESP"}" \
        "initrd ${initrd#"$ESP"}" \
        "options init=$spec/init $PARAMS"
} > "$ESP/loader/entries/nixos-eac.conf"

# loader.conf: created once, never overwritten — timeout and default belong
# to you. timeout 0 boots straight into the entry; selection happens at the
# firmware level (F11 / BootNext), not here.
if [ ! -f "$ESP/loader/loader.conf" ]; then
    mkdir -p "$ESP/loader"
    printf '%s\n' 'timeout 0' 'default nixos-eac.conf' > "$ESP/loader/loader.conf"
fi

# Firmware entry: idempotent, self-heals after BIOS updates that drop NVRAM
# entries. --create-only never touches BootOrder.
if ! efibootmgr | grep -q 'CachyOS EAC'; then
    src=$(findmnt -no SOURCE "$ESP")
    disk="/dev/$(lsblk -no pkname "$src")"
    part=$(lsblk -no partn "$src")
    efibootmgr --create-only --disk "$disk" --part "$part" \
        --label 'CachyOS EAC' --loader '\EFI\cachyos-eac\systemd-bootx64.efi'
fi
num=$(efibootmgr | sed -n 's/^Boot\([0-9A-F]\{4\}\)\* CachyOS EAC.*/\1/p; s/^Boot\([0-9A-F]\{4\}\)  CachyOS EAC.*/\1/p' | head -n1)
if [ -n "$num" ]; then
    efibootmgr | grep -q "^Boot$num\*" || efibootmgr --quiet --bootnum "$num" --active
    order=$(efibootmgr | sed -n 's/^BootOrder: //p')
    case ",$order," in
        *",$num,"*) : ;;
        *) [ -n "$order" ] && efibootmgr --quiet --bootorder "$order,$num" ;;
    esac
fi