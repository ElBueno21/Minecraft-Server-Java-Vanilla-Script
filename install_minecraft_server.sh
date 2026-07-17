#!/usr/bin/env bash

set -euo pipefail

SERVER_DIR="/opt/minecraft-server"
MC_USER="minecraft"
MC_GROUP="minecraft"
RAM_MIN="1G"
RAM_MAX="2G"

GREEN="\e[32m"
RED="\e[31m"
BLUE="\e[36m"
RESET="\e[0m"

step() {
    echo -e "\n${BLUE}[$1]${RESET} $2"
}

success() {
    echo -e "${GREEN}✓${RESET} $1"
}

error() {
    echo -e "${RED}ERROR:${RESET} $1"
}

clear

echo "=================================================="
echo " Official Vanilla Minecraft Server Installer"
echo "=================================================="

if [ "$EUID" -ne 0 ]; then
    error "Please run this script with sudo."
    echo
    echo "Example:"
    echo "    sudo bash install_minecraft_server.sh"
    exit 1
fi

if [ -n "${SUDO_USER:-}" ]; then
    INSTALL_USER="$SUDO_USER"
else
    INSTALL_USER="$(logname)"
fi

step "1/10" "Updating package lists..."
apt update
success "Package lists updated."

step "2/10" "Installing required packages..."
apt install -y curl wget jq screen openjdk-25-jre-headless
success "Required packages installed."

step "3/10" "Checking Java installation..."
java -version
success "Java installed."

step "4/10" "Creating Minecraft user and group..."

if ! getent group "$MC_GROUP" >/dev/null; then
    groupadd "$MC_GROUP"
fi

if ! id "$MC_USER" >/dev/null 2>&1; then
    useradd -r -m -d "$SERVER_DIR" -s /bin/bash -g "$MC_GROUP" "$MC_USER"
fi

mkdir -p "$SERVER_DIR"

usermod -aG "$MC_GROUP" "$INSTALL_USER"

chown -R "$MC_USER:$MC_GROUP" "$SERVER_DIR"
chmod -R 770 "$SERVER_DIR"

success "Minecraft user and group ready."
success "Added $INSTALL_USER to the minecraft group."

step "5/10" "Getting latest Minecraft release..."

MANIFEST="https://piston-meta.mojang.com/mc/game/version_manifest_v2.json"

LATEST=$(curl -s "$MANIFEST" | jq -r '.latest.release')
VERSION_JSON=$(curl -s "$MANIFEST" | jq -r --arg VER "$LATEST" '.versions[] | select(.id==$VER).url')
SERVER_URL=$(curl -s "$VERSION_JSON" | jq -r '.downloads.server.url')

if [ -z "$LATEST" ] || [ "$LATEST" = "null" ]; then
    error "Could not detect latest Minecraft version."
    exit 1
fi

if [ -z "$SERVER_URL" ] || [ "$SERVER_URL" = "null" ]; then
    error "Could not find official server.jar URL."
    exit 1
fi

echo
echo "Latest Release:"
echo "    $LATEST"

success "Latest version found."

step "6/10" "Downloading official Minecraft server.jar..."

if [ -f "$SERVER_DIR/server.jar" ]; then
    BACKUP_NAME="server.jar.backup.$(date +%Y%m%d-%H%M%S)"
    mv "$SERVER_DIR/server.jar" "$SERVER_DIR/$BACKUP_NAME"
    success "Existing server.jar backed up as $BACKUP_NAME"
fi

sudo -u "$MC_USER" wget -q --show-progress -O "$SERVER_DIR/server.jar" "$SERVER_URL"

success "Official server.jar downloaded."

step "7/10" "Creating server configuration files..."

if [ ! -f "$SERVER_DIR/eula.txt" ]; then
    cat > "$SERVER_DIR/eula.txt" <<EOF
eula=false
EOF
fi

if [ ! -f "$SERVER_DIR/server.properties" ]; then
    cat > "$SERVER_DIR/server.properties" <<EOF
motd=Vanilla Minecraft Server
difficulty=normal
gamemode=survival
online-mode=true
enable-command-block=false
max-players=20
view-distance=10
simulation-distance=10
server-port=25565
EOF
fi

success "Configuration files created."

step "8/10" "Creating run_minecraft.sh..."

cat > "$SERVER_DIR/run_minecraft.sh" <<'EOF'
#!/usr/bin/env bash

SERVER_DIR="/opt/minecraft-server"
SCREEN_NAME="minecraft"
RAM_MIN="1G"
RAM_MAX="2G"
LOG_FILE="$SERVER_DIR/minecraft-console.log"

cd "$SERVER_DIR" || exit 1

if screen -ls | grep -q "\.${SCREEN_NAME}[[:space:]]"; then
    SESSION=$(screen -ls | awk -v name="$SCREEN_NAME" '$1 ~ "\\." name "$" {print $1; exit}')

    echo
    echo "========================================="
    echo " Minecraft Server Information"
    echo "========================================="
    echo
    echo "Status:"
    echo "    Already running"
    echo
    echo "Screen Name:"
    echo "    $SCREEN_NAME"
    echo
    echo "Screen ID:"
    echo "    $SESSION"
    echo
    echo "Connect with:"
    echo "    screen -r $SESSION"
    echo
    echo "or:"
    echo "    screen -r $SCREEN_NAME"
    echo
    echo "Detach:"
    echo "    CTRL+A then D"
    echo
    exit 0
fi

echo
echo "Starting Minecraft server..."
echo

screen -dmS "$SCREEN_NAME" bash -c "cd '$SERVER_DIR' && java -Xms$RAM_MIN -Xmx$RAM_MAX -jar server.jar nogui 2>&1 | tee -a '$LOG_FILE'"

sleep 5

SESSION=$(screen -ls | awk -v name="$SCREEN_NAME" '$1 ~ "\\." name "$" {print $1; exit}')

echo
echo "========================================="
echo " Minecraft Server Information"
echo "========================================="
echo

if [ -n "$SESSION" ]; then
    echo "Status:"
    echo "    Running"
    echo
    echo "Screen Name:"
    echo "    $SCREEN_NAME"
    echo
    echo "Screen ID:"
    echo "    $SESSION"
    echo
    echo "Connect with:"
    echo "    screen -r $SESSION"
    echo
    echo "or:"
    echo "    screen -r $SCREEN_NAME"
    echo
    echo "Detach:"
    echo "    CTRL+A then D"
    echo
    echo "List Screen sessions:"
    echo "    screen -ls"
else
    echo "Status:"
    echo "    Failed to stay running"
    echo
    echo "Last log output:"
    echo "-----------------------------------------"

    if [ -f "$LOG_FILE" ]; then
        tail -n 40 "$LOG_FILE"
    else
        echo "No log file found."
    fi

    echo "-----------------------------------------"
fi
EOF

chmod +x "$SERVER_DIR/run_minecraft.sh"

success "run_minecraft.sh created."

step "9/10" "Fixing final permissions..."

chown -R "$MC_USER:$MC_GROUP" "$SERVER_DIR"
chmod -R 770 "$SERVER_DIR"

success "Permissions fixed."

step "10/10" "Installation finished."

LOCAL_IP=$(hostname -I | awk '{print $1}')

echo
echo "=================================================="
echo " Installation Complete"
echo "=================================================="
echo
echo "Minecraft Version:"
echo "    $LATEST"
echo
echo "Installation Directory:"
echo "    $SERVER_DIR"
echo
echo "Local Server Address:"
echo "    $LOCAL_IP:25565"
echo
echo "User Access:"
echo "    $INSTALL_USER was added to the minecraft group."
echo
echo "IMPORTANT:"
echo
echo "You need to log out and log back in,"
echo "or reboot, before group permissions fully apply."
echo
echo "Before starting the server,"
echo "you MUST accept the Minecraft EULA."
echo
echo "Edit:"
echo
echo "    nano $SERVER_DIR/eula.txt"
echo
echo "Change:"
echo
echo "    eula=false"
echo
echo "to:"
echo
echo "    eula=true"
echo
echo "------------------------------------------"
echo
echo "After logging back in, start the server with:"
echo
echo "    cd $SERVER_DIR"
echo "    ./run_minecraft.sh"
echo
echo "=================================================="
