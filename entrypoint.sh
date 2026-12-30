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
STEAMCMD_VALIDATE=${STEAMCMD_VALIDATE:-false}
MANIFEST="$GAME_INSTALL_DIR/steamapps/appmanifest_${GAME_ID}.acf"

set +e

# Print the latest public build of the game and lets SteamCMD finish updating.
latest_buildid() {
    timeout "$STEAMCMD_TIMEOUT" bash ./steamcmd.sh \
        +login anonymous \
        +app_info_update 1 \
        +app_info_print "$GAME_ID" \
        +quit \
        | tr -d '\r' \
        | sed -n '/"branches"/,$p' \
        | sed -n '/"public"/,/}/p' \
        | sed -nE 's/.*"buildid"[[:space:]]+"([0-9]+)".*/\1/p' \
        | head -n 1
}

# Print the installed build of the game or nothing if it is missing or partially installed.
installed_buildid() {
    # A StateFlags value of 4 means fully installed.
    grep -qE '"StateFlags"[[:space:]]+"4"' "$MANIFEST" 2>/dev/null || return 0
    sed -nE 's/.*"buildid"[[:space:]]+"([0-9]+)".*/\1/p' "$MANIFEST" | head -n 1
}

TARGET_BUILDID=$(latest_buildid)
echo "Latest build: ${TARGET_BUILDID:-unknown} | Installed build: $(installed_buildid)"

attempt=1
until [ "$attempt" -gt "$STEAMCMD_MAX_ATTEMPTS" ]; do
    # SteamCMD anonymous logins are often denied the old depot manifest a delta update needs.
    # Clear the app manifest and let SteamCMD verify the exisiting files against the new build instead.
    if [ -n "$TARGET_BUILDID" ] && [ "$(installed_buildid)" != "$TARGET_BUILDID" ] && [ -f "$MANIFEST" ]; then
        echo "Removing manifest $MANIFEST to update to build $TARGET_BUILDID."
        rm -f "$MANIFEST"
    fi

    # Only validate on request, on a fresh install, or when retrying after a failure.
    APP_UPDATE_ARGS=(+app_update "$GAME_ID")
    if [ "$STEAMCMD_VALIDATE" = "true" ] || [ ! -f "$MANIFEST" ] || [ "$attempt" -ge 2 ]; then
        APP_UPDATE_ARGS+=(validate)
    fi

    # Treat a hung SteamCMD process as a failed attempt.
    timeout "$STEAMCMD_TIMEOUT" bash ./steamcmd.sh \
        +force_install_dir "$GAME_INSTALL_DIR" \
        +login anonymous \
        "${APP_UPDATE_ARGS[@]}" \
        +quit
    STEAMCMD_EXIT=$?
    INSTALLED_BUILDID=$(installed_buildid)

    # Verify the installed build against the target build.
    # Trust the installed build over the exit code when possible.
    if [ -n "$TARGET_BUILDID" ]; then
        if [ "$INSTALLED_BUILDID" = "$TARGET_BUILDID" ]; then
            echo "Installed build $INSTALLED_BUILDID verified."
            break
        fi
        echo "Attempt $attempt/$STEAMCMD_MAX_ATTEMPTS to update failed. | Installed build ${INSTALLED_BUILDID:-none} does not match $TARGET_BUILDID."
    elif [ "$STEAMCMD_EXIT" -eq 0 ]; then
        echo "Could not query the latest build, starting installed build ${INSTALLED_BUILDID:-unknown}."
        break
    else
        echo "Attempt $attempt/$STEAMCMD_MAX_ATTEMPTS to update failed. | $STEAMCMD_EXIT."

        # Clear app manifest if update failed after the first attempt.
        if [ "$attempt" -ge 2 ] && [ -f "$MANIFEST" ]; then
            echo "Removing stale manifest $MANIFEST before retrying."
            rm -f "$MANIFEST"
        fi
    fi

    if [ "$attempt" -eq "$STEAMCMD_MAX_ATTEMPTS" ]; then
        echo "Update failed after $STEAMCMD_MAX_ATTEMPTS attempts."
        if [ "$STEAMCMD_EXIT" -eq 0 ]; then
            exit 1
        fi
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
        mkdir -p "$MODULES_DIR"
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

# Keep server process alive on SIGTERM so the server can save before the container exits.
trap '' TERM
exec ./ServerHelper.sh "${SERVER_ARGS[@]}"
