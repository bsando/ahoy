import Foundation

public enum SessionNaming {
    public static func name(title: String?, folder: String, by: NameBy) -> String {
        let title = title.flatMap { $0.isEmpty ? nil : $0 }
        switch by {
        case .title: return title ?? folder
        case .folder: return folder
        case .both:
            guard let title, title != folder else { return folder }
            return "\(title) · \(folder)"
        }
    }
}
