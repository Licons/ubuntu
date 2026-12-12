#!/usr/bin/env bash
# Đổi ảnh boot splash Plymouth (theme anime).
# Dùng: ./set-boot-splash.sh <ảnh | gif | video> [fps]
#   - Ảnh tĩnh (png/jpg…) ⇒ 1 khung; GIF/video ⇒ lặp, fps lấy theo file nếu không truyền.
#   - Cập nhật files/plymouth-anime trong repo (để script cài máy dùng ảnh mới) rồi cài lên máy.
set -euo pipefail

[[ $# -ge 1 && -f $1 ]] || { echo "Dùng: $0 <ảnh|gif|video> [fps]"; exit 1; }
SRC=$1
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/files/plymouth-anime"
T=/usr/share/plymouth/themes
MAX=60 # mỗi khung 1080p ~0.5–2 MB nằm trong initramfs (/boot)

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
# Thu nhỏ nếu rộng hơn 1920, giữ tỉ lệ; ảnh nhỏ hơn để nguyên, Plymouth tự giãn.
ffmpeg -v error -i "$SRC" -vf "scale='min(1920,iw)':-2" -start_number 0 "$TMP/frame-%d.png"
n=$(find "$TMP" -name 'frame-*.png' | wc -l)
((n >= 1)) || { echo "Không tách được khung nào từ $SRC"; exit 1; }
((n <= MAX)) || { echo "$n khung là quá nhiều (tối đa $MAX): cắt ngắn GIF/video trước."; exit 1; }

fps=${2:-$(ffprobe -v error -select_streams v:0 -show_entries stream=avg_frame_rate -of csv=p=0 "$SRC")}
# Plymouth vẽ lại ~50 lần/giây ⇒ số lần vẽ mỗi khung = 50/fps (tối thiểu 1); fps 0/0 (ảnh tĩnh) ⇒ 10.
step=$(awk -v f="$fps" 'BEGIN{split(f,a,"/"); v=(a[2]>0)?a[1]/a[2]:a[1]; if(v<=0)v=10; s=int(50/v+0.5); print (s<1)?1:s}')

rm -f "$DIR"/frame-*.png
mv "$TMP"/frame-*.png "$DIR/"
sed -i "s/^n = .*;/n = $n;/; s/^step = .*;/step = $step;/" "$DIR/anime.script"
echo "==> $n khung, $step lần vẽ/khung (~$((50 / step)) fps)"

sudo rm -rf "$T/anime"
sudo install -Dm644 -t "$T/anime" "$DIR"/*
sudo update-alternatives --install "$T/default.plymouth" default.plymouth "$T/anime/anime.plymouth" 200 >/dev/null
sudo update-alternatives --set default.plymouth "$T/anime/anime.plymouth"
sudo update-initramfs -u
echo "Xong. Reboot để xem."
