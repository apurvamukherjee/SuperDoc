import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

struct DesktopWidgetThemeTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "DesktopWidgetThemeTests-\(UUID().uuidString)")

    @Test func savedThemesFollowTheBuiltInsAndAMissingThemeFallsBackToAutomatic() {
        let mine = DesktopWidgetTheme(id: "mine", name: "Mine", surface: .solidDark, colors: ["#112233", "#445566"], dim: 0.2)
        DesktopWidgetTheme.saveCustom([mine], in: folder)

        #expect(DesktopWidgetTheme.all(in: folder) == DesktopWidgetTheme.builtIn + [mine])
        #expect(DesktopWidgetTheme.named("mine", in: folder) == mine)
        #expect(DesktopWidgetTheme.named("deleted-since", in: folder) == .automatic)
        #expect(DesktopWidgetTheme.named(nil, in: folder) == .automatic)
    }

    @Test func importedPicturesAreScaledDownForTheWidgetsMemoryLimit() throws {
        let source = folder.appending(path: "big.png")
        try writePNG(width: 3000, height: 2000, to: source)

        let name = try DesktopWidgetTheme.importImage(source, into: folder, maxPixels: 1600)

        let imported = try #require(CGImageSourceCreateWithURL(folder.appending(path: name) as CFURL, nil))
        let image = try #require(CGImageSourceCreateImageAtIndex(imported, 0, nil))
        #expect(image.width == 1600)
        #expect(image.height == 1067)
    }

    @Test func aFileThatIsntAPictureIsRefused() throws {
        let source = folder.appending(path: "notes.txt")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not a picture".utf8).write(to: source)

        #expect(throws: DesktopWidgetThemeError.self) { try DesktopWidgetTheme.importImage(source, into: folder) }
    }

    private func writePNG(width: Int, height: Int, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let context = try #require(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(red: 0.3, green: 0.5, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try #require(context.makeImage())
        let writer = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(writer, image, nil)
        #expect(CGImageDestinationFinalize(writer))
    }
}
