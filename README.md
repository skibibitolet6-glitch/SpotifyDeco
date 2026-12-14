# Spitide

**Spitide** là tweak mã nguồn mở cho thiết bị iOS jailbreak, mang đến giao diện Now Playing phong cách **deco** cùng lời bài hát đồng bộ, dành riêng cho **Spotify v8.4.26**.

> Spitide là dự án độc lập, **không liên kết, không được tài trợ, bảo trợ hay xác nhận bởi Spotify AB**. "Spotify" là nhãn hiệu của Spotify AB.

## Tính tương thích

- Khóa và tối ưu cho **Spotify 8.4.26**. Lúc khởi chạy, tweak kiểm tra `CFBundleShortVersionString`; sai phiên bản thì **tự tắt** (không hook gì) để tránh crash.
- Fat binary **armv7 + arm64**, deployment target iOS 9.0. Tweak cũng nạp vào **SpringBoard** (chỉ cho Mini lyrics nổi).

## Hai giao diện (chọn trong Settings → Spitide → Giao diện)

| | Classic | Desktop |
|---|---|---|
| Mặc định | iPhone / máy khác | iPad |
| Bố cục | Ảnh + điều khiển gọn, có ±15s | Ảnh lớn, tên bài to, chỉ prev / play / next; lời cỡ lớn ở giữa |
| Nền | Màu / bảng màu + đốm sáng | Nền mờ theo ảnh bìa (kiểu Full App Display) |
| Lời "Danh sách" | Dòng hiện tại sáng | Dòng càng xa dòng hiện tại càng mờ |

Hai giao diện dùng chung: màu chữ / nút / thanh kéo / lời đang hát tùy chỉnh, nền ảnh-video tùy chỉnh, ảnh bìa tròn (có thể xoay khi phát), 4 chế độ lời.

## Tính năng

- **Now Playing deco** thay màn hình mặc định: ảnh bìa (lấy từ UI của Spotify), thanh tua, điều khiển.
- **4 chế độ lời**: Từng câu · Tích lũy · Danh sách · Từng chữ. Nguồn [LRCLIB](https://lrclib.net), dự phòng Netease, cache trên đĩa.
- **Màu sắc tùy chỉnh**: chữ, nút, thanh kéo, lời đang hát — chọn màu có sẵn hoặc nhập mã hex.
- **Mini lyrics nổi** trên màn hình hệ thống (SpringBoard), hiển thị cả khi đã thoát Spotify.
- **Thùng rác**: nút Rác bỏ qua bài, giữ lâu chặn nghệ sĩ. **Bookmark**: lưu bài + mốc thời gian.
- **Bảng màu nền**: tự động theo ảnh bìa, 9 bảng màu có sẵn, hoặc file `Documents/Spitide-theme.ini`.
- **Nền tùy chỉnh**: ảnh tinh hoặc video (tự lặp, loại bỏ hoàn toàn âm thanh), chỉnh độ tối.
- **Loop A–B** (ẩn mặc định, bật trong Cài đặt → Công cụ).
- Cài đặt nằm trong **Settings của Spotify** (dòng "Spitide" cuối danh sách).
- Tiết kiệm tài nguyên cho máy 512MB.

## Không đưa vào (không phù hợp với Spotify iOS native)

Spicetify là công cụ vá Spotify desktop (web/Electron). Những thứ phụ thuộc web client như Shuffle+, Christian Spotify, Auto Skip Videos, WebNowPlaying, Marketplace, custom app, chèn CSS, cũng như phím tắt bàn phím ngoài, không được đưa vào Spitide. Spitide không tái tạo thanh thư viện/điều hướng của Spotify desktop — chỉ làm giao diện Now Playing.

## Cài đặt

Tải `.deb` từ tab **Releases** (hoặc Actions → Artifacts), cài bằng Filza/dpkg rồi mở lại Spotify (và respring để Mini lyrics nổi hoạt động). Bản Spitide tự thay thế gói cũ `SpotifyDeco`.

## Build

```sh
make package FINALPACKAGE=1
```

GitHub Actions build fat binary armv7 + arm64; gắn tag `v*` sẽ tạo Release kèm `.deb`.

## Nguồn tham khảo & credit

Giao diện và bộ tính năng lấy cảm hứng từ dự án mã nguồn mở **[Spicetify](https://github.com/spicetify/cli)** (ý tưởng giao diện và hành vi, dựa trên mô tả công khai và ảnh minh họa của các extension như Full App Display, Lyrics Plus). Mã Objective-C/UIKit của Spitide được viết độc lập theo hướng *clean room*, dùng Theos; không sao chép mã của Spicetify. Mã màu các bảng màu (Dracula, Nord, Rosé Pine, Catppuccin, Gruvbox, Tokyo Night) là bảng màu công khai; Spitide chỉ dùng mã màu gần giống làm nền.

## Giấy phép

[MIT](LICENSE). Spitide không liên kết với Spotify AB.
