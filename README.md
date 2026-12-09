# ubuntu

Repo này chứa script dựng máy làm việc trên Ubuntu 26.04: niri + DMS + DMS greeter (greetd), kèm cấu hình, app làm việc và dev tools. Bộ cài giống với bộ `niri/*.sh` của repo [archlinux](https://github.com/Licons/archlinux).

## Chọn script

| Máy | Script |
|---|---|
| Ubuntu Desktop (có GNOME/GDM) | `ubuntu-desktop-niri.sh` |
| Ubuntu mini ISO (không có GNOME) | `ubuntu-mini-niri.sh` |

Cả hai script đều kiểm `gdm.service` trước khi cài. Chạy nhầm loại máy thì script dừng ngay.

## Cách chạy

Chạy bằng user thường có quyền sudo, không chạy bằng root:

```bash
git clone https://github.com/Licons/ubuntu.git
cd ubuntu
./ubuntu-desktop-niri.sh   # hoặc ./ubuntu-mini-niri.sh
```

Đầu script hỏi tên/email git (bỏ qua nếu `~/.gitconfig` đã có, hoặc đặt sẵn `GIT_NAME=… GIT_EMAIL=… ./ubuntu-desktop-niri.sh`). Chạy xong thì reboot, rồi chọn phiên niri ở màn đăng nhập. Script chạy lại được: các bước đã làm sẽ được bỏ qua, file cấu hình cũ được giữ thành `*.~N~`.

## Script làm những gì

- Thêm PPA `ppa:duxlabs/dux-repo` và `ppa:duxlabs/dms`, cài niri, DMS, quickshell, greetd + `dux-greeter`, xwayland, portal.
- Cài fish (prompt + hàm `oufw`), tmux + foot, fcitx5 + Unikey (`GTK_IM_MODULE=wayland` để Firefox snap gõ được), font Noto/Adwaita.
- Cài theme Layan (GTK, Kvantum, cursor), icon Tela-circle và Nemo + nemo-terminal.
- Cài app làm việc: VLC, LibreOffice, Geany, Meld, GNOME Software + Flatpak, Telegram, GitFourchette; Firefox/Teams chỉ cài flatpak khi máy chưa có bản nào.
- Cài dev tools: Node.js, PostgreSQL, Docker, Azure CLI, zrok, RustDesk (bản preview unattended Wayland).
- Bật zram, ufw (mở 22/80/443), các dịch vụ nền; tạo `~/.gitconfig` với tên/email vừa nhập.
- Riêng bản Desktop: gỡ app GNOME/Ubuntu mà phiên niri không dùng (phiên GNOME vẫn giữ), chuyển GDM sang greetd.

## Quay lại GDM

```bash
sudo systemctl disable greetd && sudo systemctl enable gdm && sudo reboot
```

Muốn gỡ hẳn niri/DMS thì quay lại GDM như trên rồi chạy:

```bash
sudo apt purge niri quickshell dms dux-greeter greetd
sudo add-apt-repository --remove ppa:duxlabs/dux-repo
sudo add-apt-repository --remove ppa:duxlabs/dms
```

## Cấu trúc

- `niri/`: `config.kdl`, cấu hình DMS (`dms/`), `.tmux.conf`, `fix-nemo-terminal.sh`.
- `files/`: theme Layan, zrok.
- `pictures/`: ảnh dùng trong cấu hình DMS.

`niri/`, `files/` và `pictures/` là bản chép từ repo archlinux. Sửa ở repo nào thì chép sang repo kia.
