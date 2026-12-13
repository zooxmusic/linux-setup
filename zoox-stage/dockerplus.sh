#!/bin/zsh

# https://docs.docker.com/desktop/use-desktop/kubernetes/

# ==============================================================================
# 1. Install and configure Docker+
# ==============================================================================

# Add Docker's official GPG key:
sudo apt update
sudo apt install ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc


# Add the repository to Apt sources:
sudo tee /etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/debian
Suites: $(. /etc/os-release && echo "$VERSION_CODENAME")
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF

sudo apt update
sudo apt install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

#Note
# After installation, verify that Docker is running:

sudo systemctl status docker


#f I Docker is not running, start it manually:
sudo systemctl start docker

#Verify that the installation is successful by running the hello-world image:
sudo docker run hello-world





# ==============================================================================
# 2. Post Docker Install 
# ==============================================================================

# create docker group and add our user to that group

sudo groupadd docker
sudo usermod -aG docker $USER

# Need to logout and log back in

newgrp docker


docker run hello-world



# ==============================================================================
# 3. Install and convigure Kubernetes
# ==============================================================================


curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"


kubectl config use-context docker-desktop
###Headless host Docker Desktop requires a desktop environment. The retrieved installation excerpt doesn’t include the subsequent Docker Engine package-install command.
