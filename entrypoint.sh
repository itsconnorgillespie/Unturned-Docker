#!/bin/bash
set -e

# Seed SteamCMD into a writable directory so the root filesystem can be read only.
if [ ! -f "$STEAMCMD_INSTALL_DIR/steamcmd.sh" ]; then
    mkdir -p "$STEAMCMD_INSTALL_DIR"
    cp -a "$STEAMCMD_SEED_DIR/." "$STEAMCMD_INSTALL_DIR/"
fi

cd "$STEAMCMD_INSTALL_DIR" || exit

STEAMCMD_MAX_ATTEMPTS=${STEAMCMD_MAX_ATTEMPTS:-5}
STEAMCMD_RETRY_DELAY=${STEAMCMD_RETRY_DELAY:-10}
STEAMCMD_TIMEOUT=${STEAMCMD_TIMEOUT:-300}

set +e
attempt=1
until [ "$attempt" -gt "$STEAMCMD_MAX_ATTEMPTS" ]; do
    # Treat a hung SteamCMD process as a failed attempt.
    timeout "$STEAMCMD_TIMEOUT" bash ./steamcmd.sh \
        +force_install_dir "$GAME_INSTALL_DIR" \
        +login anonymous \
        +app_update "$GAME_ID" validate \
        +quit
    STEAMCMD_EXIT=$?
 
    if [ "$STEAMCMD_EXIT" -eq 0 ]; then
        break
    fi
 
    echo "Attempt $attempt/$STEAMCMD_MAX_ATTEMPTS to update failed. | $STEAMCMD_EXIT."
 
    # Clear app manifest if update failed after the first attempt.
    if [ "$attempt" -ge 2 ]; then
        MANIFEST="$GAME_INSTALL_DIR/steamapps/appmanifest_${GAME_ID}.acf"
        if [ -f "$MANIFEST" ]; then
            echo "Removing stale manifest $MANIFEST before retrying."
            rm -f "$MANIFEST"
        fi
    fi

    if [ "$attempt" -eq "$STEAMCMD_MAX_ATTEMPTS" ]; then
        echo "Update failed after $STEAMCMD_MAX_ATTEMPTS attempts."
        exit "$STEAMCMD_EXIT"
    fi
 
    sleep "$STEAMCMD_RETRY_DELAY"
    attempt=$((attempt + 1))
done
set -e

mkdir -p /home/steam/.steam/sdk64
cp -f "$STEAMCMD_INSTALL_DIR/linux64/steamclient.so" /home/steam/.steam/sdk64/steamclient.so

cd "$GAME_INSTALL_DIR" || exit

ulimit -n 2048

OPENMOD_ENABLED=${OPENMOD_INSTALL:-false}
ROCKETMOD_ENABLED=${ROCKETMOD_INSTALL:-false}
MODULES_DIR="$GAME_INSTALL_DIR/Modules"
OPENMOD_DIR="$MODULES_DIR/OpenMod.Unturned"
ROCKETMOD_DIR="$MODULES_DIR/Rocket.Unturned"

if [ "$OPENMOD_ENABLED" = "true" ]; then
    if [ ! -d "$OPENMOD_DIR" ]; then
        mkdir -p "$MODULES_DIR"
        curl -fsSL --proto '=https' --proto-redir '=https' --tlsv1.2 "$OPENMOD_INSTALL_URL" -o OpenMod.Unturned.Module.zip
        unzip -o -q OpenMod.Unturned.Module.zip -d "$MODULES_DIR"
        rm OpenMod.Unturned.Module.zip
    fi
elif [ -d "$OPENMOD_DIR" ]; then
    rm -rf "$OPENMOD_DIR"
fi

if [ "$ROCKETMOD_ENABLED" = "true" ]; then
    if [ ! -d "$ROCKETMOD_DIR" ]; then
        cp -rf "$GAME_INSTALL_DIR/Extras/Rocket.Unturned/" "$MODULES_DIR/"
    fi
elif [ -d "$ROCKETMOD_DIR" ]; then
    rm -rf "$ROCKETMOD_DIR"
fi

SERVER_ARGS=()

if [ -n "$STEAM_GSLT" ]; then
    SERVER_ARGS+=(-GSLT "$STEAM_GSLT")
fi

SERVER_ARGS+=(+InternetServer/"$SERVER_NAME")

# Keep ServerHelper.sh alive on SIGTERM so the server can save before the container exits.
trap '' TERM
exec ./ServerHelper.sh "${SERVER_ARGS[@]}"
