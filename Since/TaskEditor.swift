import SwiftUI

struct TaskEditor: View {
    @Environment(TaskStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var task: TrackedTask
    @FocusState private var naming: Bool
    @State private var failed = false

    @State private var didFocus = false
    private var isNew: Bool { !store.tasks.contains { $0.id == task.id } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Task name", text: $task.name).focused($naming)
                    NavigationLink {
                        IconPicker(task: $task)
                    } label: {
                        LabeledContent("Icon") {
                            if let symbol = task.symbol {
                                symbol.image.font(.title2)
                            } else {
                                Text(task.emoji.isEmpty ? "None" : task.emoji)
                            }
                        }
                    }
                }
                Section {
                    Toggle("Frequency", isOn: Binding(
                        get: { task.frequency != nil },
                        set: { task.frequency = $0 ? Frequency() : nil }
                    ))
                    if let frequency = Binding($task.frequency) {
                        Stepper(frequency.wrappedValue.description, value: frequency.count, in: 1...999)
                        Picker("Unit", selection: frequency.unit) {
                            ForEach(Frequency.Unit.allCases, id: \.self) { unit in
                                Text(unit.rawValue.capitalized + (frequency.count.wrappedValue == 1 ? "" : "s")).tag(unit)
                            }
                        }
                        Toggle("Remind me once", isOn: frequency.remind)
                            .accessibilityHint("Send one silent notification when the interval passes.")
                    }
                } footer: {
                    Text("Choose how often you usually do this. The elapsed time turns red when that interval passes.")
                }
                Section {
                    MinutesField(title: "Minimum interval", minutes: $task.intervalMinutes)
                    Toggle("24-hour limit", isOn: enabled($task.maximum))
                    if task.maximum > 0 {
                        Stepper("Maximum: \(task.maximum)", value: $task.maximum, in: 1...999)
                    }
                } footer: {
                    Text("The limit counts completions in the last 24 hours, including yesterday.")
                }
                Section {
                    MinutesField(title: "Additional timer", minutes: $task.extraMinutes)
                    if task.extraMinutes > 0 {
                        TextField("Timer name", text: $task.extraName)
                    }
                } footer: {
                    Text("Starts at each completion and runs independently of the minimum interval.")
                }
                if task.hasTimers {
                    Section {
                        Toggle("Notifications", isOn: $task.notify)
                        Toggle("Live Activity", isOn: $task.showLive)
                    } footer: {
                        Text("Get an alert when the wait ends and when the additional timer ends. Live Activity shows countdowns on the Lock Screen and in the Dynamic Island.")
                    }
                }
            }
            .navigationTitle(isNew ? "New Task" : "Edit Task")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if !didFocus { naming = isNew; didFocus = true }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        task.name = task.name.trimmingCharacters(in: .whitespacesAndNewlines)
                        task.extraName = task.extraName.trimmingCharacters(in: .whitespacesAndNewlines)
                        if task.extraName.isEmpty { task.extraName = "Additional timer" }
                        if !task.hasTimers { task.notify = false; task.showLive = false }
                        if store.saveSettings(task) { dismiss() } else { failed = true }
                    }
                    .disabled(task.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .modifier(LogFeedback(editor: true))
        .alert("Couldn’t save task", isPresented: $failed) {
                Button("OK") { store.message = nil }
            } message: { Text(store.message ?? "") }
        }
    }
}

private func enabled(_ value: Binding<Int>, initial: Int = 1) -> Binding<Bool> {
    Binding(get: { value.wrappedValue > 0 }, set: { value.wrappedValue = $0 ? initial : 0 })
}

private struct MinutesField: View {
    let title: String
    @Binding var minutes: Int

    var body: some View {
        Toggle(title, isOn: enabled($minutes, initial: 60))
        if minutes > 0 {
            Picker("Hours", selection: Binding(get: { minutes / 60 }, set: { minutes = max(1, $0 * 60 + minutes % 60) })) {
                ForEach(0..<25) { Text("\($0)").tag($0) }
            }
            Picker("Minutes", selection: Binding(get: { minutes % 60 }, set: { minutes = minutes / 60 * 60 + $0 })) {
                ForEach((minutes < 60 ? 1 : 0)..<60, id: \.self) { Text("\($0)").tag($0) }
            }
        }
    }
}

private struct IconPicker: View {
    private enum Kind: String, CaseIterable { case none = "None", emoji = "Emoji", symbol = "Symbol" }
    @Binding var task: TrackedTask
    @State private var kind: Kind
    @State private var symbol: TaskSymbol
    @State private var emoji: String
    @FocusState private var enteringEmoji: Bool
    @Environment(\.self) private var environment

    private var selectedColor: Binding<Color> {
        Binding(get: { symbol.color }, set: { color in
            let rgb = color.resolve(in: environment)
            symbol.customColor = .init(red: Double(rgb.red), green: Double(rgb.green), blue: Double(rgb.blue))
        })
    }

    init(task: Binding<TrackedTask>) {
        _task = task
        let value = task.wrappedValue
        _kind = State(initialValue: value.symbol != nil ? .symbol : (value.emoji.isEmpty ? .none : .emoji))
        _symbol = State(initialValue: value.symbol ?? TaskSymbol())
        _emoji = State(initialValue: value.emoji)
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 6)

    var body: some View {
        Form {
            Section {
                Picker("Icon type", selection: $kind) {
                    ForEach(Kind.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                if kind == .emoji {
                    TextField("Emoji", text: $emoji).focused($enteringEmoji)
                        .onChange(of: emoji) { emoji = String(emoji.prefix(1)) }
                }
            }
            if kind == .symbol {
                Section("Color") {
                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(TaskSymbol.Tint.allCases, id: \.self) { tint in
                            let selected = symbol.customColor == nil && symbol.tint == tint
                            Button {
                                symbol.customColor = nil
                                symbol.tint = tint
                            } label: {
                                Circle().fill(tint.color).frame(width: 32, height: 32)
                                    .overlay {
                                        if selected {
                                            Circle().strokeBorder(.primary, lineWidth: 2)
                                                .frame(width: 40, height: 40)
                                        }
                                    }
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .accessibilityLabel(tint.rawValue.capitalized)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                    ColorPicker(selection: selectedColor, supportsOpacity: false) {
                        HStack {
                            symbol.image
                            Text("Custom Color")
                        }
                    }
                }
                Section("Symbol") {
                    NavigationLink {
                        SymbolBrowser(symbol: $symbol)
                    } label: {
                        Label("Browse Symbols", systemImage: "magnifyingglass")
                    }
                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(TaskSymbol.options, id: \.name) { item in
                            Button { symbol.name = item.name } label: {
                                Image(systemName: item.name).font(.title2)
                                    .foregroundStyle(symbol.color)
                                    .frame(width: 44, height: 44)
                                    .background(symbol.color.opacity(symbol.name == item.name ? 0.18 : 0), in: Circle())
                                    .contentShape(Rectangle())
                            }
                            .accessibilityLabel(item.label)
                            .accessibilityAddTraits(symbol.name == item.name ? .isSelected : [])
                        }
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .navigationTitle("Icon")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: symbol) { task.symbol = symbol }
        .onChange(of: emoji) { task.emoji = String(emoji.prefix(1)) }
        .onChange(of: kind) {
            enteringEmoji = kind == .emoji
            task.emoji = kind == .emoji ? emoji : ""
            task.symbol = kind == .symbol ? symbol : nil
        }
    }
}

extension TaskSymbol {
    static let options: [(name: String, label: String)] = [
        ("pill.fill", "Pill"), ("pills.fill", "Pills"), ("capsule.fill", "Capsule"),
        ("cross.case.fill", "First aid"), ("syringe.fill", "Syringe"), ("heart.fill", "Heart"),
        ("eye.fill", "Eye"), ("drop.fill", "Drop"), ("bandage.fill", "Bandage"),
        ("thermometer.medium", "Temperature"), ("moon.fill", "Moon"), ("sun.max.fill", "Sun"),
        ("car.fill", "Car"), ("fuelpump.fill", "Fuel"), ("wrench.fill", "Wrench"),
        ("house.fill", "Home"), ("fan.fill", "Fan"), ("washer.fill", "Laundry"),
        ("shower.fill", "Shower"), ("sparkles", "Cleaning"), ("trash.fill", "Trash"),
        ("leaf.fill", "Leaf"), ("pawprint.fill", "Pet"), ("flame.fill", "Flame"),
        ("cup.and.saucer.fill", "Coffee"), ("fork.knife", "Food"), ("dumbbell.fill", "Exercise"),
        ("figure.walk", "Walking"), ("book.fill", "Reading"), ("scissors", "Scissors"),
        ("phone.fill", "Phone"), ("airplane", "Travel"), ("calendar", "Calendar"),
        ("clock.fill", "Clock"), ("star.fill", "Star"), ("checkmark.circle.fill", "Checkmark")
    ]
}

struct SymbolBrowser: View {
    @Binding var symbol: TaskSymbol
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    static let names: [String] = {
        guard let url = Bundle.main.url(forResource: "Symbols", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.split(separator: "\n").map(String.init)
    }()

    private var matches: [String] {
        let words = query.lowercased().split(whereSeparator: { $0 == "." || $0.isWhitespace })
        if words.isEmpty { return Self.names }
        return Self.names.filter { name in words.allSatisfy { name.contains($0) } }
    }

    var body: some View {
        let results = matches
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 52))], spacing: 12) {
                ForEach(results, id: \.self) { name in
                    Button {
                        symbol.name = name
                        dismiss()
                    } label: {
                        Image(systemName: name)
                            .resizable().scaledToFit()
                            .frame(width: 28, height: 28)
                            .foregroundStyle(symbol.color)
                            .frame(width: 52, height: 52)
                            .background(symbol.name == name ? symbol.color.opacity(0.2) : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 12))
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(name.replacingOccurrences(of: ".", with: " "))
                    .accessibilityAddTraits(symbol.name == name ? .isSelected : [])
                }
            }
            .padding()
        }
        .overlay {
            if results.isEmpty { ContentUnavailableView.search(text: query) }
        }
        .navigationTitle("Symbols")
        .searchable(text: $query, prompt: "Search by name, like pill or car")
        .scrollDismissesKeyboard(.immediately)
    }
}
