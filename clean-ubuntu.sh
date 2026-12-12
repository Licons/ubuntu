#!/usr/bin/env bash
set -euo pipefail

# Dọn máy Ubuntu: chỉ xoá cache/rác dựng lại được, không đụng dữ liệu.
#   ./clean-ubuntu.sh               dọn phần an toàn (apt, snap, flatpak, journal, log cũ, crash, docker build cache, thumbnail)
#   ./clean-ubuntu.sh -n            chạy thử: in lệnh sẽ chạy, không xoá gì
#   ./clean-ubuntu.sh --trash       thêm: dọn thùng rác
#   ./clean-ubuntu.sh --dev-cache   thêm: cache npm/yarn/pip/uv/NuGet và .angular/cache trong ~/Projects
#                                   (build lần sau chậm hơn, phải tải lại gói)
#   ./clean-ubuntu.sh -a            = --trash --dev-cache (ghép được với -n)
# Không bao giờ tự xoá: docker volume, container đã dừng, image đang có tag — chỉ liệt kê ở cuối.

DRY=0 TRASH=0 DEV=0
for a in "$@"; do
  case $a in
    -n|--dry-run) DRY=1 ;;
    --trash) TRASH=1 ;;
    --dev-cache) DEV=1 ;;
    -a|--all) TRASH=1 DEV=1 ;;
    -h|--help) sed -n '4,12p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Tham số lạ: $a (xem --help)" >&2; exit 1 ;;
  esac
done
[[ $EUID -eq 0 ]] && { echo "Chạy bằng user thường (script tự gọi sudo), không chạy bằng root." >&2; exit 1; }

run() {
  if (( DRY )); then printf '  [dry-run]'; printf ' %q' "$@"; echo; else "$@"; fi
}
size() { sudo du -sh "$@" 2>/dev/null | sort -rh || true; }
has() { command -v "$1" >/dev/null 2>&1; }
step() { echo; echo "==> $*"; }

(( DRY )) || sudo -v
BEFORE=$(df -B1 --output=avail / | tail -1)
df -h /

step "apt: gói thừa, kernel cũ, cache .deb, cấu hình gói đã gỡ (rc)"
if (( DRY )); then
  apt-get -s autoremove --purge | awk '/^Purg/{print "  [dry-run] purge", $2}'
else
  sudo apt-get autoremove --purge -y
fi
size /var/cache/apt/archives
run sudo apt-get clean
mapfile -t RC < <(dpkg -l | awk '/^rc/{print $2}' | grep -vE '^(grub|shim|efibootmgr|os-prober)')
(( ${#RC[@]} )) && run sudo apt-get purge -y "${RC[@]}"
# Không purge gói bootloader còn cấu hình (vd grub-pc ở máy EFI): postrm purge của grub-pc xoá
# /etc/default/grub mà grub-efi đang dùng chung, có thể xoá cả /boot/grub.
dpkg -l | awk '/^rc/{print $2}' | grep -E '^(grub|shim|efibootmgr|os-prober)' | sed 's/^/  giữ (bootloader): /' || true

if has snap; then
  step "snap: bản cũ (disabled), giữ 2 bản mỗi snap"
  while read -r name rev; do
    run sudo snap remove "$name" --revision="$rev"
  done < <(LANG=C snap list --all | awk 'NR>1 && /disabled/{print $1, $3}')
  run sudo snap set system refresh.retain=2
  run sudo find /var/lib/snapd/cache -type f -delete
fi

if has flatpak; then
  step "flatpak: runtime/extension không còn app nào dùng"
  run flatpak uninstall --unused -y --noninteractive
fi

step "journal (giữ 4 tuần, tối đa 200M) + log đã xoay vòng"
run sudo journalctl --vacuum-time=4weeks --vacuum-size=200M
run sudo find /var/log -type f \( -name '*.gz' -o -name '*.[0-9]' -o -name '*.old' \) -delete

step "crash report + coredump"
size /var/crash /var/lib/systemd/coredump
run sudo find /var/crash /var/lib/systemd/coredump -mindepth 1 -type f -delete

if has docker && sudo docker info >/dev/null 2>&1; then
  step "docker: build cache + image dangling (không đụng volume/container)"
  sudo docker system df || true
  run sudo docker builder prune -af
  run sudo docker image prune -f
fi

step "thumbnail"
size "$HOME/.cache/thumbnails"
run rm -rf "$HOME/.cache/thumbnails"

TRASH_DIR="$HOME/.local/share/Trash"
if (( TRASH )); then
  step "thùng rác"
  size "$TRASH_DIR"
  run find "$TRASH_DIR/files" "$TRASH_DIR/info" -mindepth 1 -delete
fi

ANGULAR=()
[[ -d $HOME/Projects ]] && mapfile -t ANGULAR < <(find "$HOME/Projects" -type d -path '*/.angular/cache' -prune 2>/dev/null)
if (( DEV )); then
  step "cache dev (npm, yarn, pip, uv, NuGet, .angular/cache)"
  if has npm; then run npm cache clean --force; fi
  if has yarn; then run yarn cache clean; fi
  if has pip3; then run pip3 cache purge; fi
  if has uv; then run uv cache clean; fi
  if has dotnet; then run dotnet nuget locals all --clear; fi
  # ng serve đang chạy sẽ tự tạo lại cache; xoá lúc đang build chỉ làm lần build đó chậm.
  (( ${#ANGULAR[@]} )) && run rm -rf "${ANGULAR[@]}"
fi

echo
echo "==> Không tự xoá — xem rồi tự quyết:"
if has docker && sudo docker info >/dev/null 2>&1; then
  echo "  docker volume không gắn container nào (có thể là data DB):"
  sudo docker volume ls -qf dangling=true | sed 's/^/    /'
  echo "  container đã dừng:"
  sudo docker ps -a --filter status=exited --format '    {{.Names}}  ({{.Image}}, {{.Status}})'
fi
(( TRASH )) || { echo "  thùng rác (--trash):"; size "$TRASH_DIR" | sed 's/^/    /'; }
if (( ! DEV )); then
  echo "  cache dev (--dev-cache):"
  size "$HOME/.npm" "$HOME/.cache/yarn" "$HOME/.cache/pip" "$HOME/.cache/uv" "$HOME/.nuget/packages" \
    ${ANGULAR[@]+"${ANGULAR[@]}"} | sed 's/^/    /'
fi
echo "  thư mục lớn nhất trong ~/.cache:"
du -xsh "$HOME"/.cache/* 2>/dev/null | sort -rh | head -5 | sed 's/^/    /'

echo
df -h /
AFTER=$(df -B1 --output=avail / | tail -1)
(( DRY )) || echo "Giải phóng: $(numfmt --to=iec $(( AFTER > BEFORE ? AFTER - BEFORE : 0 )))"
