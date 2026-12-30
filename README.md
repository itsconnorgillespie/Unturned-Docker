## Unturned Docker Image
This repository aims to reduce the hassle for setting up an Unturned Dedicated Server by leveraging Docker. By utilizing the environment variables below, this image can also automate the installation of RocketMod and OpenMod. The Docker image is currently hosted at `ghcr.io/itsconnorgillespie/unturned-docker`.

### Quickstart Commands
The following command creates an Unturned server with OpenMod and RocketMod installed. Server data will be stored in a local `data/` directory relative to where the command is executed. SteamCMD is kept in the `steamcmd` volume so it does not need to be downloaded again on every start.

```sh
docker run -it -d \
  -v ./data:/home/steam/Unturned \
  -v steamcmd:/home/steam/steamcmd \
  -p 27015:27015/tcp \
  -p 27015:27015/udp \
  -p 27016:27016/tcp \
  -p 27016:27016/udp \
  -e SERVER_NAME=server \
  -e OPENMOD_INSTALL=true \
  -e ROCKETMOD_INSTALL=true \
  --restart unless-stopped \
  --name unturned \
  ghcr.io/itsconnorgillespie/unturned-docker:latest
```

### Updates
On every start, the image updates SteamCMD and the server before launching. The latest public build is queried from Steam and compared against the installed build. The update is retried until these builds match. If the server still cannot be updated after `STEAMCMD_MAX_ATTEMPTS` attempts, the container exits instead of starting an outdated server. If Steam cannot be queried, the installed build is started.

### Environment Variables
The following environment variables can be utilized to tailor the Docker image to your specific needs.

1. `SERVER_NAME`
- Expected: string
- Default: "server"
- Description: Define the name of the server.

2. `STEAM_GSLT`
- Expected: string
- Default: *None*
- Description: If set, the GSLT is passed to the server using the `-GSLT` command line argument.

3. `OPENMOD_INSTALL`
- Expected: "true" or "false"
- Default: "false"
- Description: If enabled, installs OpenMod if not already installed. If disabled, removes OpenMod if installed.

4. `OPENMOD_INSTALL_URL`
- Expected: string
- Default: *Latest OpenMod GitHub Release*
- Description: Define a specific OpenMod module to install. Must be an HTTPS URL.

5. `ROCKETMOD_INSTALL`
- Expected: "true" or "false"
- Default: "false"
- Description: If enabled, installs RocketMod if not already installed. If disabled, removes RocketMod if installed.

6. `STEAMCMD_INSTALL_URL`
- Expected: string
- Default: *Latest SteamCMD for Linux from Valve*
- Description: Define the URL SteamCMD is downloaded from when building the image. Must be an HTTPS URL. Only applies at build time using `--build-arg`.

7. `STEAMCMD_SEED_DIR`
- Expected: string
- Default: "/opt/steamcmd"
- Description: Define the directory the image stores the SteamCMD bootstrap in. SteamCMD is copied from here to `STEAMCMD_INSTALL_DIR` on first start, where it updates itself.

8. `STEAMCMD_INSTALL_DIR`
- Expected: string
- Default: "/home/steam/steamcmd"
- Description: Define the writable directory SteamCMD runs and updates from. Mount a volume here to avoid downloading SteamCMD again on every start.

9. `STEAMCMD_MAX_ATTEMPTS`
- Expected: integer
- Default: 5
- Description: Define the number of attempts to install or update the server before exiting.

10. `STEAMCMD_RETRY_DELAY`
- Expected: integer
- Default: 10
- Description: Define the number of seconds to wait between failed install or update attempts.

11. `STEAMCMD_TIMEOUT`
- Expected: integer
- Default: 300
- Description: Define the number of seconds an install or update attempt can run before it is considered failed.

12. `STEAMCMD_VALIDATE`
- Expected: "true" or "false"
- Default: "false"
- Description: If enabled, validates every game file on each start. Validation always runs on a fresh install and when retrying a failed update.

13. `GAME_INSTALL_DIR`
- Expected: string
- Default: "/home/steam/Unturned"
- Description: Define an alternate game installation directory.
