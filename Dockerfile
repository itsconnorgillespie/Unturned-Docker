ARG STEAMCMD_INSTALL_URL=https://steamcdn-a.akamaihd.net/client/installer/steamcmd_linux.tar.gz

FROM debian:trixie-slim AS builder

ARG STEAMCMD_INSTALL_URL

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        locales && \
    sed -i '/en_US.UTF-8/s/^# //' /etc/locale.gen && \
    locale-gen

WORKDIR /steamcmd

RUN curl -fsSL --proto '=https' --proto-redir '=https' --tlsv1.2 "$STEAMCMD_INSTALL_URL" | tar -xz

FROM debian:trixie-slim

ARG STEAMCMD_INSTALL_URL

ENV DEBIAN_FRONTEND=noninteractive
ENV LANG=C.UTF-8
ENV GAME_ID=1110390

ENV SERVER_NAME=server
ENV OPENMOD_INSTALL=false
ENV OPENMOD_INSTALL_URL=https://github.com/openmod/openmod/releases/latest/download/OpenMod.Unturned.Module.zip
ENV ROCKETMOD_INSTALL=false
ENV STEAMCMD_INSTALL_URL=$STEAMCMD_INSTALL_URL
ENV STEAMCMD_SEED_DIR=/opt/steamcmd
ENV STEAMCMD_INSTALL_DIR=/home/steam/steamcmd
ENV STEAMCMD_MAX_ATTEMPTS=5
ENV STEAMCMD_RETRY_DELAY=10
ENV STEAMCMD_TIMEOUT=300
ENV STEAMCMD_VALIDATE=false
ENV GAME_INSTALL_DIR=/home/steam/Unturned

EXPOSE 27015/tcp
EXPOSE 27016/tcp
EXPOSE 27015/udp
EXPOSE 27016/udp

RUN apt-get update && \
    apt-get upgrade -y && \
    apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        unzip \
        tini \
        lib32gcc-s1 && \
    rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

RUN useradd \
    --create-home \
    --home-dir /home/steam \
    --shell /bin/bash \
    --uid 1000 \
    --user-group \
    steam && \
    mkdir -p $STEAMCMD_SEED_DIR $STEAMCMD_INSTALL_DIR $GAME_INSTALL_DIR && \
    chown -R steam:steam /home/steam $STEAMCMD_SEED_DIR

COPY --from=builder /usr/lib/locale/locale-archive /usr/lib/locale/locale-archive
COPY --from=builder --chown=steam:steam /steamcmd/ $STEAMCMD_SEED_DIR/
COPY --chmod=755 entrypoint.sh /usr/local/bin/entrypoint.sh

USER steam
WORKDIR /home/steam

ENTRYPOINT ["tini", "-g", "--", "/usr/local/bin/entrypoint.sh"]
