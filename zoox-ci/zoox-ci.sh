#!/usr/bin/env zsh
set -euo pipefail

# ==============================================================================
# 1. Postgresql for Gitea
# ==============================================================================

# Debian 13 Trixie comes with 17 in its repository

sudo apt install postgresql postgresql-contrib
sudo systemctl status postgresql --no-pager

# Confirm en_US.UTF-8 exists before creating the database (else use C.UTF-8)
locale -a | grep -i utf-8

# Database setup (as the postgres OS user):
# CREATE ROLE and CREATE DATABASE
sudo -u postgres psql -v ON_ERROR_STOP=1 <<'SQL'
CREATE ROLE gitea WITH LOGIN;
CREATE DATABASE giteadb WITH OWNER gitea TEMPLATE template0 ENCODING UTF8 LC_COLLATE 'en_US.UTF-8' LC_CTYPE 'en_US.UTF-8';
SQL

# Set the gitea role's password (prompts once, hashed as scram-sha-256)
sudo -u postgres psql -c '\password gitea'


# Create user, conventionally git
sudo adduser --system --shell /bin/bash --gecos 'Git Version Control' --group --disabled-password --home /home/git git


# Edit pg_hba.conf (/etc/postgresql/17/main/pg_hba.conf) by hand.
# Add this ABOVE the default "local all all peer" line:
#   local    giteadb    gitea    scram-sha-256

# app.ini ([database] section, /etc/gitea/app.ini) goes in later:
#   [database]
#   DB_TYPE = postgres
#   HOST    = /var/run/postgresql
#   NAME    = giteadb
#   USER    = gitea
#   PASSWD  = <the password you set above>

# postgresql.conf (/etc/postgresql/17/main/postgresql.conf)
# No changes needed for a same-host setup.

# Reload PostgreSQL to apply the new authentication rule.
sudo systemctl reload postgresql

# Test the database (prompts for the gitea password)
psql -U gitea -d giteadb -c 'SELECT 1;'



# ==============================================================================
# 2. Install Gitea from binary
# ==============================================================================

wget https://dl.gitea.com/gitea/28.4.0/gitea-28.4.0-linux-amd64
wget https://dl.gitea.com/gitea/28.4.0/gitea-28.4.0-linux-amd64.sigstore.json

sudo apt install cosign

# Verify the download
cosign verify-blob gitea-28.4.0-linux-amd64 --bundle gitea-28.4.0-linux-amd64.sigstore.json --certificate-oidc-issuer=https://token.actions.githubusercontent.com --certificate-identity-regexp="https://github.com/go-gitea/gitea/.github/workflows/release-.*"

# Only after "Verified OK"
cp gitea-28.4.0-linux-amd64 gitea
chmod +x gitea



sudo mkdir -p /var/lib/gitea/{custom,data,log}

sudo chown -R git:git /var/lib/gitea/

sudo chmod -R 750 /var/lib/gitea/

sudo mkdir /etc/gitea

sudo chown root:git /etc/gitea

sudo chmod 770 /etc/gitea

sudo cp gitea /usr/local/bin/gitea


sudo tee /etc/systemd/system/gitea.service > /dev/null <<'EOF'
[Unit]
Description=Gitea (Git with a cup of tea)
After=network.target
Wants=postgresql.service
After=postgresql.service

[Service]
RestartSec=2s
Type=simple
User=git
Group=git
WorkingDirectory=/var/lib/gitea/
ExecStart=/usr/local/bin/gitea web --config /etc/gitea/app.ini
Restart=always
Environment=USER=git HOME=/home/git GITEA_WORK_DIR=/var/lib/gitea

[Install]
WantedBy=multi-user.target
EOF



sudo systemctl enable gitea


sudo chmod 750 /etc/gitea

sudo chmod 640 /etc/gitea/app.ini


































# ==============================================================================
# 4. Teraform
# ==============================================================================     
sudo apt-get update && sudo apt-get install -y gnupg software-properties-common

## Install HashiCorp's GPG key.
wget -O- https://apt.releases.hashicorp.com/gpg | \
gpg --dearmor | \
sudo tee /usr/share/keyrings/hashicorp-archive-keyring.gpg > /dev/null

#Verify the GPG key's fingerprint.

gpg --no-default-keyring \
--keyring /usr/share/keyrings/hashicorp-archive-keyring.gpg \
--fingerprint

#The gpg command reports the key fingerprint:

/usr/share/keyrings/hashicorp-archive-keyring.gpg
-------------------------------------------------
pub   rsa4096 XXXX-XX-XX [SC]
AAAA AAAA AAAA AAAA
uid         [ unknown] HashiCorp Security (HashiCorp Package Signing) <security+packaging@hashicorp.com>
sub   rsa4096 XXXX-XX-XX [E]


# Add the official HashiCorp repository to your system.

echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(grep -oP '(?<=UBUNTU_CODENAME=).*' /etc/os-release || lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list


#Update apt to download the package information from the HashiCorp repository.

sudo apt update

# Install Terraform from the new repository.

sudo apt-get install terraform

#Verify the Installation

$ terraform -help
Usage: terraform [global options] <subcommand> [args]

The available commands for execution are listed below.
The primary workflow commands are given first, followed by
less common or more advanced commands.

Main commands:


# Add -help to any Terraform command to learn more about what it does and available options.
terraform -help


touch ~/.zshrc

terraform -install-autocomplete



# ==============================================================================
# 8. Ansible
# ==============================================================================  

wget -O - https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(grep -oP '(?<=UBUNTU_CODENAME=).*' /etc/os-release || lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt update && sudo apt install terraform



sudo apt install ansible


