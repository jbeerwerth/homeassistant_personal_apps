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
| `enable_i2c_on_boot` | Tries to enable I2C on the host at start (see the I2C section). |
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

The option `enable_i2c_on_boot` needs more rights. The app must mount the boot and overlay partitions. For this you must **turn off Protection Mode** in the app view and set `full_access` in `config.yaml`. This is a security trade-off, because the app then has broad access to the host.

The option `enable_i2c_on_boot` seems to not work because even without apparmor, protected mode disabled and full_access the mounting of the boot partition is disallowed. It is recommended to mount the sd card in a separate pc and manually edit the files which are edited in the enable_i2c.sh.

### Enabling I2C on HAOS

To simplify things curretly the default is that full_access is no longer requested and apparmor enabled. automatic enabling of i2c mode is per default disabled. The supplied solution in this app seems to not work because mounting the boot partition is blocked. It is easier to mount the haos star medium in an external pc and do the modifications there.

On HAOS (Raspberry Pi), I2C is disabled by default. The option `enable_i2c_on_boot` tries to enable it automatically:

- `dtparam=i2c_arm=on` and `dtparam=i2c_vc=on` are added to `config.txt` on the boot partition.
- `i2c-dev` is added to `/etc/modules-load.d/rpi-i2c.conf` on the overlay partition, so the module loads at boot.
- Afterwards, shut the host down **completely** (disconnect the power) and start it again. According to community reports, a second restart is often required.

Notes:
- The commands come from community guides and the HassOS I2C Configurator. Before production use, compare them with the official guide (`source/_includes/common-tasks/enable_i2c.md` in the `home-assistant/home-assistant.io` repository).
- The partition labels `hassos-boot` and `hassos-overlay` are the usual ones. If `blkid` cannot find them, the script stops with a message and changes nothing.
- On the Raspberry Pi 5, the parameters may differ. Check the log output.

### Verification

After the restart, `/dev/i2c-1` must exist. The app checks this at startup and stops with a message otherwise.

## Troubleshooting

- **`/dev/i2c-1 missing`**: I2C is not active on the host. Enable `enable_i2c_on_boot` (with Protection Mode off), or apply the steps above manually, then restart the host.
- **`Sensor error` in the log**: Check the wiring (SDA, SCL, 3.3 V, GND). Check the I2C address (`0x76` or `0x77`).
- **Blinka does not detect the platform**: Set the environment variable `BLINKA_FORCEBOARD` (for example `RASPBERRY_PI_4B`) in `run.sh` or the Dockerfile.
- **No entities in Home Assistant**: Check the MQTT integration, the discovery prefix (`homeassistant`), and whether the broker is reachable (see the log).
