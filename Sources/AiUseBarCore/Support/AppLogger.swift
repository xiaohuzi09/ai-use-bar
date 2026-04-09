import Foundation

public enum AppLogger {
    public static func info(_ message: String) {
        print("[INFO] \(message)")
    }

    public static func error(_ message: String) {
        print("[ERROR] \(message)")
    }

    public static func redacted(_ raw: String) -> String {
        guard raw.count > 8 else { return "***" }
        let prefix = raw.prefix(4)
        let suffix = raw.suffix(4)
        return "\(prefix)****\(suffix)"
    }
}
