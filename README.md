# LuxFiles

LuxFiles là ứng dụng quản lý file trên macOS, phóng में **This PC** (Windows) và **Finder** (macOS). Ứng dụng cho phép bạn xem ổ đĩa, dung lượng, thư mục nhanh, và duyệt file với chế độ danh sách hoặc lưới.

- **Platform:** macOS 14.0+
- **Language:** Swift 5.9 / SwiftUI
- **Build:** Swift Package Manager
- **Tính năng chính:** This PC, sidebar, breadcrumb, list/grid view, Quick Look thumbnail, dialog Rename/New Folder/Info, eject ổ, mở Terminal, reveal in Finder.

---

## Cài đặt & chạy

### Yêu cầu
- macOS 14.0 hoặc mới hơn
- Swift (Swift Package Manager)
- Xcode hoặc Xcode command line tools để chạy `swift test` (XCTest là một phần của Xcode.app, không có trong SDK command line tools)

### Build ứng dụng

```bash
cd LuxFiles
swift build -c release
```

Hoặc dùng script build đi kèm:

```bash
bash scripts/build_app.sh release
```

App được tạo ra tại `dist/LuxFiles.app`. Script cũng tự động codesign (ad-hoc) để app chạy được.

### Kiểm tra nhanh (smoke check)

```bash
bash scripts/smoke_check.sh
```

Điều này build debug, release và app bundle, rồi xác nhận binary đã tạo.

### Chạy app

Mở app từ Finder hoặc dòng lệnh:

```bash
open dist/LuxFiles.app
```

Hoặc chạy binary trực tiếp (chưa codesign):
```bash
.build/release/LuxFiles
```

### Mở folder ngay khi khởi động

```bash
open -a dist/LuxFiles.app /đường/dẫn/đến/thư/mục
```

Hoặc chạy binary trực tiếp với path làm argument:
```bash
.build/release/LuxFiles /đường/dẫn/đến/thư/mục
```

---

## Tính năng

### This PC
- Hiển thị danh sách ổ đĩa (internal, external, removable, network).
- Thông tin dung lượng: tổng, đã dùng, còn trống.
- Storage overview card: biểu đồ stacked, cảnh báo ổ đầy.
- Eject ổ đĩa (nếu ejectable).
- Quick Folder tile (Desktop, Documents, Downloads, Applications, Pictures, Music, Movies, Home).

### Duyệt file
- List view / Grid view (⌘1 / ⌘2).
- Sắp xếp theo Name / Date modified / Size / Kind.
- Ảnh thu nhỏ Quick Look cho ảnh, PDF, video.
- Tìm kiếm ngay trong thư mục hiện tại.
- Hiển thị file ẩn (⌘⇧.).

### Thanh công cụ & navigation
- Breadcrumb (đường dẫn).
- Back / Forward / Enclosing Folder.
- New Folder, Refresh.
- Menu Go: This PC (⇧⌘H), Home (⌥⌘H).
- Menu Edit: Copy, Cut, Paste, Duplicate, Move to Trash.
- Menu tùy chọn: Get Info, Rename, Open in Terminal, Reveal in Finder.

### Dialog
- **New Folder:** tạo thư mục mới.
- **Rename:** đổi tên file/thư mục.
- **Get Info:** chi tiết file/ổ đĩa, kích thước thư mục.

---

## Cấu trúc project

```
LuxFiles/
├── Package.swift            # SwiftPM manifest
├── Resources/
│   ├── AppIcon.icns         # Biểu tượng app
│   ├── AppIcon.iconset/     # Nguồn tạo icon
│   └── Info.plist           # Info.plist bundle
├── Sources/LuxFiles/
│   ├── LuxFilesApp.swift    # Entry point @main
│   ├── AppState.swift       # ObservableObject quản lý state
│   ├── Models.swift         # Location, Drive, FileItem, QuickFolder,...
│   ├── Components.swift     # Component UI dùng lại (CapacityBar, DriveGlyph, FileIcon, ThumbnailStore,...)
│   ├── Formatters.swift     # Format byte, date, percent
│   ├── Utilities.swift      # VisualEffectView, WindowHelper
│   └── Views/
│       ├── ContentView.swift      # Root view, NavigationSplitView
│       ├── SidebarView.swift      # Sidebar This PC, Quick Access, Devices
│       ├── ThisPCView.swift       # Trang This PC (ổ đĩa, storage, folders)
│       ├── FileBrowserView.swift # List/Grid trình duyệt file
│       ├── AddressBar.swift       # Breadcrumb + thao tác thanh address
│       ├── InfoView.swift         # Dialog thông tin file/ổ
│       └── DialogSheets.swift     # Dialog New Folder / Rename
├── scripts/
│   ├── build_app.sh          # Script build .app
│   ├── make_icon.swift       # Script tạo icon từ symbol
│   └── smoke_check.sh        # Kiểm tra build nhanh
└── dist/
    └── LuxFiles.app          # Kết quả build (không commit)
```

---

## State management

`AppState` là `ObservableObject` duy nhất, được inject vào môi trường qua `environmentObject`. State bao gồm:

- **Navigation:** `location`, `backStack`, `forwardStack`.
- **Drives:** `drives` — danh sách ổ được mount.
- **Folder contents:** `items`, `isLoading`, `loadError`.
- **Selection:** `selection: Set<URL>`.
- **Sorting / View mode / Hidden files:** lưu vào UserDefaults.
- **Clipboard:** `clipboard: ClipboardPayload?`, `cutURLs`.
- **Dialogs / Toasts / Errors:** `dialog`, `toast`, `errorMessage`.

---

## Chạy test

```bash
swift test
```

Lệnh này yêu cầu Xcode.app hoặc Xcode command line tools khi XCTest.framework có sẵn.
Nếu SDK command line tools hiện tại không có XCTest, `swift test` sẽ báo lỗi resolve module.

Trong trường hợp đó, dùng `scripts/smoke_check.sh` để kiểm tra project vẫn build được.

---

## Thêm tính năng / mở rộng

- Thêm favorites / quick access custom: sửa `QuickFolder.loadFavorites()` trong `Models.swift`.
- Thêm recent folders: lưu mảng URL vào UserDefaults, hiển thị trong This PC.
- Thêm view mode khác (list chi tiết, column width custom).
- Thêm search across volumes (FUSE hoặc index).

---

## Lưu ý

- App dùng `DiskArbitration` để lấy container ID, tránh double-count khối lượng trên cùng APFS container.
- App có fallback: nếu ổ bị unmount hoặc thư mục đang xem bị xóa, tự quay về This PC.
- Icon app được tạo bởi `scripts/make_icon.swift` (Swift file tạo PNG iconset, chạy `swift scripts/make_icon.swift` trong thư mục project).

---

## License

MIT — xem `LICENSE`.
