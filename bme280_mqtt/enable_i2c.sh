#!/usr/bin/with-contenv bashio
# EXPERIMENTELL: aktiviert I2C auf einem Raspberry Pi unter Home Assistant OS.
#
# Voraussetzungen:
#   - Protection Mode der App ist AUS und full_access ist aktiv (siehe DOCS.md).
#   - Nach dem Schreiben ist ein kompletter Neustart des Hosts nötig.
#
# Die Befehle stammen aus Community-Anleitungen und dem HassOS-I2C-Configurator.
# Vor dem Einsatz gegen die offizielle Anleitung prüfen:
# https://github.com/home-assistant/home-assistant.io (source/_includes/common-tasks/enable_i2c.md)

set -u

if [ -e /dev/i2c-1 ]; then
    bashio::log.info "I2C ist bereits aktiv (/dev/i2c-1 vorhanden)."
    exit 0
fi

# Diagnose: zeigt, ob die App wirklich Vollzugriff hat und welche Geräte sichtbar sind.
diagnose() {
    bashio::log.info "Diagnose: Capabilities: $(grep CapEff /proc/self/status 2>/dev/null)"
    bashio::log.info "Diagnose: Partitionen laut /proc/partitions:"
    while read -r line; do
        bashio::log.info "  ${line}"
    done < <(cat /proc/partitions 2>/dev/null)
    bashio::log.info "Diagnose: /dev/disk/by-label: $(ls /dev/disk/by-label 2>&1 | tr '\n' ' ')"
    bashio::log.info "Diagnose: blkid: $(blkid 2>&1 | tr '\n' ' ')"
}

# Sucht ein Partitions-Gerät: erst per Label, dann über feste Fallback-Pfade.
find_partition() {
    local label="$1"
    shift
    local dev
    dev="$(blkid -L "${label}" 2>/dev/null || true)"
    if [ -n "${dev}" ] && [ -b "${dev}" ]; then
        echo "${dev}"
        return 0
    fi
    if [ -b "/dev/disk/by-label/${label}" ]; then
        echo "/dev/disk/by-label/${label}"
        return 0
    fi
    for dev in "$@"; do
        if [ -b "${dev}" ]; then
            echo "${dev}"
            return 0
        fi
    done
    return 1
}

MNT_BOOT=/mnt/hassos-boot
MNT_OVL=/mnt/hassos-overlay
mkdir -p "${MNT_BOOT}" "${MNT_OVL}"

# Boot-Partition (FAT). Fallbacks: SD-Karte, NVMe, USB/SATA.
BOOT_DEV="$(find_partition hassos-boot /dev/mmcblk0p1 /dev/nvme0n1p1 /dev/sda1 || true)"
if [ -z "${BOOT_DEV}" ]; then
    bashio::log.warning "Boot-Partition nicht gefunden. Protection Mode aus und full_access aktiv?"
    diagnose
    exit 1
fi

if ! mount "${BOOT_DEV}" "${MNT_BOOT}"; then
    bashio::log.error "Boot-Partition ${BOOT_DEV} konnte nicht gemountet werden."
    diagnose
    exit 1
fi

# Plausibilitätsprüfung: Es muss wirklich die Raspberry-Pi-Boot-Partition sein.
if [ ! -f "${MNT_BOOT}/config.txt" ] && [ ! -f "${MNT_BOOT}/cmdline.txt" ]; then
    bashio::log.error "${BOOT_DEV} ist keine Boot-Partition (config.txt/cmdline.txt fehlen)."
    umount "${MNT_BOOT}"
    diagnose
    exit 1
fi

changed=0

# 1) config.txt: I2C-Parameter eintragen (falls nicht vorhanden)
CFG="${MNT_BOOT}/config.txt"
for line in "dtparam=i2c_arm=on" "dtparam=i2c_vc=on"; do
    if ! grep -qx "${line}" "${CFG}" 2>/dev/null; then
        echo "${line}" >> "${CFG}"
        changed=1
    fi
done

# 2) Overlay-Partition (optional): i2c-dev beim Booten laden
OVERLAY_DEV="$(find_partition hassos-overlay || true)"
if [ -n "${OVERLAY_DEV}" ] && mount "${OVERLAY_DEV}" "${MNT_OVL}"; then
    MODS="${MNT_OVL}/etc/modules-load.d/rpi-i2c.conf"
    mkdir -p "$(dirname "${MODS}")"
    if ! grep -qx "i2c-dev" "${MODS}" 2>/dev/null; then
        echo "i2c-dev" >> "${MODS}"
        changed=1
    fi
    sync
    umount "${MNT_OVL}"
else
    bashio::log.warning "Overlay-Partition nicht gefunden. Das Modul i2c-dev wird nicht eingetragen."
    diagnose
fi

sync
umount "${MNT_BOOT}"

if [ "${changed}" -eq 1 ]; then
    bashio::log.warning "I2C wurde konfiguriert. Host vollständig herunterfahren (Stromversorgung trennen) und neu starten."
else
    bashio::log.info "I2C war bereits konfiguriert. Ein Neustart des Hosts ist nötig, damit /dev/i2c-1 erscheint."
fi

# Nicht 0: Der Neustart fehlt noch, daher gilt I2C in dieser Sitzung als nicht aktiv.
exit 1
