# Spitide

**Spitide** là tweak mã nguồn mở cho thiết bị iOS jailbreak, mang đến giao diện Now Playing phong cách **deco** cùng lời bài hát đồng bộ, dành riêng cho **Spotify v8.4.26**.

> Spitide là dự án độc lập, **không liên kết, không được tài trợ, bảo trợ hay xác nhận bởi Spotify AB**. "Spotify" là nhãn hiệu của Spotify AB.

## Tính tương thích

- Khóa và tối ưu cho **Spotify 8.4.26**. Lúc khởi chạy, tweak kiểm tra `CFBundleShortVersionString`; sai phiên bản thì **tự tắt** (không hook gì) để tránh crash.
- Fat binary **armv7 + arm64** (iPad mini 1, iPhone 4s … đến thiết bị 64-bit chạy được Spotify 8.4.26). Deployment target iOS 9.0.
- Giao diện thích ứng: màn hình rộng (iPad) chia đôi — ảnh bìa + điều khiển bên trái, lời bài hát bên phải; màn hình hẹp (iPhone) xếp dọc; tự cân lại khi xoay.

## Tính năng

- Now Playing deco thay thế màn hình mặc định: ảnh bìa bo góc (lấy từ UI của Spotify), thanh tua, prev / play-pause / next, ±15s.
- **4 chế độ lời bài hát**: Từng câu · Tích lũy (câu đã hát giữ sáng) · Danh sách · Từng chữ (chữ hiện dần theo nhịp hát). Lời lấy từ [LRCLIB](https://lrclib.net), cache trên đĩa.
- **Ambient**: nền 3 màu trích từ ảnh bìa + đốm sáng trôi chậm (tắt được).
- Cài đặt nằm ngay trong **Settings của Spotify** (dòng "Spitide" cuối danh sách): chế độ lời, cỡ chữ, lệch thời gian lời, tự mở, ambient, nền chuyển động, nút nổi, ghi dump chẩn đoán.
- Tiết kiệm tài nguyên cho máy 512MB: một `UITableView` tái dùng cell, timer chỉ chạy khi panel mở + đang phát, session mạng ephemeral, UI gốc của Spotify được ẩn khi panel mở.

## Cài đặt

Tải `.deb` từ tab **Releases** (hoặc Actions → Artifacts), cài bằng Filza/dpkg rồi mở lại Spotify. Bản Spitide tự thay thế gói cũ `SpotifyDeco` (`Conflicts` + `Replaces`).

## Build

```sh
make package FINALPACKAGE=1
```

GitHub Actions (`.github/workflows/build.yml`) build fat binary armv7 + arm64; gắn tag `v*` sẽ tạo Release kèm `.deb`.

## Cách làm & nguồn tham khảo

Giao diện lấy cảm hứng từ dự án mã nguồn mở **[Spicetify](https://github.com/spicetify/cli)** (ý tưởng giao diện và hành vi). Mã Objective-C/UIKit của Spitide được viết độc lập theo hướng *clean room*, dùng Theos; không sao chép mã của Spicetify.

## Giấy phép

[MIT](LICENSE). Credit: ý tưởng giao diện tham khảo từ [Spicetify](https://github.com/spicetify/cli). Spitide không liên kết với Spotify AB.
