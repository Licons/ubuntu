#!/usr/bin/env bash
set -euo pipefail
# sudo xoá env (env_reset) ⇒ export DEBIAN_FRONTEND không tới apt; truyền thẳng qua mọi lệnh sudo.
sudo() { command sudo DEBIAN_FRONTEND=noninteractive "$@"; }
# Ubuntu chưa gộp sbin vào bin: shell gọi script có thể thiếu /usr/sbin (visudo, …) ⇒ tự thêm.
export PATH="$PATH:/usr/local/sbin:/usr/sbin:/sbin"

# Ubuntu Desktop 26.04 (GNOME + GDM): dựng máy làm việc giống bộ niri/*.sh của Arch —
# niri + DMS + DMS greeter (greetd), cấu hình, app làm việc, dev tools;
# gỡ app GNOME/Ubuntu cài sẵn mà phiên niri không dùng, rồi gỡ luôn phiên GNOME (gdm3, gnome-shell).
# Máy này phải có GNOME/GDM (hoặc đã chạy script này rồi). Ubuntu minimal thì dùng ubuntu-mini-niri.sh.
# Gói niri/DMS lấy từ PPA của Dux Labs (đổi tên từ AvengeMedia/DankLinux): ppa:duxlabs/dux-repo, ppa:duxlabs/dms.
# Chạy lại được: apt/flatpak/snap bỏ qua gói đã cài/đã gỡ, các bước cấu hình tự kiểm trước khi làm.
# Lần đầu chạy trong phiên GNOME thì giữ GNOME; reboot vào niri rồi chạy lại để gỡ phiên GNOME.
#
# Quay lại GDM: sudo apt install gdm3 ubuntu-session && sudo systemctl disable greetd \
#               && sudo systemctl enable --force gdm && sudo reboot
# Gỡ niri/DMS:  quay lại GDM như trên, rồi sudo apt purge niri quickshell dms dux-greeter greetd
#               và sudo add-apt-repository --remove ppa:duxlabs/dux-repo ppa:duxlabs/dms

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NIRI_DIR="$SCRIPT_DIR/niri"
[[ $EUID -eq 0 ]] && { echo "Run as normal user, not root."; exit 1; }
# Kiểm đúng loại máy trước khi cài gì.
# Chạy lại sau khi đã gỡ GDM: greetd đã bật thay chỗ GDM.
if ! systemctl cat gdm.service >/dev/null 2>&1 && ! systemctl is-enabled -q greetd 2>/dev/null; then
  echo "Không có gdm.service: script này cho Ubuntu Desktop (GNOME/GDM). Máy minimal dùng ubuntu-mini-niri.sh." >&2
  exit 1
fi

# Tên/email git không ghi cứng (repo public): lấy GIT_NAME/GIT_EMAIL, rồi ~/.gitconfig đang có,
# thiếu thì hỏi ngay từ đầu để không phải chờ giữa lúc cài.
GIT_NAME=${GIT_NAME:-$(git config --global user.name 2>/dev/null || true)}
GIT_EMAIL=${GIT_EMAIL:-$(git config --global user.email 2>/dev/null || true)}
[[ -n $GIT_NAME ]] || read -rp "Git user.name: " GIT_NAME
[[ -n $GIT_EMAIL ]] || read -rp "Git user.email: " GIT_EMAIL
[[ -n $GIT_NAME && -n $GIT_EMAIL ]] || { echo "Cần tên và email git (hoặc đặt GIT_NAME/GIT_EMAIL)." >&2; exit 1; }

echo "==> sudo không hỏi mật khẩu cho $USER"
# Máy cá nhân: chỉ hỏi mật khẩu sudo một lần ở đây, các bước sau và mọi lần sudo trong terminal về sau thì không.
# Ubuntu 26.04 dùng sudo-rs, vẫn đọc /etc/sudoers.d; tên tệp không được có dấu chấm (sudo bỏ qua tệp đó).
# Kiểm cú pháp bằng visudo trước khi chép vào: tệp sudoers sai làm hỏng luôn sudo.
tmp_sudoers="$(mktemp)"
printf '%s ALL=(ALL:ALL) NOPASSWD: ALL\n' "$USER" > "$tmp_sudoers"
visudo -c -f "$tmp_sudoers" >/dev/null
sudo install -m 0440 -o root -g root "$tmp_sudoers" /etc/sudoers.d/90-nopasswd
rm -f "$tmp_sudoers"

APT=(sudo apt-get install -y)

# Minimal ISO có thể thiếu phần thêm PPA; cài trước khi add-apt-repository.
if ! command -v add-apt-repository >/dev/null 2>&1; then
  echo "==> Cài software-properties-common/gnupg trước khi thêm PPA"
  sudo apt-get update
  sudo apt-get install -y software-properties-common gnupg ca-certificates
fi

echo "==> Updating system + PPA Dux Labs"
# add-apt-repository gọi API Launchpad: Launchpad trả 504 là nó crash và script dừng (đã gặp lần chạy đầu)
# ⇒ thử lại 3 lần; PPA đã thêm rồi thì bỏ qua, không gọi Launchpad nữa.
for ppa in dux-repo dms; do
  compgen -G "/etc/apt/sources.list.d/duxlabs-ubuntu-$ppa-*.sources" >/dev/null && continue
  for try in 1 2 3; do
    sudo add-apt-repository -y "ppa:duxlabs/$ppa" && break
    (( try < 3 )) || { echo "Không thêm được ppa:duxlabs/$ppa (Launchpad lỗi); chạy lại script sau." >&2; exit 1; }
    echo "Launchpad lỗi, thử lại sau 15 giây..."; sleep 15
  done
done
sudo apt-get update
sudo apt-get upgrade -y

echo "==> CLI, shell, fonts, input method, nền tảng desktop"

"${APT[@]}" \
  ufw gufw x11-xserver-utils \
  git git-lfs curl wget unzip 7zip less man-db bash-completion jq xz-utils \
  fastfetch fish tmux \
  fcitx5 fcitx5-unikey fcitx5-config-qt fcitx5-frontend-all im-config \
  fonts-noto-core fonts-noto-color-emoji fonts-noto-cjk \
  fonts-dejavu-core fonts-liberation fonts-jetbrains-mono \
  network-manager bluez pipewire pipewire-pulse wireplumber pipewire-audio \
  polkitd upower libsecret-1-0 mesa-vulkan-drivers libvulkan1 \
  fontconfig libglib2.0-bin glib2.0-bin gsettings-desktop-schemas dconf-cli \
  power-profiles-daemon cups-pk-helper

echo "==> Fish (giống niri/1-base.sh + 4-config.sh)"
mkdir -p "$HOME/.config/fish/functions"
# Luôn ghi đè config.fish: không giữ bản mặc định/khởi tạo cũ; dòng công cụ khác thêm vào (Hermes, uv…) sẽ mất,
# PATH dưới đây đã có ~/.local/bin.
cat > "$HOME/.config/fish/config.fish" <<'EOF'
if status is-interactive
    fastfetch
end

set -g fish_greeting
# Ubuntu còn tách /usr/sbin (visudo, ufw…) và snap để lệnh ở /snap/bin: thiếu thì gõ tay không thấy lệnh.
set -gx PATH /usr/bin /usr/local/bin $HOME/.local/bin $HOME/.dotnet/tools $HOME/.opencode/bin /usr/local/sbin /usr/sbin /snap/bin
set -Ux SSL_CERT_DIR "$HOME/.aspnet/dev-certs/trust:/etc/ssl/certs"
set -x DOTNET_CLI_TELEMETRY_OPTOUT 1
set -x LC_ALL C.UTF-8
EOF

cat > "$HOME/.config/fish/functions/fish_prompt.fish" <<'EOF'
function fish_prompt
    set_color purple
    echo (pwd)
    set_color green
    echo -n '> '
    set_color normal
end
EOF

# xhost (gói x11-xserver-utils): cho gufw chạy quyền root hiện cửa sổ qua XWayland.
cat > "$HOME/.config/fish/functions/oufw.fish" <<'EOF'
function oufw
    xhost +SI:localuser:root
    gufw
    xhost -SI:localuser:root
end
EOF

[[ $(getent passwd "$USER" | cut -d: -f7) == /usr/bin/fish ]] || sudo chsh -s /usr/bin/fish "$USER"

echo "==> niri + DMS + greeter"

# xwayland-satellite không Depends xwayland: thiếu nó thì app X11 (gufw…) không mở được.
# niri Recommends alacritty + fuzzel nhưng đã có foot + launcher DMS ⇒ `pkg-` (cú pháp apt: gỡ/không cài).
"${APT[@]}" \
  niri alacritty- fuzzel- xwayland xwayland-satellite quickshell dms dux-greeter greetd \
  matugen cava cliphist wl-clipboard grim slurp qml6-module-qtmultimedia \
  xdg-desktop-portal-gtk gnome-keyring \
  foot nemo

# Ubuntu Desktop đã có GNOME; cài portal bằng APT thường.
"${APT[@]}" xdg-desktop-portal-gnome

echo "==> Font Adwaita Sans/Mono"
# GTK (font-name mặc định) và foot.ini dùng Adwaita Sans/Mono; Ubuntu chỉ đổi sang Ubuntu Sans trong
# phiên GNOME của nó, thiếu font thì niri rơi về Noto Sans / DejaVu Sans Mono.
# Ubuntu không đóng gói Adwaita Mono (fonts-adwaita chỉ kéo theo bản Sans) ⇒ lấy bản upstream của GNOME.
# Không dùng fc-list | grep -q: pipefail lấy mã SIGPIPE (141) của fc-list ⇒ lần nào cũng tải lại.
if [[ $(fc-list) != *AdwaitaMono* ]]; then
  curl -fsSL https://download.gnome.org/sources/adwaita-fonts/49/adwaita-fonts-49.0.tar.xz | tar -xJ -C /tmp
  mkdir -p "$HOME/.local/share/fonts/adwaita"
  cp /tmp/adwaita-fonts-49.0/{sans,mono}/*.ttf "$HOME/.local/share/fonts/adwaita/"
  fc-cache -f "$HOME/.local/share/fonts"
fi
# Font mặc định của phiên niri: niri (hotkey overlay, màn chụp) và app gọi sans-serif/monospace đi qua
# fontconfig ⇒ đặt Adwaita Sans/Mono lên đầu, không thì fontconfig chọn Noto Sans / DejaVu Sans Mono.
mkdir -p "$HOME/.config/fontconfig"
cat > "$HOME/.config/fontconfig/fonts.conf" <<'EOF'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <alias binding="strong">
    <family>sans-serif</family>
    <prefer><family>Adwaita Sans</family></prefer>
  </alias>
  <alias binding="strong">
    <family>sans</family>
    <prefer><family>Adwaita Sans</family></prefer>
  </alias>
  <alias binding="strong">
    <family>monospace</family>
    <prefer><family>Adwaita Mono</family></prefer>
  </alias>
</fontconfig>
EOF
fc-cache -f >/dev/null

echo "==> Environment (giống niri/1-base.sh + 2-desktop.sh; áp cho mọi phiên, kể cả GNOME)"
mkdir -p "$HOME/.config/environment.d"
# GTK_IM_MODULE=wayland: app GTK gõ qua text-input-v3 → niri → fcitx5 (input-method-v2). Module fcitx của
# Firefox snap bị AppArmor chặn DBus tới fcitx5 nên không gõ được. Phiên GNOME không có ibus ⇒ mất gõ tiếng Việt ở app GTK.
cat > "$HOME/.config/environment.d/50-fcitx5.conf" <<'EOF'
GTK_IM_MODULE=wayland
QT_IM_MODULE=fcitx
INPUT_METHOD=fcitx
XMODIFIERS=@im=fcitx
SDL_IM_MODULE=fcitx
EOF
cat > "$HOME/.config/environment.d/90-desktop.conf" <<'EOF'
QT_QPA_PLATFORM=wayland
QT_QPA_PLATFORMTHEME=gtk3
QT_STYLE_OVERRIDE=kvantum
ELECTRON_OZONE_PLATFORM_HINT=auto
TERMINAL=foot
EOF

echo "==> Tắt autostart thừa của Ubuntu/GNOME trong phiên niri (GNOME vẫn chạy như cũ)"
# Bản sao ở ~/.config/autostart che bản /etc/xdg/autostart; chỉ thêm niri vào NotShowIn.
mkdir -p "$HOME/.config/autostart"
for f in org.gnome.Evolution-alarm-notify ubuntu-advantage-notification geoclue-demo-agent ubuntu-report-on-upgrade DejaDup.Monitor; do
  src="/etc/xdg/autostart/$f.desktop"
  [[ -f $src ]] || continue
  old="$(sed -n 's/^NotShowIn=//p' "$src")"
  [[ $old == *niri\;* ]] && continue
  sed -e '/^NotShowIn=/d' -e "/^\[Desktop Entry\]/a NotShowIn=${old}niri;" "$src" > "$HOME/.config/autostart/$f.desktop"
done
# Như niri/2-desktop.sh: udiskie tự mount USB, chỉ chạy trong phiên niri.
cat > "$HOME/.config/autostart/udiskie.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=udiskie
Exec=udiskie --tray
Terminal=false
OnlyShowIn=niri;
EOF
# fcitx5 không tự chạy trong niri (im-launch của im-config không chạy ở đây) ⇒ autostart bằng desktop file của gói.
ln -sf /usr/share/applications/org.fcitx.Fcitx5.desktop "$HOME/.config/autostart/"

echo "==> DMS + niri config"
mkdir -p "$HOME/.config/niri" "$HOME/.config/dms" "$HOME/Pictures/Icons"
dms setup headless --compositor niri --skip-existing
# --backup=numbered: chạy lại không làm mất bản đang dùng (giữ thành *.~N~).
cp -f --backup=numbered "$NIRI_DIR/config.kdl" "$HOME/.config/niri/"
# config.kdl spawn-at-startup script này: float cửa sổ họp của Teams.
install -Dm755 "$NIRI_DIR/teams-float.py" "$HOME/.local/bin/niri-teams-float"
cp -f --backup=numbered "$NIRI_DIR/dms/settings.json" "$NIRI_DIR/dms/plugin_settings.json" "$HOME/.config/dms/"
dms plugins restore "$NIRI_DIR/dms/plugins.lock.json"
cp -f "$SCRIPT_DIR/pictures/duck.png" "$HOME/Pictures/Icons/"
if systemctl --user cat niri.service >/dev/null 2>&1 \
   && systemctl --user cat dms.service >/dev/null 2>&1; then
  systemctl --user add-wants niri.service dms
else
  echo "Không có user session/unit niri+dms; bỏ qua add-wants (greeter sẽ khởi động)."
fi

echo "==> Kvantum (style Qt, theme Layan)"

"${APT[@]}" qt5-style-kvantum qt6-style-kvantum qt5ct qt6ct

echo "==> Theme Layan + cursor Layan + icon Tela-circle (mọi màu, như tela-circle-icon-theme-all của Arch)"
mkdir -p "$HOME/.icons" "$HOME/.themes"
tar -xf "$SCRIPT_DIR/files/Layan-Dark.tar.xz" -C "$HOME/.themes"
sudo mkdir -p /usr/share/Kvantum
sudo tar -xf "$SCRIPT_DIR/files/Layan-Kvantum.tar.xz" -C /usr/share/Kvantum
mkdir -p "$HOME/.config/Kvantum"
cat > "$HOME/.config/Kvantum/kvantum.kvconfig" <<'EOF'
[General]
theme=Layan
EOF
tar -xf "$SCRIPT_DIR/files/Layan-white-cursors.tar.xz" -C "$HOME/.icons"
if [[ ! -d $HOME/.local/share/icons/Tela-circle-nord-dark ]]; then
  rm -rf /tmp/tela-circle
  git clone --depth 1 https://github.com/vinceliuice/Tela-circle-icon-theme.git /tmp/tela-circle
  /tmp/tela-circle/install.sh -a
fi
# DMS chỉ sinh cursor.kdl khi đổi cursor trong Settings; settings.json chép vào không kích hoạt
# ⇒ ghi sẵn đúng nội dung DMS sẽ sinh. gsettings dùng chung cho cả phiên GNOME.
cat > "$HOME/.config/niri/dms/cursor.kdl" <<'EOF'
// ! DO NOT EDIT !
// ! AUTO-GENERATED BY DMS !
// ! CHANGES WILL BE OVERWRITTEN !
// ! PLACE YOUR CUSTOM CONFIGURATION ELSEWHERE !

cursor {
    xcursor-theme "Layan-white-cursors"
    xcursor-size 24
}
EOF
gsettings set org.gnome.desktop.interface cursor-theme 'Layan-white-cursors'
gsettings set org.gnome.desktop.interface cursor-size 24
gsettings set org.gnome.desktop.interface gtk-theme 'Layan-Dark'
gsettings set org.gnome.desktop.interface icon-theme 'Tela-circle-purple-dark'
# Ngoài GNOME, GTK đọc theme từ settings.ini chứ không từ gsettings: thiếu tệp này thì GTK rơi về
# /etc/gtk-3.0/settings.ini của Ubuntu (Yaru) — app XWayland và fastfetch báo Yaru dù gsettings là Layan.
for v in 3.0 4.0; do
  mkdir -p "$HOME/.config/gtk-$v"
  cat > "$HOME/.config/gtk-$v/settings.ini" <<'EOF'
[Settings]
gtk-theme-name=Layan-Dark
gtk-icon-theme-name=Tela-circle-purple-dark
gtk-cursor-theme-name=Layan-white-cursors
gtk-cursor-theme-size=24
gtk-font-name=Adwaita Sans 10
gtk-application-prefer-dark-theme=1
EOF
done
# Cursor mặc định cho app X11/XWayland (không đọc cursor.kdl của niri).
mkdir -p "$HOME/.icons/default"
cat > "$HOME/.icons/default/index.theme" <<'EOF'
[Icon Theme]
Inherits=Layan-white-cursors
EOF
gsettings set org.gnome.desktop.interface font-name 'Adwaita Sans 10'
gsettings set org.gnome.desktop.interface document-font-name 'Adwaita Sans 10'
gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark'

echo "==> Nemo: terminal mặc định + nemo-terminal"
# Như niri/2-desktop.sh: «Open in Terminal» của Nemo mở foot.
# Nemo (cả bản Ubuntu) đọc schema Cinnamon, không đọc org.gnome…terminal; schema do cinnamon-desktop-data
# (dependency của nemo) cài. Mặc định là gnome-terminal — Ubuntu 26.04 không có ⇒ bấm «Open in Terminal» không ra gì.
# foot luôn chạy tmux session main ⇒ không mở cửa sổ foot mới mà mở tab tmux mới ở thư mục đang xem
# (niri/nemo-open-terminal.sh); chưa có session thì mới mở foot.
# Ubuntu không đóng gói nemo-terminal ⇒ fix-nemo-terminal.sh cài bản upstream qua nemo-python.
install -Dm755 "$NIRI_DIR/nemo-open-terminal.sh" "$HOME/.local/bin/nemo-open-terminal"
gsettings set org.cinnamon.desktop.default-applications.terminal exec "$HOME/.local/bin/nemo-open-terminal"

"${APT[@]}" nemo-python gir1.2-vte-2.91

"$NIRI_DIR/fix-nemo-terminal.sh"
# Schema do fix-nemo-terminal.sh cài ⇒ đặt sau bước đó.
gsettings set org.nemo.extensions.nemo-terminal default-terminal-height 8

echo "==> foot + tmux"
mkdir -p "$HOME/.config/foot"
cat > "$HOME/.config/foot/foot.ini" <<'EOF'
[main]
font=Adwaita Mono:size=10
# Gạch chân 2px sát đáy ô: vạch tím của tab tmux đang chọn không đè lên chữ
underline-offset=3px
underline-thickness=2px

shell=tmux new-session -A -s main
EOF
cp -f --backup=numbered "$NIRI_DIR/.tmux.conf" "$HOME/"
mkdir -p "$HOME/.config/fastfetch" && cp -f "$NIRI_DIR/fastfetch.jsonc" "$HOME/.config/fastfetch/config.jsonc"

echo "==> nwg-look (GUI chỉnh GTK theme/icon/cursor)"

"${APT[@]}" nwg-look

echo "==> Desktop applications (giống niri/3-work-apps.sh)"
# libreoffice chỉ có sẵn khi cài kiểu "Extended selection"; có rồi thì apt bỏ qua.
# GNOME Software là app store cho cả .deb và Flatpak, không dùng snap.
# Thêm app/archive/ảnh/audio/bluetooth/gvfs/udisks để máy minimal đủ dùng
# (bản Arch có gói riêng; Ubuntu gom vào package này).

"${APT[@]}" \
  vlc ffmpeg libreoffice \
  meld geany geany-plugins \
  gnome-software gnome-software-plugin-flatpak \
  flatpak \
  papers loupe \
  nemo-fileroller file-roller viewnior \
  gnome-calculator gnome-characters \
  pavucontrol blueman \
  gvfs gvfs-backends tumbler udisks2 udiskie \
  network-manager-gnome system-config-printer

echo "==> Dev tools"

"${APT[@]}" \
  nodejs npm \
  postgresql \
  docker.io docker-compose-v2 docker-buildx \
  libfuse2t64 \
  python3-openpyxl python3-opencv python3-docx

echo "==> Flatpak apps (không có trong repo Ubuntu)"
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak install -y flathub org.telegram.desktop org.gitfourchette.gitfourchette
# Firefox/Teams: giữ bản đang có (snap hoặc flatpak), chỉ cài flatpak khi chưa có bản nào.
has_app() { snap list "$1" >/dev/null 2>&1 || flatpak info "$2" >/dev/null 2>&1; }
has_app firefox org.mozilla.firefox || flatpak install -y flathub org.mozilla.firefox
has_app teams-for-linux com.github.IsmaelMartinez.teams_for_linux || flatpak install -y flathub com.github.IsmaelMartinez.teams_for_linux

echo "==> RustDesk (preview unattended Wayland)"
# Ubuntu không có RustDesk trong repo. Bản standard mới nhất 1.5.5 vẫn phải bấm Accept và
# Share Screen ở máy remote khi đã login; preview unattended-wayland chỉ có tới 1.5.3,
# chỉ x86_64, và cho unattended + đăng nhập lại sau reboot (xem release 1.5.3).
# Gói này Conflicts/Replaces/Provides: rustdesk; script gỡ bản standard cũ trước rồi cài.
RD_VERSION="1.5.3"
RD_DEB="/tmp/rustdesk-unattended-wayland-${RD_VERSION}-x86_64.deb"
if [[ $(uname -m) != x86_64 ]]; then
  echo "RustDesk unattended-wayland preview chỉ có x86_64; bỏ qua."
else
  curl -fsSL -o "$RD_DEB" \
    "https://github.com/rustdesk/rustdesk/releases/download/${RD_VERSION}/rustdesk-unattended-wayland-${RD_VERSION}-x86_64.deb"
  # Máy mới không có gói rustdesk trong repo ⇒ apt purge báo lỗi 100; chỉ gỡ khi đã cài.
  if dpkg -s rustdesk >/dev/null 2>&1; then sudo apt-get purge -y rustdesk; fi
  sudo apt-get install -y "$RD_DEB"
fi

echo "==> Azure CLI (repo Microsoft, bản trong Ubuntu đã bị bỏ)"
command -v az >/dev/null || curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash

echo "==> zrok"
sudo tar -xzf "$SCRIPT_DIR/files/zrok_1.1.4_linux_amd64.tar.gz" -C /usr/local/bin zrok
sudo chmod +x /usr/local/bin/zrok

echo "==> zram (giống máy Arch; swapfile của Ubuntu vẫn giữ, ưu tiên thấp hơn)"

"${APT[@]}" systemd-zram-generator
sudo tee /etc/systemd/zram-generator.conf <<'EOF'
[zram0]
zram-size = ram / 2
compression-algorithm = zstd
swap-priority = 100
EOF

sudo tee /etc/sysctl.d/99-memory.conf <<'EOF'
vm.swappiness=150
vm.vfs_cache_pressure=100
EOF

sudo sysctl --system
sudo systemctl daemon-reload
sudo systemctl start /dev/zram0

echo "==> Services"
sudo systemctl enable --now docker.service
sudo usermod -aG docker "$USER"
git lfs install --skip-repo
# Bật dịch vụ nền desktop; bỏ qua đơn vị không có (máy tối giản).
for svc in NetworkManager.service bluetooth.service polkit.service upower.service; do
  if systemctl cat "$svc" >/dev/null 2>&1; then
    sudo systemctl enable --now "$svc"
  fi
done
# App GUI (gufw, Cài đặt, pkexec, Software…) xin quyền qua polkit: cho $USER qua luôn, không hiện hộp mật khẩu.
# polkitd tự nạp lại rules.d khi tệp đổi, không cần restart.
sudo tee /etc/polkit-1/rules.d/49-nopasswd.rules >/dev/null <<EOF
polkit.addRule(function(action, subject) {
    if (subject.user == "$USER") {
        return polkit.Result.YES;
    }
});
EOF
sudo chmod 0644 /etc/polkit-1/rules.d/49-nopasswd.rules
# Ubuntu mặc định dùng ibus: chuyển sang fcitx5 để gõ Unikey.
im-config -n fcitx5

sudo ufw default deny incoming
sudo ufw default allow outgoing
# Mở SSH trước khi bật firewall để không khóa kết nối từ xa.
sudo ufw allow 22/tcp
sudo ufw allow http
sudo ufw allow https
sudo ufw --force enable

echo "==> Gỡ app GNOME/Ubuntu cài sẵn mà phiên niri không dùng"
# Đã có thay thế: ptyxis → foot, gnome-text-editor → geany, showtime/rhythmbox → vlc, ibus → fcitx5.
# GIỮ: nautilus (xdg-desktop-portal-gnome phụ thuộc — portal chọn file của niri cần nó),
#      tecla (gnome-control-center phụ thuộc), papers (xem PDF), loupe (xem ảnh), gnome-calculator, gnome-characters.
REMOVE=(
  ptyxis gnome-text-editor gnome-calendar gnome-clocks gnome-snapshot gnome-logs gnome-initial-setup
  yelp gnome-user-docs ubuntu-docs deja-dup rhythmbox shotwell showtime simple-scan transmission-gtk
  remmina resources baobab orca usb-creator-gtk thunderbird
  update-manager update-notifier ubuntu-report apport apport-gtk whoopsie
  ibus ibus-data ibus-gtk ibus-table brltty speech-dispatcher speech-dispatcher-espeak-ng modemmanager spice-vdagent
)
# Gỡ gói thuộc ubuntu-desktop(-minimal) sẽ gỡ luôn hai metapackage đó ⇒ mọi gói chúng kéo vào thành
# «auto» và một lần `apt autoremove` sau này sẽ gỡ cả GNOME. Đánh dấu manual các gói còn giữ trước.
# Máy minimal không có metapackage này ⇒ chỉ đánh dấu khi có ít nhất một được cài.
meta_desktop="$(dpkg-query -W -f='${db:Status-Abbrev}\n' ubuntu-desktop ubuntu-desktop-minimal 2>/dev/null || true)"
if grep -q '^ii' <<<"$meta_desktop"; then
  mapfile -t KEEP < <(apt-cache depends --no-pre-depends --no-suggests --no-conflicts --no-breaks \
      --no-replaces --no-enhances ubuntu-desktop ubuntu-desktop-minimal 2>/dev/null \
    | awk '/^ *(Depends|Recommends):/{print $2}' | grep -v '^<' | sort -u \
    | grep -vxF -f <(printf '%s\n' "${REMOVE[@]}") \
    | xargs -r dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' 2>/dev/null | awk '$1=="ii"{print $2}')
  (( ${#KEEP[@]} )) && sudo apt-mark manual "${KEEP[@]}" >/dev/null
fi
mapfile -t INSTALLED < <(dpkg-query -W -f='${db:Status-Abbrev} ${binary:Package}\n' "${REMOVE[@]}" 2>/dev/null | awk '$1=="ii"{print $2}')
(( ${#INSTALLED[@]} )) && sudo apt-get remove -y --purge "${INSTALLED[@]}"
# Gỡ app snap; giữ base/core/mesa/gtk, snapd và snapd-desktop-integration (phụ trợ hệ thống).
# Không gỡ firefox/teams-for-linux: bản snap đang dùng thì giữ. Chạy lại: snap list báo không có ⇒ bỏ qua.
if command -v snap >/dev/null 2>&1; then
  for s in snap-store thunderbird firmware-updater hwctl prompting-client desktop-security-center; do
    if snap list "$s" >/dev/null 2>&1; then
      sudo snap remove --purge "$s"
    fi
  done
else
  echo "Không có snapd; bỏ qua gỡ app snap."
fi

echo "==> LUKS: TPM 2.0 tự mở khoá ổ khi boot"
# Máy chạy 24/7, restart rồi remote vào: hỏi passphrase lúc boot là kẹt (initramfs chưa có mạng/Tailscale).
# Intune bắt mã hoá ổ ⇒ cài Ubuntu chọn «Encrypt with LUKS»; bước này gắn TPM, passphrase lúc cài giữ làm dự phòng.
# PCR 7 (trạng thái Secure Boot): update kernel không ảnh hưởng; update BIOS, bật/tắt Secure Boot, reset TPM ⇒ lại hỏi passphrase.
# Module tpm2-tss của dracut cần lệnh tpm2 (tpm2-tools): thiếu thì initramfs không có TPM, boot vẫn hỏi passphrase.
LUKS_DEV=$(lsblk -nslpo NAME,FSTYPE "$(findmnt -nvo SOURCE /)" | awk '$2=="crypto_LUKS"{print $1; exit}')
if [[ -z "$LUKS_DEV" ]]; then
  echo "/ không nằm trên LUKS; bỏ qua."
elif [[ ! -e /dev/tpmrm0 ]]; then
  echo "Không có TPM 2.0; boot vẫn hỏi passphrase LUKS."
else
  "${APT[@]}" tpm2-tools
  # Không pipe sang grep -q: grep thoát sớm ⇒ lệnh trước nhận SIGPIPE (141), pipefail coi cả dòng là lỗi.
  if [[ $(sudo cryptsetup luksDump "$LUKS_DEV") != *systemd-tpm2* ]]; then
    echo "Nhập passphrase LUKS đang có để gắn TPM:"
    sudo systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs=7 "$LUKS_DEV"
  fi
  # Thêm tpm2-device=auto vào cột options của dòng crypttab ứng với ổ này (dòng đã có thì để nguyên).
  LUKS_UUID=$(sudo cryptsetup luksUUID "$LUKS_DEV")
  CRYPTTAB_NEW=$(mktemp)
  sudo awk -v u="$LUKS_UUID" -v d="$LUKS_DEV" 'BEGIN{OFS="\t"}
    $1 !~ /^#/ && (index($2, u) || $2 == d) && $4 !~ /tpm2-device=/ {
      if ($3 == "") $3 = "none"
      $4 = ($4 == "" ? "luks" : $4) ",tpm2-device=auto"
    } 1' /etc/crypttab > "$CRYPTTAB_NEW"
  grep -qF "$LUKS_UUID" "$CRYPTTAB_NEW" || grep -qF "$LUKS_DEV" "$CRYPTTAB_NEW" \
    || { echo "/etc/crypttab không có dòng cho $LUKS_DEV; sửa tay rồi chạy lại."; exit 1; }
  if ! sudo cmp -s "$CRYPTTAB_NEW" /etc/crypttab; then
    sudo cp --backup=numbered "$CRYPTTAB_NEW" /etc/crypttab
  fi
  rm -f "$CRYPTTAB_NEW"
  # Dựng lại initramfs khi còn thiếu module TPM (crypttab vừa đổi hoặc vừa cài tpm2-tools).
  # lsinitrd in ~2300 dòng: `lsinitrd | grep -q` luôn trả 141 dưới pipefail dù có module ⇒ script dừng
  # ở đây, không tới bước Plymouth/greeter (đã gặp). So khớp trên output đã đọc hết.
  has_tpm_initrd() { [[ $(sudo lsinitrd "/boot/initrd.img-$(uname -r)") == *libtss2-tcti-device* ]]; }
  has_tpm_initrd || sudo update-initramfs -u
  has_tpm_initrd || { echo "initramfs chưa có TPM; boot sẽ hỏi passphrase."; exit 1; }
  echo "Gắn TPM xong. Reboot thử ngay tại máy: phải vào thẳng greeter, không hỏi passphrase."
fi

echo "==> Boot splash Plymouth: theme anime (GIF lặp, files/plymouth-anime)"
# Chỉ áp khi máy có plymouth; GRUB cần "splash" trong GRUB_CMDLINE_LINUX_DEFAULT thì mới hiện.
if dpkg -s plymouth >/dev/null 2>&1; then
  T=/usr/share/plymouth/themes
  sudo install -Dm644 -t "$T/anime" "$SCRIPT_DIR"/files/plymouth-anime/*
  sudo update-alternatives --install "$T/default.plymouth" default.plymouth "$T/anime/anime.plymouth" 200
  sudo update-alternatives --set default.plymouth "$T/anime/anime.plymouth"
  sudo update-initramfs -u
else
  echo "Không có plymouth; bỏ qua boot splash."
fi

echo "==> Greeter: GDM -> greetd + DMS greeter"
# Chỉ disable, không stop: phiên GNOME đang mở vẫn chạy tới lúc reboot. Chạy lại khi GDM đã gỡ ⇒ bỏ qua.
has_gdm() { systemctl cat gdm.service >/dev/null 2>&1; }
if has_gdm; then sudo systemctl disable gdm; fi
# Cài greeter lỗi thì bật lại GDM, tránh khởi động vào TTY trống.
if ! dms-greeter install --yes; then
  if has_gdm; then
    sudo systemctl enable gdm
    echo "dms-greeter install lỗi: đã bật lại GDM. Phiên niri vẫn chọn được ở màn đăng nhập GDM."
  else
    echo "dms-greeter install lỗi và máy không còn GDM: sửa greeter trước khi reboot." >&2
  fi
  exit 1
fi
# Tự đăng nhập rồi DMS khoá ngay: sau reboot RustDesk chạy dưới user; ở màn greeter nó nối được rồi đứt sau 6s.
sudo grep -q '^\[initial_session\]' /etc/greetd/config.toml ||
  printf '\n[initial_session]\ncommand = "niri-session"\nuser = "%s"\n' "$USER" | sudo tee -a /etc/greetd/config.toml >/dev/null
jq '.lockAtStartup = true' ~/.config/dms/settings.json > ~/.config/dms/settings.json.tmp && mv ~/.config/dms/settings.json.tmp ~/.config/dms/settings.json

echo "==> Gỡ phiên GNOME (GDM, gnome-shell); giữ Settings, Online Accounts, thumbnail HEIF/WebP/JXL"
# GIỮ (cài tường minh ⇒ manual, autoremove không cuốn đi): gnome-control-center (kéo theo tecla, mutter-common),
# gnome-online-accounts, thumbnailer ảnh của Nemo. Portal GNOME + nautilus + xwayland đã cài tường minh ở trên.
# Settings chỉ mở khi XDG_CURRENT_DESKTOP=GNOME: env XDG_CURRENT_DESKTOP=GNOME gnome-control-center
"${APT[@]}" gnome-control-center gnome-online-accounts heif-thumbnailer webp-pixbuf-loader libjxl-gdk-pixbuf
GNOME_RM=(
  gdm3 gnome-shell gnome-shell-common gnome-shell-ubuntu-extensions ubuntu-session gnome-session-bin
  gnome-session-common yaru-theme-gnome-shell libgdm1 gir1.2-gdm-1.0 gir1.2-mutter-18 switcheroo-control
  libgnome-desktop-3-20t64 libgnome-qr-4-0 gir1.2-accountsservice-1.0 gir1.2-atspi-2.0 gir1.2-dbusmenu-glib-0.4
  gir1.2-gcr-4 gir1.2-gck-2 gir1.2-geoclue-2.0 gir1.2-gnomeautoar-0.1 gir1.2-gnomebg-4.0 gir1.2-gnomebluetooth-3.0
  gir1.2-gnomedesktop-3.0 gir1.2-gnomeqr-4.0 gir1.2-gstreamer-1.0 gir1.2-gweather-4.0 gir1.2-ibus-1.0
  gir1.2-nma4-1.0 gir1.2-rsvg-2.0 gir1.2-snapd-2 gir1.2-soup-3.0 gir1.2-upowerglib-1.0
)
mapfile -t GNOME_INSTALLED < <(dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' "${GNOME_RM[@]}" 2>/dev/null | awk '$1=="ii"{print $2}')
if systemctl is-active -q gdm 2>/dev/null; then
  echo "Đang chạy trong phiên GDM/GNOME: chưa gỡ GNOME. Reboot vào niri rồi chạy lại script."
elif (( ${#GNOME_INSTALLED[@]} )); then
  # prerm của gdm3 trỏ display-manager.service theo tệp này; còn ghi gdm3 thì greetd mất chỗ ⇒ boot không có greeter.
  echo /usr/sbin/greetd | sudo tee /etc/X11/default-display-manager >/dev/null
  # Không reload thì prerm stop gdm3 báo «Unit gdm.service not loaded» và dpkg dừng (đã gặp).
  sudo systemctl daemon-reload
  sudo apt-get purge -y --autoremove "${GNOME_INSTALLED[@]}"
  sudo systemctl enable --force greetd
fi

cat <<EOF > ~/.gitconfig
[user]
    name = $GIT_NAME
    email = $GIT_EMAIL
[credential]
    helper = store
[core]
    autocrlf = input
[filter "lfs"]
    smudge = git-lfs smudge -- %f
    process = git-lfs filter-process
    required = true
    clean = git-lfs clean -- %f
EOF

# Như niri/4-config.sh: chỉ tạo khung khi chưa có, không ghi đè token thật.
[[ -e ~/.git-credentials ]] || cat <<EOF > ~/.git-credentials
https://Loyalstar:@dev.azure.com
https://licons:@github.com
EOF

echo
echo "Done. Lưu việc đang làm rồi reboot; ở màn đăng nhập chọn phiên niri (nhận luôn nhóm docker + fcitx5)."
echo "Log DMS: journalctl --user -u dms -f"
