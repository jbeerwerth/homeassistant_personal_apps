# Personal Home Assistant Apps

A Git repository for my personal Homeassistant Apps. Most importantly one simple App to read and publish sensor data from a locally via I2C connected BME280 sensor to a mqtt server. This repository is intended for my personal use and might contain AI generated code. No Warranty and some options might be hardcoded for my usecase.

## Apps

| App | Description |
|---|---|
| `bme280_mqtt` | Reads a BME280 (temperature, humidity, pressure) via I2C and publishes the values to Home Assistant over MQTT (MQTT Discovery). |

## Installation

For local testing: copy the `bme280_mqtt/` folder to `/addons/bme280_mqtt/` on your Home Assistant instance (for example with the Samba or SSH app). Then go to **Settings → Apps → App Store → ⋮ → Check for updates**. The app appears under "Local apps".

For GitHub: add the repository URL under **Settings → Apps → App Store → ⋮ → Repositories**.

Options and I2C details are in `bme280_mqtt/DOCS.md`.

## License

GPL-3.0-or-later. See `LICENSE`.
