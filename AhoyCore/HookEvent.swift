import Foundation

/// The subset of a Claude Code hook payload Ahoy reads.
public struct HookEvent: Decodable, Equatable {
    public var sessionId: String
    public var transcriptPath: String
    public var cwd: String
    public var hookEventName: String
    public var toolName: String?
    public var notificationType: String?
    public var message: String?
    /// The question a desktop turn ends on (`tool_input.ask` of the app's wrap-up tool).
    public var ask: String?

    public init(sessionId: String, transcriptPath: String, cwd: String, hookEventName: String,
                toolName: String? = nil, notificationType: String? = nil, message: String? = nil,
                ask: String? = nil) {
        self.sessionId = sessionId
        self.transcriptPath = transcriptPath
        self.cwd = cwd
        self.hookEventName = hookEventName
        self.toolName = toolName
        self.notificationType = notificationType
        self.message = message
        self.ask = ask
    }

    enum CodingKeys: String, CodingKey {
        case sessionId = "session_id"
        case transcriptPath = "transcript_path"
        case cwd
        case hookEventName = "hook_event_name"
        case toolName = "tool_name"
        case notificationType = "notification_type"
        case message
        case toolInput = "tool_input"
    }

    private struct ToolInput: Decodable {
        var ask: String?
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sessionId = try c.decode(String.self, forKey: .sessionId)
        transcriptPath = try c.decode(String.self, forKey: .transcriptPath)
        cwd = try c.decode(String.self, forKey: .cwd)
        hookEventName = try c.decode(String.self, forKey: .hookEventName)
        toolName = try c.decodeIfPresent(String.self, forKey: .toolName)
        notificationType = try c.decodeIfPresent(String.self, forKey: .notificationType)
        message = try c.decodeIfPresent(String.self, forKey: .message)
        ask = (try? c.decodeIfPresent(ToolInput.self, forKey: .toolInput))?.ask
    }

    public static func decode(_ data: Data) -> HookEvent? {
        try? JSONDecoder().decode(HookEvent.self, from: data)
    }
}
