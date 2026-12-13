"""BME280 per I2C auslesen und per MQTT (mit Home Assistant MQTT Discovery) senden."""

import json
import logging
import os
import signal
import time

import adafruit_bme280.basic as adafruit_bme280
import board
import numpy as np
import paho.mqtt.client as mqtt


def env(name, default=None):
    value = os.environ.get(name)
    return value if value not in (None, "") else default


ROOM = env("ROOM", "unbekannt")
SENSOR_NAME = env("SENSOR_NAME", "BME280 Umweltsensor")
SENSOR_ID = env("SENSOR_ID", "bme280")
INTERVAL = int(env("INTERVAL_SECONDS", "30"))
I2C_ADDRESS = int(env("I2C_ADDRESS", "0x76"), 0)
SAMPLES = int(env("SAMPLES_PER_CYCLE", "5"))  # Messungen pro Zyklus, Median wird gesendet
LOG_LEVEL = env("LOG_LEVEL", "info").upper()

MQTT_HOST = env("MQTT_HOST", "core-mosquitto")
MQTT_PORT = int(env("MQTT_PORT", "1883"))
MQTT_USERNAME = env("MQTT_USERNAME")
MQTT_PASSWORD = env("MQTT_PASSWORD")
DISCOVERY_PREFIX = env("DISCOVERY_PREFIX", "homeassistant")

BASE_TOPIC = f"bme280/{SENSOR_ID}"
STATE_TOPIC = f"{BASE_TOPIC}/state"
AVAIL_TOPIC = f"{BASE_TOPIC}/availability"

log = logging.getLogger("bme280_mqtt")
running = True


def _stop(*_):
    global running
    running = False


signal.signal(signal.SIGTERM, _stop)
signal.signal(signal.SIGINT, _stop)


def discovery_messages():
    """MQTT-Discovery-Nachrichten: legen Gerät und Entitäten in Home Assistant an."""
    topic = f"{DISCOVERY_PREFIX}/device/{SENSOR_ID}/config"
    payload = {
        "device": {
            "identifiers": SENSOR_ID,
            "name": SENSOR_NAME,
            "manufacturer": "Bosch",
            "model": "BME280",
            "sw_version": "0.1.0",
            "serial_number": SENSOR_ID,
            "hw_version": "1.0",
            "suggested_area": ROOM
        },
        "origin": {
            "name": SENSOR_NAME,
            "sw_version": "1.0",
            "support_url": "https://beerwerth.com/"
        },
        "components": {
            f"{SENSOR_ID}_1_temperature": {
                "name": "Temperatur",
                "platform": "sensor",
                "state_class": "measurement",
                "device_class":"temperature",
                "icon": "mdi:thermometer",
                "unit_of_measurement":"°C",
                "suggested_display_precision": 1,
                "value_template":"{{ value_json.temperature }}",
                "unique_id":f"{SENSOR_ID}_1_temperature"
            },
            f"{SENSOR_ID}_2_humidity": {
                "name": "Luftfeuchtigkeit",
                "platform": "sensor",
                "state_class": "measurement",
                "device_class":"humidity",
                "icon": "mdi:water-percent",
                "unit_of_measurement":"%",
                "suggested_display_precision": 0,
                "value_template":"{{ value_json.humidity }}",
                "unique_id":f"{SENSOR_ID}_2_humidity"
            },
            f"{SENSOR_ID}_3_pressure": {
                "name": "Luftdruck",
                "platform": "sensor",
                "state_class": "measurement",
                "device_class":"atmospheric_pressure",
                "icon": "mdi:gauge",
                "unit_of_measurement":"mbar",
                "suggested_display_precision": 0,
                "value_template":"{{ value_json.pressure }}",
                "unique_id":f"{SENSOR_ID}_3_pressure"
            },
            f"{SENSOR_ID}_4_dewpoint": {
                "name": "Taupunkt",
                "platform": "sensor",
                "state_class": "measurement",
                "device_class":"temperature",
                "icon": "mdi:thermometer-water",
                "unit_of_measurement":"°C",
                "suggested_display_precision": 1,
                "value_template":"{{ value_json.dewpoint }}",
                "unique_id":f"{SENSOR_ID}_4_dewpoint"
            },
            f"{SENSOR_ID}_5_cpu_temperature": {
                "name": "CPU Temperatur",
                "platform": "sensor",
                "state_class": "measurement",
                "device_class":"temperature",
                "icon": "mdi:thermometer-high",
                "unit_of_measurement":"°C",
                "suggested_display_precision": 1,
                "value_template":"{{ value_json.cpu_temperature }}",
                "unique_id":f"{SENSOR_ID}_5_cpu_temperature"
            }
        },
        "state_topic": STATE_TOPIC,
        "qos": 0
        }
        
    return topic, payload

def saettigungsdampfdruck(T):
    a = 7.5
    b = 237.3

    return 6.1078*10**(a*T/(b+T))

def dampfdruck(relativeHum, T):
    return relativeHum/100.0*saettigungsdampfdruck(T)

def taupunkt(relativeHum, T):
    a = 7.5
    b = 237.3

    v = np.log10(dampfdruck(relativeHum, T)/6.1078)
    return b*v/(a-v)

def getcputemp():
    f = open("/sys/class/thermal/thermal_zone0/temp")
    temp = f.read()
    temp = float(temp)/1000.0
    f.close()
    return temp

def open_sensor():
    """Öffnet den Sensor über den I2C-Bus (board.SCL/SDA, Bus 1 auf dem Raspberry Pi)."""
    i2c = board.I2C()
    return adafruit_bme280.Adafruit_BME280_I2C(i2c, address=I2C_ADDRESS)

def read_smoothed(sensor):
    """Mehrere Messungen nehmen und den Median senden, das glättet Ausreißer."""
    temps, hums, press, cputemp = [], [], [], []
    for _ in range(SAMPLES):
        temps.append(sensor.temperature)
        hums.append(sensor.relative_humidity)
        press.append(sensor.pressure)
        cputemp.append(getcputemp())
        time.sleep(1)
    temperature = float(np.median(temps))
    humidity = float(np.median(hums))
    pressure = float(np.median(press))
    dewpoint =  taupunkt(humidity, temperature)
    cputemp = float(np.median(cputemp))
    return {
        "temperature": temperature,
        "humidity": humidity,
        "pressure": pressure,
        "dewpoint": dewpoint,
        "cpu_temperature": cputemp
    }

def on_connect(client, userdata, flags, reason_code, properties):
    if reason_code.is_failure:
        log.error("MQTT-Verbindung fehlgeschlagen: %s", reason_code)
        return
    log.info("Mit MQTT-Broker verbunden (%s:%s)", MQTT_HOST, MQTT_PORT)
    client.publish(AVAIL_TOPIC, "online", retain=True)
    topic, payload = discovery_messages()
    client.publish(topic, json.dumps(payload), retain=True)


def make_client():
    client = mqtt.Client(
        mqtt.CallbackAPIVersion.VERSION2,
        client_id=f"bme280-{SENSOR_NAME}",
    )
    if MQTT_USERNAME:
        client.username_pw_set(MQTT_USERNAME, MQTT_PASSWORD or None)
    # Last Will: bei unerwartetem Verbindungsabbruch wird der Sensor als offline markiert
    client.will_set(AVAIL_TOPIC, "offline", retain=True)
    client.reconnect_delay_set(min_delay=1, max_delay=60)
    client.on_connect = on_connect
    return client


def main():
    logging.basicConfig(
        level=getattr(logging, LOG_LEVEL, logging.INFO),
        format="%(asctime)s %(levelname)s %(message)s",
    )
    log.info("Sensor '%s' im Raum '%s', Intervall %s s", SENSOR_NAME, ROOM, INTERVAL)

    client = make_client()
    client.connect_async(MQTT_HOST, MQTT_PORT, keepalive=60)
    client.loop_start()

    sensor = None
    while running:
        try:
            if sensor is None:
                sensor = open_sensor()
                log.info("BME280 unter I2C-Adresse 0x%02X gefunden", I2C_ADDRESS)
            data = read_smoothed(sensor)
            client.publish(STATE_TOPIC, json.dumps(data))
            log.debug("Gesendet: %s", data)
        except Exception as exc:  # Sensor kann kurzzeitig ausfallen, dann neu öffnen
            log.error("Sensorfehler: %s", exc)
            sensor = None

        # Restzeit bis zum nächsten Zyklus, in 1-s-Schritten, damit SIGTERM sofort wirkt
        for _ in range(INTERVAL):
            if not running:
                break
            time.sleep(1)

    log.info("Beende, setze Status auf offline")
    client.publish(AVAIL_TOPIC, "offline", retain=True)
    client.loop_stop()
    client.disconnect()


if __name__ == "__main__":
    main()
