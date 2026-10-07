FROM debian:trixie-slim

ENV DEBIAN_FRONTEND=noninteractive
ENV LANG=C.UTF-8

ENV SERVER_NAME=server
ENV OPENMOD_INSTALL=false
ENV ROCKETMOD_INSTALL=false
ENV STEAMCMD_INSTALL_URL=https://steamcdn-a.akamaihd.net/client/installer/steamcmd_linux.tar.gz
ENV STEAMCMD_SEED_DIR=/opt/steamcmd
ENV STEAMCMD_INSTALL_DIR=/home/steam/steamcmd
ENV STEAMCMD_MAX_ATTEMPTS=5
ENV STEAMCMD_RETRY_DELAY=10
ENV STEAMCMD_TIMEOUT=300
ENV GAME_INSTALL_DIR=/home/steam/Unturned
ENV GAME_ID=1110390
ENV OPENMOD_INSTALL_URL=https://github.com/openmod/openmod/releases/latest/download/OpenMod.Unturned.Module.zip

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
    mkdir -p $STEAMCMD_SEED_DIR $GAME_INSTALL_DIR /home/steam/.steam/sdk64 && \
    chown -R steam:steam /home/steam $STEAMCMD_SEED_DIR

USER steam
WORKDIR $STEAMCMD_SEED_DIR

RUN curl -fsSL --proto '=https' --proto-redir '=https' --tlsv1.2 "$STEAMCMD_INSTALL_URL" | tar -xz && \
    ./steamcmd.sh +quit

COPY --chmod=755 entrypoint.sh /usr/local/bin/entrypoint.sh

WORKDIR /home/steam

ENTRYPOINT ["tini", "-g", "--", "/usr/local/bin/entrypoint.sh"]
