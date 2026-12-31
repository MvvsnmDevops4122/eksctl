#!/bin/bash

# Stop the script if any command fails
set -e

# Increase disk space for /home and /var directories
# Ignore errors if the partition or volume cannot be extended
growpart /dev/nvme0n1 4 || true
lvextend -r -L +20G /dev/mapper/RootVG-homeVol || true
lvextend -r -L +10G /dev/mapper/RootVG-varVol || true

# Install basic utilities required for downloading and extracting tools
dnf install -y unzip tar git

# Install AWS CLI v2 only if it is not already installed
if ! command -v aws >/dev/null 2>&1; then
  # Download AWS CLI installation package
  curl -sSLo /tmp/awscliv2.zip "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip"

  # Extract the downloaded ZIP file
  unzip -q /tmp/awscliv2.zip -d /tmp

  # Install AWS CLI
  /tmp/aws/install
fi

# Install the latest stable version of kubectl
# First, fetch the latest stable Kubernetes version
KUBECTL_VERSION=$(curl -sSL https://dl.k8s.io/release/stable.txt)

# Download kubectl binary to /usr/local/bin
curl -sSLo /usr/local/bin/kubectl "https://dl.k8s.io/release/$KUBECTL_VERSION/bin/linux/amd64/kubectl"

# Give execute permission to kubectl
chmod +x /usr/local/bin/kubectl

# Install the latest version of eksctl
# Download and extract the eksctl archive into /tmp
curl -sSL "https://github.com/eksctl-io/eksctl/releases/latest/download/eksctl_Linux_amd64.tar.gz" | tar -xz -C /tmp

# Move eksctl binary to /usr/local/bin
mv /tmp/eksctl /usr/local/bin/eksctl

# Give execute permission to eksctl
chmod +x /usr/local/bin/eksctl

# Install the latest version of k9s
# Download and extract only the k9s binary into /tmp
curl -sSL "https://github.com/derailed/k9s/releases/latest/download/k9s_Linux_amd64.tar.gz" | tar -xz -C /tmp k9s

# Move k9s binary to /usr/local/bin
mv /tmp/k9s /usr/local/bin/k9s

# Give execute permission to k9s
chmod +x /usr/local/bin/k9s

# Download kubectx and kubens from the GitHub repository
# Remove the old directory if it already exists
rm -rf /opt/kubectx

# Clone the repository with only the latest commit
git clone --depth 1 https://github.com/ahmetb/kubectx /opt/kubectx

# Create symbolic links for kubens and kubectx
ln -sf /opt/kubectx/kubens /usr/local/bin/kubens
ln -sf /opt/kubectx/kubectx /usr/local/bin/kubectx

# Create symbolic links under /usr/bin
# This makes the tools accessible in non-interactive SSH sessions too
ln -sf /usr/local/bin/kubectl /usr/bin/kubectl
ln -sf /usr/local/bin/eksctl /usr/bin/eksctl
ln -sf /usr/local/bin/k9s /usr/bin/k9s
ln -sf /usr/local/bin/kubens /usr/bin/kubens
ln -sf /usr/local/bin/kubectx /usr/bin/kubectx

# Create AWS CLI symbolic link if AWS CLI is installed
# Ignore errors if the binary is not found
[ -x /usr/local/bin/aws ] && ln -sf /usr/local/bin/aws /usr/bin/aws || true
