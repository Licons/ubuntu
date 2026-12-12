#!/usr/bin/env bash
set -euo pipefail

# Chép từ archlinux/scripts/apps.sh: dotnet + dotnet tools, npm, agents.
# Chạy sau ubuntu-*-niri.sh (cần nodejs/npm, và PATH của fish có ~/.local/bin, ~/.dotnet/tools).

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo
echo
echo "##################################################"
echo "###          INSTALL DOTNET 8+9+10             ###"
echo "##################################################"
echo
echo

net8="8.0.425"
net9="9.0.318"
net10="10.0.401"

wget -P ~/Downloads https://builds.dotnet.microsoft.com/dotnet/Sdk/$net8/dotnet-sdk-$net8-linux-x64.tar.gz
wget -P ~/Downloads https://builds.dotnet.microsoft.com/dotnet/Sdk/$net9/dotnet-sdk-$net9-linux-x64.tar.gz
wget -P ~/Downloads https://builds.dotnet.microsoft.com/dotnet/Sdk/$net10/dotnet-sdk-$net10-linux-x64.tar.gz

sudo mkdir -p /usr/share/dotnet
sudo tar -xzf ~/Downloads/dotnet-sdk-$net8-linux-x64.tar.gz -C /usr/share/dotnet/
sudo tar -xzf ~/Downloads/dotnet-sdk-$net9-linux-x64.tar.gz -C /usr/share/dotnet/
sudo tar -xzf ~/Downloads/dotnet-sdk-$net10-linux-x64.tar.gz -C /usr/share/dotnet/
sudo ln -sf /usr/share/dotnet/dotnet /usr/bin/dotnet

dotnet --info
dotnet dev-certs https --trust || true

# update thay install: tool chưa có thì cài, đã có thì không lỗi khi chạy lại.
dotnet tool update -g dotnet-ef
dotnet tool update -g dotnet-sonarscanner
dotnet tool update -g microsoft.sqlpackage

rm ~/Downloads/dotnet-sdk-{$net8,$net9,$net10}-linux-x64.tar.gz
cd "$SCRIPT_DIR"

echo
echo
echo "##################################################"
echo "###          INSTALL NPM PACKAGE               ###"
echo "##################################################"
echo
echo

sudo npm i -g bash-language-server

#sudo npm config set allow-scripts=@openapitools/openapi-generator-cli --location=user
#sudo npm i -g @openapitools/openapi-generator-cli
#sudo openapi-generator-cli version-manager set latest

# allow-scripts chỉ có từ npm 11; npm cũ hơn của Ubuntu báo «not a valid npm option» ⇒ bỏ qua.
sudo npm config set allow-scripts=yarn --location=user || true
sudo npm install -g yarn@1.22.22

echo
echo
echo "##################################################"
echo "###                   AGENTS                   ###"
echo "##################################################"
echo
echo

curl -fsSL https://claude.ai/install.sh | bash
curl -fsSL https://hermes-agent.nousresearch.com/install.sh | bash
#~ claude mcp add chrome-devtools npx chrome-devtools-mcp@latest

curl -LsSf https://astral.sh/uv/install.sh | sh
# uv/graphify cài vào ~/.local/bin; chạy từ bash chưa có thư mục này trong PATH thì lệnh sau không thấy.
export PATH="$HOME/.local/bin:$PATH"
uv tool install graphifyy
graphify install

echo
echo "### INSTALLED APPS ###"
