#!/usr/bin/with-contenv bashio
# EXPERIMENTELL: aktiviert I2C auf einem Raspberry Pi unter Home Assistant OS.
#
# Voraussetzungen:
#   - Protection Mode der App ist AUS, und full_access ist aktiv (siehe DOCS.md).
#     Ohne diese Rechte sind die Boot- und Overlay-Partition nicht sichtbar.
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

BOOT_DEV="$(blkid -L hassos-boot 2>/dev/null || true)"
OVERLAY_DEV="$(blkid -L hassos-overlay 2>/dev/null || true)"

if [ -z "${BOOT_DEV}" ] || [ -z "${OVERLAY_DEV}" ]; then
    bashio::log.warning "Boot- oder Overlay-Partition nicht gefunden. Ist Protection Mode aus und full_access aktiv?"
    exit 1
fi

MNT_BOOT=/mnt/hassos-boot
MNT_OVL=/mnt/hassos-overlay
mkdir -p "${MNT_BOOT}" "${MNT_OVL}"

if ! mount "${BOOT_DEV}" "${MNT_BOOT}"; then
    bashio::log.error "Boot-Partition ${BOOT_DEV} konnte nicht gemountet werden."
    exit 1
fi
if ! mount "${OVERLAY_DEV}" "${MNT_OVL}"; then
    bashio::log.error "Overlay-Partition ${OVERLAY_DEV} konnte nicht gemountet werden."
    umount "${MNT_BOOT}"
    exit 1
fi

changed=0

# 1) config.txt auf der Boot-Partition: I2C-Parameter eintragen (falls nicht vorhanden)
CFG="${MNT_BOOT}/config.txt"
for line in "dtparam=i2c_arm=on" "dtparam=i2c_vc=on"; do
    if ! grep -qx "${line}" "${CFG}" 2>/dev/null; then
        echo "${line}" >> "${CFG}"
        changed=1
    fi
done

# 2) Kernelmodul i2c-dev beim Booten laden (Overlay-Partition)
MODS="${MNT_OVL}/etc/modules-load.d/rpi-i2c.conf"
mkdir -p "$(dirname "${MODS}")"
if ! grep -qx "i2c-dev" "${MODS}" 2>/dev/null; then
    echo "i2c-dev" >> "${MODS}"
    changed=1
fi

sync
umount "${MNT_OVL}"
umount "${MNT_BOOT}"

if [ "${changed}" -eq 1 ]; then
    bashio::log.warning "I2C wurde konfiguriert. Host vollständig herunterfahren (Stromversorgung trennen) und neu starten."
else
    bashio::log.info "I2C war bereits konfiguriert. Ein Neustart des Hosts ist nötig, damit /dev/i2c-1 erscheint."
fi

# Nicht 0: Der Neustart fehlt noch, daher gilt I2C in dieser Sitzung als nicht aktiv.
exit 1
