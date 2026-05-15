import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var model = AgentPilotViewModel()

    var body: some View {
        ZStack {
            APTheme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                Group {
                    switch model.selectedTab {
                    case .session:
                        SessionScreen(model: model)
                    case .history:
                        HistoryScreen(model: model)
                    case .workspace:
                        WorkspaceScreen(model: model)
                    case .settings:
                        SettingsScreen(model: model)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                AppTabBar(selection: $model.selectedTab)
            }
        }
        .tint(APTheme.purple)
        .preferredColorScheme(model.appearance == .light ? .light : .dark)
        .onAppear {
            if model.appearance == .system {
                model.appearance = .dark
            }
            model.bootstrap()
        }
    }
}

private struct SessionScreen: View {
    @ObservedObject var model: AgentPilotViewModel
    @State private var draft = ""
    @State private var showNewSessionConfirm = false

    var body: some View {
        VStack(spacing: 0) {
            sessionHeader

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        if model.hasMoreMessagesBefore {
                            loadMoreButton
                        }

                        if model.messages.isEmpty {
                            EmptyState(
                                systemImage: "message",
                                title: "暂无消息",
                                subtitle: "输入指令后开始远程驱动 Agent。"
                            )
                            .frame(maxWidth: .infinity, minHeight: 340)
                        } else {
                            ForEach(model.messages) { message in
                                MessageBubble(
                                    message: message,
                                    onConfirm: model.confirmResponse,
                                    onQuestionAnswer: model.questionResponse
                                )
                                .id(message.id)
                            }
                        }

                        Color.clear
                            .frame(height: 1)
                            .id("bottom")
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 14)
                    .padding(.bottom, 8)
                }
                .background(APTheme.background)
                .onChange(of: model.messages.count) {
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
                .onChange(of: model.messages.last?.content ?? "") {
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
            }

            composer
        }
        .confirmationDialog("新开会话会归档当前消息流", isPresented: $showNewSessionConfirm, titleVisibility: .visible) {
            Button("新开会话", role: .destructive) {
                model.newSession()
            }
            Button("取消", role: .cancel) {}
        }
    }

    private var sessionHeader: some View {
        HStack(spacing: 14) {
            Circle()
                .fill(model.isConnected ? APTheme.green : APTheme.red)
                .frame(width: 10, height: 10)

            VStack(alignment: .leading, spacing: 5) {
                Text(cliDisplayName(model.cliConfig, fallback: model.localCliType))
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(APTheme.text)

                HStack(spacing: 8) {
                    Text("AgentPilot")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(APTheme.muted)

                    Text(cliStatusTitle(model.sessionStatus))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(APTheme.muted)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(APTheme.cardAlt)
                        .clipShape(Capsule())
                }
            }

            Spacer()

            Button {
                showNewSessionConfirm = true
            } label: {
                Image(systemName: "plus.message")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(APTheme.muted)
                    .frame(width: 40, height: 40)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 12)
        .background(APTheme.header)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(APTheme.border)
                .frame(height: 1)
        }
    }

    private var loadMoreButton: some View {
        Button {
            model.loadOlderMessages()
        } label: {
            Label(model.isLoadingOlderMessages ? "加载中" : "加载更早消息", systemImage: "arrow.up.circle")
                .font(.system(size: 13, weight: .semibold))
        }
        .buttonStyle(.plain)
        .foregroundStyle(APTheme.purpleText)
        .frame(maxWidth: .infinity)
        .disabled(model.isLoadingOlderMessages)
    }

    private var composer: some View {
        VStack(spacing: 7) {
            if draft.starts(with: "/") {
                SlashCommandPicker(
                    filter: String(draft.dropFirst()),
                    skills: model.skills,
                    onSelect: { command in
                        draft = command + " "
                    }
                )
            }

            HStack(spacing: 5) {
                CommandChip(title: "/ 命令", systemImage: "slash", tint: APTheme.blue) { draft = "/" }
                CommandChip(title: ">_ Bash", systemImage: "terminal", tint: APTheme.orange) { draft = "! " }
                CommandChip(title: "@ 文件", systemImage: "at", tint: APTheme.green) { draft = "@ " }
                CommandChip(title: "# 记忆", systemImage: "number", tint: APTheme.purple) { draft = "# " }
                CommandChip(title: "历史", systemImage: "clock.arrow.circlepath", tint: APTheme.muted) {
                    model.selectedTab = .history
                }
            }
            .opacity(0.72)

            HStack(spacing: 8) {
                TextField("输入指令...", text: $draft, axis: .vertical)
                    .lineLimit(1...5)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(APTheme.text)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(APTheme.input)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(APTheme.borderStrong, lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                Button {
                    model.sendMessage(draft)
                    draft = ""
                } label: {
                    Image(systemName: "paperplane")
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundStyle(APTheme.muted)
                        .frame(width: 46, height: 46)
                        .background(APTheme.cardAlt)
                        .clipShape(Circle())
                }
                .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.sessionStatus == .running)
            }

            if !model.sessionError.isEmpty {
                InlineError(text: model.sessionError)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 9)
        .background(APTheme.header)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(APTheme.border)
                .frame(height: 1)
        }
    }
}

private struct MessageBubble: View {
    let message: AgentPilotMessage
    let onConfirm: (Bool) -> Void
    let onQuestionAnswer: (String, String?) -> Void

    var body: some View {
        switch message.type {
        case "user":
            HStack {
                Spacer(minLength: 72)
                Text(message.content)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .textSelection(.enabled)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 13)
                    .background(APTheme.purpleGradient)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }

        case "ai":
            HStack {
                MarkdownMessageText(text: message.content, fontSize: 17, foreground: APTheme.text, lineSpacing: 5)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 13)
                    .background(APTheme.bubble)
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(APTheme.borderStrong, lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                Spacer(minLength: 28)
            }

        case "thinking":
            SystemNote(title: "思考中", content: message.content, systemImage: "brain.head.profile", tint: APTheme.purple)

        case "tool":
            ToolBubble(message: message)

        case "confirm":
            ConfirmBubble(message: message, onConfirm: onConfirm)

        case "question":
            QuestionBubble(message: message, onAnswer: onQuestionAnswer)

        case "error":
            SystemNote(title: "错误", content: message.content, systemImage: "xmark.octagon.fill", tint: APTheme.red)

        default:
            SystemMessageBubble(message: message)
        }
    }
}

private struct MarkdownMessageText: View {
    let text: String
    var fontSize: CGFloat
    var weight: Font.Weight = .regular
    var foreground: Color
    var lineSpacing: CGFloat = 4

    var body: some View {
        let blocks = markdownBlocks(from: text)

        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case let .text(value):
                    if !value.isEmpty {
                        Text(markdownAttributedText(value, fontSize: fontSize, foreground: foreground))
                            .font(.system(size: fontSize, weight: weight))
                            .lineSpacing(lineSpacing)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                    }

                case let .code(languageHint, code):
                    MarkdownCodeBlock(code: code, language: CodeLanguage.detectFence(languageHint))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private enum MarkdownBlock {
    case text(String)
    case code(language: String?, code: String)
}

private struct MarkdownCodeBlock: View {
    let code: String
    let language: CodeLanguage

    var body: some View {
        ScrollView(.horizontal, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(highlightedCodeLine(line, language: language))
                        .font(.system(size: 12, design: .monospaced))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .textSelection(.enabled)
                        .padding(.vertical, 2)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(APTheme.header)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(APTheme.borderStrong, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var lines: [String] {
        code.components(separatedBy: .newlines)
    }
}

private func markdownBlocks(from text: String) -> [MarkdownBlock] {
    var blocks: [MarkdownBlock] = []
    var textLines: [String] = []
    var codeLines: [String] = []
    var languageHint: String?
    var isInCodeFence = false

    func flushText() {
        guard !textLines.isEmpty else { return }
        blocks.append(.text(textLines.joined(separator: "\n")))
        textLines.removeAll(keepingCapacity: true)
    }

    func flushCode() {
        blocks.append(.code(language: languageHint, code: codeLines.joined(separator: "\n")))
        codeLines.removeAll(keepingCapacity: true)
        languageHint = nil
    }

    for line in text.components(separatedBy: .newlines) {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("```") {
            if isInCodeFence {
                flushCode()
                isInCodeFence = false
            } else {
                flushText()
                let hint = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespacesAndNewlines)
                languageHint = hint.isEmpty ? nil : hint
                isInCodeFence = true
            }
            continue
        }

        if isInCodeFence {
            codeLines.append(line)
        } else {
            textLines.append(line)
        }
    }

    if isInCodeFence {
        flushCode()
    } else {
        flushText()
    }

    if blocks.isEmpty {
        return [.text(text)]
    }

    return blocks
}

private func markdownAttributedText(_ text: String, fontSize: CGFloat, foreground: Color) -> AttributedString {
    let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .full)
    var attributed = (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    attributed.foregroundColor = foreground

    for run in attributed.runs {
        if run.link != nil {
            attributed[run.range].foregroundColor = APTheme.purpleText
        }

        if let intent = run.inlinePresentationIntent, intent.contains(.code) {
            attributed[run.range].font = .system(size: fontSize, design: .monospaced)
            attributed[run.range].foregroundColor = APTheme.codeString
        }
    }

    return attributed
}

private struct SystemMessageBubble: View {
    let message: AgentPilotMessage

    var body: some View {
        HStack {
            HStack(spacing: 8) {
                Image(systemName: "terminal")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(APTheme.muted)

                Text("系统消息")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(APTheme.text)

                if let time = message.time, !time.isEmpty {
                    Text(shortTime(time))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(APTheme.muted)
                }

                Text(systemContent)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(APTheme.muted)
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(APTheme.card)
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(APTheme.borderStrong, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            Spacer(minLength: 0)
        }
    }

    private var systemContent: String {
        if !message.content.isEmpty {
            return message.content
        }
        if let details = message.details {
            return details.prettyDescription(maxDepth: 1).shortened(to: 60)
        }
        return ""
    }
}

private struct ToolBubble: View {
    let message: AgentPilotMessage
    @State private var expanded = false

    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    expanded.toggle()
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(APTheme.purpleText)

                    Image(systemName: "terminal")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(APTheme.purpleText)

                    Text("工具调用")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(APTheme.purpleText)

                    Text(toolCountText)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(APTheme.greenText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(APTheme.green.opacity(0.18))
                        .clipShape(Capsule())

                    Text(message.time.map(shortTime) ?? "")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(APTheme.muted)

                    Text(toolTitle)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(APTheme.muted)
                        .lineLimit(1)

                    Spacer()

                    if message.status == "success" {
                        Image(systemName: "checkmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(APTheme.green)
                    } else {
                        MessageStatusBadge(status: message.status)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
            }
            .buttonStyle(.plain)

            if expanded {
                Divider()
                    .overlay(APTheme.borderStrong)

                VStack(alignment: .leading, spacing: 10) {
                    if let details = message.toolDetails, !details.isEmpty {
                        ToolDetailBlock(title: "输入", text: details)
                    }
                    if let result = message.toolResult, !result.isEmpty {
                        ToolDetailBlock(title: "输出", text: result)
                    }
                    if (message.toolDetails?.isEmpty ?? true) && (message.toolResult?.isEmpty ?? true) {
                        MarkdownMessageText(text: message.content, fontSize: 14, weight: .medium, foreground: APTheme.muted)
                    }
                }
                .padding(12)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(APTheme.bubble)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(APTheme.borderStrong, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var toolTitle: String {
        if let name = message.toolName, !name.isEmpty, name != "result" {
            return name
        }
        return "Shell"
    }

    private var toolCountText: String {
        message.status == "success" ? "已完成" : statusText(message.status ?? "running")
    }
}

private struct ConfirmBubble: View {
    let message: AgentPilotMessage
    let onConfirm: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Label("需要确认", systemImage: "hand.raised.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(APTheme.orange)
                Spacer()
                MessageStatusBadge(status: message.status)
            }

            MarkdownMessageText(text: message.content, fontSize: 15, foreground: APTheme.text)

            if let permission = message.permission {
                VStack(alignment: .leading, spacing: 6) {
                    if let tool = permission.toolName {
                        Label(tool, systemImage: "wrench.and.screwdriver")
                    }
                    if let path = permission.filePath, !path.isEmpty {
                        Label(path, systemImage: "doc")
                            .lineLimit(1)
                    }
                    if let command = permission.command, !command.isEmpty {
                        Label(command, systemImage: "terminal")
                            .lineLimit(2)
                    }
                }
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(APTheme.muted)
            }

            if message.status == "pending" {
                HStack(spacing: 8) {
                    PillButton(title: "拒绝", systemImage: "xmark", tint: APTheme.red) {
                        onConfirm(false)
                    }
                    PillButton(title: "批准", systemImage: "checkmark", tint: APTheme.green) {
                        onConfirm(true)
                    }
                }
            }
        }
        .padding(14)
        .background(APTheme.bubble)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(APTheme.orange.opacity(0.35), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct QuestionBubble: View {
    let message: AgentPilotMessage
    let onAnswer: (String, String?) -> Void
    @State private var customAnswer = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Label("需要回答", systemImage: "questionmark.bubble.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(APTheme.blue)
                Spacer()
                MessageStatusBadge(status: message.status)
            }

            MarkdownMessageText(text: message.content, fontSize: 15, foreground: APTheme.text)

            ForEach(message.question?.questions ?? []) { item in
                VStack(alignment: .leading, spacing: 7) {
                    Text(item.header ?? item.question)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(APTheme.muted)

                    ForEach(item.options) { option in
                        Button {
                            onAnswer(option.label, message.question?.toolUseId)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(option.label)
                                        .font(.system(size: 15, weight: .bold))
                                    if let description = option.description, !description.isEmpty {
                                        Text(description)
                                            .font(.system(size: 12))
                                            .foregroundStyle(APTheme.muted)
                                    }
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(APTheme.muted)
                            }
                            .padding(10)
                            .background(APTheme.cardAlt)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if message.status == "pending" {
                HStack(spacing: 8) {
                    TextField("自定义回答", text: $customAnswer, axis: .vertical)
                        .lineLimit(1...3)
                        .textInputAutocapitalization(.never)
                        .font(.system(size: 15))
                        .foregroundStyle(APTheme.text)
                        .padding(10)
                        .background(APTheme.input)
                        .clipShape(RoundedRectangle(cornerRadius: 10))

                    Button {
                        let answer = customAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !answer.isEmpty else { return }
                        onAnswer(answer, message.question?.toolUseId)
                        customAnswer = ""
                    } label: {
                        Image(systemName: "paperplane.fill")
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .background(APTheme.purple)
                            .clipShape(Circle())
                    }
                    .disabled(customAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .padding(14)
        .background(APTheme.bubble)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(APTheme.blue.opacity(0.35), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct HistoryScreen: View {
    @ObservedObject var model: AgentPilotViewModel

    var body: some View {
        VStack(spacing: 0) {
            historyHeader
            historyTabs

            ScrollView {
                LazyVStack(spacing: 10) {
                    if model.historyLoading && model.historyTasks.isEmpty {
                        ProgressView()
                            .tint(APTheme.purple)
                            .frame(maxWidth: .infinity, minHeight: 240)
                    } else if model.filteredHistoryTasks.isEmpty {
                        EmptyState(systemImage: "clock", title: "暂无相关会话", subtitle: "完成的 Agent 任务会出现在这里。")
                            .frame(maxWidth: .infinity, minHeight: 340)
                    } else {
                        ForEach(model.filteredHistoryTasks) { task in
                            HistoryTaskRow(task: task) {
                                model.historyDetail = task
                                model.loadHistoryTask(task.id)
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 14)
                .padding(.bottom, 16)
            }
        }
        .background(APTheme.background)
        .sheet(item: $model.historyDetail) { task in
            HistoryDetailSheet(model: model, task: task)
                .presentationDetents([.large])
        }
        .onAppear {
            model.loadHistory()
        }
    }

    private var historyHeader: some View {
        HStack {
            Text("历史记录")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(APTheme.text)

            Spacer()

            Button("清空") {
                model.clearHistory()
            }
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(APTheme.muted)
            .disabled(model.historyTasks.isEmpty)
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 12)
        .background(APTheme.header)
    }

    private var historyTabs: some View {
        HStack(spacing: 0) {
            HistoryTabButton(title: "全部", count: model.historyTasks.count, id: "all", selection: $model.historyFilter)
            HistoryTabButton(title: "执行中", count: model.historyTasks.filter { $0.status == "running" || $0.status == "confirm" }.count, id: "running", selection: $model.historyFilter)
            HistoryTabButton(title: "已完成", count: model.historyTasks.filter { $0.status == "completed" }.count, id: "completed", selection: $model.historyFilter)
            HistoryTabButton(title: "已失败", count: model.historyTasks.filter { $0.status == "failed" }.count, id: "failed", selection: $model.historyFilter)
        }
        .frame(height: 56)
        .background(APTheme.header)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(APTheme.border)
                .frame(height: 1)
        }
    }
}

private struct HistoryTaskRow: View {
    let task: AgentPilotHistoryTask
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center) {
                    Label(historyStatusText(task.status), systemImage: historyIcon(task.status))
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(historyColor(task.status))

                    Spacer()

                    Text(relativeTime(task.startTime))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(APTheme.muted)
                }

                Text(task.title)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(APTheme.text)
                    .lineLimit(2)

                HStack(spacing: 12) {
                    Text("\(task.confirmCount ?? 0) 次确认")
                    Text("·")
                    Text("\(task.toolCount ?? 0) 个工具调用")
                    Text("·")
                    Text(task.duration ?? "1m 00s")
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(APTheme.muted.opacity(0.7))
                }
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(APTheme.muted)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(APTheme.card)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(APTheme.borderStrong, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct HistoryDetailSheet: View {
    @ObservedObject var model: AgentPilotViewModel
    let task: AgentPilotHistoryTask

    private var displayedTask: AgentPilotHistoryTask {
        model.historyDetail ?? task
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: displayedTask.title, subtitle: "完整消息流") {
                model.historyDetail = nil
            }

            if model.historyDetailLoading {
                ProgressView("正在加载会话详情")
                    .tint(APTheme.purple)
                    .foregroundStyle(APTheme.text)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if !model.historyDetailError.isEmpty {
                EmptyState(systemImage: "exclamationmark.triangle", title: model.historyDetailError, subtitle: nil)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(displayedTask.messages ?? []) { message in
                            MessageBubble(
                                message: message,
                                onConfirm: { _ in },
                                onQuestionAnswer: { _, _ in }
                            )
                        }
                    }
                    .padding(14)
                }
            }

            followUpBar
        }
        .background(APTheme.background)
        .preferredColorScheme(.dark)
    }

    private var followUpBar: some View {
        VStack(spacing: 6) {
            if displayedTask.canResume == true {
                HStack(alignment: .bottom, spacing: 8) {
                    TextField("基于这段会话继续追问…", text: $model.historyFollowUp, axis: .vertical)
                        .lineLimit(1...4)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(APTheme.text)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(APTheme.input)
                        .clipShape(RoundedRectangle(cornerRadius: 14))

                    Button {
                        model.resumeHistoryFollowUp()
                    } label: {
                        Image(systemName: model.historyResuming ? "hourglass" : "paperplane.fill")
                            .foregroundStyle(.white)
                            .frame(width: 42, height: 42)
                            .background(APTheme.purple)
                            .clipShape(Circle())
                    }
                    .disabled(model.historyFollowUp.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.historyResuming)
                }
            } else {
                Text("该会话记录缺少可恢复的 CLI 会话 ID，无法继续追问。")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(APTheme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(12)
        .background(APTheme.header)
        .overlay(alignment: .top) {
            Rectangle().fill(APTheme.border).frame(height: 1)
        }
    }
}

private struct WorkspaceScreen: View {
    @ObservedObject var model: AgentPilotViewModel
    @State private var showCommitSheet = false

    var body: some View {
        VStack(spacing: 0) {
            workspaceHeader

            if model.workspaceMode == .files {
                fileBrowser
            } else {
                changesBrowser
            }
        }
        .background(APTheme.background)
        .sheet(isPresented: Binding(get: { model.selectedFilePath != nil }, set: { if !$0 { model.closeFile() } })) {
            FilePreviewSheet(model: model)
                .presentationDetents([.large])
        }
        .sheet(isPresented: Binding(get: { model.selectedChangePath != nil }, set: { if !$0 { model.closeChange() } })) {
            DiffPreviewSheet(model: model)
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showCommitSheet) {
            CommitSheet(model: model)
                .presentationDetents([.medium, .large])
        }
        .onAppear {
            model.refreshCurrentWorkspaceMode()
        }
        .onChange(of: model.workspaceMode) {
            model.refreshCurrentWorkspaceMode()
        }
    }

    private var workspaceHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text((model.cliConfig?.workDir ?? model.localWorkDir).lastPathComponentName)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(APTheme.text)

                    Text(formatShortWorkdir(model.cliConfig?.workDir ?? model.localWorkDir))
                        .font(.system(size: 16, weight: .medium, design: .monospaced))
                        .foregroundStyle(APTheme.muted)
                        .lineLimit(1)
                }

                Spacer()

                Button {
                    model.refreshCurrentWorkspaceMode()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(APTheme.muted)
                        .frame(width: 44, height: 44)
                        .background(APTheme.header)
                        .overlay(Circle().stroke(APTheme.borderStrong, lineWidth: 1))
                        .clipShape(Circle())
                }
            }

            AppSegmentedControl(selection: $model.workspaceMode)
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 14)
        .background(APTheme.header)
        .overlay(alignment: .bottom) {
            Rectangle().fill(APTheme.border).frame(height: 1)
        }
    }

    private var fileBrowser: some View {
        VStack(spacing: 0) {
            BreadcrumbDotBar(path: model.workspacePath) { path in
                model.loadWorkspaceTree(path: path)
            }

            if model.workspaceLoading {
                ProgressView()
                    .tint(APTheme.purple)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if !model.workspaceError.isEmpty {
                EmptyState(systemImage: "exclamationmark.triangle", title: model.workspaceError, subtitle: nil)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let tree = model.workspaceTree {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        if tree.isRoot != true {
                            FileEntryButton(
                                title: "..",
                                subtitle: nil,
                                systemImage: "arrow.up",
                                tint: APTheme.muted,
                                showsChevron: false
                            ) {
                                model.loadWorkspaceTree(path: tree.parent ?? "")
                            }
                        }

                        ForEach(tree.dirs) { dir in
                            FileEntryButton(
                                title: dir.name,
                                subtitle: nil,
                                systemImage: "folder",
                                tint: APTheme.folder,
                                showsChevron: true
                            ) {
                                model.loadWorkspaceTree(path: dir.path)
                            }
                        }

                        ForEach(tree.files) { file in
                            FileEntryButton(
                                title: file.name,
                                subtitle: fileMeta(file),
                                systemImage: fileIcon(file.name),
                                tint: fileColor(file.name),
                                showsChevron: false
                            ) {
                                model.openFile(file.path)
                            }
                        }
                    }
                    .padding(.top, 18)
                    .padding(.bottom, 18)
                }
            } else {
                EmptyState(systemImage: "folder", title: "暂无工作区", subtitle: "在设置中启动 CLI 后刷新。")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var changesBrowser: some View {
        VStack(spacing: 0) {
            if model.changesLoading {
                ProgressView()
                    .tint(APTheme.purple)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if !model.changesError.isEmpty {
                EmptyState(systemImage: "exclamationmark.triangle", title: model.changesError, subtitle: nil)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let changes = model.changes, changes.isGitRepo == false {
                EmptyState(systemImage: "point.3.connected.trianglepath.dotted", title: "非 Git 仓库", subtitle: nil)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let changes = model.changes, !changes.files.isEmpty {
                changeToolbar(changes)

                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(changes.files) { file in
                            WorkspaceChangeRow(
                                file: file,
                                actionKey: model.changeActionKey,
                                onOpen: { model.openChange(file.path) },
                                onStage: { model.stageChange(path: file.path) },
                                onUnstage: { model.unstageChange(path: file.path) }
                            )
                        }
                    }
                    .padding(14)
                }
            } else {
                EmptyState(systemImage: "checkmark.seal", title: "工作区干净", subtitle: nil)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            if !model.changeActionError.isEmpty {
                InlineError(text: model.changeActionError)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
            }
        }
    }

    private func changeToolbar(_ changes: AgentPilotWorkdirChanges) -> some View {
        VStack(spacing: 8) {
            HStack {
                Label(changes.branch ?? "HEAD", systemImage: "point.3.connected.trianglepath.dotted")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(APTheme.muted)
                    .lineLimit(1)

                Spacer()

                Text("\(changes.files.count) 个文件")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(APTheme.muted)
            }

            HStack(spacing: 8) {
                if model.hasStageableChanges {
                    PillButton(title: "全部暂存", systemImage: "plus", tint: APTheme.green) {
                        model.stageChange()
                    }
                }

                if model.hasUnstageableChanges {
                    PillButton(title: "全部取消", systemImage: "minus", tint: APTheme.muted) {
                        model.unstageChange()
                    }
                }

                Spacer()

                PillButton(title: "提交", systemImage: "arrow.up.doc", tint: APTheme.purple) {
                    showCommitSheet = true
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(APTheme.header)
        .overlay(alignment: .bottom) {
            Rectangle().fill(APTheme.border).frame(height: 1)
        }
    }
}

private struct SettingsScreen: View {
    @ObservedObject var model: AgentPilotViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("设置")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(APTheme.text)
                    .padding(.top, 8)

                settingsSection("外观") {
                    SettingCard {
                        HStack(spacing: 14) {
                            CircleIcon(systemImage: "moon", tint: APTheme.text, background: APTheme.cardAlt)

                            VStack(alignment: .leading, spacing: 4) {
                                Text("深色模式")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundStyle(APTheme.text)
                                Text("切换界面主题")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(APTheme.muted)
                            }

                            Spacer()

                            Toggle("", isOn: Binding(
                                get: { model.appearance != .light },
                                set: { model.appearance = $0 ? .dark : .light }
                            ))
                            .labelsHidden()
                            .tint(APTheme.purple)
                        }
                        .padding(.vertical, 6)
                    }
                }

                settingsSection("连接信息") {
                    VStack(spacing: 0) {
                        HStack(spacing: 14) {
                            CircleIcon(systemImage: "server.rack", tint: APTheme.green, background: APTheme.green.opacity(0.16))

                            VStack(alignment: .leading, spacing: 6) {
                                Text("Agent Server")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundStyle(APTheme.text)

                                HStack(spacing: 7) {
                                    Circle()
                                        .fill(model.isConnected ? APTheme.green : APTheme.red)
                                        .frame(width: 9, height: 9)
                                    Text(connectionTitle(model.connectionStatus))
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundStyle(APTheme.muted)
                                }
                            }

                            Spacer()
                        }
                        .padding(16)

                        Divider().overlay(APTheme.border)

                        VStack(spacing: 14) {
                            SettingValueRow(title: "服务器地址", value: model.serverHost, copyable: true)
                            SettingValueRow(title: "端口", value: model.serverPort, copyable: true)
                            SettingValueRow(title: "CLI 状态", badge: cliStatusTitle(model.sessionStatus), tint: cliStatusColor(model.sessionStatus))
                            SettingValueRow(title: "权限模式", badge: "跳过权限检查", tint: APTheme.orange)
                        }
                        .padding(16)
                    }
                    .background(APTheme.card)
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(APTheme.borderStrong, lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                settingsSection("CLI 配置") {
                    VStack(spacing: 0) {
                        HStack(spacing: 14) {
                            CircleIcon(systemImage: "terminal", tint: APTheme.purpleText, background: Color.white.opacity(0.92))

                            VStack(alignment: .leading, spacing: 4) {
                                Text("运行环境")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundStyle(APTheme.text)
                                Text("配置底层 Agent CLI 参数")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(APTheme.muted)
                            }

                            Spacer()
                        }
                        .padding(16)

                        Divider().overlay(APTheme.border)

                        VStack(alignment: .leading, spacing: 12) {
                            Text("CLI 类型")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(APTheme.text)

                            CLITypePicker(value: Binding(
                                get: { model.localCliType },
                                set: { model.updateCLIType($0) }
                            ))
                        }
                        .padding(16)

                        Divider().overlay(APTheme.border)

                        SettingInputBlock(title: "CLI 命令", text: $model.localCliCommand, systemImage: nil)

                        Divider().overlay(APTheme.border)

                        SettingInputBlock(title: "工作目录", text: $model.localWorkDir, systemImage: "folder")
                            .onTapGesture {
                                model.openDirPicker()
                            }

                        Divider().overlay(APTheme.border)

                        VStack(alignment: .leading, spacing: 10) {
                            Text("确认模式")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(APTheme.text)
                            CLIConfirmPicker(value: Binding(
                                get: { model.localConfirmMode },
                                set: { model.updateConfirmMode($0) }
                            ))
                        }
                        .padding(16)

                        Divider().overlay(APTheme.border)

                        VStack(spacing: 8) {
                            if model.isConnected {
                                FullWidthAction(title: "新开会话", systemImage: "plus.message", tint: APTheme.purple) {
                                    model.newSession()
                                    model.selectedTab = .session
                                }
                                FullWidthAction(title: "重启 CLI 进程", systemImage: "arrow.clockwise", tint: APTheme.red) {
                                    model.restartCLI()
                                    model.selectedTab = .session
                                }
                            } else {
                                FullWidthAction(title: "启动 CLI", systemImage: "power", tint: APTheme.purple) {
                                    model.startCLI()
                                }
                            }
                        }
                        .padding(16)
                    }
                    .background(APTheme.card)
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(APTheme.borderStrong, lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 22)
        }
        .background(APTheme.background)
        .sheet(isPresented: $model.dirPickerOpen) {
            DirectoryPickerSheet(model: model)
                .presentationDetents([.medium, .large])
        }
    }

    private func settingsSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(APTheme.muted)
                .padding(.leading, 4)
            content()
        }
    }
}

private struct FilePreviewSheet: View {
    @ObservedObject var model: AgentPilotViewModel

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: (model.selectedFilePath ?? "文件").lastPathComponentName, subtitle: model.selectedFilePath ?? "") {
                model.closeFile()
            }

            Group {
                if model.fileLoading {
                    ProgressView("正在读取")
                        .tint(APTheme.purple)
                        .foregroundStyle(APTheme.text)
                } else if !model.fileError.isEmpty {
                    EmptyState(systemImage: "exclamationmark.triangle", title: model.fileError, subtitle: nil)
                } else if let file = model.selectedFile {
                    FilePreview(file: file)
                } else {
                    EmptyState(systemImage: "doc.text", title: "暂无文件内容", subtitle: nil)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(APTheme.background)
        .preferredColorScheme(.dark)
    }
}

private struct FilePreview: View {
    let file: AgentPilotWorkdirFile

    var body: some View {
        if file.tooLarge == true {
            EmptyState(systemImage: "exclamationmark.triangle", title: "文件过大", subtitle: file.size.map(formatBytes))
        } else if file.isImage == true {
            if let image = imageFromDataURL(file.dataUrl) {
                ScrollView([.vertical, .horizontal]) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .padding()
                }
            } else {
                EmptyState(systemImage: "photo", title: "图片预览不可用", subtitle: file.mimeType)
            }
        } else if file.isBinary == true {
            EmptyState(systemImage: "doc.zipper", title: "二进制文件", subtitle: file.mimeType)
        } else {
            CodeTextView(text: file.content ?? "", language: CodeLanguage.detect(file), highlightLine: nil)
        }
    }
}

private struct DiffPreviewSheet: View {
    @ObservedObject var model: AgentPilotViewModel

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: (model.selectedChangePath ?? "变更").lastPathComponentName, subtitle: model.selectedChangePath ?? "") {
                model.closeChange()
            }

            Group {
                if model.diffLoading {
                    ProgressView("正在读取")
                        .tint(APTheme.purple)
                        .foregroundStyle(APTheme.text)
                } else if !model.diffError.isEmpty {
                    EmptyState(systemImage: "exclamationmark.triangle", title: model.diffError, subtitle: nil)
                } else if let diff = model.selectedDiff?.diff, !diff.isEmpty {
                    DiffTextView(diff: diff, truncated: model.selectedDiff?.truncated == true)
                } else {
                    EmptyState(systemImage: "arrow.triangle.2.circlepath", title: "暂无 diff 内容", subtitle: nil)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(APTheme.background)
        .preferredColorScheme(.dark)
    }
}

private struct CommitSheet: View {
    @ObservedObject var model: AgentPilotViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SheetHeader(title: "提交代码", subtitle: "\(model.stagedChangeCount) 个已暂存") {
                dismiss()
            }

            HStack {
                Text("\(model.stagedChangeCount) 个已暂存")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(APTheme.muted)

                Spacer()

                PillButton(title: model.commitMessageLoading ? "生成中" : "AI 生成", systemImage: "sparkles", tint: APTheme.purple) {
                    model.generateCommitMessage()
                }
                .disabled(model.commitMessageLoading || model.stagedChangeCount == 0)
            }
            .padding(.horizontal, 16)

            TextField("feat(scope): describe the change", text: $model.commitMessage, axis: .vertical)
                .font(.system(size: 15, design: .monospaced))
                .foregroundStyle(APTheme.text)
                .lineLimit(6...10)
                .padding(12)
                .background(APTheme.input)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 16)

            if !model.commitError.isEmpty {
                InlineError(text: model.commitError)
                    .padding(.horizontal, 16)
            }

            if !model.commitResult.isEmpty {
                Label(model.commitResult, systemImage: "checkmark.circle.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(APTheme.green)
                    .padding(.horizontal, 16)
            }

            FullWidthAction(title: model.commitLoading ? "提交中" : "提交代码", systemImage: "arrow.up.doc.fill", tint: APTheme.purple) {
                model.commitChanges()
            }
            .disabled(model.commitLoading || model.commitMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.stagedChangeCount == 0)
            .padding(.horizontal, 16)

            Spacer()
        }
        .background(APTheme.background)
        .preferredColorScheme(.dark)
    }
}

private struct DirectoryPickerSheet: View {
    @ObservedObject var model: AgentPilotViewModel

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "选择工作目录", subtitle: model.dirPickerCurrent) {
                model.dirPickerOpen = false
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if !model.dirPickerQuickAccess.isEmpty {
                        SectionTitle("快速访问")
                        ForEach(model.dirPickerQuickAccess) { item in
                            FileEntryButton(title: item.name, subtitle: item.path, systemImage: quickAccessIcon(item.icon), tint: APTheme.folder, showsChevron: true) {
                                model.loadDirPicker(dir: item.path)
                            }
                        }
                    }

                    SectionTitle(model.dirPickerCurrent)
                    if !model.dirPickerIsRoot {
                        FileEntryButton(title: "返回上级", subtitle: nil, systemImage: "arrow.up", tint: APTheme.muted, showsChevron: false) {
                            model.loadDirPicker(dir: model.dirPickerParent)
                        }
                    }

                    ForEach(model.dirPickerDirs) { dir in
                        FileEntryButton(title: dir.name, subtitle: dir.path, systemImage: "folder", tint: APTheme.folder, showsChevron: true) {
                            model.loadDirPicker(dir: dir.path)
                        }
                    }

                    if !model.dirPickerError.isEmpty {
                        InlineError(text: model.dirPickerError)
                            .padding(14)
                    }

                    FullWidthAction(title: "使用当前目录", systemImage: "checkmark", tint: APTheme.purple) {
                        model.usePickedDirectory()
                    }
                    .padding(14)
                }
            }
            .overlay {
                if model.dirPickerLoading {
                    ProgressView()
                        .tint(APTheme.purple)
                }
            }
        }
        .background(APTheme.background)
        .preferredColorScheme(.dark)
    }
}

private struct AppTabBar: View {
    @Binding var selection: AgentPilotTab

    private let tabs: [(AgentPilotTab, String, String)] = [
        (.session, "会话", "message"),
        (.history, "历史", "clock"),
        (.workspace, "代码", "chevron.left.forwardslash.chevron.right"),
        (.settings, "设置", "gearshape")
    ]

    var body: some View {
        HStack {
            ForEach(tabs, id: \.0) { tab, title, icon in
                Button {
                    selection = tab
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: icon)
                            .font(.system(size: 24, weight: .medium))
                        Text(title)
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(selection == tab ? APTheme.purple : APTheme.tabMuted)
                    .frame(maxWidth: .infinity)
                    .frame(height: 60)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 2)
        .background(APTheme.header)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(APTheme.border)
                .frame(height: 1)
        }
    }
}

private struct AppSegmentedControl: View {
    @Binding var selection: AgentPilotWorkspaceMode

    var body: some View {
        HStack(spacing: 0) {
            segment(title: "代码", icon: "chevron.left.forwardslash.chevron.right", mode: .files)
            segment(title: "变更", icon: "point.3.connected.trianglepath.dotted", mode: .changes)
        }
        .padding(4)
        .background(APTheme.cardAlt)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func segment(title: String, icon: String, mode: AgentPilotWorkspaceMode) -> some View {
        Button {
            selection = mode
        } label: {
            Label(title, systemImage: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(selection == mode ? APTheme.text : APTheme.muted)
                .frame(maxWidth: .infinity)
                .frame(height: 42)
                .background(selection == mode ? APTheme.header : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct HistoryTabButton: View {
    let title: String
    let count: Int
    let id: String
    @Binding var selection: String

    var body: some View {
        Button {
            selection = id
        } label: {
            VStack(spacing: 8) {
                HStack(spacing: 7) {
                    Text(title)
                        .font(.system(size: 16, weight: .bold))

                    Text("\(count)")
                        .font(.system(size: 13, weight: .bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(selection == id ? APTheme.purple.opacity(0.65) : APTheme.cardAlt)
                        .clipShape(Circle())
                }
                .foregroundStyle(selection == id ? APTheme.purpleText : APTheme.muted)

                Rectangle()
                    .fill(selection == id ? APTheme.purple : Color.clear)
                    .frame(height: 2)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }
}

private struct BreadcrumbDotBar: View {
    let path: String
    let onSelect: (String) -> Void

    var body: some View {
        HStack {
            Button {
                onSelect("")
            } label: {
                Text(".")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(APTheme.purple)
                    .frame(width: 28, height: 30)
                    .background(Color.white.opacity(0.94))
                    .clipShape(RoundedRectangle(cornerRadius: 7))
            }

            if !path.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(breadcrumbs, id: \.path) { crumb in
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(APTheme.muted)
                            Button(crumb.label) {
                                onSelect(crumb.path)
                            }
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(APTheme.muted)
                        }
                    }
                }
            }

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(APTheme.header)
        .overlay(alignment: .bottom) {
            Rectangle().fill(APTheme.border).frame(height: 1)
        }
    }

    private var breadcrumbs: [(label: String, path: String)] {
        let parts = path.split(separator: "/").map(String.init)
        return parts.indices.map { index in
            (label: parts[index], path: parts.prefix(index + 1).joined(separator: "/"))
        }
    }
}

private struct FileEntryButton: View {
    let title: String
    let subtitle: String?
    let systemImage: String
    let tint: Color
    let showsChevron: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: systemImage)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(tint)
                    .frame(width: 22)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(APTheme.text)
                        .lineLimit(1)

                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.system(size: 13, weight: .medium, design: .monospaced))
                            .foregroundStyle(APTheme.muted)
                            .lineLimit(1)
                    }
                }

                Spacer()

                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(APTheme.muted.opacity(0.68))
                }
            }
            .padding(.horizontal, 16)
            .frame(minHeight: subtitle == nil ? 48 : 62)
        }
        .buttonStyle(.plain)
    }
}

private struct WorkspaceChangeRow: View {
    let file: AgentPilotWorkspaceChange
    let actionKey: String?
    let onOpen: () -> Void
    let onStage: () -> Void
    let onUnstage: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button(action: onOpen) {
                HStack(spacing: 10) {
                    Text(file.label)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(changeColor(file.status))
                        .frame(width: 44, height: 22)
                        .background(changeColor(file.status).opacity(0.14))
                        .clipShape(Capsule())

                    Image(systemName: fileIcon(file.name))
                        .foregroundStyle(fileColor(file.name))
                        .frame(width: 22)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(file.name)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(APTheme.text)
                            .lineLimit(1)
                        Text(file.path)
                            .font(.system(size: 13, design: .monospaced))
                            .foregroundStyle(APTheme.muted)
                            .lineLimit(1)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .foregroundStyle(APTheme.muted.opacity(0.7))
                }
            }
            .buttonStyle(.plain)

            HStack(spacing: 8) {
                if workspaceHasUnstagedChange(file) {
                    PillButton(title: "暂存", systemImage: actionKey == "stage:\(file.path)" ? "hourglass" : "plus", tint: APTheme.green, action: onStage)
                        .disabled(actionKey != nil)
                }

                if workspaceHasStagedChange(file) {
                    PillButton(title: "取消", systemImage: actionKey == "unstage:\(file.path)" ? "hourglass" : "minus", tint: APTheme.muted, action: onUnstage)
                        .disabled(actionKey != nil)
                }
            }
        }
        .padding(14)
        .background(APTheme.card)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(APTheme.borderStrong, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct CodeTextView: View {
    let text: String
    let language: CodeLanguage
    let highlightLine: Int?

    var body: some View {
        let fileLines = lines
        let numberWidth = lineNumberWidth(for: fileLines.count)

        GeometryReader { geometry in
            ScrollView([.vertical, .horizontal]) {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(fileLines.enumerated()), id: \.offset) { index, line in
                        HStack(alignment: .top, spacing: 10) {
                            Text(verbatim: "\(index + 1)")
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundStyle(APTheme.muted)
                                .frame(width: numberWidth, alignment: .trailing)

                            Text(highlightedCodeLine(line, language: language))
                                .font(.system(size: 13, design: .monospaced))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                                .textSelection(.enabled)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 2)
                        .frame(minWidth: geometry.size.width, alignment: .leading)
                        .background(highlightLine == index + 1 ? APTheme.purple.opacity(0.12) : Color.clear)
                    }
                }
                .padding(.vertical, 8)
                .frame(minWidth: geometry.size.width, alignment: .leading)
            }
        }
    }

    private var lines: [String] {
        text.components(separatedBy: .newlines)
    }

    private func lineNumberWidth(for lineCount: Int) -> CGFloat {
        max(38, CGFloat(String(max(lineCount, 1)).count) * 8 + 16)
    }
}

private enum CodeLanguage {
    case swift
    case javascript
    case python
    case go
    case rust
    case json
    case html
    case css
    case shell
    case yaml
    case markdown
    case plain

    static func detect(_ file: AgentPilotWorkdirFile) -> CodeLanguage {
        let name = (file.name ?? file.path ?? "").lowercased()
        let mime = (file.mimeType ?? "").lowercased()

        return detect(name: name, mime: mime)
    }

    static func detectFence(_ hint: String?) -> CodeLanguage {
        guard let hint, !hint.isEmpty else {
            return .plain
        }

        return detect(name: hint.lowercased(), mime: "")
    }

    private static func detect(name: String, mime: String) -> CodeLanguage {
        if name.hasSuffix(".swift") { return .swift }
        if ["swift"].contains(name) { return .swift }
        if name.hasSuffix(".js") || name.hasSuffix(".jsx") || name.hasSuffix(".ts") || name.hasSuffix(".tsx") || name.hasSuffix(".mjs") || name.hasSuffix(".cjs") || ["js", "jsx", "javascript", "ts", "tsx", "typescript"].contains(name) { return .javascript }
        if name.hasSuffix(".py") || ["py", "python"].contains(name) { return .python }
        if name.hasSuffix(".go") || name == "go" { return .go }
        if name.hasSuffix(".rs") || ["rs", "rust"].contains(name) { return .rust }
        if name.hasSuffix(".json") || name.hasSuffix(".jsonc") || name.hasSuffix(".lock") || mime.contains("json") || ["json", "jsonc"].contains(name) { return .json }
        if name.hasSuffix(".html") || name.hasSuffix(".htm") || name.hasSuffix(".xml") || name.hasSuffix(".svg") || ["html", "xml", "svg"].contains(name) { return .html }
        if name.hasSuffix(".css") || name.hasSuffix(".scss") || name.hasSuffix(".sass") || name.hasSuffix(".less") || ["css", "scss", "sass", "less"].contains(name) { return .css }
        if name.hasSuffix(".sh") || name.hasSuffix(".bash") || name.hasSuffix(".zsh") || name.hasSuffix(".env") || name == "dockerfile" || name == "makefile" { return .shell }
        if ["sh", "bash", "zsh", "shell", "terminal"].contains(name) { return .shell }
        if name.hasSuffix(".yml") || name.hasSuffix(".yaml") || name.hasSuffix(".toml") || ["yml", "yaml", "toml"].contains(name) { return .yaml }
        if name.hasSuffix(".md") || name.hasSuffix(".markdown") || ["md", "markdown"].contains(name) { return .markdown }

        return .plain
    }
}

private struct CodeHighlightRule {
    let regex: NSRegularExpression
    let color: Color
    let captureGroup: Int

    init(_ pattern: String, color: Color, captureGroup: Int = 0, options: NSRegularExpression.Options = []) {
        regex = try! NSRegularExpression(pattern: pattern, options: options)
        self.color = color
        self.captureGroup = captureGroup
    }
}

private func highlightedCodeLine(_ rawLine: String, language: CodeLanguage) -> AttributedString {
    let line = rawLine.isEmpty ? " " : rawLine
    var attributed = AttributedString(line)
    attributed.foregroundColor = APTheme.text

    let commentRange = codeCommentRange(in: line, language: language)
    let codeRange = line.startIndex..<(commentRange?.lowerBound ?? line.endIndex)

    for rule in codeHighlightRules(for: language) {
        applyHighlightRule(rule, source: line, searchRange: codeRange, attributed: &attributed)
    }

    if let commentRange {
        applyHighlightColor(APTheme.codeComment, sourceRange: commentRange, attributed: &attributed)
    }

    return attributed
}

private func codeHighlightRules(for language: CodeLanguage) -> [CodeHighlightRule] {
    let commonStrings = CodeHighlightRule(#""([^"\\]|\\.)*"|'([^'\\]|\\.)*'|`([^`\\]|\\.)*`"#, color: APTheme.codeString)
    let commonNumbers = CodeHighlightRule(#"\b(0x[0-9A-Fa-f]+|\d+(\.\d+)?)\b"#, color: APTheme.codeNumber)

    switch language {
    case .swift:
        return [
            CodeHighlightRule(#"\b(import|class|struct|enum|protocol|extension|func|var|let|if|else|switch|case|default|for|while|repeat|guard|defer|return|throw|throws|try|catch|async|await|in|where|as|is|init|deinit|private|fileprivate|internal|public|open|static|final|override|mutating|nonmutating|associatedtype|typealias|some|any|nil|true|false|self|Self|super)\b"#, color: APTheme.codeKeyword),
            CodeHighlightRule(#"\b[A-Z][A-Za-z0-9_]*\b"#, color: APTheme.codeType),
            CodeHighlightRule(#"\b([A-Za-z_][A-Za-z0-9_]*)\s*(?=\()"#, color: APTheme.codeFunction, captureGroup: 1),
            commonNumbers,
            commonStrings
        ]

    case .javascript:
        return [
            CodeHighlightRule(#"\b(import|from|export|default|const|let|var|function|return|if|else|switch|case|for|while|do|break|continue|class|extends|new|this|super|async|await|try|catch|finally|throw|typeof|instanceof|in|of|as|type|interface|enum|public|private|protected|readonly|static|null|undefined|true|false)\b"#, color: APTheme.codeKeyword),
            CodeHighlightRule(#"\b[A-Z][A-Za-z0-9_$]*\b"#, color: APTheme.codeType),
            CodeHighlightRule(#"\b([A-Za-z_$][A-Za-z0-9_$]*)\s*(?=\()"#, color: APTheme.codeFunction, captureGroup: 1),
            commonNumbers,
            commonStrings
        ]

    case .python:
        return [
            CodeHighlightRule(#"\b(import|from|as|class|def|return|if|elif|else|for|while|break|continue|try|except|finally|raise|with|lambda|yield|async|await|in|is|not|and|or|None|True|False|self|pass|global|nonlocal)\b"#, color: APTheme.codeKeyword),
            CodeHighlightRule(#"\b([A-Za-z_][A-Za-z0-9_]*)\s*(?=\()"#, color: APTheme.codeFunction, captureGroup: 1),
            commonNumbers,
            commonStrings
        ]

    case .go:
        return [
            CodeHighlightRule(#"\b(package|import|func|var|const|type|struct|interface|map|chan|go|defer|select|case|default|switch|if|else|for|range|return|break|continue|fallthrough|nil|true|false)\b"#, color: APTheme.codeKeyword),
            CodeHighlightRule(#"\b[A-Z][A-Za-z0-9_]*\b"#, color: APTheme.codeType),
            CodeHighlightRule(#"\b([A-Za-z_][A-Za-z0-9_]*)\s*(?=\()"#, color: APTheme.codeFunction, captureGroup: 1),
            commonNumbers,
            commonStrings
        ]

    case .rust:
        return [
            CodeHighlightRule(#"\b(use|mod|pub|crate|super|self|Self|fn|let|mut|const|static|struct|enum|trait|impl|type|where|match|if|else|loop|while|for|in|return|break|continue|async|await|move|ref|as|dyn|unsafe|true|false|None|Some|Ok|Err)\b"#, color: APTheme.codeKeyword),
            CodeHighlightRule(#"\b[A-Z][A-Za-z0-9_]*\b"#, color: APTheme.codeType),
            CodeHighlightRule(#"\b([A-Za-z_][A-Za-z0-9_]*)!?\s*(?=\()"#, color: APTheme.codeFunction, captureGroup: 1),
            commonNumbers,
            commonStrings
        ]

    case .json:
        return [
            CodeHighlightRule(#"\b(true|false|null)\b"#, color: APTheme.codeKeyword),
            commonNumbers,
            commonStrings,
            CodeHighlightRule(#""([^"\\]|\\.)*"\s*:"#, color: APTheme.codeAttribute)
        ]

    case .html:
        return [
            commonStrings,
            CodeHighlightRule(#"</?[A-Za-z][A-Za-z0-9:-]*"#, color: APTheme.codeKeyword),
            CodeHighlightRule(#"\s([A-Za-z_:][-A-Za-z0-9_:.]*)(?==)"#, color: APTheme.codeAttribute, captureGroup: 1)
        ]

    case .css:
        return [
            CodeHighlightRule(#"(^|\s|;)([-A-Za-z]+)(?=\s*:)"#, color: APTheme.codeAttribute, captureGroup: 2),
            CodeHighlightRule(#"\b(auto|none|block|inline|flex|grid|absolute|relative|fixed|sticky|solid|hidden|visible|transparent|inherit|initial|unset|var|calc|rgb|rgba|hsl|hsla)\b"#, color: APTheme.codeKeyword),
            CodeHighlightRule(#"#[0-9A-Fa-f]{3,8}\b"#, color: APTheme.codeString),
            commonNumbers,
            commonStrings
        ]

    case .shell:
        return [
            CodeHighlightRule(#"\b(if|then|else|elif|fi|for|while|do|done|case|esac|function|return|export|local|readonly|unset|alias|source|in)\b"#, color: APTheme.codeKeyword),
            CodeHighlightRule(#"\$[A-Za-z_][A-Za-z0-9_]*|\$\{[^}]+\}"#, color: APTheme.codeAttribute),
            commonNumbers,
            commonStrings
        ]

    case .yaml:
        return [
            CodeHighlightRule(#"^\s*-?\s*([A-Za-z0-9_.-]+)\s*:"#, color: APTheme.codeAttribute, captureGroup: 1),
            CodeHighlightRule(#"\b(true|false|null|yes|no|on|off)\b"#, color: APTheme.codeKeyword, options: [.caseInsensitive]),
            commonNumbers,
            commonStrings
        ]

    case .markdown:
        return [
            CodeHighlightRule(#"^#{1,6}\s+.*$"#, color: APTheme.codeKeyword),
            CodeHighlightRule(#"`[^`]+`"#, color: APTheme.codeString),
            CodeHighlightRule(#"\[[^\]]+\]\([^)]+\)"#, color: APTheme.codeAttribute),
            CodeHighlightRule(#"(\*\*|__)[^*_]+(\*\*|__)"#, color: APTheme.codeType)
        ]

    case .plain:
        return []
    }
}

private func codeCommentRange(in line: String, language: CodeLanguage) -> Range<String.Index>? {
    let markers: [String]
    switch language {
    case .swift, .javascript, .go, .rust:
        markers = ["//", "/*"]
    case .python, .shell, .yaml:
        markers = ["#"]
    case .html:
        markers = ["<!--"]
    case .css:
        markers = ["/*"]
    case .json, .markdown, .plain:
        markers = []
    }

    guard !markers.isEmpty else { return nil }

    var index = line.startIndex
    var quote: Character?
    var isEscaped = false

    while index < line.endIndex {
        let character = line[index]

        if isEscaped {
            isEscaped = false
            index = line.index(after: index)
            continue
        }

        if character == "\\" {
            isEscaped = true
            index = line.index(after: index)
            continue
        }

        if let activeQuote = quote {
            if character == activeQuote {
                quote = nil
            }
            index = line.index(after: index)
            continue
        }

        if character == "\"" || character == "'" || character == "`" {
            quote = character
            index = line.index(after: index)
            continue
        }

        for marker in markers where line[index...].hasPrefix(marker) {
            return index..<line.endIndex
        }

        index = line.index(after: index)
    }

    return nil
}

private func applyHighlightRule(
    _ rule: CodeHighlightRule,
    source: String,
    searchRange: Range<String.Index>,
    attributed: inout AttributedString
) {
    let nsRange = NSRange(searchRange, in: source)
    rule.regex.enumerateMatches(in: source, range: nsRange) { match, _, _ in
        guard
            let match,
            match.numberOfRanges > rule.captureGroup,
            let range = Range(match.range(at: rule.captureGroup), in: source)
        else {
            return
        }
        applyHighlightColor(rule.color, sourceRange: range, attributed: &attributed)
    }
}

private func applyHighlightColor(
    _ color: Color,
    sourceRange: Range<String.Index>,
    attributed: inout AttributedString
) {
    guard
        let lower = AttributedString.Index(sourceRange.lowerBound, within: attributed),
        let upper = AttributedString.Index(sourceRange.upperBound, within: attributed)
    else {
        return
    }

    attributed[lower..<upper].foregroundColor = color
}

private struct DiffTextView: View {
    let diff: String
    let truncated: Bool

    var body: some View {
        let diffLines = diff.components(separatedBy: .newlines)

        GeometryReader { geometry in
            ScrollView([.vertical, .horizontal]) {
                VStack(alignment: .leading, spacing: 0) {
                    if truncated {
                        Text("diff 内容过长，已截断。")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(APTheme.orange)
                            .padding(12)
                            .frame(minWidth: geometry.size.width, alignment: .leading)
                    }

                    ForEach(Array(diffLines.enumerated()), id: \.offset) { _, line in
                        Text(verbatim: line.isEmpty ? " " : line)
                            .font(.system(size: 13, design: .monospaced))
                            .foregroundStyle(diffForeground(line))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .textSelection(.enabled)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 2)
                            .frame(minWidth: geometry.size.width, alignment: .leading)
                            .background(diffBackground(line))
                    }
                }
                .frame(minWidth: geometry.size.width, alignment: .leading)
            }
        }
    }
}

private struct SlashCommandPicker: View {
    let filter: String
    let skills: [AgentPilotSkill]
    let onSelect: (String) -> Void

    private let staticCommands: [(String, String)] = [
        ("/help", "查看所有可用命令"),
        ("/compact", "压缩对话上下文"),
        ("/model", "查看或切换模型"),
        ("/cost", "查看当前会话费用"),
        ("/clear", "清空对话历史"),
        ("/config", "查看配置"),
        ("/status", "查看账户状态"),
        ("/doctor", "检查 CLI 健康状态"),
        ("/review", "代码审查模式"),
        ("/init", "初始化项目记忆文件")
    ]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(filteredCommands, id: \.0) { command, description in
                    Button {
                        onSelect(command)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(command)
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundStyle(APTheme.purpleText)
                            Text(description)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(APTheme.muted)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(APTheme.card)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxHeight: 50)
    }

    private var filteredCommands: [(String, String)] {
        let skillCommands = skills.compactMap { skill -> (String, String)? in
            guard let command = skill.command, !command.isEmpty else { return nil }
            return (command, skill.description ?? skill.name)
        }

        let source = staticCommands + skillCommands
        let normalized = filter.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else {
            return Array(source.prefix(12))
        }

        return source
            .filter { command, description in
                command.lowercased().contains(normalized) || description.lowercased().contains(normalized)
            }
            .prefix(12)
            .map { $0 }
    }
}

private struct CommandChip: View {
    let title: String
    let systemImage: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(tint)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(tint.opacity(0.10))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(tint.opacity(0.35), lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain)
    }
}

private struct SettingCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(APTheme.card)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(APTheme.borderStrong, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct SettingValueRow: View {
    let title: String
    let value: String?
    let badge: String?
    let tint: Color
    let copyable: Bool

    init(title: String, value: String, copyable: Bool = false) {
        self.title = title
        self.value = value
        self.badge = nil
        self.tint = APTheme.muted
        self.copyable = copyable
    }

    init(title: String, badge: String, tint: Color) {
        self.title = title
        self.value = nil
        self.badge = badge
        self.tint = tint
        self.copyable = false
    }

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(APTheme.muted)

            Spacer()

            if let badge {
                Text(badge)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(tint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(tint.opacity(0.16))
                    .clipShape(Capsule())
            } else if let value {
                Text(value)
                    .font(.system(size: 15, weight: .medium, design: .monospaced))
                    .foregroundStyle(APTheme.text)
                    .lineLimit(1)
                    .truncationMode(.middle)

                if copyable {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(APTheme.muted)
                }
            }
        }
    }
}

private struct SettingInputBlock: View {
    let title: String
    @Binding var text: String
    let systemImage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(APTheme.text)

            HStack(spacing: 10) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(APTheme.folder)
                }

                TextField("", text: $text)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.system(size: 16, weight: .medium, design: .monospaced))
                    .foregroundStyle(APTheme.text)
            }
            .padding(.horizontal, 12)
            .frame(height: 46)
            .background(APTheme.input)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(APTheme.borderStrong, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .padding(16)
    }
}

private struct CLITypePicker: View {
    @Binding var value: String

    var body: some View {
        HStack(spacing: 0) {
            cliButton(title: "Claude Code", value: "claude")
            cliButton(title: "Codex CLI", value: "codex")
        }
        .padding(4)
        .background(APTheme.input)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(APTheme.borderStrong, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func cliButton(title: String, value tabValue: String) -> some View {
        Button {
            value = tabValue
        } label: {
            Text(title)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(value == tabValue ? APTheme.purpleText : APTheme.muted)
                .frame(maxWidth: .infinity)
                .frame(height: 38)
                .background(value == tabValue ? APTheme.card : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }
}

private struct CLIConfirmPicker: View {
    @Binding var value: String

    var body: some View {
        HStack(spacing: 0) {
            confirmButton(title: "按次确认", value: "key")
            confirmButton(title: "自动确认", value: "auto")
        }
        .padding(4)
        .background(APTheme.input)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(APTheme.borderStrong, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func confirmButton(title: String, value tabValue: String) -> some View {
        Button {
            value = tabValue
        } label: {
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(value == tabValue ? APTheme.purpleText : APTheme.muted)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(value == tabValue ? APTheme.card : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }
}

private struct FullWidthAction: View {
    let title: String
    let systemImage: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 42)
                .background(tint)
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

private struct PillButton: View {
    let title: String
    let systemImage: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(tint)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(tint.opacity(0.12))
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

private struct MessageStatusBadge: View {
    let status: String?

    var body: some View {
        if let status, !status.isEmpty {
            Text(statusText(status))
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(statusColor(status))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(statusColor(status).opacity(0.14))
                .clipShape(Capsule())
        }
    }
}

private struct ToolDetailBlock: View {
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(APTheme.purpleText)

            ScrollView(.horizontal, showsIndicators: true) {
                Text(text)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(APTheme.muted)
                    .textSelection(.enabled)
                    .padding(8)
            }
            .frame(maxHeight: 140)
            .background(APTheme.header)
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }
}

private struct SystemNote: View {
    let title: String
    let content: String
    let systemImage: String
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: systemImage)
                .foregroundStyle(tint)
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(APTheme.text)
                if !content.isEmpty {
                    MarkdownMessageText(text: content, fontSize: 13, weight: .medium, foreground: APTheme.muted)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(APTheme.card)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(APTheme.borderStrong, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private struct EmptyState: View {
    let systemImage: String
    let title: String
    let subtitle: String?

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(APTheme.muted.opacity(0.7))

            Text(title)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(APTheme.muted)
                .multilineTextAlignment(.center)

            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(APTheme.muted.opacity(0.75))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 30)
            }
        }
        .padding(20)
    }
}

private struct InlineError: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(APTheme.red)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(APTheme.red.opacity(0.10))
            .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

private struct CircleIcon: View {
    let systemImage: String
    let tint: Color
    let background: Color

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 22, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: 48, height: 48)
            .background(background)
            .clipShape(Circle())
    }
}

private struct SheetHeader: View {
    let title: String
    let subtitle: String
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(APTheme.borderStrong)
                .frame(width: 44, height: 5)
                .padding(.top, 8)
                .padding(.bottom, 10)

            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(APTheme.text)
                        .lineLimit(1)

                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundStyle(APTheme.muted)
                            .lineLimit(1)
                    }
                }

                Spacer()

                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(APTheme.muted)
                        .frame(width: 32, height: 32)
                        .background(APTheme.cardAlt)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
        .background(APTheme.header)
        .overlay(alignment: .bottom) {
            Rectangle().fill(APTheme.border).frame(height: 1)
        }
    }
}

private struct SectionTitle: View {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(APTheme.muted)
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 6)
    }
}

private enum APTheme {
    static let background = Color(hex: 0x050914)
    static let header = Color(hex: 0x111827)
    static let card = Color(hex: 0x141D2B)
    static let cardAlt = Color(hex: 0x202B3B)
    static let bubble = Color(hex: 0x202B3A)
    static let input = Color(hex: 0x202A3A)
    static let border = Color(hex: 0x223044)
    static let borderStrong = Color(hex: 0x344255)
    static let text = Color(hex: 0xE7EAF0)
    static let muted = Color(hex: 0x929BAA)
    static let tabMuted = Color(hex: 0xA2AAB8)
    static let purple = Color(hex: 0x8B3DFF)
    static let purpleText = Color(hex: 0xB999FF)
    static let green = Color(hex: 0x22C55E)
    static let greenText = Color(hex: 0x7BE39A)
    static let blue = Color(hex: 0x3B82F6)
    static let orange = Color(hex: 0xF59E0B)
    static let red = Color(hex: 0xEF4444)
    static let folder = Color(hex: 0xF2A600)
    static let codeKeyword = Color(hex: 0xC084FC)
    static let codeString = Color(hex: 0xFBBF24)
    static let codeNumber = Color(hex: 0x67E8F9)
    static let codeComment = Color(hex: 0x6B7280)
    static let codeType = Color(hex: 0x60A5FA)
    static let codeFunction = Color(hex: 0x34D399)
    static let codeAttribute = Color(hex: 0xF472B6)

    static let purpleGradient = LinearGradient(
        colors: [Color(hex: 0x7D3DF2), Color(hex: 0x913DFF)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

private extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xff) / 255,
            green: Double((hex >> 8) & 0xff) / 255,
            blue: Double(hex & 0xff) / 255,
            opacity: opacity
        )
    }
}

private func cliDisplayName(_ config: AgentPilotCLIConfig?, fallback: String) -> String {
    let type = config?.cliType ?? fallback
    return type == "claude" ? "Claude Code" : "Codex CLI"
}

private func connectionTitle(_ status: AgentPilotConnectionStatus) -> String {
    switch status {
    case .connecting:
        return "连接中"
    case .connected:
        return "已连接"
    case .disconnected:
        return "已断开"
    case .reconnecting:
        return "重连中"
    }
}

private func cliStatusTitle(_ status: AgentPilotSessionStatus) -> String {
    switch status {
    case .idle:
        return "空闲"
    case .running:
        return "执行中"
    case .confirm:
        return "待确认"
    case .question:
        return "待回答"
    case .disconnected:
        return "未连接"
    }
}

private func cliStatusColor(_ status: AgentPilotSessionStatus) -> Color {
    switch status {
    case .idle:
        return APTheme.muted
    case .running:
        return APTheme.purple
    case .confirm:
        return APTheme.orange
    case .question:
        return APTheme.blue
    case .disconnected:
        return APTheme.red
    }
}

private func statusText(_ status: String) -> String {
    switch status {
    case "running":
        return "运行中"
    case "success":
        return "已完成"
    case "failed":
        return "失败"
    case "pending":
        return "待处理"
    case "approved":
        return "已批准"
    case "rejected":
        return "已拒绝"
    case "answered":
        return "已回答"
    default:
        return status
    }
}

private func statusColor(_ status: String) -> Color {
    switch status {
    case "running", "pending":
        return APTheme.purple
    case "success", "approved", "answered":
        return APTheme.green
    case "failed", "rejected":
        return APTheme.red
    default:
        return APTheme.muted
    }
}

private func historyStatusText(_ status: String) -> String {
    switch status {
    case "running":
        return "执行中"
    case "confirm":
        return "待确认"
    case "completed":
        return "已完成"
    case "failed":
        return "已失败"
    default:
        return status
    }
}

private func historyIcon(_ status: String) -> String {
    switch status {
    case "running":
        return "play.circle"
    case "confirm":
        return "hand.raised"
    case "completed":
        return "checkmark.circle"
    case "failed":
        return "xmark.circle"
    default:
        return "clock"
    }
}

private func historyColor(_ status: String) -> Color {
    switch status {
    case "running":
        return APTheme.purple
    case "confirm":
        return APTheme.orange
    case "completed":
        return APTheme.green
    case "failed":
        return APTheme.red
    default:
        return APTheme.muted
    }
}

private func relativeTime(_ milliseconds: Double?) -> String {
    guard let milliseconds else {
        return "-"
    }

    let date = Date(timeIntervalSince1970: milliseconds / 1000)
    let diff = Date().timeIntervalSince(date)
    if diff < 60 {
        return "刚刚"
    }
    if diff < 3600 {
        return "\(Int(diff / 60))分钟前"
    }
    if diff < 86_400 {
        return "\(Int(diff / 3600))小时前"
    }
    if diff < 172_800 {
        return "昨天"
    }
    if diff < 604_800 {
        return "\(Int(diff / 86_400))天前"
    }
    return date.formatted(date: .abbreviated, time: .omitted)
}

private func shortTime(_ value: String) -> String {
    if value.count >= 5 {
        let suffix = value.suffix(5)
        if suffix.contains(":") {
            return String(suffix)
        }
    }
    return value
}

private func formatShortWorkdir(_ value: String) -> String {
    value.replacingOccurrences(of: "/Users/bytedance", with: "~")
}

private func formatBytes(_ bytes: Int) -> String {
    if bytes < 1024 {
        return "\(bytes) B"
    }
    if bytes < 1024 * 1024 {
        return String(format: "%.1f KB", Double(bytes) / 1024)
    }
    return String(format: "%.1f MB", Double(bytes) / 1024 / 1024)
}

private func fileMeta(_ entry: AgentPilotFileEntry) -> String {
    var parts: [String] = []
    if let size = entry.size {
        parts.append(formatBytes(size))
    }
    if let ext = entry.ext, !ext.isEmpty {
        parts.append(ext)
    }
    return parts.joined(separator: " · ")
}

private func fileIcon(_ name: String) -> String {
    let lower = name.lowercased()
    if lower == "package.json" || lower.contains("lock") {
        return "cube"
    }
    if lower.hasSuffix(".swift") || lower.hasSuffix(".ts") || lower.hasSuffix(".tsx") || lower.hasSuffix(".js") || lower.hasSuffix(".jsx") || lower.hasSuffix(".py") || lower.hasSuffix(".go") || lower.hasSuffix(".rs") {
        return "curlybraces"
    }
    if lower.hasSuffix(".json") || lower.hasSuffix(".plist") || lower.hasSuffix(".yaml") || lower.hasSuffix(".yml") || lower.hasSuffix(".toml") {
        return "doc.badge.gearshape"
    }
    if lower.hasSuffix(".html") || lower.hasSuffix(".xml") {
        return "doc.richtext"
    }
    if lower.hasSuffix(".png") || lower.hasSuffix(".jpg") || lower.hasSuffix(".jpeg") || lower.hasSuffix(".gif") || lower.hasSuffix(".webp") || lower.hasSuffix(".svg") {
        return "photo"
    }
    if lower.hasSuffix(".md") || lower.hasSuffix(".txt") || lower.hasSuffix(".log") {
        return "doc.text"
    }
    if lower.hasSuffix(".zip") || lower.hasSuffix(".gz") || lower.hasSuffix(".tar") {
        return "archivebox"
    }
    return "doc"
}

private func fileColor(_ name: String) -> Color {
    let lower = name.lowercased()
    if lower == "package.json" || lower.contains("lock") {
        return APTheme.orange
    }
    if lower.hasSuffix(".json") || lower.hasSuffix(".yaml") || lower.hasSuffix(".yml") {
        return Color(hex: 0xFACC15)
    }
    if lower.hasSuffix(".html") {
        return Color(hex: 0xFB923C)
    }
    if lower.hasSuffix(".png") || lower.hasSuffix(".jpg") || lower.hasSuffix(".jpeg") || lower.hasSuffix(".gif") || lower.hasSuffix(".webp") || lower.hasSuffix(".svg") {
        return APTheme.green
    }
    if lower.hasSuffix(".swift") || lower.hasSuffix(".ts") || lower.hasSuffix(".tsx") || lower.hasSuffix(".js") || lower.hasSuffix(".jsx") {
        return Color(hex: 0x38BDF8)
    }
    return APTheme.muted
}

private func changeColor(_ status: String) -> Color {
    if status.contains("D") {
        return APTheme.red
    }
    if status.contains("A") || status == "??" {
        return APTheme.green
    }
    if status.contains("R") || status.contains("C") {
        return APTheme.blue
    }
    if status.contains("U") {
        return APTheme.orange
    }
    return Color(hex: 0xFACC15)
}

private func workspaceHasUnstagedChange(_ file: AgentPilotWorkspaceChange) -> Bool {
    file.status == "??" || (file.worktreeStatus != " " && file.worktreeStatus != "?" && file.worktreeStatus != "!")
}

private func workspaceHasStagedChange(_ file: AgentPilotWorkspaceChange) -> Bool {
    file.indexStatus != " " && file.indexStatus != "?" && file.indexStatus != "!"
}

private func diffForeground(_ line: String) -> Color {
    if line.hasPrefix("+") && !line.hasPrefix("+++") {
        return APTheme.greenText
    }
    if line.hasPrefix("-") && !line.hasPrefix("---") {
        return Color(hex: 0xFCA5A5)
    }
    if line.hasPrefix("@@") {
        return APTheme.purpleText
    }
    if line.hasPrefix("diff --git") {
        return APTheme.blue
    }
    return APTheme.text
}

private func diffBackground(_ line: String) -> Color {
    if line.hasPrefix("+") && !line.hasPrefix("+++") {
        return APTheme.green.opacity(0.10)
    }
    if line.hasPrefix("-") && !line.hasPrefix("---") {
        return APTheme.red.opacity(0.10)
    }
    if line.hasPrefix("@@") {
        return APTheme.purple.opacity(0.10)
    }
    return Color.clear
}

private func imageFromDataURL(_ dataURL: String?) -> UIImage? {
    guard
        let dataURL,
        let comma = dataURL.firstIndex(of: ",")
    else {
        return nil
    }

    let encoded = String(dataURL[dataURL.index(after: comma)...])
    guard let data = Data(base64Encoded: encoded) else {
        return nil
    }

    return UIImage(data: data)
}

private func quickAccessIcon(_ icon: String?) -> String {
    switch icon {
    case "home":
        return "house"
    case "desktop":
        return "desktopcomputer"
    case "documents":
        return "doc.text"
    case "downloads":
        return "arrow.down.circle"
    default:
        return "folder"
    }
}
