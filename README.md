# Spitide

**Spitide** là tweak mã nguồn mở cho thiết bị iOS jailbreak, mang đến giao diện Now Playing phong cách **deco** cùng lời bài hát đồng bộ, dành riêng cho **Spotify v8.4.26**.

> Spitide là dự án độc lập, **không liên kết, không được tài trợ, bảo trợ hay xác nhận bởi Spotify AB**. "Spotify" là nhãn hiệu của Spotify AB.

## Tính tương thích

- Khóa và tối ưu cho **Spotify 8.4.26**. Lúc khởi chạy, tweak kiểm tra `CFBundleShortVersionString`; sai phiên bản thì **tự tắt** (không hook gì) để tránh crash.
- Fat binary **armv7 + arm64**, deployment target iOS 9.0.
- Giao diện thích ứng: màn hình rộng (iPad) chia đôi; màn hình hẹp (iPhone) xếp dọc.

## Tính năng

- Now Playing deco thay màn hình mặc định: ảnh bìa (lấy từ UI của Spotify), thanh tua, prev / play-pause / next, ±15s.
- **4 chế độ lời**: Từng câu · Tích lũy · Danh sách · Từng chữ. Nguồn: [LRCLIB](https://lrclib.net), dự phòng Netease; cache trên đĩa.
- **Ambient** 3 màu từ ảnh bìa + đốm sáng trôi chậm, hoặc **bảng màu** có sẵn (Spotify, Dracula, Nord, Rosé Pine, Catppuccin Mocha, Gruvbox, Tokyo Night, Hoàng hôn, Đại dương) hoặc file `Documents/Spitide-theme.ini` tự viết.
- Cài đặt nằm trong **Settings của Spotify** (dòng "Spitide" cuối danh sách).
- Tiết kiệm tài nguyên cho máy 512MB.

## Đối chiếu với Spicetify

Spicetify là công cụ vá Spotify **desktop** (web/Electron); Spitide chạy trên Spotify **iOS native**, nên chỉ chuyển được những gì có thể. Bảng dưới đây là danh sách extension/app dựng sẵn của Spicetify và tình trạng tương ứng:

| Spicetify | Spitide |
|---|---|
| Full App Display | ✅ Now Playing toàn màn hình (ảnh bìa + nền động) |
| Pop-up Lyrics | ✅ Mini lyrics nổi trên mọi màn hình (bật trong cài đặt) |
| Lyrics Plus (custom app) | ✅ Lời đồng bộ, 4 chế độ, chỉnh cỡ chữ / lệch thời gian, nhiều nguồn (LRCLIB + Netease). Không có dịch lời |
| Loopy Loop | ✅ Nút A / B trên trình phát, vạch đánh dấu trên thanh tua |
| Trash Bin | ✅ Nút Rác (giữ lâu = chặn nghệ sĩ), tự bỏ qua; quản lý trong cài đặt |
| Bookmark | ⚠️ Lưu bài + mốc thời gian, tua lại khi bài đang phát. Không mở được trang/bài theo link (iOS không có API) |
| Keyboard Shortcut | ⚠️ Phím tắt cho bàn phím ngoài trong trình phát (không điều hướng toàn app) |
| Theme / color.ini | ⚠️ Bảng màu + file `Spitide-theme.ini` cho giao diện của Spitide (không đổi màu toàn bộ Spotify) |
| Shuffle+ | ❌ Cần API hàng đợi/context không có trên bản native |
| Christian Spotify / Auto Skip Videos | ❌ Không đọc được cờ explicit / video |
| WebNowPlaying | ❌ Dành cho Rainmeter (Windows) |
| Marketplace, custom apps (Reddit, New Releases), CSS inject | ❌ Phụ thuộc web client |

## Cài đặt

Tải `.deb` từ tab **Releases** (hoặc Actions → Artifacts), cài bằng Filza/dpkg rồi mở lại Spotify. Bản Spitide tự thay thế gói cũ `SpotifyDeco`.

## Build

```sh
make package FINALPACKAGE=1
```

GitHub Actions build fat binary armv7 + arm64; gắn tag `v*` sẽ tạo Release kèm `.deb`.

## Nguồn tham khảo & credit

Giao diện và bộ tính năng lấy cảm hứng từ dự án mã nguồn mở **[Spicetify](https://github.com/spicetify/cli)** (ý tưởng giao diện và hành vi, dựa trên mô tả công khai của các extension). Mã Objective-C/UIKit của Spitide được viết độc lập theo hướng *clean room*, dùng Theos; không sao chép mã của Spicetify. Tên bảng màu (Dracula, Nord, Rosé Pine, Catppuccin, Gruvbox, Tokyo Night) là tên các bảng màu công khai; Spitide chỉ dùng mã màu gần giống làm nền.

## Giấy phép

[MIT](LICENSE). Spitide không liên kết với Spotify AB.
