# SpotifyDeco

Tweak Theos (Objective-C) cho **Spotify 8.4.26** trên **iOS 9.3.5 / armv7** (iPad mini 1, 512MB RAM, 1024x768). Mục đích trưng bày/deco.

## Tính năng

- Nút tròn ♪ (kéo được) ở góc màn hình Spotify → bấm để mở/đóng panel overlay.
- **Cột trái:** ảnh bìa bo góc, tên bài + nghệ sĩ, thanh tua, thời gian, `-15s` / bài trước / phát-tạm dừng / bài kế / `+15s`.
- **Cột phải:** lời bài hát đồng bộ theo thời gian, dòng hiện tại sáng, tự cuộn giữa; tự cuộn tay thì tạm dừng auto-scroll 3s; chạm 1 dòng để tua tới dòng đó.
- Layout tự co theo xoay ngang/dọc.

## Cách hoạt động

- Thông tin bài hát lấy từ hook `-[MPNowPlayingInfoCenter setNowPlayingInfo:]` (API public, không phụ thuộc class private của Spotify).
- Điều khiển (play/pause/next/prev/seek) gửi qua `MRMediaRemoteSendCommand` (MediaRemote, private) tới Spotify.
- Lời bài hát lấy từ [LRCLIB](https://lrclib.net) (LRC có timestamp; fallback lời thường), cache trên đĩa (`Caches/SpotifyDeco`, tối đa ~80 file).

## Tối ưu cho 512MB / A5

- Không blur, không shadow, không `masksToBounds`; ảnh bìa bo góc vẽ 1 lần mỗi bài.
- Một `UITableView` tái sử dụng cell; chiều cao dòng tính 1 lần và cache.
- Timer 0.3s chỉ chạy khi panel mở **và** đang phát **và** app ở foreground; tìm dòng hiện tại bằng binary search; đổi dòng chỉ tô lại cell đang hiện.
- Chỉ tải lời khi panel đang mở; session mạng `ephemeral` (không cache RAM/disk); panel bị gỡ khỏi window khi đóng.

## Build

GitHub Actions (`.github/workflows/build.yml`) build ra `.deb` trong tab Actions → Artifacts. Hoặc local:

```sh
make package FINALPACKAGE=1
```

Cài `.deb` bằng Filza/dpkg rồi respring (hoặc kill Spotify).

## Lưu ý / hạn chế

- **Chỉ hiện trong app Spotify**, không vẽ được lên lock screen (tweak chỉ inject vào `com.spotify.client`).
- Nút tua (`-15s`/`+15s`/thanh trượt) dùng lệnh seek của MediaRemote; nếu Spotify 8.4.26 không đáp ứng thì tua sẽ không có tác dụng (play/pause/next/prev vẫn dùng được). Khi đó cần class-dump Spotify để hook trực tiếp player.
- iOS 9 thiếu root cert mới nên HTTPS tới lrclib có thể lỗi; `SPDLyrics.m` có `SPD_TLS_FALLBACK` (mặc định bật) chỉ bỏ qua kiểm tra chứng chỉ **cho host lrclib.net** khi lỗi TLS. Đặt `0` nếu không muốn.
- Workflow/Makefile chưa test trên máy thật; nếu build lỗi (SDK/armv7) hãy gửi log để chỉnh.
