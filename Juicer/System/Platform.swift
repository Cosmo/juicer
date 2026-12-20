import AppKit
import CoreGraphics
import Foundation

struct DisplayMode: Codable, Hashable, Sendable {
    var width: Int
    var height: Int
    var pixelWidth: Int
    var pixelHeight: Int
    var refreshRate: Double
    var isNative: Bool = false

    var isHiDPI: Bool { pixelWidth == width * 2 && pixelHeight == height * 2 }
    var isOneToOne: Bool { pixelWidth == width && pixelHeight == height }

    /// Same mode, ignoring the native flag, which isn't part of the identity.
    func sameMode(as other: DisplayMode) -> Bool {
        width == other.width && height == other.height && pixelWidth == other.pixelWidth
            && pixelHeight == other.pixelHeight && abs(refreshRate - other.refreshRate) < 0.5
    }
}

struct DisplayInfo: Sendable {
    var current: DisplayMode
    var modes: [DisplayMode]

    /// The mode the display reports as native, or the one with the most pixels.
    var native: DisplayMode? {
        modes.first(where: \.isNative) ?? modes.max { $0.pixelWidth * $0.pixelHeight < $1.pixelWidth * $1.pixelHeight }
    }
}

/// Everything Juicer needs from the system, so the engine can be tested with a fake.
protocol Platform: Sendable {
    var shell: Shell { get }
    var admin: AdminRunner { get }
    var userID: UInt32 { get }
    func cpuBrand() -> String
    func fileExists(_ path: String) -> Bool
    func mainDisplay() async -> DisplayInfo?
    func setMainDisplayMode(_ mode: DisplayMode) async -> Bool
    func desktopImages() async -> [URL]
    func setDesktopImages(_ urls: [URL]) async -> Bool
}

struct LivePlatform: Platform {
    var shell: Shell = ProcessShell()
    var admin: AdminRunner = AppleScriptAdminRunner()
    var userID: UInt32 { getuid() }

    func cpuBrand() -> String {
        var size = 0
        guard sysctlbyname("machdep.cpu.brand_string", nil, &size, nil, 0) == 0, size > 0 else { return "" }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname("machdep.cpu.brand_string", &buffer, &size, nil, 0) == 0 else { return "" }
        return String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    func fileExists(_ path: String) -> Bool { FileManager.default.fileExists(atPath: path) }

    /// IOKit's kDisplayModeNativeFlag.
    private static let nativeFlag: UInt32 = 0x0200_0000

    private static func mode(_ mode: CGDisplayMode) -> DisplayMode {
        DisplayMode(
            width: mode.width, height: mode.height,
            pixelWidth: mode.pixelWidth, pixelHeight: mode.pixelHeight,
            refreshRate: mode.refreshRate,
            isNative: mode.ioFlags & nativeFlag != 0)
    }

    private static func allModes(_ display: CGDirectDisplayID) -> [CGDisplayMode] {
        let options = [kCGDisplayShowDuplicateLowResolutionModes: kCFBooleanTrue] as CFDictionary
        return (CGDisplayCopyAllDisplayModes(display, options) as? [CGDisplayMode]) ?? []
    }

    func mainDisplay() async -> DisplayInfo? {
        let display = CGMainDisplayID()
        guard let current = CGDisplayCopyDisplayMode(display) else { return nil }
        return DisplayInfo(current: Self.mode(current), modes: Self.allModes(display).map(Self.mode))
    }

    func setMainDisplayMode(_ target: DisplayMode) async -> Bool {
        let display = CGMainDisplayID()
        guard let mode = Self.allModes(display).first(where: { Self.mode($0).sameMode(as: target) }) else { return false }
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success else { return false }
        guard CGConfigureDisplayWithDisplayMode(config, display, mode, nil) == .success else {
            CGCancelDisplayConfiguration(config)
            return false
        }
        return CGCompleteDisplayConfiguration(config, .permanently) == .success
    }

    func desktopImages() async -> [URL] {
        await MainActor.run {
            NSScreen.screens.compactMap { NSWorkspace.shared.desktopImageURL(for: $0) }
        }
    }

    func setDesktopImages(_ urls: [URL]) async -> Bool {
        guard let first = urls.first else { return false }
        return await MainActor.run {
            var succeeded = true
            for (index, screen) in NSScreen.screens.enumerated() {
                let url = index < urls.count ? urls[index] : first
                do {
                    try NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: [:])
                } catch {
                    succeeded = false
                }
            }
            return succeeded
        }
    }
}
