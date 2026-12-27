import AppKit

/// Identity for processes that aren't app bundles themselves but live inside one.
/// Wine wrappers (Sikarugir, CrossOver, Whisky…) launch a background-only stub from
/// the .app, and the windows belong to bare `wine` processes with no bundle ID, a
/// generic icon, and the name "wine". Resolving the enclosing .app lets those
/// windows show the wrapper's name/icon and match its pin.
extension NSRunningApplication {
    /// The .app this process should be presented as: itself when it has a bundle ID,
    /// otherwise the outermost .app containing its executable.
    private var hostBundle: Bundle? {
        guard bundleIdentifier == nil, let exe = executableURL else { return nil }
        return HostBundleCache.bundle(forExecutable: exe)
    }

    var effectiveBundleID: String? { bundleIdentifier ?? hostBundle?.bundleIdentifier }

    var displayName: String {
        if let host = hostBundle {
            return host.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
                ?? host.object(forInfoDictionaryKey: "CFBundleName") as? String
                ?? host.bundleURL.deletingPathExtension().lastPathComponent
        }
        return localizedName ?? "Unknown"
    }

    var displayIcon: NSImage {
        if let host = hostBundle { return HostBundleCache.icon(for: host) }
        return icon ?? NSImage()
    }
}

/// refresh() runs every second, so the path walk and icon load are done once per
/// executable (misses are cached too — most bundle-less processes have no host).
private enum HostBundleCache {
    private static var bundles: [String: Bundle?] = [:]
    private static var icons: [String: NSImage] = [:]

    static func bundle(forExecutable exe: URL) -> Bundle? {
        if let hit = bundles[exe.path] { return hit }
        // Outermost .app wins: wrappers nest helper bundles, the top one is what the user launched.
        var found: Bundle?
        var url = exe.deletingLastPathComponent()
        while url.path != "/" {
            if url.pathExtension == "app", let b = Bundle(url: url), b.bundleIdentifier != nil { found = b }
            url = url.deletingLastPathComponent()
        }
        bundles[exe.path] = found
        return found
    }

    static func icon(for bundle: Bundle) -> NSImage {
        let path = bundle.bundlePath
        if let hit = icons[path] { return hit }
        let image = NSWorkspace.shared.icon(forFile: path)
        icons[path] = image
        return image
    }
}
