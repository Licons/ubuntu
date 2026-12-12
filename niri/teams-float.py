#!/usr/bin/env python3
# Float mọi cửa sổ Teams (flatpak) mở thêm khi đã có cửa sổ Teams khác: meeting, call, compact view.
# Không dùng window-rule theo title vì Teams đặt title «Meeting…» sau lúc mở, mà niri chỉ áp open-floating lúc mở.
import json, subprocess

APP = "com.github.IsmaelMartinez.teams_for_linux"


def to_float(ids, ev):
    """Cập nhật ids (cửa sổ Teams đang mở), trả id cần float hoặc None."""
    if "WindowsChanged" in ev:  # ảnh chụp lúc mới nối vào: không float cửa sổ có sẵn
        ids.clear()
        ids.update(w["id"] for w in ev["WindowsChanged"]["windows"] if w["app_id"] == APP)
    elif "WindowClosed" in ev:
        ids.discard(ev["WindowClosed"]["id"])
    elif "WindowOpenedOrChanged" in ev:
        w = ev["WindowOpenedOrChanged"]["window"]
        if w["app_id"] == APP and w["id"] not in ids:
            had_main = bool(ids)
            ids.add(w["id"])
            if had_main and not w["is_floating"]:
                return w["id"]
    return None


def _check():
    ids = set()
    win = lambda i, app=APP, fl=False: {"id": i, "app_id": app, "is_floating": fl}
    assert to_float(ids, {"WindowsChanged": {"windows": [win(1), win(2, "foot")]}}) is None
    assert to_float(ids, {"WindowOpenedOrChanged": {"window": win(1)}}) is None  # đổi title cửa sổ chính
    assert to_float(ids, {"WindowOpenedOrChanged": {"window": win(3)}}) == 3  # cửa sổ họp
    assert to_float(ids, {"WindowOpenedOrChanged": {"window": win(3)}}) is None
    assert to_float(ids, {"WindowOpenedOrChanged": {"window": win(4, "foot")}}) is None
    to_float(ids, {"WindowClosed": {"id": 1}})
    to_float(ids, {"WindowClosed": {"id": 3}})
    assert to_float(ids, {"WindowOpenedOrChanged": {"window": win(5)}}) is None  # Teams mở lại: cửa sổ chính


if __name__ == "__main__":
    _check()
    ids = set()
    with subprocess.Popen(["niri", "msg", "-j", "event-stream"], stdout=subprocess.PIPE, text=True) as p:
        for line in p.stdout:
            wid = to_float(ids, json.loads(line))
            if wid is not None:
                subprocess.run(["niri", "msg", "action", "move-window-to-floating", "--id", str(wid)])
