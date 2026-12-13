# Basis-Image der Home-Assistant-Apps (Alpine). Seit Supervisor 2026.04.0 wird
# BUILD_FROM nicht mehr automatisch gesetzt, daher explizit hier.
# Für reproduzierbare Builds später auf einen festen Tag pinnen.
FROM ghcr.io/home-assistant/base:latest

ENV LANG=C.UTF-8 \
    PYTHONUNBUFFERED=1

# Python 3, pip und numpy aus dem Alpine-Repository (numpy muss so nicht kompiliert werden).
# Build-Werkzeuge nur für den Fall, dass ein Paket doch kompiliert werden muss; sie werden danach entfernt.
RUN apk add --no-cache python3 py3-pip py3-numpy \
    && apk add --no-cache --virtual .build-deps gcc musl-dev python3-dev linux-headers

# Python-Pakete (adafruit-circuitpython-bme280, adafruit-blinka, paho-mqtt, numpy)
COPY requirements.txt /tmp/requirements.txt
RUN pip3 install --no-cache-dir --break-system-packages -r /tmp/requirements.txt \
    && apk del .build-deps \
    && rm -f /tmp/requirements.txt

# Anwendung und Startskripte
COPY app /app
COPY run.sh enable_i2c.sh /
RUN chmod a+x /run.sh /enable_i2c.sh

LABEL \
    io.hass.version="${BUILD_VERSION}" \
    io.hass.type="app" \
    io.hass.arch="${BUILD_ARCH}"

CMD [ "/run.sh" ]
