# LuxFiles

LuxFiles là ứng dụng quản lý file trên macOS, phỏng theo **This PC** (Windows) và **Finder** (macOS). Ứng dụng cho phép bạn xem ổ đĩa, dung lượng, thư mục nhanh, và duyệt file với chế độ danh sách hoặc lưới.

- **Platform:** macOS 14.0+
- **Language:** Swift 5.9 / SwiftUI
- **Build:** Swift Package Manager
- **Tính năng chính:** This PC, sidebar, breadcrumb, list/grid view, Quick Look thumbnail, dialog Rename/New Folder/Info, eject ổ, mở Terminal, reveal in Finder, kéo thả file, và tìm kiếm nâng cao.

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
open dist/LuxFiles.app /đường/dẫn/đến/thư/mục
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

### Kéo thả (drag and drop)
- Kéo file hoặc thư mục từ Finder và thả vào LuxFiles để **mô phỏng thao tác Cut/Paste** (di chuyển vào thư mục đang xem).
- Kéo một item trong danh sách và thả vào một thư mục khác để di chuyển nó.
- Kéo một thư mục ra ngoài LuxFiles để **mở** thư mục đó (hiện hành động như Open).
- Khi đang kéo vào cửa sổ, LuxFiles hiện vùng nhấn mạnh ("Drop to move items here") và có overlay khi thả được.
- Nếu mục trùng tên, LuxFiles thêm hậu tố như ` copy` hoặc ` copy 2` để không ghi đè.
- Không thể thả một thư mục vào chính thư mục con của nó (chống vòng lặp).
- Kéo thả cũng hoạt động trong kết quả tìm kiếm: thả một kết quả vào một thư mục con để di chuyển nó.

> Lưu ý: LuxFiles là app macOS riêng, nên thả từ Finder vào LuxFiles được xử lý bằng `NSItemProvider` với type `URL`. Nếu hệ điều hành không cấp URL cho file đó, thao tác có thể không chạy; hãy thử với một file văn bản đơn giản để kiểm tra.

### Tìm kiếm nâng cao
Bấm vào ô tìm kiếm ở thanh công cụ, gõ từ khóa rồi nhấn **Return**, hoặc dùng **⌘F** để tập trung vào ô tìm kiếm.

Cơ chế:
- **Tên:** hiển thị item trong thư mục hiện tại có tên chứa từ khóa (không phân biệt hoa/thường).
- **Loại file:** chọn loại trong menu *File type* (ví dụ plain text, PDF, hình ảnh, video, zip). Có thể chọn nhiều loại cùng lúc.
- **Chứa trong nội dung:** nhập một từ hoặc cụm từ. LuxFiles đọc nội dung file văn bản và hiển thị file có chứa cụm đó (không phân biệt hoa/thường). Chỉ đọc tối đa ~8 MB mỗi file để app không bị treo với file rất lớn.
- **Thư mục:** chỉ hiển thị thư mục.
- **Dung lượng:** nhập khoảng dung lượng (Bytes, KB, MB, GB) và LuxFiles chỉ hiển thị file trong khoảng đó.

Mỗi bộ lọc hiện thành một chip có dấu x để xóa nhanh. Có tùy chọn **Include subfolders** để tìm trong cả cây thư mục con (mặc định chỉ thư mục hiện tại).

Giới hạn:
- Kết quả tối đa 2000 mục; khi đạt giới hạn, header ghi "limit reached".
- Tìm trong nội dung chạy trên thread nền, nên giao diện không bị treo.
- Tìm kiếm chỉ chạy trong thư mục đang xem (hoặc cây con nếu bật *Include subfolders*), không quét toàn bộ ổ đĩa.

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
- **Search inside files:** nhập từ khóa để tìm trong nội dung file.
- **Search by size:** nhập khoảng dung lượng để lọc.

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
│   ├── Models.swift         # Location, Drive, FileItem, QuickFolder, ActiveDialog
│   ├── Search.swift         # Logic tìm kiếm: SearchFilter, ContentSearcher, FileSearch
│   ├── Components.swift     # Component UI dùng lại (CapacityBar, DriveGlyph, FileIcon, ThumbnailStore,...)
│   ├── Formatters.swift     # Format byte, date, percent
│   ├── Utilities.swift      # VisualEffectView, WindowHelper
│   └── Views/
│       ├── ContentView.swift      # Root view, NavigationSplitView
│       ├── SidebarView.swift      # Sidebar This PC, Quick Access, Devices
│       ├── ThisPCView.swift       # Trang This PC (ổ đĩa, storage, folders)
│       ├── FileBrowserView.swift  # List/Grid trình duyệt file
│       ├── AddressBar.swift       # Breadcrumb + thanh address + status bar
│       ├── InfoView.swift         # Dialog thông tin file/ổ
│       ├── DialogSheets.swift     # Dialog New Folder / Rename / tìm kiếm
│       └── SearchUI.swift         # Thanh tìm kiếm, chip bộ lọc, kết quả, hộp thoại tìm kiếm
├── scripts/
│   ├── build_app.sh          # Script build .app
│   ├── smoke_check.sh        # Script kiểm tra build
│   └── make_icon.swift       # Script tạo icon từ symbol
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
- **Search:** `searchFilter`, `searchResults`, `isSearching`, `searchError`, `searchTruncated`, `searchRecursive`.

Khi có tìm kiếm đang chạy, `displayedItems` trả về `searchResults` thay vì `items`, nên list hiện kết quả tìm kiếm.

---

## Thêm tính năng / mở rộng

- Thêm favorites / quick access custom: sửa `QuickFolder.loadFavorites()` trong `Models.swift`.
- Thêm recent folders: lưu mảng URL vào UserDefaults, hiển thị trong This PC.
- Thêm view mode khác (list chi tiết, column width custom).
- Thêm tìm kiếm theo metadata (ngày tạo, thẻ, EXIF): mở rộng `SearchFilter` trong `Search.swift` và thêm trường vào `FileItem`.
- Thêm tìm kiếm toàn đĩa: cần index hệ thống (Spotlight) hoặc chạy `FileSearch` trên thư mục gốc, kèm giới hạn kết quả.

---

## Chạy test

```bash
swift test
```

Lệnh này yêu cầu Xcode.app hoặc Xcode command line tools khi XCTest.framework có sẵn.
Nếu SDK command line tools hiện tại không có XCTest, `swift test` sẽ báo lỗi resolve module.

Trong trường hợp đó, dùng `scripts/smoke_check.sh` để kiểm tra project vẫn build được.

---

## Lưu ý

- App dùng `DiskArbitration` để lấy container ID, tránh double-count khối lượng trên cùng APFS container.
- App có fallback: nếu ổ bị unmount hoặc thư mục đang xem bị xóa, tự quay về This PC.
- Icon app được tạo bởi `scripts/make_icon.swift` (Swift file tạo PNG iconset, chạy `swift scripts/make_icon.swift` trong thư mục project).
- Tìm kiếm nội dung chỉ đọc file văn bản/binary thường; thư mục không bị đọc nội dung.
- Kéo thả dùng `NSItemProvider` type `URL`. Trên macOS, việc thả từ Finder thường hoạt động; nếu một thao tác không chạy, kiểm tra quyền truy cập thư mục của app trong System Settings › Privacy & Security.

---

## License

MIT. Xem file `LICENSE`.