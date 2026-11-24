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

    public init(sessionId: String, transcriptPath: String, cwd: String, hookEventName: String,
                toolName: String? = nil, notificationType: String? = nil, message: String? = nil) {
        self.sessionId = sessionId
        self.transcriptPath = transcriptPath
        self.cwd = cwd
        self.hookEventName = hookEventName
        self.toolName = toolName
        self.notificationType = notificationType
        self.message = message
    }

    enum CodingKeys: String, CodingKey {
        case sessionId = "session_id"
        case transcriptPath = "transcript_path"
        case cwd
        case hookEventName = "hook_event_name"
        case toolName = "tool_name"
        case notificationType = "notification_type"
        case message
    }

    public static func decode(_ data: Data) -> HookEvent? {
        try? JSONDecoder().decode(HookEvent.self, from: data)
    }
}
