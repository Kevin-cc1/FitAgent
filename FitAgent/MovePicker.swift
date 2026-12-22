import SwiftUI
import SwiftData

// 选动作：常用的点一下就行，没有的输入一次，之后自动变成常用
struct MovePicker: View {
    struct Choice {
        let name: String
        let sets: Int
        let reps: Int
        let weight: Double
        let part: BodyPart?
    }

    @Environment(\.modelContext) private var context
    @Query(sort: \SavedMove.lastUsed, order: .reverse) private var saved: [SavedMove]
    @State private var search = ""
    @State private var part: BodyPart?      // nil = 全部

    let onClose: () -> Void
    let onPick: (Choice) -> Void

    init(onClose: @escaping () -> Void, onPick: @escaping (Choice) -> Void) {
        self.onClose = onClose
        self.onPick = onPick
    }

    private var query: String { search.trimmingCharacters(in: .whitespaces) }

    private var savedMatches: [SavedMove] {
        saved.filter { (part == nil || $0.part == part) && matches($0.name) }
    }

    // 动作库里的，已经在常用里的不重复显示
    private func libraryMatches(_ part: BodyPart) -> [LibraryMove] {
        let names = Set(saved.map(\.name))
        return MoveLibrary.moves(for: part).filter { !names.contains($0.name) && matches($0.name) }
    }

    private var shownParts: [BodyPart] {
        (part.map { [$0] } ?? BodyPart.allCases).filter { !libraryMatches($0).isEmpty }
    }

    private func matches(_ name: String) -> Bool {
        query.isEmpty || name.localizedCaseInsensitiveContains(query)
    }

    private var canCreate: Bool {
        !query.isEmpty && !saved.contains { $0.name == query } && MoveLibrary.move(named: query) == nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onClose) { CloseIcon(name: "xmark") }
                .accessibilityLabel("关闭")
                .padding(.top, 20)
            Text("练什么动作？")
                .font(.system(size: 36, weight: .heavy))
                .padding(.top, 24)
            searchField
                .padding(.top, 20)
            partPicker
                .padding(.horizontal, -24)
                .padding(.top, 16)
            list
                .padding(.horizontal, -24)
                .padding(.top, 4)
        }
        .padding(.horizontal, 24)
    }

    private var searchField: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.headline)
                .foregroundStyle(.secondary)
            TextField("搜索", text: $search, prompt: Text("搜索，或输入新动作"))
                .submitLabel(.done)
                .onSubmit { if canCreate { create() } }
            if !search.isEmpty {
                Button { search = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .accessibilityLabel("清空")
            }
        }
        .padding(.horizontal, 18)
        .frame(height: 54)
        .background(Color(.secondarySystemBackground), in: Capsule())
    }

    // 部位标签，横向滑动
    private var partPicker: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                partChip("全部", value: nil)
                ForEach(BodyPart.allCases) { partChip($0.rawValue, value: $0) }
            }
            .padding(.horizontal, 24)
        }
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: part)
    }

    private func partChip(_ title: String, value: BodyPart?) -> some View {
        let isOn = part == value
        return Button {
            withAnimation(.snappy) { part = value }
        } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isOn ? Theme.onAccent : Theme.accent)
                .padding(.horizontal, 18)
                .frame(height: 42)
                .background(isOn ? Theme.accent : Color(.secondarySystemBackground), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var list: some View {
        List {
            if canCreate {
                Button(action: create) {
                    MoveRow(icon: "plus", title: "新建「\(query)」",
                            detail: part.map { "归到「\($0.rawValue)」，以后在常用里" } ?? "以后会出现在常用里",
                            highlighted: true)
                }
                .moveRowStyle()
            }

            if !savedMatches.isEmpty {
                sectionTitle("常用")
                ForEach(savedMatches) { move in
                    Button {
                        onPick(Choice(name: move.name, sets: move.setCount, reps: move.reps,
                                      weight: move.weight, part: move.part))
                    } label: {
                        MoveRow(icon: "clock.arrow.circlepath", letter: move.part?.short,
                                title: move.name, detail: "上次 \(move.summary)")
                    }
                    .moveRowStyle()
                    .swipeActions {
                        Button("移除", role: .destructive) { context.delete(move) }
                    }
                }
            }

            ForEach(shownParts) { part in
                sectionTitle(part.rawValue)
                ForEach(libraryMatches(part)) { move in
                    Button {
                        onPick(Choice(name: move.name, sets: move.sets, reps: move.reps, weight: 0, part: move.part))
                    } label: {
                        MoveRow(icon: "dumbbell.fill", letter: part.short, title: move.name,
                                detail: "\(move.equipment) · \(move.sets) 组 × \(move.reps) 次")
                    }
                    .moveRowStyle()
                }
            }
        }
        .listStyle(.plain)
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.immediately)
    }

    private func create() {
        onPick(Choice(name: query, sets: 3, reps: 10, weight: 0, part: part))
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 16, leading: 24, bottom: 4, trailing: 24))
    }
}

private extension View {
    func moveRowStyle() -> some View {
        buttonStyle(.plain)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 8, leading: 24, bottom: 8, trailing: 24))
    }
}

struct MoveRow: View {
    let icon: String
    var letter: String?         // 有部位时，圆圈里显示部位的字
    let title: String
    let detail: String
    var highlighted = false

    var body: some View {
        HStack(spacing: 16) {
            if let letter {
                Text(letter)
                    .font(.headline)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 48, height: 48)
                    .background(Color(.secondarySystemBackground), in: Circle())
                    .accessibilityHidden(true)
            } else {
                CircleIcon(name: icon, selected: highlighted)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.body.weight(.semibold))
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.bold))
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }
}

// 左上角的圆形关闭 / 返回按钮
struct CloseIcon: View {
    let name: String

    var body: some View {
        Image(systemName: name)
            .font(.headline)
            .foregroundStyle(Theme.accent)
            .frame(width: 44, height: 44)
            .background(Color(.secondarySystemBackground), in: Circle())
    }
}
