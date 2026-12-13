#!/usr/bin/with-contenv bashio
# Startskript der App: liest die Optionen, prüft I2C und MQTT, startet das Python-Programm.

export ROOM="$(bashio::config 'room')"
export SENSOR_NAME="$(bashio::config 'sensor_name')"
export SENSOR_ID="$(bashio::config 'sensor_id')"
export INTERVAL_SECONDS="$(bashio::config 'interval_seconds')"
export I2C_ADDRESS="$(bashio::config 'i2c_address')"
export LOG_LEVEL="$(bashio::config 'log_level')"
export BLINKA_FORCEBOARD=RASPBERRY_PI_4B
export BLINKA_FORCECHIP=BCM2XXX

# Optional: I2C beim Start aktivieren (experimentell, siehe DOCS.md)
if bashio::config.true 'enable_i2c_on_boot'; then
    /enable_i2c.sh || bashio::log.warning "I2C-Aktivierung hat nicht geklappt, siehe Log oben."
fi

if [ ! -e /dev/i2c-1 ]; then
    bashio::log.fatal "/dev/i2c-1 fehlt. I2C ist auf dem Host nicht aktiv oder die App hat das Gerät nicht bekommen."
    bashio::log.fatal "Siehe DOCS.md, Abschnitt I2C. Nach einer Änderung am Host ist meist ein Neustart nötig."
    exit 1
fi

# MQTT: zuerst die Optionen der App, sonst der MQTT-Dienst von Home Assistant
if bashio::config.has_value 'mqtt_host'; then
    export MQTT_HOST="$(bashio::config 'mqtt_host')"
    export MQTT_PORT="$(bashio::config 'mqtt_port')"
    export MQTT_USERNAME="$(bashio::config 'mqtt_username')"
    export MQTT_PASSWORD="$(bashio::config 'mqtt_password')"
    bashio::log.info "MQTT-Broker aus den App-Optionen: ${MQTT_HOST}:${MQTT_PORT}"
elif bashio::services.available 'mqtt'; then
    export MQTT_HOST="$(bashio::services mqtt 'host')"
    export MQTT_PORT="$(bashio::services mqtt 'port')"
    export MQTT_USERNAME="$(bashio::services mqtt 'username')"
    export MQTT_PASSWORD="$(bashio::services mqtt 'password')"
    bashio::log.info "MQTT-Broker aus dem Home-Assistant-Dienst: ${MQTT_HOST}:${MQTT_PORT}"
else
    bashio::log.fatal "Kein MQTT-Broker gefunden. MQTT-Dienst installieren oder mqtt_host in den Optionen setzen."
    exit 1
fi

bashio::log.info "Starte BME280-Sensor '${SENSOR_NAME}' (Raum: ${ROOM})"
exec python3 -u /app/main.py
