#!/usr/bin/env bash
set -e

GITHUB_USER="zooxmusic"
STATIC_IP="${1:-}"
GATEWAY="192.168.1.1"
DNS_SERVERS="1.1.1.1"

# ==============================================================================
# Preflight: full, valid IP on the gateway's subnet, or nothing happens
# ==============================================================================
usage() { echo "Usage: $0 <static-ip>   (e.g. $0 ${GATEWAY%.*}.20)" >&2; exit 1; }

if [[ "$EUID" -eq 0 ]]; then
  echo "Error: run as your normal user, not sudo." >&2; usage
fi

[[ -z "$STATIC_IP" ]] && { echo "Error: static IP argument is required." >&2; usage; }

if [[ ! "$STATIC_IP" =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
  echo "Error: '$STATIC_IP' is not a full IPv4 address." >&2; usage
fi

IFS=. read -r O1 O2 O3 O4 <<< "$STATIC_IP"
for O in "$O1" "$O2" "$O3" "$O4"; do
  (( 10#$O <= 255 )) || { echo "Error: octet '$O' in '$STATIC_IP' is over 255." >&2; usage; }
done

if [[ "${STATIC_IP%.*}" != "${GATEWAY%.*}" ]]; then
  echo "Error: $STATIC_IP is not on the gateway subnet ${GATEWAY%.*}.0/24." >&2; usage
fi

if [[ "$STATIC_IP" == "$GATEWAY" ]] || (( 10#$O4 == 0 || 10#$O4 == 255 )); then
  echo "Error: $STATIC_IP is the gateway, network, or broadcast address." >&2; usage
fi

# ==============================================================================
# 1. Baseline Packages, C++ Compiler & OpenSSH Server
# ==============================================================================
sudo apt update
sudo apt install -y \
  openssh-server \
  curl \
  wget \
  git \
  zsh \
  network-manager \
  zip \
  unzip \
  fastfetch \
  build-essential \
  libncurses-dev

if ! command -v g++ >/dev/null 2>&1; then
  sudo apt install -y build-essential g++
fi

sudo systemctl enable --now ssh

# ==============================================================================
# 2. SSH Keygen & Authorized Keys
# ==============================================================================
mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"

if [ ! -f "$HOME/.ssh/id_ed25519" ]; then
  ssh-keygen -t ed25519 -C "brian@zooxmusic.com" -f "$HOME/.ssh/id_ed25519" -N ""
fi

touch "$HOME/.ssh/authorized_keys"
chmod 600 "$HOME/.ssh/authorized_keys"

KEYS=(
  "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINdmXab4fKhFGqaQDF5YicXA0AifSg9DeYlZ6ttJ3joT brian@zooxmusic"
  "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIHaNb5oSKa4FA5Og3itKDYWLglk5ukkF2wqO1OhUUKy brian@zooxmusic.com"
)

for KEY in "${KEYS[@]}"; do
  grep -qxF "$KEY" "$HOME/.ssh/authorized_keys" || echo "$KEY" >> "$HOME/.ssh/authorized_keys"
done

# ==============================================================================
# 3. Install SDKMAN! (Unattended, Without Touching .zshrc)
# ==============================================================================
set +e
if [ ! -d "$HOME/.sdkman" ]; then
  SDK_HOST="get.sdkman.io"
  curl -s "https://${SDK_HOST}?rcupdate=false" | bash
fi
set -e

# ==============================================================================
# 4. Zsh, Oh My Zsh, Completions & Autosuggestions
# ==============================================================================
if [ "$SHELL" != "$(which zsh)" ]; then
  sudo chsh -s "$(which zsh)" "$USER"
fi

if [ ! -d "$HOME/.oh-my-zsh" ]; then
  SUB="raw"
  DOMAIN="githubusercontent.com"
  RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh -c "$(curl -fsSL "https://${SUB}.${DOMAIN}/ohmyzsh/ohmyzsh/master/tools/install.sh")"
fi

GH_HOST="github.com"
ZSH_CUSTOM="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"
if [ ! -d "$ZSH_CUSTOM/plugins/zsh-autosuggestions" ]; then
  git clone "https://${GH_HOST}/zsh-users/zsh-autosuggestions.git" "$ZSH_CUSTOM/plugins/zsh-autosuggestions"
fi

if [ ! -d "$ZSH_CUSTOM/plugins/zsh-completions" ]; then
  git clone "https://${GH_HOST}/zsh-users/zsh-completions.git" "$ZSH_CUSTOM/plugins/zsh-completions"
fi

# ==============================================================================
# 5. Install GitHub CLI (gh), Create ~/Development/os & Clone zsh-scripts
# ==============================================================================
if ! command -v gh >/dev/null 2>&1; then
  SUB="cli"
  DOMAIN="github.com"
  sudo mkdir -p -m 755 /etc/apt/keyrings
  curl -fsSL "https://${SUB}.${DOMAIN}/packages/githubcli-archive-keyring.gpg" | sudo tee /etc/apt/keyrings/githubcli-archive-keyring.gpg > /dev/null
  sudo chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://${SUB}.${DOMAIN}/packages stable main" | sudo tee /etc/apt/sources.list.d/github-cli.list > /dev/null
  sudo apt update
  sudo apt install -y gh
fi

mkdir -p "$HOME/Development/os"

if ! gh auth status >/dev/null 2>&1; then
  gh auth login
fi

if [ ! -d "$HOME/Development/os/zsh-scripts/.git" ]; then
  gh repo clone "${GITHUB_USER}/zsh-scripts" "$HOME/Development/os/zsh-scripts"
else
  git -C "$HOME/Development/os/zsh-scripts" pull --ff-only
fi

# ==============================================================================
# 6. Sync Latest JDK Majors (17, 21, 25, 26, Graal) & Generate .zsh_jdk_funcs
# ==============================================================================
set +e
export SDKMAN_DIR="$HOME/.sdkman"
[[ -s "$SDKMAN_DIR/bin/sdkman-init.sh" ]] && source "$SDKMAN_DIR/bin/sdkman-init.sh"

JAVA_LIST=$(sdk list java)

latest_id() {
  local major="$1"
  local vendor="$2"
  echo "$JAVA_LIST" \
    | awk -F'|' '{print $NF}' \
    | tr -d ' ' \
    | grep -E "^${major}(\.[0-9.+_-]+)?-${vendor}$" \
    | sort -V \
    | tail -n 1
}

ID_26=$(latest_id 26 tem)
ID_25=$(latest_id 25 tem)
ID_21=$(latest_id 21 tem)
ID_17=$(latest_id 17 tem)
ID_GRAAL=$(latest_id 25 graal)

for ID in "$ID_26" "$ID_25" "$ID_21" "$ID_17" "$ID_GRAAL"; do
  if [[ -n "$ID" ]] && [[ ! -d "$SDKMAN_DIR/candidates/java/$ID" ]]; then
    sdk install java "$ID"
  fi
done

[[ -n "$ID_25" ]] && sdk default java "$ID_25"
set -e

FUNCS_TARGET="$HOME/Development/os/zsh-scripts/.sdk_funcs"
truncate -s 0 FUNCS_TARGET
cat << EOF > "$FUNCS_TARGET"
function javav() {
  sdk list java
}

function use() {
  sdk default java "\$1"
}

${ID_26:+function use26() { use "$ID_26"; }}
${ID_25:+function use25() { use "$ID_25"; }}
${ID_21:+function use21() { use "$ID_21"; }}
${ID_17:+function use17() { use "$ID_17"; }}
${ID_GRAAL:+function graal() { use "$ID_GRAAL"; }}
EOF

## I do not not know why fucker cannot clean up
# after themselves, this file serves no FUCKING PURPOSE
# WHAT SO EVER SO WHY IS IT STILL OHN THE FilE SYSTEM empty
# I MIGHT YOU FILTHY FUCKING AI'S
rm -f "$HOME/Development/os/zsh-scripts/.jdk_funcs"
# ==============================================================================
# 7b. Hostname prompt + fastfetch at the bottom of oh-my-zsh.sh
#     (lives here, not in .zshrc, so a custom .zshrc can replace it)
# ==============================================================================
OMZ_MAIN="$HOME/.oh-my-zsh/oh-my-zsh.sh"
if ! grep -qF"$OMZ_MAIN"; then
  cat << 'EOF' >> "$OMZ_MAIN"

# Hostname in prompt only when connected via SSH
if [[ -n "$SSH_CONNECTION" ]]; then
  PROMPT="%{$fg[cyan]%}%m%{$reset_color%} $PROMPT"
fi

# Run fastfetch once on interactive shell startup
if [[ -o interactive ]] && command -v fastfetch >/dev/null 2>&1; then
  fastfetch
fi
EOF
fi

# ==============================================================================
# 8. GNU nano 9.3 (Compiled from Source + 256-Color Syntax for User & Root)
# ==============================================================================
NANO_VER="9.3"
NANO_HOST="www.nano-editor.org"
GNU_HOST="ftp.gnu.org"
if ! /usr/local/bin/nano --version 2>/dev/null | grep -q "version $NANO_VER"; then
  cd /tmp
  rm -rf "nano-${NANO_VER}" "nano-${NANO_VER}.tar.xz"
  wget "https://${NANO_HOST}/dist/v9/nano-${NANO_VER}.tar.xz" || \
    wget "https://${GNU_HOST}/gnu/nano/nano-${NANO_VER}.tar.xz"
  tar -xJf "nano-${NANO_VER}.tar.xz"
  cd "nano-${NANO_VER}"
  ./configure --prefix=/usr/local --enable-utf8 --enable-color --enable-nanorc
  make -j"$(nproc)"
  sudo make install
  cd /tmp && rm -rf "nano-${NANO_VER}" "nano-${NANO_VER}.tar.xz"
fi

sudo ln -sf /usr/local/bin/nano /usr/bin/nano

cat << 'EOF' > "$HOME/.nanorc"
set constantshow
set linenumbers
set tabsize 2
set tabstospaces
include "/usr/local/share/nano/*.nanorc"
EOF

sudo cp "$HOME/.nanorc" /root/.nanorc

# ==============================================================================
# 9. Install & Configure Samba (SMB) Shares (Documents & Downloads Only)
# ==============================================================================
sudo apt install -y samba

mkdir -p "$HOME/Documents" "$HOME/Downloads"

# Ensure default [homes] share stays disabled/unbrowsable
sudo sed -i '/^\[homes\]/,/^\[/ s/browseable = yes/browseable = no/' /etc/samba/smb.conf

for SHARE in Documents Downloads; do
  if ! grep -q "^\[${SHARE}\]" /etc/samba/smb.conf; then
    sudo tee -a /etc/samba/smb.conf > /dev/null << EOF

[${SHARE}]
   path = ${HOME}/${SHARE}
   browseable = yes
   read only = no
   guest ok = no
   valid users = ${USER}
   create mask = 0664
   directory mask = 0775
EOF
  fi
done

sudo smbpasswd -a "$USER"
sudo smbpasswd -e "$USER"

sudo systemctl enable --now smbd nmbd
sudo systemctl restart smbd nmbd

# ==============================================================================
# 10. Static IP via NetworkManager (last, because it drops the SSH session)
# ==============================================================================
sudo sed -i '4,$ s/^[^#]/#&/' /etc/network/interfaces

sudo systemctl enable --now NetworkManager
sudo systemctl restart NetworkManager
sleep 2

IFACE=$(nmcli -t -f DEVICE,TYPE device | awk -F: '$2=="ethernet" {print $1; exit}')

if [[ -z "$IFACE" ]]; then
  echo "Error: no wired ethernet interface detected; static IP was not applied." >&2
  exit 1
fi

CON_NAME=$(nmcli -t -f NAME,DEVICE connection show | awk -F: -v dev="$IFACE" '$2==dev {print $1; exit}')
if [[ -z "$CON_NAME" ]]; then
  CON_NAME="Wired connection 1"
  sudo nmcli connection add type ethernet ifname "$IFACE" con-name "$CON_NAME"
fi

sudo nmcli connection modify "$CON_NAME" \
  ipv4.method manual \
  ipv4.addresses "${STATIC_IP}/24" \
  ipv4.gateway "$GATEWAY" \
  ipv4.dns "$DNS_SERVERS" \
  ipv6.method disabled \
  connection.autoconnect yes

echo "Bootstrap complete. Switching $IFACE ($CON_NAME) to ${STATIC_IP}/24."
echo "Reconnect via SSH at: ssh ${USER}@${STATIC_IP}"
nohup bash -c "sleep 1 && sudo nmcli connection up '$CON_NAME'" >/dev/null 2>&1 &

cd ~
rm .zsh
exec zsh

# ==============================================================================
# 11. Network Speed Test (Why you may ask? I like it, that's why)
# ==============================================================================
# Install apt-get
curl -s https://packagecloud.io/install/repositories/ookla/speedtest-cli/script.deb.sh | sudo bash
# Now you may use apt-get
sudo apt-get install speedtest