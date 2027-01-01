// swift-tools-version: 5.9
import AppKit
import CoreGraphics

// Generates AppIcon.iconset from the supplied template image and builds the
// .icns by feeding the iconset through Iconutil.
//
// Usage: swift scripts/make_icon.swift

let iconset = "Resources/AppIcon.iconset"
let preview = "Resources/AppIcon-preview.png"

func createIconset() throws {
    try FileManager.default.createDirectory(atPath: iconset, withIntermediateDirectories: true)
    // One representative PNG at 1024x1024; iconutil will downscale for the standard sizes.
    if let template = NSImage(named: "AppIconTemplate") {
        let size = NSSize(width: 1024, height: 1024)
        let rep = template.representations.first as? NSBitmapImageRep
        let cgImage = rep?.cgImage(forProposedRect: nil, context: nil, hints: nil)
            ?? template.cgImage(forProposedRect: nil, context: nil, hints: nil)
        guard let img = cgImage else { throw NSError(domain: "make_icon", code: 1, userInfo: nil) }
        let image = NSImage(cgImage: img, size: size)
        let data = image.pngData()!
        try data.write(to: URL(fileURLWithPath: iconset + "/icon_1024x1024.png"))
        // Preview.
        let previewRep = NSBitmapImageRep(cgImage: img)
        let previewImage = NSImage(cgImage: img, size: NSSize(width: 200, height: 200))
        let previewData = previewImage.pngData()!
        try previewData.write(to: URL(fileURLWithPath: preview))
    } else {
        fputs("No AppIconTemplate image found.\n", stderr)
    }
}

func buildIcns() throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
    process.arguments = ["-c", "icns", iconset]
    try process.run()
    process.waitUntilExit()
    if process.terminationStatus != 0 {
        throw NSError(domain: "make_icon", code: Int(process.terminationStatus), userInfo: nil)
    }
}

do {
    try createIconset()
    try buildIcns()
    print("Built \(iconset) → Resources/AppIcon.icns")
} catch {
    fputs("make_icon failed: \(error.localizedDescription)\n", stderr)
    exit(1)
}
