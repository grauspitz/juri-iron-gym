import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

struct TrainingPlanControls: View {
    @Environment(\.trainingModeUI) private var trainingModeUI
    @EnvironmentObject private var store: TrainingStore
    @AppStorage("trainingPlanTarget") private var target = 10
    @State private var confirmingEnd = false
    @State private var confirmingClear = false
    @State private var editingPlan = false
    @State private var showStart = false
    @State private var draftReps = 10
    @State private var draftActions: [TrainingPlanAction] = []
    @Binding var note: String
    @Binding var reps: Int
    var compact = false
    var prominentStart = false
    var startInScreen: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let plan = store.activePlan {
                HStack {
                    Text(compact ? "已完成 \(store.planProgressCount)/目标 \(plan.target) 组" : "训练计划  \(store.planProgressCount) / \(plan.target) 组")
                        .lineLimit(1).minimumScaleFactor(0.7)
                    if compact {
                        Button("结束训练") { TrainingSound.tap(); TrainingFeedback.adjustHaptic(); confirmingEnd = true }
                            .buttonStyle(ConsoleHeaderButtonStyle())
                    } else {
                        Spacer()
                        Button("结束训练") { TrainingSound.tap(); confirmingEnd = true }
                    }
                }
                if let actions = plan.actions {
                    if compact, let action = store.plannedAction(for: note) {
                        Text(planActionSummary(action))
                            .font(.caption).lineLimit(1)
                    } else if !compact {
                        ForEach(actions) { action in
                            Text(planActionSummary(action))
                                .font(.caption).lineLimit(1)
                        }
                    }
                }
                if store.planIsComplete {
                    Text("已完成 · 可继续记录训练").font(.caption).foregroundStyle(.green)
                }
                HStack {
                    Button("编辑计划") {
                        draftReps = reps
                        draftActions = plan.actions ?? []
                        editingPlan = true
                        showStart = true
                    }.disabled(plan.actions == nil)
                    Button("清空计划", role: .destructive) { confirmingClear = true }
                }.font(.caption)
            } else {
                let todayCount = store.sets.filter { Calendar.current.isDateInToday($0.date) }.count
                Text(todayCount > 0 ? "暂无进行中的计划 · 今日已记录 \(todayCount) 组" : "暂无进行中的计划")
                    .font(compact ? .caption : .subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                startButton
                    .frame(maxWidth: prominentStart ? .infinity : nil)
                    .buttonStyle(TrainingActionStyle(kind: prominentStart ? .primary : .secondary))
            }
        }
        .sheet(isPresented: Binding(get: { showStart && !trainingModeUI }, set: { showStart = $0 })) {
            planEditorForm.presentationDetents(compact ? [.fraction(0.5)] : [.large])
        }
        .fullScreenCover(isPresented: Binding(get: { showStart && trainingModeUI }, set: { showStart = $0 })) {
            planEditorForm
        }
        .onChange(of: target) { _ in TrainingSound.adjust() }
        .alert("结束本次训练？", isPresented: $confirmingEnd) {
            Button("结束训练", role: .destructive) { TrainingSound.confirm(); if compact { TrainingFeedback.confirmHaptic() }; store.finishTraining() }
            Button("继续训练", role: .cancel) {}
        } message: { Text("已记录的训练数据会保留。") }
        .alert("清空当前计划？", isPresented: $confirmingClear) {
            Button("清空计划", role: .destructive) { store.finishTraining() }
            Button("取消", role: .cancel) {}
        } message: { Text("当前训练将结束，已记录的训练数据和历史计划会保留。") }
    }
    private var planEditorForm: some View {
            TrainingPlanEntryForm(actions: $draftActions, defaultReps: draftReps, editing: editingPlan) {
                guard let first = draftActions.first else { return }
                target = first.target
                draftActions.forEach { store.rememberCustomAction($0.name) }
                if editingPlan, var plan = store.activePlan {
                    plan.actions = draftActions
                    plan.target = draftActions.reduce(0) { $0 + $1.target }
                    store.activePlan = plan
                } else {
                    note = first.name
                    reps = first.reps ?? draftReps
                    store.activePlan = TrainingPlan(target: draftActions.reduce(0) { $0 + $1.target }, startedAt: Date(), actions: draftActions)
                }
                showStart = false
                TrainingSound.confirm()
            }
    }
    private func planActionSummary(_ action: TrainingPlanAction) -> String {
        let weight = action.weightKg.map { " · 目标 \($0.formattedWeight) kg" } ?? ""
        let group = action.groupType.map { " · \($0.rawValue)" } ?? ""
        return "\(action.name)\(group)：\(store.completedCount(for: action))/\(action.target) 组\(weight)"
    }
    private var startButton: some View {
        Button("开始训练") {
            TrainingSound.tap()
            if compact { TrainingFeedback.adjustHaptic() }
            if let startInScreen = startInScreen { startInScreen(); return }
            draftReps = reps
            draftActions = [TrainingPlanAction(name: note, target: target, reps: reps)]
            editingPlan = false
            showStart = true
        }
        .lineLimit(1).minimumScaleFactor(0.7)
    }
}

struct TrainingModalLayout<Content: View>: View {
    let title: String
    let confirmTitle: String
    let confirmDisabled: Bool
    let cancel: () -> Void
    let confirm: () -> Void
    let content: Content

    init(title: String, confirmTitle: String, confirmDisabled: Bool = false,
         cancel: @escaping () -> Void, confirm: @escaping () -> Void,
         @ViewBuilder content: () -> Content) {
        self.title = title
        self.confirmTitle = confirmTitle
        self.confirmDisabled = confirmDisabled
        self.cancel = cancel
        self.confirm = confirm
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Button("取消", action: cancel)
                    .buttonStyle(TrainingModalHeaderButtonStyle())
                    .fixedSize()
                Spacer(minLength: 0)
                Text(title).font(.headline).foregroundStyle(.black)
                    .lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                Button(confirmTitle, action: confirm)
                    .buttonStyle(TrainingModalHeaderButtonStyle(confirm: true))
                    .disabled(confirmDisabled)
                    .fixedSize()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(minHeight: 60)
            .layoutPriority(1)
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(UIColor.systemGroupedBackground))
        .preferredColorScheme(.light)
    }
}

struct TrainingModalHeaderButtonStyle: ButtonStyle {
    var confirm = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(confirm ? .white : .primary)
                .padding(.horizontal, 15)
                .frame(minWidth: 64, minHeight: 44)
                .background(confirm ? TrainingTheme.accent : Color.white, in: Capsule())
                .overlay(Capsule().stroke(Color.black.opacity(confirm ? 0 : 0.06), lineWidth: 1))
                .shadow(color: .black.opacity(isEnabled ? 0.07 : 0), radius: 4, y: 2)
                .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
    }
}

struct TrainingPlanEntryForm: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: TrainingStore
    @Binding var actions: [TrainingPlanAction]
    let defaultReps: Int
    var folded = false
    var cancel: (() -> Void)? = nil
    var editing = false
    let confirm: () -> Void
    @State private var selections: [UUID: [UUID: Int]] = [:]
    @State private var weightInputs: [UUID: String] = [:]
    @FocusState private var focusedWeight: UUID?
    @State private var weightMessage: String?
    @State private var actionToRemove: UUID?
    @State private var historyToUse: TrainingPlan?
    @State private var expandedAction: UUID?
    @State private var collapsedActions: Set<UUID> = []
    @State private var selectedHistoryTitle: String?
    @State private var draggedAction: UUID?

    private var valid: Bool {
        let names = actions.map { TrainingStore.actionKey($0.name) }
        return !names.isEmpty && names.allSatisfy { !$0.isEmpty } && !hasUncorrectedWeight
    }

    private var hasUncorrectedWeight: Bool {
        actions.contains { action in
            guard let input = weightInputs[action.id] else { return false }
            return input != (action.weightKg ?? store.total).formattedWeight
        }
    }

    var body: some View {
        Group {
            if folded { foldedBody } else { normalBody }
        }
            .onAppear {
                collapsedActions = Set(actions.map(\.id))
                expandedAction = nil
                for index in actions.indices where actions[index].weightKg == nil {
                    actions[index].weightKg = store.total
                    selections[actions[index].id] = store.selected
                    if !editing { applyRecordedWeight(for: actions[index].id, name: actions[index].name) }
                }
                if !editing {
                    for index in actions.indices where actions[index].groupType == nil {
                        actions[index].groupType = .working
                    }
                }
            }
            .alert("无法调整目标重量", isPresented: Binding(get: { weightMessage != nil }, set: { if !$0 { weightMessage = nil } })) {
                Button("好", role: .cancel) { weightMessage = nil }
            } message: { Text(weightMessage ?? "") }
            .alert("移除此动作？", isPresented: Binding(get: { actionToRemove != nil }, set: { if !$0 { actionToRemove = nil } })) {
                Button("移除", role: .destructive) {
                    if let id = actionToRemove {
                        logPlanReorder(event: "delete_confirmed", before: id.uuidString)
                        actions.removeAll { $0.id == id }
                        selections.removeValue(forKey: id)
                        weightInputs.removeValue(forKey: id)
                        collapsedActions.remove(id)
                    }
                    actionToRemove = nil
                }
                Button("取消", role: .cancel) {
                    logPlanReorder(event: "delete_cancelled", before: actionToRemove?.uuidString ?? "")
                    actionToRemove = nil
                }
            } message: { Text("此动作将从当前计划中移除。") }
            .alert("使用历史计划？", isPresented: Binding(get: { historyToUse != nil }, set: { if !$0 { historyToUse = nil } })) {
                Button("替换当前内容") {
                    if let plan = historyToUse {
                        selectedHistoryTitle = historyTitle(plan)
                        actions = (plan.actions ?? []).map { action in
                            var copy = action
                            copy.id = UUID()
                            if copy.groupType == nil { copy.groupType = .working }
                            return copy
                        }
                        selections.removeAll()
                        weightInputs.removeAll()
                        expandedAction = nil
                        collapsedActions = Set(actions.map(\.id))
                    }
                    historyToUse = nil
                }
                Button("取消", role: .cancel) { historyToUse = nil }
            } message: { Text("当前正在编辑的计划内容将被历史计划替换。") }
    }

    private var normalBody: some View {
        NavigationStack {
        VStack(spacing: 0) {
            HStack {
                Text("训练计划")
                    .font(.title2.bold())
                Spacer()
                if !editing && !store.planHistory.isEmpty {
                    Menu {
                        ForEach(store.planHistory, id: \.id) { plan in
                            Button(historyTitle(plan)) { historyToUse = plan }
                        }
                    } label: {
                        Label("历史计划复用", systemImage: "clock.arrow.circlepath")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 12).frame(minHeight: 44)
                            .background(Color.white, in: Capsule())
                    }
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
            Form {
                ForEach($actions) { $item in
                    VStack(alignment: .leading, spacing: 14) {
                        if !collapsedActions.contains(item.id) {
                            HStack(spacing: 10) {
                            Text("\((actions.firstIndex { $0.id == item.id } ?? 0) + 1).")
                                .font(.headline).foregroundColor(.primary)
                            TextField("选择或输入动作", text: Binding(
                                get: { item.name },
                                set: { name in
                                    item.name = name
                                    if !editing { applyRecordedWeight(for: item.id, name: name) }
                                }
                            )).foregroundColor(.black)
                                .disabled(editing && store.completedCount(for: item) > 0)
                                Button { collapsedActions.insert(item.id) } label: {
                                    Image(systemName: "chevron.up").frame(width: 40, height: 44).contentShape(Rectangle())
                                }.buttonStyle(.plain).foregroundColor(.secondary).accessibilityLabel("收起动作")
                            }
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack {
                                    ForEach(TrainingStore.standardActions + store.customActions, id: \.self) { name in
                                        Button(name) {
                                            item.name = name
                                            if !editing { applyRecordedWeight(for: item.id, name: name) }
                                        }
                                            .buttonStyle(TrainingTagStyle(selected: item.name == name))
                                            .disabled(editing && store.completedCount(for: item) > 0)
                                    }
                                }
                            }
                            Picker("组别", selection: Binding(
                                get: { item.groupType ?? .working },
                                set: { item.groupType = $0 }
                            )) {
                                ForEach(TrainingGroupType.allCases) { type in
                                    Text(type.rawValue).tag(type)
                                }
                            }.pickerStyle(.segmented).frame(minHeight: 44)
                            Stepper("目标组数：\(item.target) 组", value: $item.target, in: 1...999)
                                .foregroundColor(.black).frame(minHeight: 48)
                            Stepper("每组次数：\(item.reps ?? defaultReps) 次", value: Binding(
                                get: { item.reps ?? defaultReps },
                                set: { item.reps = $0 }
                            ), in: 1...999).foregroundColor(.black).frame(minHeight: 48)
                            Stepper {
                                HStack(spacing: 2) {
                                    Text("目标重量：")
                                    TextField("重量", text: Binding(
                                        get: { weightInputs[item.id] ?? (item.weightKg ?? store.total).formattedWeight },
                                        set: { weightInputs[item.id] = $0 }
                                    ))
                                    .keyboardType(.decimalPad)
                                    .focused($focusedWeight, equals: item.id)
                                    .frame(minWidth: 55, maxWidth: 85)
                                    .accessibilityLabel("目标重量，千克")
                                    Text("kg")
                                }
                            } onIncrement: {
                                adjustWeight(for: item.id, increase: true)
                            } onDecrement: {
                                adjustWeight(for: item.id, increase: false)
                            }.foregroundColor(.black).frame(minHeight: 48)
                            Button("库存矫正") { correctWeight(for: item.id) }
                            if let input = weightInputs[item.id], input != (item.weightKg ?? store.total).formattedWeight {
                                Text("输入后请点击库存矫正，再保存计划。")
                                    .font(.footnote).foregroundColor(.secondary)
                            }
                        } else {
                            HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("\((actions.firstIndex { $0.id == item.id } ?? 0) + 1). \(item.name.isEmpty ? "未填写动作" : item.name)")
                                            .font(.headline).foregroundColor(.primary)
                                        Text("\((item.groupType ?? .working).rawValue) · \(item.target) 组 × \(item.reps ?? defaultReps) 次 · \((item.weightKg ?? store.total).formattedWeight) kg")
                                            .font(.footnote)
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Button { collapsedActions.remove(item.id) } label: {
                                        Image(systemName: "chevron.down").frame(width: 40, height: 44).contentShape(Rectangle())
                                    }.buttonStyle(.plain).foregroundColor(.secondary).accessibilityLabel("展开动作")
                            }
                            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                        }
                    }
                    .padding(.leading, actions.count > 1 ? 36 : 0)
                    .overlay(alignment: .leading) {
                        if actions.count > 1 && !(editing && store.completedCount(for: item) > 0) {
                            Button {
                                logPlanReorder(event: "delete_button_tapped", before: item.id.uuidString)
                                actionToRemove = item.id
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .font(.system(size: 20))
                                    .foregroundColor(TrainingTheme.accent.opacity(0.75))
                                    .frame(width: 36, height: 44).contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityLabel("删除动作")
                        }
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        if actions.count > 1 && !(editing && store.completedCount(for: item) > 0) {
                            Button(role: .destructive) {
                                logPlanReorder(event: "swipe_delete_tapped", before: item.id.uuidString)
                                actionToRemove = item.id
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                    }
                }
                .onMove { offsets, destination in
                    let before = actions.map { "\($0.id.uuidString):\($0.name)" }.joined(separator: " | ")
                    actions.move(fromOffsets: offsets, toOffset: destination)
                    logPlanReorder(event: "move", source: offsets.map(String.init).joined(separator: ","), destination: destination, before: before)
                }
                if !valid {
                    Text(hasUncorrectedWeight ? "输入重量后，请点击库存矫正。" : "请填写每个动作。")
                        .foregroundColor(.secondary)
                }
                if editing {
                    Text("已记录的动作不能改名或移除，以保留进度；修改目标组数会改变完成进度。")
                        .font(.footnote).foregroundColor(.secondary)
                }
            }
            .buttonStyle(TrainingModalButtonStyle())
            .tint(TrainingTheme.accent)
            .environment(\.editMode, .constant(.active))
            .onAppear { logPlanReorder(event: "list_appeared") }
        }
        .background(Color(UIColor.systemGroupedBackground))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button { if let cancel = cancel { cancel() } else { dismiss() } } label: {
                    Label("取消", systemImage: "xmark")
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(action: confirm) {
                    Label(editing ? "保存" : "开始训练", systemImage: editing ? "checkmark" : "play.fill")
                }.disabled(!valid)
            }
            ToolbarItem(placement: .bottomBar) {
                Button {
                    let action = TrainingPlanAction(name: "", target: 1, reps: defaultReps, weightKg: store.total, groupType: .working)
                    selections[action.id] = store.selected
                    actions.append(action)
                } label: {
                    Label("添加动作", systemImage: "plus")
                }
                .disabled(actions.count >= 20)
            }
        }
        .tint(TrainingTheme.accent)
        .preferredColorScheme(.light)
        }
    }

    private func logPlanReorder(event: String, source: String = "", destination: Int = -1, before: String = "") {
        let payload: [String: Any] = [
            "plan_reorder_event": event,
            "editing": editing,
            "action_count": actions.count,
            "source_indices": source,
            "destination_index": destination,
            "before": before,
            "after": actions.map { "\($0.id.uuidString):\($0.name)" }.joined(separator: " | ")
        ]
        if let data = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]),
           let line = String(data: data, encoding: .utf8) {
            print(line)
        }
    }

    private var foldedBody: some View {
        VStack(spacing: 0) {
            HStack {
                Button("取消") { if let cancel = cancel { cancel() } else { dismiss() } }
                    .frame(minWidth: 60, minHeight: 44).contentShape(Rectangle())
                Spacer()
                Text("制定训练计划").font(.system(size: 19, weight: .heavy))
                Spacer()
                Color.clear.frame(width: 60, height: 44).allowsHitTesting(false)
            }.padding(.horizontal, 12)
            List {
                    if !store.planHistory.isEmpty {
                        Menu {
                            ForEach(store.planHistory, id: \.id) { plan in
                                Button(historyTitle(plan)) { historyToUse = plan }
                            }
                        } label: {
                            HStack {
                                Label("复用历史计划", systemImage: "clock.arrow.circlepath")
                                Spacer()
                                Text(selectedHistoryTitle ?? "选择计划").lineLimit(1).foregroundColor(.white.opacity(0.7))
                                Image(systemName: "chevron.right")
                            }.font(.system(size: 14, weight: .semibold)).padding(10).frame(minHeight: 44)
                                .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 9))
                                .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.red.opacity(0.7)))
                        }
                        .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 12))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                    ForEach($actions) { $item in
                        VStack(alignment: .leading, spacing: 7) {
                            foldedActionHeader(item)
                            if expandedAction == item.id {
                                TextField("选择或输入动作", text: Binding(get: { item.name }, set: { name in
                                    item.name = name
                                    if !editing { applyRecordedWeight(for: item.id, name: name) }
                                })).textFieldStyle(.roundedBorder).foregroundColor(.black)
                                    .environment(\.colorScheme, .light)
                                    .disabled(editing && store.completedCount(for: item) > 0)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 6) {
                                        ForEach(TrainingStore.standardActions + store.customActions, id: \.self) { name in
                                            Button(name) {
                                                item.name = name
                                                if !editing { applyRecordedWeight(for: item.id, name: name) }
                                            }
                                            .padding(.horizontal, 12).frame(minHeight: 40)
                                            .background(item.name == name ? Color.purple : Color.white.opacity(0.12), in: Capsule())
                                            .disabled(editing && store.completedCount(for: item) > 0)
                                        }
                                    }
                                }
                                Picker("组别", selection: Binding(get: { item.groupType ?? .working }, set: { item.groupType = $0 })) {
                                    ForEach(TrainingGroupType.allCases) { type in Text(type.rawValue).tag(type) }
                                }.pickerStyle(.segmented)
                                numberRow("组数", value: $item.target, unit: "组")
                                numberRow("每组次数", value: Binding(get: { item.reps ?? defaultReps }, set: { item.reps = $0 }), unit: "次")
                                HStack {
                                    Text("目标重量")
                                    Spacer()
                                    Button { adjustWeight(for: item.id, increase: false) } label: { Image(systemName: "minus").frame(width: 44, height: 44).contentShape(Rectangle()) }
                                    TextField("重量", text: Binding(get: { weightInputs[item.id] ?? (item.weightKg ?? store.total).formattedWeight }, set: { weightInputs[item.id] = $0 }))
                                        .keyboardType(.decimalPad).focused($focusedWeight, equals: item.id)
                                        .multilineTextAlignment(.center).frame(width: 70).accessibilityLabel("目标重量，千克")
                                    Text("kg").font(.caption)
                                    Button { adjustWeight(for: item.id, increase: true) } label: { Image(systemName: "plus").frame(width: 44, height: 44).contentShape(Rectangle()) }
                                }
                                HStack {
                                    Button("使用当前重量") {
                                        item.weightKg = store.total
                                        selections[item.id] = store.selected
                                        weightInputs[item.id] = store.total.formattedWeight
                                        focusedWeight = nil
                                    }
                                    Spacer()
                                    Button("库存矫正") { correctWeight(for: item.id) }
                                }.font(.system(size: 13, weight: .semibold)).foregroundColor(.purple).frame(minHeight: 36)
                                if let input = weightInputs[item.id], input != (item.weightKg ?? store.total).formattedWeight {
                                    Text("输入后请点击库存矫正，再开始训练。") .font(.caption).foregroundColor(.orange)
                                }
                            }
                        }
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.red.opacity(0.75)))
                        .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 12))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .onDrop(of: [UTType.text], delegate: PlanActionDropDelegate(target: item.id, actions: $actions, draggedAction: $draggedAction))
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            if actions.count > 1 && !(editing && store.completedCount(for: item) > 0) {
                                Button(role: .destructive) { actionToRemove = item.id } label: {
                                    Label("删除", systemImage: "trash")
                                }
                            }
                        }
                    }
                    Button {
                        let action = TrainingPlanAction(name: "", target: 1, reps: defaultReps, weightKg: store.total, groupType: .working)
                        selections[action.id] = store.selected
                        actions.append(action)
                        expandedAction = action.id
                    } label: {
                        Label("添加动作", systemImage: "plus").frame(maxWidth: .infinity, minHeight: 44)
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.purple, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                    }
                    .disabled(actions.count >= 20)
                    .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 12))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    if !valid {
                        Text(hasUncorrectedWeight ? "输入重量后，请点击库存矫正。" : "请填写每个动作。")
                            .font(.caption).foregroundColor(.orange)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .padding(.horizontal, 12)
            .environment(\.colorScheme, .dark)
            Button(action: confirm) {
                Text(editing ? "保存" : "开始训练").font(.system(size: 16, weight: .heavy))
                    .frame(maxWidth: 160, minHeight: 44)
                    .background(LinearGradient(colors: [.purple, Color.purple.opacity(0.55)], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 10))
            }.disabled(!valid).opacity(valid ? 1 : 0.5).padding(.horizontal, 12).padding(.bottom, 10)
        }
        .foregroundColor(.white).buttonStyle(.plain).tint(.purple)
        .background(Color(red: 0.07, green: 0.05, blue: 0.08))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.red.opacity(0.8), lineWidth: 1.5).padding(3).allowsHitTesting(false))
    }

    private func numberRow(_ title: String, value: Binding<Int>, unit: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Button { value.wrappedValue = max(1, value.wrappedValue - 1) } label: { Image(systemName: "minus").frame(width: 44, height: 44).contentShape(Rectangle()) }
            TextField(title, value: value, formatter: NumberFormatter())
                .keyboardType(.numberPad).multilineTextAlignment(.center).frame(width: 45)
                .onChange(of: value.wrappedValue) { newValue in
                    if newValue < 1 || newValue > 999 { value.wrappedValue = min(999, max(1, newValue)) }
                }
            Text(unit).font(.caption)
            Button { value.wrappedValue = min(999, value.wrappedValue + 1) } label: { Image(systemName: "plus").frame(width: 44, height: 44).contentShape(Rectangle()) }
        }
    }

    private func foldedActionHeader(_ item: TrainingPlanAction) -> some View {
        HStack(spacing: 10) {
            dragHandle(item, color: .white.opacity(0.65))
            VStack(alignment: .leading, spacing: 3) {
                Text("动作 \((actions.firstIndex { $0.id == item.id } ?? 0)  + 1)  \(item.name)")
                    .font(.system(size: 15, weight: .bold))
                if expandedAction != item.id {
                    Text("\((item.groupType ?? .working).rawValue) · \(item.target) 组 × \(item.reps ?? defaultReps) 次 · \((item.weightKg ?? store.total).formattedWeight) kg")
                        .font(.system(size: 12)).foregroundColor(.white.opacity(0.7)).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            Button {
                expandedAction = expandedAction == item.id ? nil : item.id
            } label: {
                Image(systemName: expandedAction != item.id ? "chevron.down" : "chevron.up")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }.buttonStyle(.plain)
                .accessibilityLabel(expandedAction == item.id ? "收起动作" : "展开动作")
            if actions.count > 1 && !(editing && store.completedCount(for: item) > 0) {
                Button {
                    actionToRemove = item.id
                } label: {
                    Image(systemName: "trash")
                        .foregroundColor(.red)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("删除动作 \((actions.firstIndex { $0.id == item.id } ?? 0) + 1)")
            }
        }
    }

    private func dragHandle(_ item: TrainingPlanAction, color: Color) -> some View {
        Image(systemName: "line.3.horizontal")
            .font(.system(size: 18, weight: .medium))
            .foregroundColor(color.opacity(actions.count > 1 ? 1 : 0.35))
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
            .onDrag {
                draggedAction = item.id
                return NSItemProvider(object: item.id.uuidString as NSString)
            }
            .accessibilityLabel("拖动调整动作顺序")
    }

    private func applyRecordedWeight(for id: UUID, name: String) {
        guard let index = actions.firstIndex(where: { $0.id == id }),
              let best = store.actionSets(name).max(by: TrainingStore.isLowerRecord) else { return }
        actions[index].weightKg = best.weight
        selections.removeValue(forKey: id)
        weightInputs.removeValue(forKey: id)
    }

    private func historyTitle(_ plan: TrainingPlan) -> String {
        let date = plan.startedAt?.formatted(date: .abbreviated, time: .shortened) ?? "未记录时间"
        let names = (plan.actions ?? []).map { $0.name }.joined(separator: "、")
        return "\(date) · \(names)"
    }

    private func adjustWeight(for id: UUID, increase: Bool) {
        guard let index = actions.firstIndex(where: { $0.id == id }) else { return }
        if let input = weightInputs[id], input != (actions[index].weightKg ?? store.total).formattedWeight {
            focusedWeight = nil
            weightMessage = "请先点击库存矫正，再使用加减调重。"
            return
        }
        let result: WeightStepResult
        if let current = selections[id] {
            result = WeightStepCalculator.calculate(plates: store.plates, selected: current, barWeight: store.barWeight, increase: increase)
        } else {
            result = WeightStepCalculator.calculate(plates: store.plates, targetKg: actions[index].weightKg ?? store.total, barWeight: store.barWeight, increase: increase)
        }
        switch result {
        case .selection(let selection):
            applyWeight(selection, at: index)
        case .unavailable:
            weightMessage = "当前库存没有更\(increase ? "重" : "轻")的配重方案。"
        case .tooManyCombinations:
            weightMessage = "库存组合过多，请减少规格或库存数量后重试。"
        }
    }

    private func correctWeight(for id: UUID) {
        guard let index = actions.firstIndex(where: { $0.id == id }) else { return }
        let input = weightInputs[id] ?? (actions[index].weightKg ?? store.total).formattedWeight
        focusedWeight = nil
        guard let value = Double(input.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")), value.isFinite, value >= 0 else {
            weightMessage = "请输入有效的目标重量。"
            return
        }
        switch WeightStepCalculator.nearestSelection(plates: store.plates, targetKg: value, barWeight: store.barWeight) {
        case .selection(let selection):
            applyWeight(selection, at: index)
        case .unavailable:
            weightMessage = "无法根据当前库存计算配重。"
        case .tooManyCombinations:
            weightMessage = "库存组合过多，请减少规格或库存数量后重试。"
        }
    }

    private func applyWeight(_ selection: [UUID: Int], at index: Int) {
        let id = actions[index].id
        let weight = store.barWeight + store.plates.reduce(0) {
            $0 + $1.kilograms * Double(selection[$1.id, default: 0]) * 2
        }
        selections[id] = selection
        actions[index].weightKg = weight
        weightInputs[id] = weight.formattedWeight
        TrainingSound.adjust()
    }
}

private struct PlanActionDropDelegate: DropDelegate {
    let target: UUID
    @Binding var actions: [TrainingPlanAction]
    @Binding var draggedAction: UUID?

    func dropEntered(info: DropInfo) {
        guard let dragged = draggedAction, dragged != target,
              let from = actions.firstIndex(where: { $0.id == dragged }),
              let to = actions.firstIndex(where: { $0.id == target }) else { return }
        withAnimation { actions.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to) }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
        draggedAction = nil
        return true
    }
}

struct TrainingEntryForm: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: TrainingStore
    let title: String
    @Binding var action: String
    @Binding var reps: Int
    var target: Binding<Int>? = nil
    var folded = false
    var cancel: (() -> Void)? = nil
    let confirm: () -> Void

    var body: some View {
        if folded {
            FoldedRecordForm(action: $action, reps: $reps, cancel: { if let cancel = cancel { cancel() } else { dismiss() } }, confirm: confirm)
        } else {
        TrainingModalLayout(title: title, confirmTitle: title,
                            confirmDisabled: action.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                            cancel: { if let cancel = cancel { cancel() } else { dismiss() } }, confirm: confirm) {
            Form {
                Section {
                    TextField("选择或输入动作", text: $action)
                        .foregroundColor(.black)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(Array(NSOrderedSet(array: (store.activePlan?.actions?.map { $0.name } ?? []) + TrainingStore.standardActions + store.customActions)) as? [String] ?? [], id: \.self) { name in
                                Button(name) {
                                    action = name
                                    if let plannedReps = store.plannedAction(for: name)?.reps {
                                        reps = plannedReps
                                    }
                                }
                                    .buttonStyle(TrainingTagStyle(selected: action == name))
                            }
                        }
                    }
                } header: {
                    Text("动作").foregroundColor(.black.opacity(0.7))
                }
                Section {
                    if let planned = store.plannedAction(for: action) {
                        let group = planned.groupType.map { " · \($0.rawValue)" } ?? ""
                        let weight = planned.weightKg.map { " · 目标 \($0.formattedWeight) kg" } ?? ""
                        Text("计划\(group)\(weight) · 当前配重 \(store.total.formattedWeight) kg")
                            .font(.footnote).foregroundColor(.secondary)
                    }
                    if let target = target {
                        Stepper("目标组数：\(target.wrappedValue) 组", value: target, in: 1...999)
                            .foregroundColor(.black)
                    }
                    Stepper("每组次数：\(reps) 次", value: $reps, in: 1...999)
                        .foregroundColor(.black)
                } header: {
                    Text("训练设置").foregroundColor(.black.opacity(0.7))
                }
            }
            .foregroundStyle(.primary)
            .buttonStyle(TrainingModalButtonStyle())
            .tint(TrainingTheme.accent)
        }
        }
    }
}

struct TrainingCalendar: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Binding var selectedDate: Date
    let sets: [TrainingSet]
    var compact = false
    var dayHeight: CGFloat? = nil
    @State private var month = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: Date())) ?? Date()
    private let columns = Array(repeating: GridItem(.flexible()), count: 7)
    private var calendar: Calendar { Calendar.current }
    private var days: [Date?] {
        guard let interval = calendar.dateInterval(of: .month, for: month), let range = calendar.range(of: .day, in: .month, for: month) else { return [] }
        let weekday = calendar.component(.weekday, from: interval.start)
        let leading = (weekday - calendar.firstWeekday + 7) % 7
        return Array(repeating: nil, count: leading) + range.compactMap { calendar.date(byAdding: .day, value: $0 - 1, to: interval.start) }.map { Optional($0) }
    }
    private var weekdays: [String] {
        let symbols = calendar.shortWeekdaySymbols
        let start = calendar.firstWeekday - 1
        return Array(symbols[start...]) + Array(symbols[..<start])
    }

    var body: some View {
        VStack(spacing: compact ? 5 : 12) {
            HStack {
                Button { changeMonth(-1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44).contentShape(Rectangle()) }.accessibilityLabel("上个月")
                Spacer()
                Text(month.formatted(.dateTime.year().month(.wide))).font(.headline)
                Spacer()
                Button { changeMonth(1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44).contentShape(Rectangle()) }.accessibilityLabel("下个月")
            }
            LazyVGrid(columns: columns, spacing: compact ? 2 : 8) {
                ForEach(weekdays.indices, id: \.self) { index in Text(weekdays[index]).font(.caption).lineLimit(1).minimumScaleFactor(0.65).foregroundStyle(.secondary) }
                ForEach(days.indices, id: \.self) { index in
                    if let day = days[index] {
                        let types = trainingTypes(on: day)
                        let isSelected = calendar.isDate(selectedDate, inSameDayAs: day)
                        Button { selectedDate = day } label: {
                            VStack(spacing: 2) {
                                VStack(spacing: 1) {
                                    if isSelected && (!compact || dayHeight != nil) {
                                        let avatarSize: CGFloat = dayHeight.map { min(52, max(20, $0 - 35)) } ?? (horizontalSizeClass == .regular ? 52 : 34)
                                        Image(types.isEmpty ? "CalendarRestDay" : "CalendarTrainingDay")
                                            .resizable().scaledToFit()
                                            .frame(width: avatarSize, height: avatarSize)
                                            .scaleEffect(types.isEmpty ? 1.1 : 1)
                                            .accessibilityHidden(true)
                                    } else if !compact && horizontalSizeClass == .compact {
                                        // 小屏所有日期预留头像高度，切换日期时不改变周行高度。
                                        Color.clear.frame(width: 34, height: 34)
                                            .accessibilityHidden(true)
                                    }
                                    Text("\(calendar.component(.day, from: day))")
                                        .font(.body).lineLimit(1).minimumScaleFactor(0.65)
                                        .foregroundStyle(isSelected ? TrainingTheme.accent : Color.primary)
                                }
                                .frame(maxWidth: .infinity, minHeight: compact ? 24 : 34)
                                Text(types.joined(separator: "、"))
                                    .font(.system(size: 9))
                                    .foregroundStyle(TrainingTheme.accent)
                                    .lineLimit(2).minimumScaleFactor(0.7)
                                    .frame(maxWidth: .infinity, minHeight: compact ? 12 : 22, alignment: .top)
                            }.frame(maxWidth: .infinity, minHeight: max(44, dayHeight ?? 0)).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                        .accessibilityLabel("\(day.formatted(date: .abbreviated, time: .omitted))\(types.isEmpty ? "" : "，" + types.joined(separator: "、"))")
                    } else { Color.clear.frame(height: dayHeight ?? (compact ? 36 : 58)) }
                }
            }
        }.padding(.vertical, compact ? 2 : 8)
    }

    private func trainingTypes(on day: Date) -> [String] {
        var types: [String] = []
        for set in sets where calendar.isDate(set.date, inSameDayAs: day) {
            let note = (set.note ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let type = note.isEmpty ? "未分类" : note
            if !types.contains(type) { types.append(type) }
        }
        return types
    }

    private func changeMonth(_ offset: Int) {
        if let next = calendar.date(byAdding: .month, value: offset, to: month) { month = next }
    }
}

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct BackupSection: View {
    @EnvironmentObject private var store: TrainingStore
    @State private var document = BackupDocument(data: Data())
    @State private var exporting = false
    @State private var exportFilename = "蛛莉铁馆备份"
    @State private var importing = false
    @State private var pendingBackup: TrainingBackup?
    @State private var confirmRestore = false
    @State private var message: String?

    var body: some View {
        Section("数据备份") {
            Button("导出备份") {
                do {
                    let encoder = JSONEncoder()
                    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
                    document = BackupDocument(data: try encoder.encode(store.backup()))
                    exportFilename = "蛛莉铁馆备份"
                    exporting = true
                } catch { message = "无法生成备份，请重试。" }
            }
            Button("导出训练记录供 AI 分析") {
                do {
                    document = BackupDocument(data: try store.analysisExport())
                    exportFilename = "蛛莉铁馆训练记录"
                    exporting = true
                } catch { message = "无法生成训练记录，请重试。" }
            }
            Button("恢复备份") { importing = true }
            Text("备份包含规格、杆重、训练记录、训练时段、已关联的健康消耗、当前计划和历史计划。恢复会覆盖当前数据。") .font(.footnote).foregroundStyle(.secondary)
            Text("训练记录导出包含动作、重量、次数、时间和已关联的健康消耗，可提供给 AI 分析，不可用于恢复备份。") .font(.footnote).foregroundStyle(.secondary)
        }
        .fileExporter(isPresented: $exporting, document: document, contentType: .json, defaultFilename: exportFilename) { result in
            if case .failure = result { message = "导出失败，请重试。" }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                let data = try Data(contentsOf: url)
                let backup = try JSONDecoder().decode(TrainingBackup.self, from: data)
                guard backup.isValid else { message = "备份内容无效或版本不受支持。"; return }
                pendingBackup = backup
                confirmRestore = true
            } catch { message = "无法读取备份，请选择有效的备份文件。" }
        }
        .alert("恢复备份？", isPresented: $confirmRestore) {
            Button("覆盖并恢复", role: .destructive) {
                if let backup = pendingBackup { store.restore(backup); pendingBackup = nil; message = "备份已恢复。" }
            }
            Button("取消", role: .cancel) { pendingBackup = nil }
        } message: { Text("将覆盖当前规格、杆重和全部训练记录。建议先导出当前数据。") }
        .alert("数据备份", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("好", role: .cancel) { message = nil }
        } message: { Text(message ?? "") }
    }
}

struct ProvisioningStatusSection: View {
    private let expiration = Self.profileExpiration()
    @AppStorage("expiryReminderEnabled") private var reminderEnabled = false
    @State private var reminderMessage: String?
    private let reminderID = "provisioning-expiration-reminder"

    var body: some View {
        Section("开发描述文件") {
            if let expiration = expiration {
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    let remaining = expiration.timeIntervalSince(context.date)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(remaining > 0 ? "剩余有效期" : "已到期").font(.headline)
                            Spacer()
                            if remaining > 0 {
                                let minutes = Int(ceil(remaining / 60))
                                Text("\(minutes / 1440) 天 \((minutes % 1440) / 60) 小时 \(minutes % 60) 分")
                                    .monospacedDigit().foregroundStyle(remaining <= 86400 ? .orange : .secondary)
                            }
                        }
                        Text("到期时间：\(expiration.formatted(date: .numeric, time: .shortened))")
                            .font(.subheadline).foregroundStyle(.secondary)
                        if remaining > 0 && remaining <= 86400 {
                            Text("即将到期，请连接 Xcode 重新安装。") .font(.footnote).foregroundStyle(.orange)
                        }
                    }.padding(.vertical, 3)
                }
                if reminderEnabled {
                    Button("关闭到期提醒") {
                        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [reminderID])
                        reminderEnabled = false
                        reminderMessage = "到期提醒已关闭。"
                    }
                } else {
                    Button("开启到期提醒") { Task { await enableReminder(for: expiration) } }
                }
                Text("开启后会在到期前 24 小时发送本机通知；重新安装后请打开应用更新提醒。") .font(.footnote).foregroundStyle(.secondary)
                Text("仅显示描述文件的到期时间，实际运行还受签名和设备设置影响。") .font(.footnote).foregroundStyle(.secondary)
            } else {
                Text("当前无法获取描述文件到期时间。") .foregroundStyle(.secondary)
                Text("模拟器或部分安装方式可能没有可读取的描述文件。") .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .task {
            if reminderEnabled {
                if let expiration = expiration { await scheduleReminder(for: expiration, showMessage: false) }
                else { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [reminderID]) }
            }
        }
        .alert("到期提醒", isPresented: Binding(get: { reminderMessage != nil }, set: { if !$0 { reminderMessage = nil } })) {
            Button("好", role: .cancel) { reminderMessage = nil }
        } message: { Text(reminderMessage ?? "") }
    }

    @MainActor
    private func enableReminder(for expiration: Date) async {
        guard expiration > Date() else { reminderMessage = "描述文件已到期，请先重新安装应用。"; return }
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
            guard granted else { reminderMessage = "通知权限未开启，请在 iPhone 设置中允许蛛莉铁馆发送通知。"; return }
            reminderEnabled = true
            await scheduleReminder(for: expiration, showMessage: true)
        } catch { reminderMessage = "无法开启通知，请稍后重试。" }
    }

    @MainActor
    private func scheduleReminder(for expiration: Date, showMessage: Bool) async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
            center.removePendingNotificationRequests(withIdentifiers: [reminderID])
            if showMessage { reminderMessage = "通知权限未开启，请在 iPhone 设置中允许蛛莉铁馆发送通知。" }
            return
        }
        guard expiration > Date() else {
            center.removePendingNotificationRequests(withIdentifiers: [reminderID])
            if showMessage { reminderMessage = "描述文件已到期，请先重新安装应用。" }
            return
        }
        let content = UNMutableNotificationContent()
        content.title = "蛛莉铁馆即将到期"
        content.body = "开发描述文件即将到期，请连接 Xcode 重新安装。"
        content.sound = .default
        let reminderDate = expiration.addingTimeInterval(-86400)
        let delay = max(2, reminderDate.timeIntervalSinceNow)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
        do {
            try await center.add(UNNotificationRequest(identifier: reminderID, content: content, trigger: trigger))
            if showMessage { reminderMessage = delay <= 2 ? "已开启提醒，描述文件将在 24 小时内到期。" : "已开启提醒，将在到期前 24 小时通知你。" }
        } catch { reminderEnabled = false; reminderMessage = "提醒设置失败，请稍后重试。" }
    }

    private static func profileExpiration() -> Date? {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url),
              let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
              let plist = try? PropertyListSerialization.propertyList(from: data.subdata(in: start.lowerBound..<end.upperBound), options: [], format: nil),
              let values = plist as? [String: Any] else { return nil }
        return values["ExpirationDate"] as? Date
    }
}

// iPhone Duo 内屏优先：根据可用空间排列日历与记录，折痕区域不放置操作。
struct InnerCalendarPage: View {
    @Environment(\.trainingModeUI) private var trainingModeUI
    @EnvironmentObject private var store: TrainingStore
    @Binding var selectedDate: Date
    @State private var editingSet: TrainingSet?
    @State private var selectedRecordID: UUID?
    @State private var deletingSet: TrainingSet?

    private var daySets: [TrainingSet] {
        store.sets.filter { Calendar.current.isDate($0.date, inSameDayAs: selectedDate) }
            .sorted { $0.date > $1.date }
    }

    var body: some View {
        GeometryReader { geometry in
            if geometry.size.width >= geometry.size.height {
                let fold = division(in: geometry)
                let gap: CGFloat = fold?.width ?? 12
                let left = fold.map { max(0, $0.minX - 12) } ?? max(0, (geometry.size.width - 36) / 2)
                let right = fold.map { max(0, geometry.size.width - $0.maxX - 12) } ?? left
                let height = max(0, geometry.size.height - 24)
                HStack(alignment: .top, spacing: 0) {
                    calendar(height: height).frame(width: left)
                    Color.clear.frame(width: gap)
                    records.frame(width: right, height: height)
                }.padding(12)
            } else {
                let availableHeight = max(0, geometry.size.height - 36)
                let calendarHeight = availableHeight * 0.56
                VStack(spacing: 12) {
                    calendar(height: calendarHeight)
                    records.frame(height: availableHeight - calendarHeight)
                }.padding(12)
            }

        }
        .onChange(of: selectedDate) { _ in selectedRecordID = nil }
        .sheet(item: Binding(get: { trainingModeUI ? nil : editingSet }, set: { editingSet = $0 })) { set in EditNoteView(set: set) }
        .fullScreenCover(item: Binding(get: { trainingModeUI ? editingSet : nil }, set: { editingSet = $0 })) { set in EditNoteView(set: set) }
        .alert("删除训练记录？", isPresented: Binding(get: { deletingSet != nil }, set: { if !$0 { deletingSet = nil } })) {
            Button("删除", role: .destructive) {
                if let id = deletingSet?.id { store.sets.removeAll { $0.id == id } }
                deletingSet = nil
            }
            Button("取消", role: .cancel) { deletingSet = nil }
        } message: { Text("删除后无法撤销。") }
    }

    private func calendar(height: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("训练日历", systemImage: "calendar").font(.headline)
            TrainingCalendar(selectedDate: $selectedDate, sets: store.sets, compact: true,
                             dayHeight: max(0, (height - 106) / 6))
            Spacer(minLength: 0)
        }
        .padding(12).frame(maxWidth: .infinity, minHeight: height, maxHeight: height, alignment: .topLeading)
        .background(TrainingTheme.card, in: RoundedRectangle(cornerRadius: 20))
    }

    private var records: some View {
        let volume = daySets.reduce(0.0) { $0 + $1.weight * Double($1.reps) }
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(selectedDate.formatted(date: .abbreviated, time: .omitted)).font(.headline)
                Spacer(minLength: 4)
                TrainingShareButton(date: selectedDate, compact: true)
            }
            Text("\(daySets.count) 组 · 训练量 \(volume.formattedWeight) kg")
                .font(.subheadline).foregroundStyle(.secondary)
            if daySets.isEmpty {
                Text("当天没有训练记录").font(.subheadline).foregroundStyle(.secondary)
                Spacer(minLength: 0)
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(daySets) { set in
                            HStack(spacing: 0) {
                            Button { selectedRecordID = set.id; editingSet = set } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(set.note?.isEmpty == false ? set.note! : "未分类")
                                            .font(.subheadline.weight(.semibold)).lineLimit(1)
                                        Text(set.date.formatted(date: .omitted, time: .shortened))
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 4)
                                    Text("\(set.weight.formattedWeight) kg × \(set.reps)")
                                        .font(.subheadline).lineLimit(1).minimumScaleFactor(0.7)
                                }.frame(maxWidth: .infinity, minHeight: 44)
                            }
                            .buttonStyle(TrainingRecordSelectionStyle(selected: selectedRecordID == set.id))
                            Button(role: .destructive) { deletingSet = set } label: {
                                Image(systemName: "trash").frame(width: 44, height: 44)
                            }.buttonStyle(.plain).accessibilityLabel("删除这条训练记录")
                            }
                        }
                    }
                }
            }
        }
        .padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(TrainingTheme.card, in: RoundedRectangle(cornerRadius: 20))
    }

    private func division(in geometry: GeometryProxy) -> CGRect? {
        if #available(iOS 27.1, *) {
            return geometry.reservedRegions(kind: .division).map(\.frame).first {
                $0.height > $0.width && $0.minX > 12 && $0.maxX < geometry.size.width - 12
            }
        }
        return nil
    }
}
