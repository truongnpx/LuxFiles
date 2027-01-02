import XCTest

@testable import LuxFiles

final class LuxFilesTests: XCTestCase {

    // MARK: - Formatters

    func testBytesConversion() {
        XCTAssertEqual(Fmt.bytes(0), "0 bytes")
        XCTAssertEqual(Fmt.bytes(500), "500 bytes")
        XCTAssertEqual(Fmt.bytes(1000), "1 KB")
        XCTAssertEqual(Fmt.bytes(1500), "1.5 KB")
        XCTAssertEqual(Fmt.bytes(1_000_000), "1 MB")
        XCTAssertEqual(Fmt.bytes(1_500_000), "1.5 MB")
        XCTAssertEqual(Fmt.bytes(1_000_000_000), "1 GB")
        XCTAssertEqual(Fmt.bytes(1_500_000_000), "1.5 GB")
        XCTAssertEqual(Fmt.bytes(1_000_000_000_000), "1 TB")
    }

    func testBytesDecimals() {
        XCTAssertEqual(Fmt.bytes(999_000_000_000, decimals: false), "999 GB")
        XCTAssertEqual(Fmt.bytes(1_000_000_000_000, decimals: false), "1 TB")
        XCTAssertEqual(Fmt.bytes(1_499_000_000_000, decimals: false), "1 TB")
        XCTAssertEqual(Fmt.bytes(1_500_000_000_000, decimals: false), "2 TB")
    }

    func testPercent() {
        XCTAssertEqual(Fmt.percent(0), "0%")
        XCTAssertEqual(Fmt.percent(0.5), "50%")
        XCTAssertEqual(Fmt.percent(0.999), "99%")
        XCTAssertEqual(Fmt.percent(1.0), "100%")
        XCTAssertEqual(Fmt.percent(1.2), "100%")
    }

    func testItemCount() {
        XCTAssertEqual(Fmt.itemCount(1), "1 item")
        XCTAssertEqual(Fmt.itemCount(2), "2 items")
        XCTAssertEqual(Fmt.itemCount(10), "10 items")
    }

    func testDriveCount() {
        XCTAssertEqual(Fmt.driveCount(1), "1 drive")
        XCTAssertEqual(Fmt.driveCount(2), "2 drives")
        XCTAssertEqual(Fmt.driveCount(5), "5 drives")
    }

    // MARK: - StorageSummary

    func testStorageSummarySingleDrive() {
        let drives = [
            Drive(
                id: "/",
                url: URL(fileURLWithPath: "/"),
                name: "Macintosh HD",
                total: 500_000_000_000,
                available: 200_000_000_000,
                isInternal: true,
                isRemovable: false,
                isEjectable: false,
                isLocal: true,
                isRoot: true,
                containerID: nil
            )
        ]
        let summary = StorageSummary(drives: drives)
        XCTAssertEqual(summary.total, 500_000_000_000)
        XCTAssertEqual(summary.used, 300_000_000_000)
        XCTAssertEqual(summary.free, 200_000_000_000)
        XCTAssertEqual(summary.driveCount, 1)
        XCTAssertEqual(summary.segments.count, 1)
        XCTAssertEqual(summary.segments[0].name, "Macintosh HD")
    }

    func testStorageSummaryDoubleCountContainer() {
        // Two volumes on same APFS container should not double-count capacity.
        let drives = [
            Drive(
                id: "/",
                url: URL(fileURLWithPath: "/"),
                name: "Macintosh HD",
                total: 500_000_000_000,
                available: 200_000_000_000,
                isInternal: true,
                isRemovable: false,
                isEjectable: false,
                isLocal: true,
                isRoot: true,
                containerID: "container-123"
            ),
            Drive(
                id: "/System",
                url: URL(fileURLWithPath: "/System"),
                name: "System",
                total: 500_000_000_000,
                available: 200_000_000_000,
                isInternal: true,
                isRemovable: false,
                isEjectable: false,
                isLocal: true,
                isRoot: false,
                containerID: "container-123"
            )
        ]
        let summary = StorageSummary(drives: drives)
        // Should count container once.
        XCTAssertEqual(summary.total, 500_000_000_000)
        XCTAssertEqual(summary.used, 300_000_000_000)
        XCTAssertEqual(summary.driveCount, 2)
        XCTAssertEqual(summary.segments.count, 1)
    }

    func testStorageSummaryMultipleContainers() {
        let drives = [
            Drive(
                id: "/",
                url: URL(fileURLWithPath: "/"),
                name: "Macintosh HD",
                total: 500_000_000_000,
                available: 200_000_000_000,
                isInternal: true,
                isRemovable: false,
                isEjectable: false,
                isLocal: true,
                isRoot: true,
                containerID: "container-1"
            ),
            Drive(
                id: "/Volumes/External",
                url: URL(fileURLWithPath: "/Volumes/External"),
                name: "External",
                total: 1_000_000_000_000,
                available: 900_000_000_000,
                isInternal: false,
                isRemovable: false,
                isEjectable: true,
                isLocal: true,
                isRoot: false,
                containerID: "container-2"
            ),
            Drive(
                id: "/Volumes/External2",
                url: URL(fileURLWithPath: "/Volumes/External2"),
                name: "External2",
                total: 500_000_000_000,
                available: 400_000_000_000,
                isInternal: false,
                isRemovable: true,
                isEjectable: true,
                isLocal: true,
                isRoot: false,
                containerID: "container-2"
            )
        ]
        let summary = StorageSummary(drives: drives)
        XCTAssertEqual(summary.total, 1_500_000_000_000)
        XCTAssertEqual(summary.used, 100_000_000_000 + 100_000_000_000 + 100_000_000_000)
        XCTAssertEqual(summary.driveCount, 3)
        XCTAssertEqual(summary.segments.count, 2)
    }

    // MARK: - QuickFolder names

    func testQuickFolderNames() {
        let favorites = QuickFolder.loadFavorites()
        let names = Set(favorites.map(\.name))
        XCTAssertTrue(names.contains("Home"))
        XCTAssertTrue(names.contains("Desktop"))
        XCTAssertTrue(names.contains("Documents"))
        XCTAssertTrue(names.contains("Downloads"))
        XCTAssertTrue(names.contains("Applications"))
        XCTAssertTrue(names.contains("Pictures"))
        XCTAssertTrue(names.contains("Music"))
        XCTAssertTrue(names.contains("Movies"))
    }
}
