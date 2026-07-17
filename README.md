# Vanilla Minecraft Server Installer

A one-shot script (`install_minecraft_server.sh`) that installs the latest **official vanilla Minecraft: Java Edition** server on a Debian/Ubuntu-based Linux server, running inside a detachable `screen` session.

This guide walks through **every step**, starting from an already-open SSH session on your server.

---

## What the script does

- Updates package lists and installs `curl`, `wget`, `jq`, `screen`, and `openjdk-25-jre-headless`
- Creates a dedicated `minecraft` system user/group
- Adds your current user to the `minecraft` group so you can manage the server files
- Downloads the **latest official release** server.jar directly from Mojang's version manifest
- Creates `eula.txt` and `server.properties` with sane defaults
- Creates a `run_minecraft.sh` helper script that starts/checks the server inside `screen`
- Installs everything to `/opt/minecraft-server`

---

## Prerequisites

- You are SSH'd into a Debian/Ubuntu-based Linux server (e.g. Ubuntu 22.04/24.04, Debian 11/12)
- Your user has `sudo` privileges
- The server has internet access (it downloads packages and the server jar from Mojang)
- Port `25565` (default Minecraft port) is reachable (you'll open this later if you want outside players to connect)

---

## Step-by-step

### 1. Confirm you're in your home directory (optional but recommended)

```bash
cd ~
```

### 2. Get the installer script onto the server

Pick **one** of the following depending on how you have the file:

**Option A: you already have `install_minecraft_server.sh` locally and need to upload it**

From your **local machine** (not the SSH session), in a separate terminal:

```bash
scp install_minecraft_server.sh youruser@your-server-ip:~
```

Then go back to your SSH session on the server for the next steps.

**Option B: the file lives in a Git repo**

```bash
git clone <your-repo-url>
cd <your-repo-folder>
```

**Option C: you'll create the file directly on the server**

```bash
nano install_minecraft_server.sh
```

Paste in the script contents, then save and exit (`CTRL+O`, `Enter`, `CTRL+X`).

### 3. Make the script executable

```bash
chmod +x install_minecraft_server.sh
```

### 4. Run the installer with `sudo`

The script checks for root and will refuse to run without it.

```bash
sudo bash install_minecraft_server.sh
```

### 5. Watch the install steps run (1 through 10)

You'll see colored progress output for each stage:

1. `apt update`
2. Installs `curl`, `wget`, `jq`, `screen`, `openjdk-25-jre-headless`
3. Verifies Java installed (`java -version`)
4. Creates the `minecraft` user/group, creates `/opt/minecraft-server`, and adds **your** user to the `minecraft` group
5. Queries Mojang's version manifest for the latest release
6. Downloads the official `server.jar` into `/opt/minecraft-server` (backs up any existing jar first)
7. Writes default `eula.txt` (`eula=false`) and `server.properties`
8. Writes the `run_minecraft.sh` helper script
9. Fixes ownership/permissions on `/opt/minecraft-server` (owned by `minecraft:minecraft`, mode `770`)
10. Prints an installation summary

If anything fails (e.g. `jq` can't reach Mojang, or you didn't use `sudo`), the script exits immediately with a red `ERROR:` message — fix the reported issue and re-run it.

### 6. Log out and back in (required)

The script added your user to the `minecraft` group, but that only takes effect on a **new login session**.

```bash
exit
```

Then reconnect:

```bash
ssh youruser@your-server-ip
```

*(Alternatively, run `newgrp minecraft` in your current session to pick up the group without a full logout — but re-login is more reliable.)*

### 7. Accept the Minecraft EULA

Mojang requires explicit EULA acceptance before the server will start.

```bash
nano /opt/minecraft-server/eula.txt
```

Change:

```
eula=false
```

to:

```
eula=true
```

Save and exit (`CTRL+O`, `Enter`, `CTRL+X`).

### 8. (Optional) Review/edit server settings

```bash
nano /opt/minecraft-server/server.properties
```

Defaults set by the installer:

| Setting | Default |
|---|---|
| `motd` | Vanilla Minecraft Server |
| `difficulty` | normal |
| `gamemode` | survival |
| `online-mode` | true |
| `enable-command-block` | false |
| `max-players` | 20 |
| `view-distance` | 10 |
| `simulation-distance` | 10 |
| `server-port` | 25565 |

Adjust anything you like (e.g. `motd`, `difficulty`, `max-players`), then save and exit.

### 9. Start the server

```bash
cd /opt/minecraft-server
./run_minecraft.sh
```

This launches the server inside a background `screen` session named `minecraft`, allocating `1G` min / `2G` max RAM to Java, and logs console output to `minecraft-console.log`.

Wait a few seconds — the script checks whether the server stayed running and prints a status block:

- **If it started successfully**, you'll see the screen session name/ID and how to attach to it.
- **If it failed to stay running**, the script prints the last 40 lines of the log so you can diagnose the problem (commonly: EULA not accepted yet).

### 10. Attach to the server console

```bash
screen -r minecraft
```

Here you can watch the live server log and type server commands directly (e.g. `op yourname`, `whitelist add yourname`, `stop`).

### 11. Detach without stopping the server

Press:

```
CTRL+A then D
```

This leaves the server running in the background and returns you to your normal shell.

### 12. Check server status any time

Re-run the helper script — it detects an already-running session instead of starting a duplicate:

```bash
cd /opt/minecraft-server
./run_minecraft.sh
```

Or list all screen sessions directly:

```bash
screen -ls
```

### 13. Find your connection address

The installer prints your server's local IP and port at the end of installation:

```
<local-ip>:25565
```

You can also get it manually:

```bash
hostname -I
```

- **Same network (LAN):** players connect using `<local-ip>:25565`.
- **Over the internet:** you'll need to forward/open port `25565` (TCP) on your router/firewall or cloud provider's security group, then share your public IP or domain instead.

### 14. Stop the server

Attach to the console and stop it cleanly (avoids world corruption):

```bash
screen -r minecraft
```

Then inside the Minecraft console:

```
stop
```

---

## Optional: Give Your Server a Domain with playit.gg

If you don't want to forward ports on your router, don't have a static IP, or your server is behind CGNAT (common on home internet), [playit.gg](https://playit.gg) creates an outbound tunnel from your server to their network and hands you a free hostname that players connect to instead of your IP. No firewall/router changes needed.

This is entirely optional and independent of the installer script above — your Minecraft server keeps running exactly the same way, you're just adding a tunnel in front of it. Screenshots below are from an actual run, in order.

### 1. Create a playit.gg account

Go to [playit.gg](https://playit.gg) and click **Get Started** (top right) or **Start for Free**, then sign in.

![playit.gg homepage](screenshots/playit-setup/01-playit-homepage.png)

### 2. Download the Linux agent

A fresh account has no agents yet. Click **Download Agent**.

![Dashboard with no agents yet](screenshots/playit-setup/02-dashboard-no-agents.png)

Choose the **Linux** tab and copy the recommended **one-line install script**.

![Download for Linux modal with one-line install script](screenshots/playit-setup/03-download-linux-modal.png)

### 3. Run the install script on your server

Paste the copied command into your SSH session:

```bash
curl -fsSL https://packages.playit.gg/install.sh | bash
```

It walks through each step interactively — press `y` to approve every prompt:

![Terminal starting the install script](screenshots/playit-setup/04-terminal-install-start.png)
![Terminal asking for sudo password](screenshots/playit-setup/05-terminal-sudo-password.png)
![Terminal installing the APT signing key](screenshots/playit-setup/06-terminal-apt-signing-key.png)
![Terminal setting key permissions](screenshots/playit-setup/07-terminal-key-permissions.png)
![Terminal configuring the playit APT repository](screenshots/playit-setup/08-terminal-configure-apt-repo.png)
![Terminal updating APT package metadata](screenshots/playit-setup/10-terminal-apt-update-fetch.png)
![Terminal finishing package list fetch, starting playit install](screenshots/playit-setup/11-terminal-package-lists-fetched.png)

Installing the package creates a dedicated `playit` system user/group and registers `playit.service` with systemd, so it can run in the background automatically from now on:

![Terminal installing the playit package](screenshots/playit-setup/12-terminal-install-playit-package.png)

Your user gets added to the `playit` group, then it asks whether to start playit now — answer `y`:

![Terminal adding user to playit group and prompting to start](screenshots/playit-setup/13-terminal-add-user-to-group.png)

### 4. Claim the agent to your account

The terminal prints a claim URL:

![Terminal printing the claim URL](screenshots/playit-setup/14-terminal-claim-link-printed.png)

Open that URL in a browser, review the agent's IP/location, and click **Continue**:

![Claim Agent review page with IP and location](screenshots/playit-setup/15-claim-agent-review.png)

Give the agent a name (e.g. `minecraft-agent`) and click **Add Agent**:

![Claim Agent name field](screenshots/playit-setup/16-claim-agent-name.png)

It confirms the agent is set up and connected. Click **Create a tunnel**:

![Agent set up and connected confirmation](screenshots/playit-setup/17-agent-connected.png)

Back in your terminal, the same session now shows a live status view with no tunnels yet — that's next:

![Terminal live status view with no tunnels configured](screenshots/playit-setup/18-terminal-playit-dashboard-empty.png)

### 5. Create the Minecraft Java tunnel

Name the tunnel (e.g. `Minecraft Tunnel`) and click **Next**:

![New Tunnel name field](screenshots/playit-setup/19-new-tunnel-name-field.png)
![New Tunnel with name filled in](screenshots/playit-setup/20-new-tunnel-named.png)

Pick **Minecraft Java** as the tunnel type:

![Tunnel type picker with Minecraft Java selected](screenshots/playit-setup/21-tunnel-type-minecraft-java.png)

Leave **Free Network** selected (fine for most home setups) and click **Next**:

![Public Endpoint step with Free Network selected](screenshots/playit-setup/22-public-endpoint-free-network.png)

Set the origin — where playit should forward traffic on your server:

- **Local IP**: your server's LAN IP (find yours with `hostname -I`)
- **Local Port**: `25565` (or whatever `server-port` you set in `server.properties`)
- **Proxy Protocol**: `None`

![Origin Config with local IP and port fields](screenshots/playit-setup/23-origin-config-local-ip-port.png)

Review everything and click **Create Tunnel**:

![Tunnel review summary before creation](screenshots/playit-setup/24-tunnel-review-summary.png)

### 6. Get your address

playit assigns a free domain right away — in this example, `java-encyclopedia.gl.joinmc.link`. That's the address you give to players instead of your IP.

![Tunnel created showing assigned domain](screenshots/playit-setup/25-tunnel-created-domain.png)

Back in the terminal, the live status view now shows the tunnel active and routing traffic:

![Terminal showing the tunnel active and routing](screenshots/playit-setup/26-terminal-tunnel-active-confirmed.png)

### 7. Share the address with players

Give players the domain shown on the tunnel page (e.g. `java-encyclopedia.gl.joinmc.link`) instead of your local IP or `<local-ip>:25565`. No port number is needed — the Minecraft Java tunnel type handles that automatically.

### 8. Notes

- `online-mode=true` in `server.properties` still works fine through the tunnel — playit passes the real connection through, it doesn't proxy authentication.
- Because playit installs as a systemd service, it starts automatically on boot. Check on it any time with `systemctl status playit`, or reopen the live status view with `playit`.
- If you disable or delete the tunnel from the dashboard, or stop the service (`sudo systemctl stop playit`), the domain stops routing — your Minecraft server itself is unaffected either way.
- Free playit accounts have reasonable bandwidth/uptime limits; check their pricing page if you outgrow it.

---

## Quick reference

| Task | Command |
|---|---|
| Install everything | `sudo bash install_minecraft_server.sh` |
| Start the server | `cd /opt/minecraft-server && ./run_minecraft.sh` |
| View live console | `screen -r minecraft` |
| Detach console | `CTRL+A` then `D` |
| Stop the server | Attach, then type `stop` |
| List running sessions | `screen -ls` |
| Edit server settings | `nano /opt/minecraft-server/server.properties` |
| View console log file | `cat /opt/minecraft-server/minecraft-console.log` |
| Check playit service status | `systemctl status playit` |
| View playit live status/logs | `playit` |

---

## Troubleshooting

- **"Please run this script with sudo."** — you ran it without `sudo`. Use `sudo bash install_minecraft_server.sh`.
- **Server fails to stay running right after install** — you likely haven't accepted the EULA yet. See [Step 7](#7-accept-the-minecraft-eula).
- **Permission denied writing to `/opt/minecraft-server`** — you haven't logged out/back in since installing (see [Step 6](#6-log-out-and-back-in-required)), so your shell doesn't have the new `minecraft` group membership yet.
- **Can't connect from another computer** — check that port `25565/tcp` is open in your firewall/router/cloud security group, and that you're using the correct public/local IP for your situation.
- **`jq`/`curl` errors during install (step 5)** — the server couldn't reach Mojang's API (`piston-meta.mojang.com`); check internet access/DNS on the server and re-run the script.
