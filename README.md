# Spitide

**Spitide** là tweak mã nguồn mở cho thiết bị iOS jailbreak, mang đến giao diện Now Playing phong cách **deco** cùng lời bài hát đồng bộ, dành riêng cho **Spotify v8.4.26**.

> Spitide là dự án độc lập, **không liên kết, không được tài trợ, bảo trợ hay xác nhận bởi Spotify AB**. "Spotify" là nhãn hiệu của Spotify AB.

## Tính tương thích

- Khóa và tối ưu cho **Spotify 8.4.26**. Lúc khởi chạy, tweak kiểm tra `CFBundleShortVersionString`; sai phiên bản thì **tự tắt** để tránh crash.
- Fat binary **armv7 + arm64**, deployment target iOS 9.0. Tweak cũng nạp vào **SpringBoard** (chỉ cho Mini lyrics nổi).
- Giao diện thích ứng: màn hình rộng (iPad) chia đôi; màn hình hẹp (iPhone) xếp dọc.

## Tính năng

- **Now Playing deco** thay màn hình mặc định: ảnh bìa (lấy từ UI của Spotify), thanh tua, prev / play-pause / next, ±15s.
- **4 chế độ lời**: Từng câu · Tích lũy · Danh sách · Từng chữ. Nguồn [LRCLIB](https://lrclib.net), dự phòng Netease, cache trên đĩa.
- **Mini lyrics nổi** ngay trên màn hình hệ thống (SpringBoard), hiển thị cả khi đã thoát Spotify; chế độ "Mọi nơi" hoặc "Ngoài Spotify".
- **Thùng rác**: nút Rác bỏ qua bài, giữ lâu chặn nghệ sĩ. **Bookmark**: lưu bài + mốc thời gian.
- **Bảng màu**: tự động theo ảnh bìa (3 màu + đốm sáng trôi), 9 bảng màu có sẵn, hoặc file `Documents/Spitide-theme.ini`.
- **Nền tùy chỉnh**: ảnh tinh hoặc video nền (tự lặp, loại bỏ hoàn toàn âm thanh), chỉnh độ tối.
- **Loop A–B** (ẩn mặc định, bật trong Cài đặt → Công cụ).
- Cài đặt nằm trong **Settings của Spotify** (dòng "Spitide" cuối danh sách).
- Tiết kiệm tài nguyên cho máy 512MB.

## Lộ trình

- [x] Tính năng cốt lõi + tối ưu
- [x] Nền ảnh / video
- [ ] Hai chế độ giao diện: **Desktop Spotify** (ưu tiên iPad) và **Classic** (mặc định cho thiết bị khác), chọn được trong Settings — làm sau khi chốt tính năng và sửa lỗi

## Không đưa vào (không phù hợp với Spotify iOS native)

Spicetify là công cụ vá Spotify desktop (web/Electron). Những thứ phụ thuộc web client như Shuffle+, Christian Spotify, Auto Skip Videos, WebNowPlaying, Marketplace, custom app và chèn CSS không được đưa vào Spitide.

## Cài đặt

Tải `.deb` từ tab **Releases** (hoặc Actions → Artifacts), cài bằng Filza/dpkg rồi mở lại Spotify (và respring để Mini lyrics nổi hoạt động). Bản Spitide tự thay thế gói cũ `SpotifyDeco`.

## Build

```sh
make package FINALPACKAGE=1
```

GitHub Actions build fat binary armv7 + arm64; gắn tag `v*` sẽ tạo Release kèm `.deb`.

## Nguồn tham khảo & credit

Giao diện và bộ tính năng lấy cảm hứng từ dự án mã nguồn mở **[Spicetify](https://github.com/spicetify/cli)** (ý tưởng giao diện và hành vi, dựa trên mô tả công khai của các extension). Mã Objective-C/UIKit của Spitide được viết độc lập theo hướng *clean room*, dùng Theos; không sao chép mã của Spicetify. Mã màu các bảng màu (Dracula, Nord, Rosé Pine, Catppuccin, Gruvbox, Tokyo Night) là bảng màu công khai; Spitide chỉ dùng mã màu gần giống làm nền.

## Giấy phép

[MIT](LICENSE). Spitide không liên kết với Spotify AB.
