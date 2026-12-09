import SwiftUI

struct FoldedTrainingHUD: View {
    @EnvironmentObject private var store: TrainingStore
    @Environment(\.handheldControls) private var handheldControls
    @Binding var note: String
    @State private var actionToDelete: String?
    @State private var showActionList = false
    @GestureState private var wheelDrag: CGFloat = 0
    @AppStorage("actionWheelFeedback") private var wheelFeedback = true
    let reps: Int
    let totalWeight: Double
    let barWeight: Double
    let todayCount: Int
    let remainingSeconds: Int?
    let totalDuration: Int
    let isPaused: Bool
    let informationY: CGFloat

    private let neon = Color(red: 0.74, green: 1, blue: 0.12)
    private var modes: [String] {
        let values = TrainingStore.standardActions + store.customActions
        return note.isEmpty || values.contains(where: { TrainingStore.actionKey($0) == TrainingStore.actionKey(note) }) ? values : values + [note]
    }
    private var selectedIndex: Int { modes.firstIndex { TrainingStore.actionKey($0) == TrainingStore.actionKey(note) } ?? 0 }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let panelWidth = min(max(size.width * 0.20, 100), 170)
            let buttonHeight = min(max(size.height * 0.085, 26), 34)
            let topCenterY = max(buttonHeight, 44) / 2 + 8
            let modesWidth = min(size.width * 0.37, max(0, size.width / 2 - 52))
            let modesHeight = min(size.height * 0.40, modesWidth * 0.49)
            ZStack(alignment: .topLeading) {
                actionWheel(width: modesWidth, height: modesHeight)
                    .offset(x: 8, y: 4)
                    .zIndex(1)

                fightHUD(width: size.width)
                    .allowsHitTesting(false)
                    .position(x: size.width / 2, y: topCenterY)

                stats(width: panelWidth)
                    .position(x: size.width - panelWidth / 2 - 10,
                              y: size.height * (informationY < 0.5 ? 0.40 : 0.75))
            }
        }
        .alert("删除自定义动作？", isPresented: Binding(get: { actionToDelete != nil }, set: { if !$0 { actionToDelete = nil } })) {
            Button("删除", role: .destructive) {
                if let action = actionToDelete, store.canDeleteCustomAction(action) {
                    store.deleteCustomAction(action)
                    if TrainingStore.actionKey(note) == TrainingStore.actionKey(action) { note = TrainingStore.standardActions[0] }
                }
                actionToDelete = nil
            }
            Button("取消", role: .cancel) { actionToDelete = nil }
        } message: { Text("仅删除没有训练记录且未加入当前计划的自定义动作。") }
        .sheet(isPresented: $showActionList) {
            NavigationStack {
                List {
                    ForEach(modes, id: \.self) { mode in
                        Button {
                            select(mode)
                            showActionList = false
                        } label: {
                            HStack {
                                Text(mode).foregroundColor(.primary)
                                Spacer()
                                if TrainingStore.actionKey(note) == TrainingStore.actionKey(mode) { Image(systemName: "checkmark").foregroundColor(.purple) }
                            }
                        }
                        .contextMenu {
                            if store.canDeleteCustomAction(mode) {
                                Button("删除动作", role: .destructive) { showActionList = false; actionToDelete = mode }
                            }
                        }
                    }
                }
                .navigationTitle("选择动作").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("关闭") { showActionList = false } } }
            }
        }
    }

    private func actionWheel(width: CGFloat, height: CGFloat) -> some View {
        let rowHeight = height * 0.30
        return ZStack {
            Image("ActionWheelReference").resizable().frame(width: width, height: height).allowsHitTesting(false)
            ZStack {
                wheelLabel(at: selectedIndex - 1, height: height * 0.17, selected: false)
                    .offset(y: -height * 0.28)
                wheelLabel(at: selectedIndex, height: height * 0.30, selected: true)
                wheelLabel(at: selectedIndex + 1, height: height * 0.17, selected: false)
                    .offset(y: height * 0.28)
            }
            .offset(y: max(-rowHeight * 0.3, min(rowHeight * 0.3, wheelDrag)))
            .frame(width: width * 0.50, height: height * 0.70)
            .clipped()
            .contentShape(Rectangle())
            .onTapGesture { showActionList = true }
            .gesture(DragGesture(minimumDistance: 10)
                .updating($wheelDrag) { value, state, _ in state = value.translation.height }
                .onEnded { value in
                    let distance = abs(value.predictedEndTranslation.height) > abs(value.translation.height) ? value.predictedEndTranslation.height : value.translation.height
                    guard abs(distance) > 12 else { return }
                    let steps = min(modes.count - 1, max(1, Int((abs(distance) / max(1, rowHeight)).rounded())))
                    shift(distance < 0 ? steps : -steps)
                })
            .position(x: width * 0.48, y: height * 0.50)
            wheelArrow(direction: -1)
                .frame(width: width * 0.12, height: height * 0.25)
                .position(x: width * 0.86, y: height * 0.32)
            wheelArrow(direction: 1)
                .frame(width: width * 0.12, height: height * 0.25)
                .position(x: width * 0.86, y: height * 0.67)
        }
        .frame(width: width, height: height)
        .accessibilityElement(children: .contain)
    }

    private func wheelLabel(at index: Int, height: CGFloat, selected: Bool) -> some View {
        let name = index >= 0 && index < modes.count ? modes[index] : ""
        return Group {
            if selected {
                WheelMarquee(text: name).foregroundColor(.black)
            } else {
                Text(name).font(.system(size: max(10, height * 0.65), weight: .bold))
                    .foregroundColor(.white.opacity(0.42)).blur(radius: 0.5)
                    .lineLimit(1).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(height: height)
        .accessibilityHidden(!selected)
    }

    private func wheelArrow(direction: Int) -> some View {
        Button { shift(direction) } label: {
            Color.clear.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(direction < 0 ? "上一个动作" : "下一个动作")
    }

    private func shift(_ amount: Int) {
        guard !modes.isEmpty else { return }
        let index = min(modes.count - 1, max(0, selectedIndex + amount))
        guard index != selectedIndex else { return }
        withAnimation(.easeOut(duration: 0.18)) { select(modes[index]) }
    }

    private func select(_ name: String) {
        guard TrainingStore.actionKey(note) != TrainingStore.actionKey(name) else { return }
        note = name
        if wheelFeedback { TrainingSound.adjust(); TrainingFeedback.adjustHaptic() }
    }

    private func fightHUD(width: CGFloat) -> some View {
        let resting = (remainingSeconds ?? 0) > 0
        let clockWidth: CGFloat = 72
        let barWidth = max(0, width / 2 - clockWidth / 2 - 12)
        return ZStack(alignment: .topLeading) {
            VStack(spacing: 2) {
                Text(isPaused && resting ? "PAUSED" : "TIME")
                    .font(.custom("Orbitron-Regular", size: 7).weight(.black))
                Text(resting ? String(format: "%02d:%02d", (remainingSeconds ?? 0) / 60, (remainingSeconds ?? 0) % 60) : "--:--")
                    .font(.custom("Orbitron-Regular", size: 17).weight(.black))
                    .monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
            .foregroundStyle(.white)
            .frame(width: clockWidth, height: 40)
            .background(Color(red: 0.16, green: 0.02, blue: 0.24).opacity(0.9))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.purple, lineWidth: 2))
            .shadow(color: .purple, radius: 4)
            .position(x: width / 2, y: 20)

            VStack(spacing: 3) {
                fightBar(progress: store.activePlan.map { min(1, Double(store.planProgressCount) / Double($0.target)) } ?? 0, energy: false)
                    .frame(height: 13)
                    .shadow(color: store.celebrationID == nil ? .clear : .cyan, radius: 8)
                    .opacity(store.celebrationID == nil ? 1 : 0.55)
                    .animation(store.celebrationID == nil ? .default : .easeInOut(duration: 0.3).repeatCount(5, autoreverses: true), value: store.celebrationID)
                fightBar(progress: resting && totalDuration > 0 ? min(1, max(0, 1 - Double(remainingSeconds ?? 0) / Double(totalDuration))) : 1, energy: true)
                    .frame(width: barWidth * 0.78, height: 9, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(width: barWidth)
            .position(x: width / 2 + clockWidth / 2 + barWidth / 2, y: 20)
        }
        .frame(width: width, height: 40)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((store.activePlan.map { "训练计划 \(store.planProgressCount) / \($0.target) 组，" } ?? "未开始训练计划，") + (resting ? "休息剩余 \(remainingSeconds ?? 0) 秒，能量恢复 \(totalDuration > 0 ? Int((min(1, max(0, 1 - Double(remainingSeconds ?? 0) / Double(totalDuration))) * 100).rounded()) : 100)%\(isPaused ? "，已暂停" : "")" : "训练中，能量满格"))
    }

    private func fightBar(progress: Double, energy: Bool) -> some View {
        GeometryReader { geometry in
        ZStack(alignment: .leading) {
            Color(red: 0.12, green: 0.10, blue: 0.17)
            LinearGradient(
                    colors: energy ? [Color(red: 0.83, green: 1, blue: 0.24), Color(red: 0.22, green: 0.78, blue: 0.04)] : [.white, Color(red: 0.36, green: 0.72, blue: 1), Color(red: 0.15, green: 0.26, blue: 0.58)],
                    startPoint: .top, endPoint: .bottom
                )
                .frame(width: geometry.size.width * CGFloat(progress))
            if energy {
                HStack(spacing: 0) {
                    ForEach(0..<6, id: \.self) { _ in
                        Spacer(minLength: 0)
                        Rectangle().fill(Color.black.opacity(0.65)).frame(width: 2)
                    }
                }
            }
        }
        .clipShape(HealthBarShape(reversed: true))
        .overlay(HealthBarShape(reversed: true).stroke(Color.white.opacity(0.9), lineWidth: 1.5))
        }
    }

    private func stats(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("TRAINING STATUS").font(.custom("Orbitron-Regular", size: 8).weight(.black)).foregroundStyle(neon)
            Text("\(totalWeight.formattedWeight) kg")
                .font(.custom("Orbitron-Regular", size: 19).weight(.black)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.5)
            Text("杆重 \(barWeight.formattedWeight) kg")
            Text("每组 \(reps) 次  ·  今日 \(todayCount) 组")
        }
        .font(.custom("ZCOOLQingKeHuangYou-Regular", size: 12))
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(7)
        .background(Color(red: 0.08, green: 0.02, blue: 0.17).opacity(0.86))
        .overlay(Rectangle().stroke(Color.purple.opacity(0.9), lineWidth: 1))
        .frame(width: width)
    }
}

private struct WheelMarquee: View {
    let text: String
    @State private var textWidth: CGFloat = 0

    var body: some View {
        GeometryReader { geometry in
            TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
                let overflow = max(0, textWidth - geometry.size.width + 12)
                let travel = overflow / 18
                let phase = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: max(1, travel * 2 + 2))
                let progress = min(travel, max(0, phase - 1), max(0, travel * 2 + 1 - phase))
                Text(text).font(.custom("ZCOOLQingKeHuangYou-Regular", size: max(12, geometry.size.height * 0.58)).weight(.bold))
                    .lineLimit(1).fixedSize()
                    .background(GeometryReader { proxy in Color.clear.onAppear { textWidth = proxy.size.width }.onChange(of: text) { _ in textWidth = proxy.size.width } })
                    .offset(x: overflow > 0 ? -progress * 18 : 0)
                    .frame(width: geometry.size.width, height: geometry.size.height, alignment: overflow > 0 ? .leading : .center)
            }
            .clipped()
        }
    }
}

private struct HealthBarShape: Shape {
    let reversed: Bool

    func path(in rect: CGRect) -> Path {
        let cut = min(rect.height * 0.65, rect.width / 2)
        var path = Path()
        path.move(to: CGPoint(x: reversed ? cut : 0, y: 0))
        path.addLine(to: CGPoint(x: reversed ? rect.width : rect.width - cut, y: 0))
        path.addLine(to: CGPoint(x: reversed ? rect.width - cut : rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: reversed ? 0 : cut, y: rect.height))
        path.closeSubpath()
        return path
    }
}
