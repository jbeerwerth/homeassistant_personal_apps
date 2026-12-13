ARG BUILD_FROM
FROM ${BUILD_FROM}

ENV LANG=C.UTF-8 \
    PYTHONUNBUFFERED=1

# Python-Pakete (Abhängigkeiten werden beim Build automatisch installiert)
COPY requirements.txt /tmp/requirements.txt
RUN pip3 install --no-cache-dir --break-system-packages -r /tmp/requirements.txt \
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
