import Combine
import Foundation
import SwiftUI

enum AgentPilotAPIError: LocalizedError {
    case invalidBaseURL
    case emptyResponse
    case badStatus(Int, String)
    case server(String)
    case encodingFailed
    case webSocketUnavailable

    var errorDescription: String? {
        switch self {
        case .invalidBaseURL:
            return "Invalid AgentPilot server address."
        case .emptyResponse:
            return "The server returned an empty response."
        case let .badStatus(code, message):
            return "HTTP \(code): \(message)"
        case let .server(message):
            return message
        case .encodingFailed:
            return "Failed to encode the request payload."
        case .webSocketUnavailable:
            return "WebSocket is not connected."
        }
    }
}

enum AgentPilotTab: Hashable {
    case session
    case history
    case workspace
    case settings
}

enum AgentPilotConnectionStatus: String {
    case connecting
    case connected
    case disconnected
    case reconnecting

    var displayName: String {
        switch self {
        case .connecting:
            return "connecting"
        case .connected:
            return "connected"
        case .disconnected:
            return "disconnected"
        case .reconnecting:
            return "reconnecting"
        }
    }
}

enum AgentPilotSessionStatus: String {
    case idle
    case running
    case confirm
    case question
    case disconnected

    var displayName: String {
        switch self {
        case .idle:
            return "idle"
        case .running:
            return "running"
        case .confirm:
            return "confirm"
        case .question:
            return "question"
        case .disconnected:
            return "disconnected"
        }
    }
}

enum AgentPilotAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system:
            return "System"
        case .light:
            return "Light"
        case .dark:
            return "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system:
            return nil
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }
}

enum AgentPilotWorkspaceMode: String, CaseIterable, Identifiable {
    case files
    case changes

    var id: String { rawValue }
}

struct AgentPilotConfigPayload: Decodable {
    let type: String?
    let config: AgentPilotCLIConfig?
    let status: String?
    let sessionId: String?
    let time: String?

    private let directConfig: AgentPilotCLIConfig?

    var effectiveConfig: AgentPilotCLIConfig? {
        config ?? directConfig
    }

    enum CodingKeys: String, CodingKey {
        case type
        case config
        case status
        case sessionId
        case time
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = try container.decodeIfPresent(String.self, forKey: .type)
        config = try container.decodeIfPresent(AgentPilotCLIConfig.self, forKey: .config)
        status = try container.decodeIfPresent(String.self, forKey: .status)
        sessionId = try container.decodeIfPresent(String.self, forKey: .sessionId)
        time = try container.decodeIfPresent(String.self, forKey: .time)
        directConfig = try? AgentPilotCLIConfig(from: decoder)
    }
}

struct AgentPilotCLIConfig: Decodable, Equatable {
    var cliType: String?
    var cliCommand: String?
    var workDir: String?
    var confirmMode: String?
    var cliArgs: [String]?
    var runMode: String?
}

struct AgentPilotSkillsPayload: Decodable {
    let skills: [AgentPilotSkill]
}

struct AgentPilotSkill: Decodable, Identifiable, Equatable {
    var id: String { command ?? name }

    let name: String
    let command: String?
    let description: String?
    let path: String?
    let source: String?
}

struct AgentPilotWorkdirsPayload: Decodable {
    let current: String?
    let workdirs: [AgentPilotWorkdir]
}

struct AgentPilotWorkdir: Decodable, Identifiable {
    var id: String { path }

    let path: String
    let name: String
    let lastUsedAt: Double?
    let createdAt: Double?
}

struct AgentPilotSessionData: Decodable {
    let sessionId: String?
    let messages: [AgentPilotMessage]
    let lastSeq: Int
    let firstSeq: Int
    let hasMoreBefore: Bool
    let tokenUsage: AgentPilotTokenUsage?
}

struct AgentPilotTokenUsage: Codable, Equatable {
    var inputTokens: Int
    var outputTokens: Int
    var cacheReadTokens: Int
    var cacheCreationTokens: Int
    var costUsd: Double

    static let zero = AgentPilotTokenUsage(
        inputTokens: 0,
        outputTokens: 0,
        cacheReadTokens: 0,
        cacheCreationTokens: 0,
        costUsd: 0
    )

    enum CodingKeys: String, CodingKey {
        case inputTokens
        case outputTokens
        case cacheReadTokens
        case cacheCreationTokens
        case costUsd
    }

    init(
        inputTokens: Int,
        outputTokens: Int,
        cacheReadTokens: Int,
        cacheCreationTokens: Int,
        costUsd: Double
    ) {
        self.inputTokens = inputTokens
        self.outputTokens = outputTokens
        self.cacheReadTokens = cacheReadTokens
        self.cacheCreationTokens = cacheCreationTokens
        self.costUsd = costUsd
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        inputTokens = try container.decodeIfPresent(Int.self, forKey: .inputTokens) ?? 0
        outputTokens = try container.decodeIfPresent(Int.self, forKey: .outputTokens) ?? 0
        cacheReadTokens = try container.decodeIfPresent(Int.self, forKey: .cacheReadTokens) ?? 0
        cacheCreationTokens = try container.decodeIfPresent(Int.self, forKey: .cacheCreationTokens) ?? 0
        costUsd = try container.decodeIfPresent(Double.self, forKey: .costUsd) ?? 0
    }
}

struct AgentPilotQuestionOption: Decodable, Identifiable, Equatable {
    var id: String { label }

    let label: String
    let description: String?
}

struct AgentPilotQuestionItem: Decodable, Identifiable, Equatable {
    var id: String { "\(header ?? "")-\(question)" }

    let question: String
    let header: String?
    let options: [AgentPilotQuestionOption]
    let multiSelect: Bool?
}

struct AgentPilotQuestionInfo: Decodable, Equatable {
    let questions: [AgentPilotQuestionItem]
    let toolUseId: String?
}

struct AgentPilotPermissionInfo: Decodable, Equatable {
    let toolName: String?
    let category: String?
    let filePath: String?
    let command: String?
    let diffContent: String?
    let input: JSONValue?
    let description: String?
}

struct AgentPilotMessage: Decodable, Identifiable, Equatable {
    var id: String
    var seq: Int?
    var type: String
    var content: String
    var time: String?
    var status: String?
    var toolName: String?
    var toolDetails: String?
    var toolUseId: String?
    var toolResult: String?
    var permission: AgentPilotPermissionInfo?
    var question: AgentPilotQuestionInfo?
    var details: JSONValue?

    enum CodingKeys: String, CodingKey {
        case id
        case seq
        case type
        case content
        case time
        case status
        case toolName
        case toolDetails
        case toolUseId
        case toolResult
        case permission
        case question
        case details
    }

    init(
        id: String = UUID().uuidString,
        seq: Int? = nil,
        type: String,
        content: String,
        time: String? = nil,
        status: String? = nil,
        toolName: String? = nil,
        toolDetails: String? = nil,
        toolUseId: String? = nil,
        toolResult: String? = nil,
        permission: AgentPilotPermissionInfo? = nil,
        question: AgentPilotQuestionInfo? = nil,
        details: JSONValue? = nil
    ) {
        self.id = id
        self.seq = seq
        self.type = type
        self.content = content
        self.time = time
        self.status = status
        self.toolName = toolName
        self.toolDetails = toolDetails
        self.toolUseId = toolUseId
        self.toolResult = toolResult
        self.permission = permission
        self.question = question
        self.details = details
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        seq = try container.decodeIfPresent(Int.self, forKey: .seq)
        type = try container.decodeIfPresent(String.self, forKey: .type) ?? "system"
        content = try container.decodeIfPresent(String.self, forKey: .content) ?? ""
        time = try container.decodeIfPresent(String.self, forKey: .time)
        status = try container.decodeIfPresent(String.self, forKey: .status)
        toolName = try container.decodeIfPresent(String.self, forKey: .toolName)
        toolDetails = try container.decodeIfPresent(String.self, forKey: .toolDetails)
        toolUseId = try container.decodeIfPresent(String.self, forKey: .toolUseId)
        toolResult = try container.decodeIfPresent(String.self, forKey: .toolResult)
        permission = try container.decodeIfPresent(AgentPilotPermissionInfo.self, forKey: .permission)
        question = try container.decodeIfPresent(AgentPilotQuestionInfo.self, forKey: .question)
        details = try container.decodeIfPresent(JSONValue.self, forKey: .details)
    }
}

struct AgentPilotHistoryPayload: Decodable {
    let tasks: [AgentPilotHistoryTask]
}

struct AgentPilotHistoryTaskPayload: Decodable {
    let task: AgentPilotHistoryTask?
}

struct AgentPilotHistoryTask: Decodable, Identifiable, Equatable {
    var id: String
    var workDir: String?
    var status: String
    var title: String
    var confirmCount: Int?
    var toolCount: Int?
    var duration: String?
    var startTime: Double?
    var endTime: Double?
    var canResume: Bool?
    var messages: [AgentPilotMessage]?

    enum CodingKeys: String, CodingKey {
        case id
        case workDir
        case status
        case title
        case confirmCount
        case toolCount
        case duration
        case startTime
        case endTime
        case canResume
        case messages
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        workDir = try container.decodeIfPresent(String.self, forKey: .workDir)
        status = try container.decodeIfPresent(String.self, forKey: .status) ?? "completed"
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? "Untitled session"
        confirmCount = try container.decodeIfPresent(Int.self, forKey: .confirmCount)
        toolCount = try container.decodeIfPresent(Int.self, forKey: .toolCount)
        duration = try container.decodeIfPresent(String.self, forKey: .duration)
        startTime = try container.decodeIfPresent(Double.self, forKey: .startTime)
        endTime = try container.decodeIfPresent(Double.self, forKey: .endTime)
        canResume = try container.decodeIfPresent(Bool.self, forKey: .canResume)
        messages = try container.decodeIfPresent([AgentPilotMessage].self, forKey: .messages)
    }
}

struct AgentPilotDirList: Decodable {
    let dir: String?
    let parent: String?
    let dirs: [AgentPilotFileEntry]
    let files: [AgentPilotFileEntry]?
    let quickAccess: [AgentPilotQuickAccess]?
    let isRoot: Bool?
}

struct AgentPilotWorkdirTree: Decodable {
    let type: String?
    let workDir: String?
    let path: String?
    let parent: String?
    let isRoot: Bool?
    let dirs: [AgentPilotFileEntry]
    let files: [AgentPilotFileEntry]
}

struct AgentPilotFileEntry: Decodable, Identifiable, Equatable {
    var id: String { path }

    let name: String
    let path: String
    let ext: String?
    let size: Int?
    let mtime: Double?
}

struct AgentPilotQuickAccess: Decodable, Identifiable, Equatable {
    var id: String { path }

    let name: String
    let path: String
    let icon: String?
}

struct AgentPilotWorkdirFile: Decodable, Identifiable {
    var id: String { path ?? UUID().uuidString }

    let type: String?
    let workDir: String?
    let path: String?
    let name: String?
    let size: Int?
    let mtime: Double?
    let content: String?
    let tooLarge: Bool?
    let isBinary: Bool?
    let mimeType: String?
    let isImage: Bool?
    let dataUrl: String?
}

struct AgentPilotWorkdirChanges: Decodable {
    let type: String?
    let workDir: String?
    let isGitRepo: Bool?
    let branch: String?
    let files: [AgentPilotWorkspaceChange]
    let diff: String?
    let diffPath: String?
    let truncated: Bool?
}

struct AgentPilotWorkspaceChange: Decodable, Identifiable, Equatable {
    var id: String { path }

    let path: String
    let name: String
    let status: String
    let indexStatus: String
    let worktreeStatus: String
    let label: String
}

struct AgentPilotCommitMessagePayload: Decodable {
    let workDir: String?
    let message: String?
}

struct AgentPilotCommitPayload: Decodable {
    let workDir: String?
    let branch: String?
    let commitHash: String?
    let message: String?
}

struct AgentPilotRawResponse: Decodable {
    let value: JSONValue

    init(from decoder: Decoder) throws {
        value = try JSONValue(from: decoder)
    }
}

enum JSONValue: Codable, Hashable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()

        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Int.self) {
            self = .number(Double(value))
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else if let value = try? container.decode([String: JSONValue].self) {
            self = .object(value)
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported JSON value.")
        }
    }

    init(jsonObject: Any?) {
        guard let jsonObject else {
            self = .null
            return
        }

        switch jsonObject {
        case is NSNull:
            self = .null
        case let value as Bool:
            self = .bool(value)
        case let value as NSNumber:
            if CFGetTypeID(value) == CFBooleanGetTypeID() {
                self = .bool(value.boolValue)
            } else {
                self = .number(value.doubleValue)
            }
        case let value as String:
            self = .string(value)
        case let value as [Any]:
            self = .array(value.map { JSONValue(jsonObject: $0) })
        case let value as [String: Any]:
            self = .object(value.mapValues { JSONValue(jsonObject: $0) })
        default:
            self = .string(String(describing: jsonObject))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()

        switch self {
        case let .string(value):
            try container.encode(value)
        case let .number(value):
            try container.encode(value)
        case let .bool(value):
            try container.encode(value)
        case let .object(value):
            try container.encode(value)
        case let .array(value):
            try container.encode(value)
        case .null:
            try container.encodeNil()
        }
    }
}

final class AgentPilotHTTPClient {
    private let baseURL: URL
    private let session: URLSession
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    init(baseURL: URL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    func health() async throws -> String {
        let (data, response) = try await session.data(for: URLRequest(url: baseURL))
        try validate(response: response, data: data)

        guard let body = String(data: data, encoding: .utf8) else {
            throw AgentPilotAPIError.emptyResponse
        }

        return body
    }

    func config() async throws -> AgentPilotConfigPayload {
        try await get("/api/config")
    }

    func skills() async throws -> AgentPilotSkillsPayload {
        try await get("/api/skills")
    }

    func workdirs() async throws -> AgentPilotWorkdirsPayload {
        try await get("/api/workdirs")
    }

    func session(afterSeq: Int? = nil, beforeSeq: Int? = nil, limit: Int = 80) async throws -> AgentPilotSessionData {
        var query = [URLQueryItem(name: "limit", value: "\(limit)")]

        if let afterSeq {
            query.append(URLQueryItem(name: "afterSeq", value: "\(afterSeq)"))
        }

        if let beforeSeq {
            query.append(URLQueryItem(name: "beforeSeq", value: "\(beforeSeq)"))
        }

        return try await get("/api/session", query: query)
    }

    func history() async throws -> AgentPilotHistoryPayload {
        try await get("/api/history")
    }

    func historyTask(id: String) async throws -> AgentPilotHistoryTaskPayload {
        try await get("/api/history/\(id)")
    }

    func deleteHistoryTask(id: String) async throws -> AgentPilotRawResponse {
        try await send(method: "DELETE", path: "/api/history/\(id)", body: [String: JSONValue]())
    }

    func clearHistory() async throws -> AgentPilotRawResponse {
        try await send(method: "DELETE", path: "/api/history", body: [String: JSONValue]())
    }

    func migrateLocalData(messages: [JSONValue] = [], historyTasks: [JSONValue] = []) async throws -> AgentPilotRawResponse {
        let body: [String: JSONValue] = [
            "messages": .array(messages),
            "historyTasks": .array(historyTasks)
        ]

        return try await send(
            method: "POST",
            path: "/api/migrate-local-data",
            body: body
        )
    }

    func listDirectory(dir: String = "~", includeFiles: Bool = false) async throws -> AgentPilotDirList {
        try await get(
            "/api/dir",
            query: [
                URLQueryItem(name: "dir", value: dir),
                URLQueryItem(name: "includeFiles", value: includeFiles ? "true" : "false")
            ]
        )
    }

    func workdirTree(path: String = "") async throws -> AgentPilotWorkdirTree {
        try await get("/api/workdir/tree", query: [URLQueryItem(name: "path", value: path)])
    }

    func workdirFile(path: String) async throws -> AgentPilotWorkdirFile {
        try await get("/api/workdir/file", query: [URLQueryItem(name: "path", value: path)])
    }

    func workdirChanges(path: String? = nil) async throws -> AgentPilotWorkdirChanges {
        var query: [URLQueryItem] = []

        if let path, !path.isEmpty {
            query.append(URLQueryItem(name: "path", value: path))
        }

        return try await get("/api/workdir/changes", query: query)
    }

    func trackWorkdirFile(path: String) async throws -> AgentPilotRawResponse {
        try await send(method: "POST", path: "/api/workdir/track", body: ["path": JSONValue.string(path)])
    }

    func stage(path: String? = nil) async throws -> AgentPilotRawResponse {
        try await send(method: "POST", path: "/api/workdir/stage", body: pathBody(path))
    }

    func unstage(path: String? = nil) async throws -> AgentPilotRawResponse {
        try await send(method: "POST", path: "/api/workdir/unstage", body: pathBody(path))
    }

    func commitMessage() async throws -> AgentPilotCommitMessagePayload {
        try await send(method: "POST", path: "/api/workdir/commit-message", body: [String: JSONValue]())
    }

    func commit(message: String) async throws -> AgentPilotCommitPayload {
        try await send(method: "POST", path: "/api/workdir/commit", body: ["message": JSONValue.string(message)])
    }

    private func get<T: Decodable>(_ path: String, query: [URLQueryItem] = []) async throws -> T {
        var request = URLRequest(url: try endpoint(path, query: query))
        request.httpMethod = "GET"
        return try await perform(request)
    }

    private func send<T: Decodable, Body: Encodable>(method: String, path: String, body: Body) async throws -> T {
        var request = URLRequest(url: try endpoint(path))
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try encoder.encode(body)
        return try await perform(request)
    }

    private func perform<T: Decodable>(_ request: URLRequest) async throws -> T {
        let (data, response) = try await session.data(for: request)
        try validate(response: response, data: data)

        if data.isEmpty {
            throw AgentPilotAPIError.emptyResponse
        }

        if isServerErrorObject(data) {
            let payload = try decoder.decode(AgentPilotServerError.self, from: data)
            throw AgentPilotAPIError.server(payload.error)
        }

        return try decoder.decode(T.self, from: data)
    }

    private func endpoint(_ path: String, query: [URLQueryItem] = []) throws -> URL {
        let normalizedPath = path.hasPrefix("/") ? String(path.dropFirst()) : path
        let url = baseURL.appendingPathComponent(normalizedPath)

        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            throw AgentPilotAPIError.invalidBaseURL
        }

        components.queryItems = query.isEmpty ? nil : query

        guard let finalURL = components.url else {
            throw AgentPilotAPIError.invalidBaseURL
        }

        return finalURL
    }

    private func validate(response: URLResponse, data: Data) throws {
        guard let response = response as? HTTPURLResponse else {
            return
        }

        guard (200..<300).contains(response.statusCode) else {
            let message = decodeServerError(from: data) ?? String(data: data, encoding: .utf8) ?? "Request failed."
            throw AgentPilotAPIError.badStatus(response.statusCode, message)
        }
    }

    private func decodeServerError(from data: Data) -> String? {
        try? decoder.decode(AgentPilotServerError.self, from: data).error
    }

    private func isServerErrorObject(_ data: Data) -> Bool {
        guard
            let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            object.count == 1,
            object["error"] is String
        else {
            return false
        }

        return true
    }

    private func pathBody(_ path: String?) -> [String: JSONValue] {
        guard let path, !path.isEmpty else {
            return [:]
        }

        return ["path": .string(path)]
    }
}

private struct AgentPilotServerError: Decodable {
    let error: String
}

@MainActor
final class AgentPilotViewModel: ObservableObject {
    @Published var selectedTab: AgentPilotTab = .session
    @Published var appearance: AgentPilotAppearance {
        didSet { UserDefaults.standard.set(appearance.rawValue, forKey: Self.appearanceKey) }
    }

    @Published var serverHost: String {
        didSet { UserDefaults.standard.set(serverHost, forKey: Self.serverHostKey) }
    }

    @Published var serverPort: String {
        didSet { UserDefaults.standard.set(serverPort, forKey: Self.serverPortKey) }
    }

    @Published var useTLS: Bool {
        didSet { UserDefaults.standard.set(useTLS, forKey: Self.useTLSKey) }
    }

    @Published var connectionStatus: AgentPilotConnectionStatus = .disconnected
    @Published var sessionStatus: AgentPilotSessionStatus = .disconnected
    @Published var cliConfig: AgentPilotCLIConfig?
    @Published var messages: [AgentPilotMessage] = []
    @Published var tokenUsage: AgentPilotTokenUsage = .zero
    @Published var hasMoreMessagesBefore = false
    @Published var isLoadingOlderMessages = false
    @Published var sessionError = ""
    @Published var skills: [AgentPilotSkill] = []
    @Published var skillsLoading = false

    @Published var localCliType: String {
        didSet { UserDefaults.standard.set(localCliType, forKey: Self.localCliTypeKey) }
    }

    @Published var localConfirmMode: String {
        didSet { UserDefaults.standard.set(localConfirmMode, forKey: Self.localConfirmModeKey) }
    }

    @Published var localCliCommand: String {
        didSet { UserDefaults.standard.set(localCliCommand, forKey: Self.localCliCommandKey) }
    }

    @Published var localWorkDir: String {
        didSet { UserDefaults.standard.set(localWorkDir, forKey: Self.localWorkDirKey) }
    }

    @Published var historyTasks: [AgentPilotHistoryTask] = []
    @Published var historyFilter = "all"
    @Published var historyLoading = false
    @Published var historyError = ""
    @Published var historyDetail: AgentPilotHistoryTask?
    @Published var historyDetailLoading = false
    @Published var historyDetailError = ""
    @Published var historyFollowUp = ""
    @Published var historyResuming = false

    @Published var workspaceMode: AgentPilotWorkspaceMode = .files
    @Published var workspaceTree: AgentPilotWorkdirTree?
    @Published var workspacePath = ""
    @Published var workspaceLoading = false
    @Published var workspaceError = ""
    @Published var selectedFilePath: String?
    @Published var selectedFile: AgentPilotWorkdirFile?
    @Published var fileLoading = false
    @Published var fileError = ""
    @Published var changes: AgentPilotWorkdirChanges?
    @Published var changesLoading = false
    @Published var changesError = ""
    @Published var selectedChangePath: String?
    @Published var selectedDiff: AgentPilotWorkdirChanges?
    @Published var diffLoading = false
    @Published var diffError = ""
    @Published var changeActionError = ""
    @Published var changeActionKey: String?
    @Published var commitMessage = ""
    @Published var commitError = ""
    @Published var commitResult = ""
    @Published var commitMessageLoading = false
    @Published var commitLoading = false

    @Published var dirPickerOpen = false
    @Published var dirPickerCurrent = "~"
    @Published var dirPickerParent = ""
    @Published var dirPickerIsRoot = false
    @Published var dirPickerDirs: [AgentPilotFileEntry] = []
    @Published var dirPickerQuickAccess: [AgentPilotQuickAccess] = []
    @Published var dirPickerLoading = false
    @Published var dirPickerError = ""

    let clientId: String

    private var socketTask: URLSessionWebSocketTask?
    private var requestCounter = 0
    private var reconnectAttempts = 0
    private var shouldReconnect = true
    private var reconnectTask: Task<Void, Never>?
    private let decoder = JSONDecoder()

    private static let serverHostKey = "agentPilot.serverHost"
    private static let serverPortKey = "agentPilot.serverPort"
    private static let useTLSKey = "agentPilot.useTLS"
    private static let appearanceKey = "agentPilot.appearance"
    private static let localCliTypeKey = "agentPilot.cliType"
    private static let localConfirmModeKey = "agentPilot.confirmMode"
    private static let localCliCommandKey = "agentPilot.cliCommand"
    private static let localWorkDirKey = "agentPilot.workDir"

    init() {
        let defaults = UserDefaults.standard
        serverHost = defaults.string(forKey: Self.serverHostKey) ?? "127.0.0.1"
        serverPort = defaults.string(forKey: Self.serverPortKey) ?? "3101"
        useTLS = defaults.object(forKey: Self.useTLSKey) as? Bool ?? false
        appearance = AgentPilotAppearance(rawValue: defaults.string(forKey: Self.appearanceKey) ?? "") ?? .system
        localCliType = defaults.string(forKey: Self.localCliTypeKey) ?? "codex"
        localConfirmMode = defaults.string(forKey: Self.localConfirmModeKey) ?? "key"
        localCliCommand = defaults.string(forKey: Self.localCliCommandKey) ?? "codex"
        localWorkDir = defaults.string(forKey: Self.localWorkDirKey) ?? "~"
        clientId = Self.loadClientId()
    }

    var isConnected: Bool {
        connectionStatus == .connected
    }

    var isCliBusy: Bool {
        sessionStatus == .running || sessionStatus == .confirm || sessionStatus == .question
    }

    var displayBaseURL: String {
        baseURL(scheme: useTLS ? "https" : "http")?.absoluteString ?? "\(serverHost):\(serverPort)"
    }

    var filteredHistoryTasks: [AgentPilotHistoryTask] {
        historyTasks.filter { task in
            switch historyFilter {
            case "running":
                return task.status == "running" || task.status == "confirm"
            case "completed":
                return task.status == "completed"
            case "failed":
                return task.status == "failed"
            default:
                return true
            }
        }
    }

    var stagedChangeCount: Int {
        changes?.files.filter(hasStagedChange).count ?? 0
    }

    var hasStageableChanges: Bool {
        changes?.files.contains(where: hasUnstagedChange) ?? false
    }

    var hasUnstageableChanges: Bool {
        changes?.files.contains(where: hasStagedChange) ?? false
    }

    func bootstrap() {
        connectSocket()
        loadSessionFromServer()
        loadHistory()
        loadSkills()
    }

    func reconnectSocket() {
        disconnectSocket(allowReconnect: false)
        shouldReconnect = true
        reconnectAttempts = 0
        connectSocket()
    }

    func connectSocket() {
        guard socketTask == nil else {
            return
        }

        guard let url = socketURL else {
            connectionStatus = .disconnected
            sessionError = "Invalid WebSocket address."
            return
        }

        shouldReconnect = true
        connectionStatus = reconnectAttempts > 0 ? .reconnecting : .connecting
        let task = URLSession.shared.webSocketTask(with: url)
        socketTask = task
        task.resume()
        receiveNext(from: task)
    }

    func disconnectSocket(allowReconnect: Bool = false) {
        shouldReconnect = allowReconnect
        reconnectTask?.cancel()
        reconnectTask = nil
        socketTask?.cancel(with: .goingAway, reason: nil)
        socketTask = nil

        if !allowReconnect {
            connectionStatus = .disconnected
            sessionStatus = .disconnected
        }
    }

    func loadSessionFromServer(limit: Int = 80) {
        guard let client = makeHTTPClient() else {
            sessionError = "Invalid server address."
            return
        }

        Task {
            do {
                let data = try await client.session(limit: limit)
                messages = mergeConsecutiveMessages(data.messages)
                tokenUsage = data.tokenUsage ?? .zero
                hasMoreMessagesBefore = data.hasMoreBefore
                sessionError = ""
            } catch {
                sessionError = error.localizedDescription
            }
        }
    }

    func loadOlderMessages() {
        guard
            !isLoadingOlderMessages,
            hasMoreMessagesBefore,
            let firstSeq = messages.compactMap(\.seq).min(),
            let client = makeHTTPClient()
        else {
            return
        }

        isLoadingOlderMessages = true

        Task {
            do {
                let data = try await client.session(beforeSeq: firstSeq, limit: 80)
                messages = mergeConsecutiveMessages(data.messages + messages)
                hasMoreMessagesBefore = data.hasMoreBefore
            } catch {
                sessionError = error.localizedDescription
            }

            isLoadingOlderMessages = false
        }
    }

    func sendMessage(_ content: String) {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return
        }

        sendSocketPayload(type: "send_message", fields: ["content": trimmed])
    }

    func confirmResponse(approved: Bool) {
        sendSocketPayload(type: "confirm_response", fields: ["approved": approved])
    }

    func questionResponse(answer: String, toolUseId: String?) {
        var fields: [String: Any] = ["answer": answer]
        if let toolUseId, !toolUseId.isEmpty {
            fields["toolUseId"] = toolUseId
        }
        sendSocketPayload(type: "question_response", fields: fields)
    }

    func interrupt() {
        sendSocketPayload(type: "interrupt")
    }

    func newSession() {
        messages = []
        tokenUsage = .zero
        hasMoreMessagesBefore = false
        sendSocketPayload(type: "restart_cli")
    }

    func startCLI() {
        var fields: [String: Any] = [
            "cliType": localCliType,
            "cliCommand": localCliCommand.trimmingCharacters(in: .whitespacesAndNewlines),
            "workDir": localWorkDir.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "~" : localWorkDir,
            "confirmMode": localConfirmMode,
            "cliArgs": cliArgs(for: localCliType)
        ]

        if fields["cliCommand"] as? String == "" {
            fields["cliCommand"] = localCliType == "codex" ? "codex" : "claude"
        }

        sendSocketPayload(type: "start_cli", fields: fields)
    }

    func restartCLI() {
        messages = []
        tokenUsage = .zero
        hasMoreMessagesBefore = false
        sendSocketPayload(type: "restart_cli")
    }

    func updateConfirmMode(_ mode: String) {
        localConfirmMode = mode
        if isConnected {
            sendSocketPayload(type: "set_confirm_mode", fields: ["mode": mode])
        }
    }

    func updateCLIType(_ type: String) {
        localCliType = type
        localCliCommand = type == "codex" ? "codex" : "claude"
        if isConnected && !isCliBusy {
            startCLI()
        }
    }

    func loadSkills() {
        guard !skillsLoading, let client = makeHTTPClient() else {
            return
        }

        skillsLoading = true

        Task {
            defer { skillsLoading = false }
            do {
                let payload = try await client.skills()
                skills = payload.skills
            } catch {
                skills = []
            }
        }
    }

    func loadHistory() {
        guard let client = makeHTTPClient() else {
            historyError = "Invalid server address."
            return
        }

        historyLoading = true
        historyError = ""

        Task {
            do {
                let payload = try await client.history()
                historyTasks = payload.tasks.sorted {
                    ($0.startTime ?? 0) > ($1.startTime ?? 0)
                }
            } catch {
                historyError = error.localizedDescription
            }

            historyLoading = false
        }
    }

    func loadHistoryTask(_ id: String) {
        guard let client = makeHTTPClient() else {
            historyDetailError = "Invalid server address."
            return
        }

        historyDetailLoading = true
        historyDetailError = ""

        Task {
            do {
                let payload = try await client.historyTask(id: id)
                guard let task = payload.task else {
                    historyDetailError = "Session record does not exist."
                    historyDetail = nil
                    historyDetailLoading = false
                    return
                }

                historyDetail = task
                if let index = historyTasks.firstIndex(where: { $0.id == task.id }) {
                    historyTasks[index] = task
                }
            } catch {
                historyDetailError = error.localizedDescription
            }

            historyDetailLoading = false
        }
    }

    func deleteHistoryTask(_ id: String) {
        guard let client = makeHTTPClient() else {
            historyError = "Invalid server address."
            return
        }

        Task {
            do {
                _ = try await client.deleteHistoryTask(id: id)
                historyTasks.removeAll { $0.id == id }
                if historyDetail?.id == id {
                    historyDetail = nil
                }
            } catch {
                historyError = error.localizedDescription
            }
        }
    }

    func clearHistory() {
        guard let client = makeHTTPClient() else {
            historyError = "Invalid server address."
            return
        }

        Task {
            do {
                _ = try await client.clearHistory()
                historyTasks = []
                historyDetail = nil
            } catch {
                historyError = error.localizedDescription
            }
        }
    }

    func resumeHistoryFollowUp() {
        guard let historyDetail else {
            return
        }

        let content = historyFollowUp.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty else {
            return
        }

        guard historyDetail.canResume == true else {
            historyDetailError = "This session cannot be resumed."
            return
        }

        historyResuming = true
        sendSocketPayload(type: "resume_history", fields: ["id": historyDetail.id, "content": content])
        historyFollowUp = ""
        selectedTab = .session

        Task {
            try? await Task.sleep(nanoseconds: 600_000_000)
            historyResuming = false
        }
    }

    func loadWorkspaceTree(path: String? = nil) {
        guard let client = makeHTTPClient() else {
            workspaceError = "Invalid server address."
            return
        }

        let target = path ?? workspacePath
        workspaceLoading = true
        workspaceError = ""

        Task {
            do {
                let tree = try await client.workdirTree(path: target)
                workspaceTree = tree
                workspacePath = tree.path ?? target
            } catch {
                workspaceError = error.localizedDescription
            }

            workspaceLoading = false
        }
    }

    func openFile(_ path: String) {
        guard let client = makeHTTPClient() else {
            fileError = "Invalid server address."
            return
        }

        selectedFilePath = path
        selectedFile = nil
        fileError = ""
        fileLoading = true

        Task {
            do {
                selectedFile = try await client.workdirFile(path: path)
            } catch {
                fileError = error.localizedDescription
            }

            fileLoading = false
        }
    }

    func closeFile() {
        selectedFilePath = nil
        selectedFile = nil
        fileError = ""
    }

    func loadChanges() {
        guard let client = makeHTTPClient() else {
            changesError = "Invalid server address."
            return
        }

        changesLoading = true
        changesError = ""
        changeActionError = ""

        Task {
            do {
                changes = try await client.workdirChanges()
            } catch {
                changesError = error.localizedDescription
            }

            changesLoading = false
        }
    }

    func openChange(_ path: String) {
        guard let client = makeHTTPClient() else {
            diffError = "Invalid server address."
            return
        }

        selectedChangePath = path
        selectedDiff = nil
        diffError = ""
        diffLoading = true

        Task {
            do {
                selectedDiff = try await client.workdirChanges(path: path)
            } catch {
                diffError = error.localizedDescription
            }

            diffLoading = false
        }
    }

    func closeChange() {
        selectedChangePath = nil
        selectedDiff = nil
        diffError = ""
    }

    func stageChange(path: String? = nil) {
        changeAction(path: path, action: "stage")
    }

    func unstageChange(path: String? = nil) {
        changeAction(path: path, action: "unstage")
    }

    func generateCommitMessage() {
        guard stagedChangeCount > 0 else {
            commitError = "Stage files before generating a commit message."
            return
        }

        guard let client = makeHTTPClient() else {
            commitError = "Invalid server address."
            return
        }

        commitMessageLoading = true
        commitError = ""
        commitResult = ""

        Task {
            do {
                let payload = try await client.commitMessage()
                commitMessage = payload.message ?? ""
            } catch {
                commitError = error.localizedDescription
            }

            commitMessageLoading = false
        }
    }

    func commitChanges() {
        let message = commitMessage.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !message.isEmpty else {
            commitError = "Commit message cannot be empty."
            return
        }

        guard stagedChangeCount > 0 else {
            commitError = "Stage files before committing."
            return
        }

        guard let client = makeHTTPClient() else {
            commitError = "Invalid server address."
            return
        }

        commitLoading = true
        commitError = ""
        commitResult = ""

        Task {
            do {
                let payload = try await client.commit(message: message)
                commitResult = "Committed \(payload.commitHash ?? "")"
                commitMessage = ""
                loadChanges()
            } catch {
                commitError = error.localizedDescription
            }

            commitLoading = false
        }
    }

    func openDirPicker() {
        dirPickerOpen = true
        loadDirPicker(dir: localWorkDir.isEmpty ? "~" : localWorkDir)
    }

    func loadDirPicker(dir: String) {
        guard let client = makeHTTPClient() else {
            dirPickerError = "Invalid server address."
            return
        }

        dirPickerLoading = true
        dirPickerError = ""

        Task {
            do {
                let payload = try await client.listDirectory(dir: dir, includeFiles: false)
                dirPickerCurrent = payload.dir ?? dir
                dirPickerParent = payload.parent ?? ""
                dirPickerIsRoot = payload.isRoot ?? false
                dirPickerDirs = payload.dirs
                dirPickerQuickAccess = payload.quickAccess ?? []
            } catch {
                dirPickerError = error.localizedDescription
            }

            dirPickerLoading = false
        }
    }

    func usePickedDirectory() {
        localWorkDir = dirPickerCurrent
        dirPickerOpen = false
        if isConnected && !isCliBusy {
            startCLI()
        }
    }

    func refreshCurrentWorkspaceMode() {
        switch workspaceMode {
        case .files:
            loadWorkspaceTree()
        case .changes:
            loadChanges()
        }
    }

    private func changeAction(path: String?, action: String) {
        guard let client = makeHTTPClient() else {
            changeActionError = "Invalid server address."
            return
        }

        let key = "\(action):\(path ?? "*")"
        changeActionKey = key
        changeActionError = ""

        Task {
            do {
                if action == "stage" {
                    _ = try await client.stage(path: path)
                } else {
                    _ = try await client.unstage(path: path)
                }

                loadChanges()
                if let path, selectedChangePath == path {
                    openChange(path)
                }
            } catch {
                changeActionError = error.localizedDescription
            }

            changeActionKey = nil
        }
    }

    private func makeHTTPClient() -> AgentPilotHTTPClient? {
        guard let url = baseURL(scheme: useTLS ? "https" : "http") else {
            return nil
        }

        return AgentPilotHTTPClient(baseURL: url)
    }

    private var socketURL: URL? {
        baseURL(scheme: useTLS ? "wss" : "ws")
    }

    private func baseURL(scheme: String) -> URL? {
        let parts = normalizedAddressParts()
        guard !parts.host.isEmpty else {
            return nil
        }

        var components = URLComponents()
        components.scheme = scheme
        components.host = parts.host
        components.port = parts.port
        return components.url
    }

    private func normalizedAddressParts() -> (host: String, port: Int?) {
        var text = serverHost.trimmingCharacters(in: .whitespacesAndNewlines)

        for prefix in ["http://", "https://", "ws://", "wss://"] where text.lowercased().hasPrefix(prefix) {
            text.removeFirst(prefix.count)
            break
        }

        if let slashIndex = text.firstIndex(of: "/") {
            text = String(text[..<slashIndex])
        }

        var host = text
        var parsedPort: Int?

        if let colonIndex = text.lastIndex(of: ":") {
            let candidatePort = String(text[text.index(after: colonIndex)...])

            if let port = Int(candidatePort) {
                parsedPort = port
                host = String(text[..<colonIndex])
            }
        }

        let configuredPort = Int(serverPort.trimmingCharacters(in: .whitespacesAndNewlines))
        return (host, configuredPort ?? parsedPort ?? 3101)
    }

    private func receiveNext(from task: URLSessionWebSocketTask) {
        task.receive { [weak self] result in
            Task { @MainActor in
                guard let self, self.socketTask === task else {
                    return
                }

                switch result {
                case let .success(message):
                    self.handleSocketMessage(message)
                    self.receiveNext(from: task)
                case let .failure(error):
                    self.socketTask = nil
                    if self.shouldReconnect {
                        self.sessionError = error.localizedDescription
                        self.scheduleReconnect()
                    } else {
                        self.connectionStatus = .disconnected
                        self.sessionStatus = .disconnected
                    }
                }
            }
        }
    }

    private func scheduleReconnect() {
        guard reconnectAttempts < 10 else {
            connectionStatus = .disconnected
            sessionStatus = .disconnected
            return
        }

        reconnectAttempts += 1
        connectionStatus = .reconnecting
        reconnectTask?.cancel()
        reconnectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            await MainActor.run {
                self?.connectSocket()
            }
        }
    }

    private func handleSocketMessage(_ message: URLSessionWebSocketTask.Message) {
        let payload: String

        switch message {
        case let .string(text):
            payload = text
        case let .data(data):
            payload = String(data: data, encoding: .utf8) ?? ""
        @unknown default:
            payload = ""
        }

        guard
            let data = payload.data(using: .utf8),
            let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            appendMessage(AgentPilotMessage(type: "system", content: payload, time: currentTimeString()))
            return
        }

        let type = object["type"] as? String ?? "message"

        switch type {
        case "connected":
            connectionStatus = .connected
            reconnectAttempts = 0
            sessionStatus = sessionStatus(from: object["status"])
            if let config: AgentPilotCLIConfig = decodeSocketObject(object["config"]) {
                applyCLIConfig(config)
            }
            loadSessionFromServer()

        case "config":
            sessionStatus = sessionStatus(from: object["status"])
            if let config: AgentPilotCLIConfig = decodeSocketObject(object["config"]) {
                applyCLIConfig(config)
            }

        case "status":
            sessionStatus = sessionStatus(from: object["status"])

        case "session_reset":
            messages = []
            tokenUsage = .zero
            hasMoreMessagesBefore = false
            sessionStatus = .idle
            if let config: AgentPilotCLIConfig = decodeSocketObject(object["config"]) {
                applyCLIConfig(config)
            }

        case "session_restored":
            let restored = decodeSocketMessages(object["messages"])
            messages = mergeConsecutiveMessages(restored)
            tokenUsage = calculateTokenUsage(messages)
            hasMoreMessagesBefore = false
            sessionStatus = sessionStatus(from: object["status"])
            if let config: AgentPilotCLIConfig = decodeSocketObject(object["config"]) {
                applyCLIConfig(config)
            }

        case "user_message":
            appendMessage(socketMessage(from: object, mappedType: "user"))

        case "ai_message":
            appendStreamingMessage(socketMessage(from: object, mappedType: "ai"))

        case "thinking_message":
            appendStreamingMessage(socketMessage(from: object, mappedType: "thinking"))

        case "tool_call":
            handleToolCall(object)

        case "confirm_request":
            appendMessage(socketMessage(from: object, mappedType: "confirm", defaultStatus: "pending"))
            sessionStatus = .confirm

        case "confirm_result":
            let approved = object["approved"] as? Bool ?? false
            messages = messages.map { message in
                guard message.type == "confirm", message.status == "pending" else {
                    return message
                }

                var copy = message
                copy.status = approved ? "approved" : "rejected"
                return copy
            }

        case "ask_question":
            appendMessage(socketMessage(from: object, mappedType: "question", defaultStatus: "pending"))
            sessionStatus = .question

        case "ask_question_result":
            let toolUseId = object["toolUseId"] as? String
            messages = messages.map { message in
                guard message.type == "question", message.status == "pending" else {
                    return message
                }

                if let toolUseId, message.question?.toolUseId != toolUseId {
                    return message
                }

                var copy = message
                copy.status = "answered"
                return copy
            }

        case "confirm_mode_changed":
            let mode = object["mode"] as? String ?? "key"
            localConfirmMode = mode
            if var config = cliConfig {
                config.confirmMode = mode
                cliConfig = config
            }

        case "system":
            let details = JSONValue(jsonObject: object["details"])
            appendMessage(socketMessage(from: object, mappedType: "system", details: details))
            if let detailsObject = object["details"] as? [String: Any],
               detailsObject["subtype"] as? String == "result" {
                tokenUsage = tokenUsage.adding(resultDetails: detailsObject)
            }

        case "error":
            appendMessage(socketMessage(from: object, mappedType: "error"))

        case "history_changed":
            loadHistory()

        case "workdirs_changed":
            if let current = object["current"] as? String, !current.isEmpty {
                localWorkDir = current
            }
            refreshCurrentWorkspaceMode()

        case "history_resumed":
            historyResuming = false
            if object["success"] as? Bool == false {
                historyDetailError = object["error"] as? String ?? "Failed to resume history."
            } else if let restored = object["messages"] {
                messages = mergeConsecutiveMessages(decodeSocketMessages(restored))
                tokenUsage = calculateTokenUsage(messages)
                selectedTab = .session
            }

        default:
            break
        }
    }

    @discardableResult
    private func sendSocketPayload(type: String, fields: [String: Any] = [:]) -> String? {
        guard let task = socketTask else {
            sessionError = AgentPilotAPIError.webSocketUnavailable.localizedDescription
            connectSocket()
            return nil
        }

        var payload: [String: Any] = [
            "type": type,
            "requestId": nextRequestId(),
            "clientId": clientId
        ]

        fields.forEach { payload[$0.key] = $0.value }

        guard
            JSONSerialization.isValidJSONObject(payload),
            let data = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]),
            let text = String(data: data, encoding: .utf8)
        else {
            sessionError = AgentPilotAPIError.encodingFailed.localizedDescription
            return nil
        }

        let requestId = payload["requestId"] as? String

        Task {
            do {
                try await task.send(.string(text))
            } catch {
                await MainActor.run {
                    self.sessionError = error.localizedDescription
                    self.socketTask = nil
                    self.scheduleReconnect()
                }
            }
        }

        return requestId
    }

    private func nextRequestId() -> String {
        requestCounter += 1
        return "ios_\(requestCounter)_\(Int(Date().timeIntervalSince1970 * 1000))"
    }

    private func appendMessage(_ message: AgentPilotMessage) {
        messages.append(message)
    }

    private func appendStreamingMessage(_ message: AgentPilotMessage) {
        guard let last = messages.last, last.type == message.type else {
            messages.append(message)
            return
        }

        messages[messages.count - 1].content += message.content
    }

    private func handleToolCall(_ object: [String: Any]) {
        let toolUseId = object["toolUseId"] as? String
        let status = object["status"] as? String

        if let toolUseId,
           status == "success" || status == "failed",
           let index = messages.firstIndex(where: { $0.toolUseId == toolUseId && $0.type == "tool" && $0.status == "running" }) {
            messages[index].status = status
            messages[index].toolResult = stringOrPrettyJSON(object["details"])
            return
        }

        if let toolUseId,
           status == "running",
           let index = messages.firstIndex(where: { $0.toolUseId == toolUseId && $0.type == "tool" }) {
            if messages[index].toolDetails?.isEmpty ?? true {
                messages[index].toolDetails = stringOrPrettyJSON(object["details"])
            }
            return
        }

        appendMessage(socketMessage(from: object, mappedType: "tool"))
    }

    private func socketMessage(
        from object: [String: Any],
        mappedType: String,
        defaultStatus: String? = nil,
        details: JSONValue? = nil
    ) -> AgentPilotMessage {
        let question = mappedType == "question"
            ? AgentPilotQuestionInfo(
                questions: decodeSocketQuestions(object["questions"]),
                toolUseId: object["toolUseId"] as? String
            )
            : nil

        let permission: AgentPilotPermissionInfo? = decodeSocketObject(object["permission"])

        return AgentPilotMessage(
            id: object["id"] as? String ?? UUID().uuidString,
            seq: object["seq"] as? Int,
            type: mappedType,
            content: object["content"] as? String ?? "",
            time: object["time"] as? String ?? currentTimeString(),
            status: object["status"] as? String ?? defaultStatus,
            toolName: object["toolName"] as? String,
            toolDetails: stringOrPrettyJSON(object["details"] ?? object["toolDetails"]),
            toolUseId: object["toolUseId"] as? String,
            toolResult: stringOrPrettyJSON(object["toolResult"]),
            permission: permission,
            question: question,
            details: details
        )
    }

    private func decodeSocketQuestions(_ value: Any?) -> [AgentPilotQuestionItem] {
        guard let value else {
            return []
        }

        return decodeSocketObject(value) ?? []
    }

    private func decodeSocketMessages(_ value: Any?) -> [AgentPilotMessage] {
        guard let value else {
            return []
        }

        return decodeSocketObject(value) ?? []
    }

    private func decodeSocketObject<T: Decodable>(_ value: Any?) -> T? {
        guard let value, JSONSerialization.isValidJSONObject(value) else {
            return nil
        }

        guard let data = try? JSONSerialization.data(withJSONObject: value) else {
            return nil
        }

        return try? decoder.decode(T.self, from: data)
    }

    private func applyCLIConfig(_ config: AgentPilotCLIConfig) {
        cliConfig = config
        let type = config.cliType ?? inferCLIType(config.cliCommand)
        localCliType = type
        localCliCommand = config.cliCommand ?? (type == "codex" ? "codex" : "claude")
        localConfirmMode = config.confirmMode ?? localConfirmMode
        localWorkDir = config.workDir ?? localWorkDir
    }

    private func sessionStatus(from value: Any?) -> AgentPilotSessionStatus {
        guard let raw = value as? String else {
            return .disconnected
        }

        return AgentPilotSessionStatus(rawValue: raw) ?? .disconnected
    }

    private func mergeConsecutiveMessages(_ source: [AgentPilotMessage]) -> [AgentPilotMessage] {
        var result: [AgentPilotMessage] = []

        for message in source {
            if let last = result.last,
               (last.type == "ai" && message.type == "ai") || (last.type == "thinking" && message.type == "thinking") {
                result[result.count - 1].content += message.content
            } else {
                result.append(message)
            }
        }

        return result
    }

    private func calculateTokenUsage(_ source: [AgentPilotMessage]) -> AgentPilotTokenUsage {
        source.reduce(.zero) { usage, message in
            guard
                message.type == "system",
                case let .object(details)? = message.details,
                case let .string(subtype)? = details["subtype"],
                subtype == "result"
            else {
                return usage
            }

            return usage.adding(jsonDetails: details)
        }
    }

    private func cliArgs(for type: String) -> [String] {
        if type == "codex" {
            return [
                "--dangerously-bypass-approvals-and-sandbox",
                "-m",
                "gpt-5.5",
                "-c",
                "model_reasoning_effort=\"xhigh\""
            ]
        }

        return ["--dangerously-skip-permissions"]
    }

    private func inferCLIType(_ command: String?) -> String {
        let name = command?
            .split(whereSeparator: { $0 == "/" || $0 == "\\" })
            .last?
            .lowercased() ?? ""
        return name.contains("claude") ? "claude" : "codex"
    }

    private func hasUnstagedChange(_ file: AgentPilotWorkspaceChange) -> Bool {
        file.status == "??" || (file.worktreeStatus != " " && file.worktreeStatus != "?" && file.worktreeStatus != "!")
    }

    private func hasStagedChange(_ file: AgentPilotWorkspaceChange) -> Bool {
        file.indexStatus != " " && file.indexStatus != "?" && file.indexStatus != "!"
    }

    private func stringOrPrettyJSON(_ value: Any?) -> String? {
        guard let value else {
            return nil
        }

        if let text = value as? String {
            return text
        }

        guard JSONSerialization.isValidJSONObject(value),
              let data = try? JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys]) else {
            return String(describing: value)
        }

        return String(data: data, encoding: .utf8)
    }

    private func currentTimeString() -> String {
        Date().formatted(date: .omitted, time: .shortened)
    }

    private static func loadClientId() -> String {
        let key = "agentPilot.clientId"

        if let existing = UserDefaults.standard.string(forKey: key), !existing.isEmpty {
            return existing
        }

        let value = "ios-\(UUID().uuidString.lowercased())"
        UserDefaults.standard.set(value, forKey: key)
        return value
    }
}

extension AgentPilotTokenUsage {
    func adding(resultDetails: [String: Any]) -> AgentPilotTokenUsage {
        AgentPilotTokenUsage(
            inputTokens: inputTokens + (resultDetails["inputTokens"] as? Int ?? 0),
            outputTokens: outputTokens + (resultDetails["outputTokens"] as? Int ?? 0),
            cacheReadTokens: cacheReadTokens + (resultDetails["cacheReadTokens"] as? Int ?? 0),
            cacheCreationTokens: cacheCreationTokens + (resultDetails["cacheCreationTokens"] as? Int ?? 0),
            costUsd: costUsd + (resultDetails["costUsd"] as? Double ?? 0)
        )
    }

    func adding(jsonDetails: [String: JSONValue]) -> AgentPilotTokenUsage {
        AgentPilotTokenUsage(
            inputTokens: inputTokens + Int(jsonDetails["inputTokens"]?.numberValue ?? 0),
            outputTokens: outputTokens + Int(jsonDetails["outputTokens"]?.numberValue ?? 0),
            cacheReadTokens: cacheReadTokens + Int(jsonDetails["cacheReadTokens"]?.numberValue ?? 0),
            cacheCreationTokens: cacheCreationTokens + Int(jsonDetails["cacheCreationTokens"]?.numberValue ?? 0),
            costUsd: costUsd + (jsonDetails["costUsd"]?.numberValue ?? 0)
        )
    }
}

extension JSONValue {
    var numberValue: Double? {
        if case let .number(value) = self {
            return value
        }

        return nil
    }

    func prettyDescription(maxDepth: Int = 4, depth: Int = 0) -> String {
        guard depth <= maxDepth else {
            return "..."
        }

        switch self {
        case let .string(value):
            return value
        case let .number(value):
            return String(format: value.rounded() == value ? "%.0f" : "%.4f", value)
        case let .bool(value):
            return value ? "true" : "false"
        case .null:
            return "null"
        case let .array(values):
            if values.isEmpty {
                return "[]"
            }

            return values
                .prefix(16)
                .map { "- \($0.prettyDescription(maxDepth: maxDepth, depth: depth + 1))" }
                .joined(separator: "\n")
        case let .object(object):
            if object.isEmpty {
                return "{}"
            }

            return object.keys
                .sorted()
                .prefix(32)
                .map { key in
                    "\(key): \(object[key]?.prettyDescription(maxDepth: maxDepth, depth: depth + 1) ?? "null")"
                }
                .joined(separator: "\n")
        }
    }
}

extension String {
    func shortened(to limit: Int) -> String {
        guard count > limit else {
            return self
        }

        let index = self.index(startIndex, offsetBy: limit)
        return "\(self[..<index])..."
    }

    var lastPathComponentName: String {
        let parts = split(separator: "/").filter { !$0.isEmpty }
        return parts.last.map(String.init) ?? (isEmpty ? "AgentPilot" : self)
    }
}
