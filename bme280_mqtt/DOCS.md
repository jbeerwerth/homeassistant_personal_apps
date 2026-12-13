# BME280 MQTT

Reads a BME280 sensor over I2C and publishes temperature, humidity and pressure via MQTT. The entities are created automatically in Home Assistant through **MQTT Discovery**.

## Installation

1. Copy the `bme280_mqtt/` folder to the app folder (`/addons/bme280_mqtt/`), or add the repository to Home Assistant.
2. Install the **MQTT service** (for example the Mosquitto app), if you don't have it yet.
3. Install the app. The base image and the Python packages (`adafruit-circuitpython-bme280`, `adafruit-blinka`, `paho-mqtt`, `numpy`) are installed automatically during the build.
4. Set the options (see below) and start the app.

## Options

| Option | Description |
|---|---|
| `room` | Room of the sensor, e.g. `Living room`. Used as device name and area. |
| `sensor_name` | Human readable name of the sensor. |
| `sensor_id` | Unique name, only `a-z`, `0-9` and `_`. Example: `bme280_living_room`. Determines topics and entity IDs. Must be unique per sensor. |
| `interval_seconds` | Time between two measurements (5 to 3600). |
| `i2c_address` | `0x76` or `0x77`, depending on how the SDO pin is wired. |
| `blinka_board` | The currently useed Rapsberrypi version for example `RASPBERRY_PI_5`, `RASPBERRY_PI_4B` or `RASPBERRY_PI_4B`. |
| `blinka_chip` | The chipset used, mostly `BCM2XXX`. |
| `mqtt_host`, `mqtt_port`, `mqtt_username`, `mqtt_password` | Leave empty to use the credentials of the Home Assistant MQTT service. |
| `log_level` | `debug`, `info`, `warning` or `error`. |

### MQTT topics

- State: `bme280/<sensor_name>/state` (JSON with `temperature`, `humidity`, `pressure`)
- Availability: `bme280/<sensor_name>/availability` (`online` / `offline`, with Last Will)
- Discovery: `homeassistant/sensor/<sensor_name>/<temperature|humidity|pressure>/config`

For a second sensor, install the app a second time with its own `sensor_name`. Each device then shows its room as its area.

## I2C

### Device access (`devices`)

The app receives only `/dev/i2c-1` through `config.yaml`. This is enough for the Raspberry Pi (bus 1) and works with Protection Mode enabled. Other buses must be added to `config.yaml`. Changes to `devices` take effect only after you **uninstall and reinstall** the app. A simple rebuild is not enough.

### Enabling I2C on HAOS

You need to add the lines:
```
dtparam=i2c_arm=on
dtparam=i2c_vc=on
```
to the `/boot/config.txt´ on the hassos-boot partition. Please mount the install media on a different machine or use the root teminal (not the SSH App).

Furthermore the option
```
i2c-dev
```
needs to be set in the to be created configuration file `/etc/modules-load.d/rpi-i2c.conf`. Do not forget to reboot afterwards.

### Verification

After the restart, `/dev/i2c-1` must exist. The app checks this at startup and stops with a message otherwise.

## Troubleshooting

- **`/dev/i2c-1 missing`**: I2C is not active on the host. Apply the steps above manually, then restart the host.
- **`Sensor error` in the log**: Check the wiring (SDA, SCL, 3.3 V, GND). Check the I2C address (`0x76` or `0x77`).
- **Blinka does not detect the platform**: Set the blinka_board and blinka_chip correctly according to your current Raspberrypi version.
- **No entities in Home Assistant**: Check the MQTT integration, the discovery prefix (`homeassistant`), and whether the broker is reachable (see the log).
