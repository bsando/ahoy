import CoreGraphics

public enum FullScreen {
    /// `windows` are on-screen, layer-0 window frames in the same coordinates as `screen`.
    public static func covers(_ screen: CGRect, windows: [CGRect]) -> Bool {
        windows.contains { $0 == screen }
    }
}
