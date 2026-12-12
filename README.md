# ubuntu

Repo này chứa script dựng máy làm việc trên Ubuntu 26.04: niri + DMS + DMS greeter (greetd), kèm cấu hình, app làm việc và dev tools. Bộ cài giống với bộ `niri/*.sh` của repo [archlinux](https://github.com/Licons/archlinux).

## Chọn script

| Máy | Script |
|---|---|
| Ubuntu Desktop (có GNOME/GDM) | `ubuntu-desktop-niri.sh` |
| Ubuntu mini ISO (không có GNOME) | `ubuntu-mini-niri.sh` |

Cả hai script đều kiểm `gdm.service` trước khi cài. Chạy nhầm loại máy thì script dừng ngay. Bản Desktop vẫn chạy lại được sau khi đã gỡ GDM (khi đó greetd đang bật).

## Cách chạy

Chạy bằng user thường có quyền sudo, không chạy bằng root:

```bash
sudo apt install -y git   # Ubuntu Desktop cài mới chưa có git
git clone https://github.com/Licons/ubuntu.git
cd ubuntu
./ubuntu-desktop-niri.sh   # hoặc ./ubuntu-mini-niri.sh
```

Đầu script hỏi tên/email git (bỏ qua nếu `~/.gitconfig` đã có, hoặc đặt sẵn `GIT_NAME=… GIT_EMAIL=… ./ubuntu-desktop-niri.sh`). Chạy xong thì reboot, rồi chọn phiên niri ở màn đăng nhập. Script chạy lại được: các bước đã làm sẽ được bỏ qua, file cấu hình cũ được giữ thành `*.~N~`.

Sau đó (tuỳ chọn) chạy `./apps.sh` để cài .NET SDK 8/9/10 + dotnet tools (`dotnet-ef`, `dotnet-sonarscanner`, `sqlpackage`), gói npm (`bash-language-server`, `yarn`) và agents (Claude Code, Hermes, uv + graphify). Script này chép từ `archlinux/scripts/apps.sh`.

## Script làm những gì

- Thêm PPA `ppa:duxlabs/dux-repo` và `ppa:duxlabs/dms`, cài niri, DMS, quickshell, greetd + `dux-greeter`, xwayland, portal.
- Cài fish (prompt + hàm `oufw`), tmux + foot, fcitx5 + Unikey (`GTK_IM_MODULE=wayland` để Firefox snap gõ được), font Noto/Adwaita.
- Cài theme Layan (GTK, Kvantum, cursor), icon Tela-circle và Nemo + nemo-terminal.
- Cài app làm việc: VLC, LibreOffice, Geany, Meld, GNOME Software + Flatpak, Telegram, GitFourchette; Firefox/Teams chỉ cài flatpak khi máy chưa có bản nào.
- Cài dev tools: Node.js, PostgreSQL, Docker, Azure CLI, zrok, RustDesk (bản preview unattended Wayland).
- Bật zram, ufw (mở 22/80/443), các dịch vụ nền; tạo `~/.gitconfig` với tên/email vừa nhập.
- Ổ `/` mã hoá LUKS (lúc cài Ubuntu chọn «Encrypt with LUKS», Intune đòi mã hoá ổ) và máy có TPM 2.0 ⇒ gắn TPM để boot tự mở khoá, không hỏi passphrase (máy restart rồi remote vào được). Lần đầu script hỏi passphrase LUKS một lần. Passphrase vẫn là đường dự phòng: update BIOS, bật/tắt Secure Boot hay reset TPM thì boot lại hỏi passphrase ⇒ chỉ làm mấy việc đó khi ngồi ở máy.
- Boot splash Plymouth theme anime (`files/plymouth-anime`, GIF 8 khung lặp); máy không có plymouth thì bỏ qua.
- Riêng bản Desktop: gỡ app GNOME/Ubuntu mà phiên niri không dùng, chuyển GDM sang greetd, rồi gỡ luôn phiên GNOME (`gdm3`, `gnome-shell`, `ubuntu-session`). Giữ `gnome-control-center` (mở bằng `env XDG_CURRENT_DESKTOP=GNOME gnome-control-center`), `gnome-online-accounts` và thumbnailer HEIF/WebP/JXL cho Nemo. Lần đầu chạy trong phiên GNOME thì chưa gỡ được: reboot vào niri rồi chạy lại script.

## Quay lại GDM

```bash
sudo apt install gdm3 ubuntu-session
sudo systemctl disable greetd && sudo systemctl enable --force gdm && sudo reboot
```

Muốn gỡ hẳn niri/DMS thì quay lại GDM như trên rồi chạy:

```bash
sudo apt purge niri quickshell dms dux-greeter greetd
sudo add-apt-repository --remove ppa:duxlabs/dux-repo
sudo add-apt-repository --remove ppa:duxlabs/dms
```

## Dọn máy

`clean-ubuntu.sh` chỉ xoá cache và rác dựng lại được: gói thừa và kernel cũ (`apt autoremove --purge`), cache `.deb`, cấu hình gói đã gỡ, bản snap cũ, runtime flatpak không dùng, journal quá 4 tuần/200M, log đã xoay vòng, crash report, docker build cache + image dangling, thumbnail.

```bash
./clean-ubuntu.sh -n          # chạy thử, chỉ in lệnh
./clean-ubuntu.sh             # dọn phần an toàn
./clean-ubuntu.sh --trash     # thêm thùng rác
./clean-ubuntu.sh --dev-cache # thêm cache npm/yarn/pip/uv/NuGet và .angular/cache trong ~/Projects
./clean-ubuntu.sh -a          # cả hai
```

Docker volume, container đã dừng và cấu hình gói bootloader (`grub-pc`…) không bao giờ bị xoá, chỉ được liệt kê ở cuối.

`set-boot-splash.sh` đổi ảnh màn hình khởi động (Plymouth): nhận ảnh tĩnh, GIF hoặc video (tối đa 60 khung), cập nhật `files/plymouth-anime` rồi cài lên máy và build lại initramfs.

```bash
./set-boot-splash.sh ~/Pictures/anh.gif      # fps theo file
./set-boot-splash.sh ~/Pictures/anh.gif 15   # ép 15 fps
./set-boot-splash.sh ~/Pictures/anh.jpg      # ảnh tĩnh
```

## Cấu trúc

- `niri/`: `config.kdl`, cấu hình DMS (`dms/`), `.tmux.conf`, `fix-nemo-terminal.sh`.
- `files/`: theme Layan, zrok, theme Plymouth anime.
- `pictures/`: ảnh dùng trong cấu hình DMS.

`niri/`, `files/` và `pictures/` là bản chép từ repo archlinux. Sửa ở repo nào thì chép sang repo kia.
