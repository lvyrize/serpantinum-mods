#!/usr/bin/env bash
# Show "Arch Linux" instead of "CachyOS" around the system.
#
#   sudo ~/.local/share/arch-rebrand/arch-rebrand.sh           apply everything
#   sudo ~/.local/share/arch-rebrand/arch-rebrand.sh --undo    put CachyOS back
#
# What it changes (originals saved as *.cachyos-orig next to each file):
#   /etc/os-release      NAME / PRETTY_NAME / LOGO / URLs -> Arch.
#                        ID=cachyos is KEPT so CachyOS tools, mirrors, kernel
#                        manager and updates keep working.
#   /etc/lsb-release     DISTRIB_DESCRIPTION -> "Arch Linux"
#   /boot/limine.conf    boot menu entry title -> "Arch Linux"
#   /etc/default/limine  TARGET_OS_NAME="Arch Linux" so kernel updates keep using that entry
#   Plymouth             new "arch" boot splash (CachyOS spinner + Arch watermark),
#                        rebuilds initramfs once
#   pacman hook          re-applies os-release/lsb-release when packages overwrite them
#
# Not touched: the kernel package name (linux-cachyos), CachyOS repos and apps.
set -euo pipefail

HERE="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
HOOK=/etc/pacman.d/hooks/zz-arch-rebrand.hook
THEMES=/usr/share/plymouth/themes
LIMINE=/boot/limine.conf

[[ $EUID -eq 0 ]] || { echo "Run with sudo."; exit 1; }

backup() { [[ -e $1 && ! -e $1.cachyos-orig ]] && cp -a "$1" "$1.cachyos-orig" || true; }
say() { printf '\e[38;2;232;201;160m==>\e[0m %s\n' "$*"; }

set_kv() {  # set_kv file KEY value   (value written verbatim)
    local f=$1 k=$2 v=$3
    if grep -q "^$k=" "$f"; then sed -i "s|^$k=.*|$k=$v|" "$f"; else echo "$k=$v" >>"$f"; fi
}

text_files() {
    backup /etc/os-release
    # /etc/os-release may be a symlink into /usr/lib; make it a real file so
    # package updates of /usr/lib/os-release do not undo this.
    if [[ -L /etc/os-release ]]; then cp --remove-destination "$(readlink -f /etc/os-release)" /etc/os-release; fi
    set_kv /etc/os-release NAME '"Arch Linux"'
    set_kv /etc/os-release PRETTY_NAME '"Arch Linux"'
    set_kv /etc/os-release LOGO 'archlinux-logo'
    set_kv /etc/os-release HOME_URL '"https://archlinux.org/"'
    set_kv /etc/os-release DOCUMENTATION_URL '"https://wiki.archlinux.org/"'
    set_kv /etc/os-release SUPPORT_URL '"https://bbs.archlinux.org/"'
    set_kv /etc/os-release BUG_REPORT_URL '"https://gitlab.archlinux.org/groups/archlinux/-/issues"'

    if [[ -f /etc/lsb-release ]]; then
        backup /etc/lsb-release
        set_kv /etc/lsb-release DISTRIB_DESCRIPTION '"Arch Linux"'
    fi
}

if [[ ${1:-} == --hook ]]; then text_files; exit 0; fi

if [[ ${1:-} == --undo ]]; then
    for f in /etc/os-release /etc/lsb-release "$LIMINE" /etc/default/limine; do
        [[ -e $f.cachyos-orig ]] && { mv "$f.cachyos-orig" "$f"; say "restored $f"; }
    done
    rm -f "$HOOK"
    if [[ $(plymouth-set-default-theme) == arch ]]; then
        say "switching boot splash back to cachyos (rebuilding initramfs)"
        plymouth-set-default-theme -R cachyos
    fi
    rm -rf "$THEMES/arch"
    say "done. Reboot to see the boot menu/splash change."
    exit 0
fi

say "os-release / lsb-release"
text_files
grep -E '^(NAME|PRETTY_NAME|ID|LOGO)=' /etc/os-release | sed 's/^/    /'

say "pacman hook ($HOOK)"
mkdir -p "$(dirname "$HOOK")"
cat >"$HOOK" <<EOF
# Runs after CachyOS's own os-release.hook / lsb-release.hook (alphabetical order),
# which rewrite the files back to CachyOS when these packages update.
[Trigger]
Operation = Install
Operation = Upgrade
Type = Package
Target = filesystem
Target = lsb-release
Target = cachyos-hooks

[Action]
Description = Keeping Arch branding...
When = PostTransaction
Exec = $HERE/arch-rebrand.sh --hook
EOF

if [[ -f $LIMINE ]]; then
    say "limine boot menu"
    backup "$LIMINE"
    # top-level entries look like "/CachyOS" or "/+CachyOS"; kernel sub-entries (//...) are left alone
    sed -i -E 's#^(\s*/\+?)CachyOS( Linux)?\s*$#\1Arch Linux#' "$LIMINE"
    sed -i -E 's#^(\s*interface_branding:.*)CachyOS#\1Arch Linux#I' "$LIMINE"
    grep -nE '^\s*/[^/]|interface_branding' "$LIMINE" | sed 's/^/    /' || true
    if grep -qE '^\s*/\+?Arch Linux\s*$' "$LIMINE"; then
        if [[ -f /etc/default/limine ]]; then
            backup /etc/default/limine
            set_kv /etc/default/limine TARGET_OS_NAME '"Arch Linux"'
        fi
    else
        echo "    !! could not find a /CachyOS entry to rename; boot menu left as is"
    fi
else
    say "no $LIMINE found, skipping boot menu"
fi

say "plymouth boot splash"
if [[ -d $THEMES/cachyos ]]; then
    rm -rf "$THEMES/arch"
    cp -a "$THEMES/cachyos" "$THEMES/arch"
    mv "$THEMES/arch/cachyos.plymouth" "$THEMES/arch/arch.plymouth"
    sed -i -e 's|^Name=.*|Name=Arch|' \
           -e 's|^Description=.*|Description=Spinner with Arch Linux watermark|' \
           -e 's|themes//*cachyos|themes/arch|' "$THEMES/arch/arch.plymouth"
    install -m644 "$HERE/watermark.png" "$THEMES/arch/watermark.png"
    if [[ $(plymouth-set-default-theme) != arch ]]; then
        say "rebuilding initramfs for the new splash (takes a minute)"
        plymouth-set-default-theme -R arch
    fi
else
    say "cachyos plymouth theme not found, skipping splash"
fi

say "done. Open a new terminal (hostnamectl / fastfetch) and reboot to see boot menu + splash."
