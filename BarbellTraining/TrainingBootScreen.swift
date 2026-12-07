import SwiftUI

struct TrainingBootScreen: View {
    let started: Date
    let duration: TimeInterval
    let isShutdown: Bool

    var body: some View {
        TimelineView(.animation) { timeline in
            let elapsed = max(0, timeline.date.timeIntervalSince(started))
            let progress = min(1, elapsed / duration)
            let full = duration > 2
            let ready = full ? elapsed >= 3.8 : progress >= 0.78
            let showLogo = isShutdown ? elapsed < 1.15 : (full ? elapsed >= 1.2 : elapsed >= 0.2)
            let loading = full ? min(1, max(0, (elapsed - 2) / 1.8)) : min(1, max(0, (progress - 0.25) / 0.53))
            let eased = 1 - pow(1 - loading, 2)
            let color: Color = ready ? Color(red: 0.68, green: 1, blue: 0.12) : .purple

            GeometryReader { geometry in
                ZStack {
                    bootBackdrop(size: geometry.size)
                    bootCabinet(size: geometry.size)
                    if !isShutdown && elapsed >= (full ? 0.5 : 0) && !showLogo {
                        Circle().stroke(Color.purple.opacity(0.7), lineWidth: 2)
                            .frame(width: min(geometry.size.width, geometry.size.height) * min(0.7, 0.1 + progress))
                            .shadow(color: .purple, radius: 16)
                        Circle().fill(Color.white).frame(width: 6, height: 6).shadow(color: .purple, radius: 16)
                    }
                    if isShutdown && elapsed >= 1.1 {
                        Capsule().fill(LinearGradient(colors: [.clear, .purple, .white, .purple, .clear], startPoint: .leading, endPoint: .trailing))
                            .frame(width: geometry.size.width * max(0, 1 - (elapsed - 1.1) / 0.6), height: 3)
                            .shadow(color: .purple, radius: 12)
                    }
                    if showLogo {
                        VStack(spacing: max(3, min(10, geometry.size.height * 0.025))) {
                            Image("TrainingStartupArtwork")
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: geometry.size.width * 0.70, maxHeight: geometry.size.height * 0.78)
                                .accessibilityLabel("蛛俐铁馆训练系统")
                            if !isShutdown && (full ? elapsed >= 2 : progress >= 0.25) {
                                progressBar(progress: eased, ready: ready, color: color)
                                    .frame(width: min(geometry.size.width * 0.64, 460))
                                HStack {
                                    Text(ready ? "READY" : loading < 0.35 ? "LOADING PROFILE" : loading < 0.7 ? "CALIBRATING EQUIPMENT" : "PREPARING TRAINING")
                                    Spacer()
                                    Text("\(Int(eased * 100))%")
                                }
                                .font(.custom("Orbitron-Regular", size: max(7, min(10, geometry.size.height * 0.03))))
                                .foregroundStyle(color)
                                .frame(width: min(geometry.size.width * 0.64, 460))
                            }
                        }
                    }
                }
                .frame(width: geometry.size.width, height: geometry.size.height)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isShutdown ? "正在退出训练模式" : "正在启动训练模式")
    }

    private func bootBackdrop(size: CGSize) -> some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.16, green: 0.02, blue: 0.24), Color(red: 0.04, green: 0.02, blue: 0.12), Color(red: 0.10, green: 0.02, blue: 0.17)], startPoint: .topLeading, endPoint: .bottomTrailing)
            Image("TrainingStartupArtwork")
                .resizable().scaledToFill()
                .frame(width: size.width, height: size.height)
                .blur(radius: 22)
                .blendMode(.screen)
                .opacity(0.45)
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .accessibilityHidden(true)
    }

    private func bootCabinet(size: CGSize) -> some View {
        let sideWidth = size.width * 0.15
        return ZStack {
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.purple.opacity(0.65), lineWidth: 1)
                .padding(3)
            HStack(spacing: 0) {
                BootCabinetSide()
                    .frame(width: sideWidth)
                Spacer(minLength: 0)
                BootCabinetSide()
                    .scaleEffect(x: -1, y: 1)
                    .frame(width: sideWidth)
            }
            .padding(.vertical, 4)
            BootInnerFrameShape()
                .fill(Color.black.opacity(0.72))
                .overlay(BootInnerFrameShape().stroke(Color(red: 0.76, green: 0.16, blue: 0.89).opacity(0.85), lineWidth: 1))
                .overlay(BootInnerFrameShape().stroke(Color.pink.opacity(0.25), lineWidth: 3).blur(radius: 2))
                .frame(width: size.width * 0.72, height: max(0, size.height - 10))
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func progressBar(progress: Double, ready: Bool, color: Color) -> some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3).fill(Color.purple.opacity(0.2))
                RoundedRectangle(cornerRadius: 3).fill(color)
                    .frame(width: geometry.size.width * progress)
                    .shadow(color: color.opacity(0.8), radius: ready ? 7 : 4)
                HStack(spacing: 0) {
                    ForEach(0..<16, id: \.self) { _ in
                        Spacer(minLength: 0)
                        Rectangle().fill(Color.black.opacity(0.55)).frame(width: 2)
                    }
                }
            }
        }
        .frame(height: 7)
    }
}

private struct BootCabinetSide: View {
    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            ZStack {
                BootSideShape()
                    .fill(LinearGradient(colors: [Color(red: 0.13, green: 0.05, blue: 0.20), Color(red: 0.045, green: 0.02, blue: 0.09), Color(red: 0.15, green: 0.05, blue: 0.22)], startPoint: .leading, endPoint: .trailing))
                    .overlay(BootSideShape().stroke(Color.purple.opacity(0.75), lineWidth: 1))
                VStack(spacing: max(2, height * 0.015)) {
                    ForEach(0..<12, id: \.self) { _ in
                        HStack(spacing: max(2, width * 0.05)) {
                            ForEach(0..<4, id: \.self) { _ in
                                Rectangle().fill(Color.purple.opacity(0.45))
                                    .frame(width: max(1, min(3, width * 0.04)), height: max(1, min(3, width * 0.04)))
                            }
                        }
                    }
                }
                .offset(x: width * 0.16)
                Capsule()
                    .fill(LinearGradient(colors: [.white, .pink, .purple], startPoint: .top, endPoint: .bottom))
                    .frame(width: max(2, min(5, width * 0.09)), height: height * 0.18)
                    .shadow(color: .pink.opacity(0.9), radius: 5)
                    .offset(x: -width * 0.22)
                VStack {
                    accentLines(width: width).padding(.top, height * 0.04)
                    Spacer()
                    ventLines(width: width).padding(.bottom, height * 0.035)
                }
                .padding(.horizontal, width * 0.18)
                VStack {
                    screw(width: width).padding(.top, height * 0.09)
                    Spacer()
                    screw(width: width).padding(.bottom, height * 0.15)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, width * 0.08)
            }
        }
    }

    private func screw(width: CGFloat) -> some View {
        Circle().fill(LinearGradient(colors: [.white.opacity(0.7), .gray, .black], startPoint: .topLeading, endPoint: .bottomTrailing))
            .frame(width: max(3, min(7, width * 0.11)), height: max(3, min(7, width * 0.11)))
            .overlay(Circle().stroke(Color.black, lineWidth: 0.7))
    }

    private func ventLines(width: CGFloat) -> some View {
        VStack(spacing: max(1, width * 0.04)) {
            ForEach(0..<3, id: \.self) { index in
                Capsule().fill(Color.black.opacity(0.9))
                    .frame(width: width * (0.48 - CGFloat(index) * 0.06), height: max(1, width * 0.04))
                    .rotationEffect(.degrees(14))
            }
        }
    }

    private func accentLines(width: CGFloat) -> some View {
        ZStack {
            BootLightRecess()
                .fill(LinearGradient(colors: [Color(red: 0.24, green: 0.10, blue: 0.31), Color(red: 0.06, green: 0.02, blue: 0.12)], startPoint: .top, endPoint: .bottom))
                .overlay(BootLightRecess().stroke(Color.purple.opacity(0.85), lineWidth: 0.8))
            HStack(spacing: max(1, width * 0.035)) {
                ForEach(0..<3, id: \.self) { _ in
                    BootLightStripe()
                        .fill(LinearGradient(colors: [.white, Color(red: 1, green: 0.35, blue: 0.91), Color(red: 0.83, green: 0.05, blue: 0.72)], startPoint: .top, endPoint: .bottom))
                        .frame(width: max(2, width * 0.075), height: max(3, width * 0.16))
                }
            }
            .shadow(color: .pink.opacity(0.65), radius: 2)
        }
        .frame(width: width * 0.62, height: max(7, width * 0.25))
    }
}

private struct BootLightRecess: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.width * 0.18, y: 0))
        path.addLine(to: CGPoint(x: rect.width, y: 0))
        path.addLine(to: CGPoint(x: rect.width * 0.82, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()
        return path
    }
}

private struct BootLightStripe: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.width * 0.38, y: 0))
        path.addLine(to: CGPoint(x: rect.width, y: 0))
        path.addLine(to: CGPoint(x: rect.width * 0.62, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()
        return path
    }

}

private struct BootInnerFrameShape: Shape {
    func path(in rect: CGRect) -> Path {
        let cut = min(rect.width * 0.035, rect.height * 0.055)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + cut, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - cut, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + cut))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - cut))
        path.addLine(to: CGPoint(x: rect.maxX - cut, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + cut, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - cut))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + cut))
        path.closeSubpath()
        return path
    }
}

private struct BootSideShape: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
        }
        var path = Path()
        path.move(to: point(0, 0.02))
        path.addLine(to: point(1, 0.02))
        path.addLine(to: point(0.88, 0.08))
        path.addLine(to: point(0.88, 0.91))
        path.addLine(to: point(1, 0.99))
        path.addLine(to: point(0, 0.99))
        path.addLine(to: point(0, 0.83))
        path.addLine(to: point(0.26, 0.77))
        path.addLine(to: point(0.38, 0.73))
        path.addLine(to: point(0.38, 0.59))
        path.addLine(to: point(0.25, 0.55))
        path.addLine(to: point(0.25, 0.31))
        path.addLine(to: point(0.38, 0.27))
        path.addLine(to: point(0.38, 0.17))
        path.addLine(to: point(0.13, 0.17))
        path.addLine(to: point(0, 0.17))
        path.closeSubpath()
        return path
    }
}

struct TrainingShutdownScreen: View {
    let started: Date

    var body: some View {
        TimelineView(.animation) { timeline in
            let elapsed = max(0, timeline.date.timeIntervalSince(started))
            let fadeIn = min(1, elapsed / 0.6)
            let energy = max(0.2, 1 - max(0, elapsed - 1.1) / 1.3 * 0.8)
            let compression = max(0.005, 1 - max(0, elapsed - 2.4) / 0.22)
            let lineWidth = max(0, 1 - max(0, elapsed - 2.62) / 0.28)
            let remaining = max(0, min(1, 1 - (elapsed - 1.1) / 1.3))
            GeometryReader { geometry in
                ZStack {
                    LinearGradient(colors: [Color(red: 0.14, green: 0.02, blue: 0.22), Color(red: 0.03, green: 0.02, blue: 0.09), Color(red: 0.12, green: 0.02, blue: 0.18)], startPoint: .topLeading, endPoint: .bottomTrailing)
                        .opacity(fadeIn * max(0, min(1, (2.9 - elapsed) / 0.5)))
                    if elapsed >= 0.35 && elapsed < 2.9 {
                        Circle()
                            .stroke(Color.purple.opacity(0.13 * energy), lineWidth: 1)
                            .frame(width: min(geometry.size.width, geometry.size.height) * 0.55)
                            .scaleEffect(1 + min(0.2, elapsed * 0.06))
                        VStack(spacing: max(3, min(10, geometry.size.height * 0.025))) {
                            TrainingEmblem()
                                .frame(width: min(117, geometry.size.height * 0.34), height: min(99, geometry.size.height * 0.29))
                                .shadow(color: .purple.opacity(0.8 * energy), radius: 18)
                            CyberGymTitle(title: "蛛俐铁馆")
                                .scaleEffect(min(1, max(0.55, geometry.size.height / 250)))
                            Text("SYSTEM SHUTTING DOWN")
                                .tracking(2)
                                .font(.custom("Orbitron-Regular", size: max(8, min(11, geometry.size.height * 0.035))))
                                .foregroundStyle(Color.purple.opacity(energy))
                            shutdownBar(remaining: remaining)
                                .frame(width: min(geometry.size.width * 0.55, 340), height: 5)
                            Text("POWERING OFF TRAINING SYSTEM")
                                .tracking(0.8)
                                .font(.custom("Orbitron-Regular", size: 7))
                                .foregroundStyle(Color.purple.opacity(0.65 * energy))
                        }
                        .opacity(fadeIn * energy)
                        .scaleEffect(x: elapsed < 2.62 ? 1 : lineWidth, y: compression)
                        if elapsed >= 2.4 {
                            Capsule()
                                .fill(LinearGradient(colors: [.clear, .purple, .white, .purple, .clear], startPoint: .leading, endPoint: .trailing))
                                .frame(width: geometry.size.width * 0.72 * lineWidth, height: 2)
                                .shadow(color: .purple, radius: 12)
                        }
                    }
                }
                .frame(width: geometry.size.width, height: geometry.size.height)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("正在退出训练模式")
    }

    private func shutdownBar(remaining: Double) -> some View {
        GeometryReader { geometry in
            HStack(spacing: 4) {
                ForEach(0..<12, id: \.self) { index in
                    Capsule().fill(Double(index) / 12 < remaining ? Color.purple : Color.purple.opacity(0.15))
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }
}

private struct TrainingEmblem: View {
    var body: some View {
        ZStack {
            EmblemShield()
                .fill(LinearGradient(colors: [Color(red: 0.20, green: 0.07, blue: 0.30), Color(red: 0.05, green: 0.02, blue: 0.12)], startPoint: .top, endPoint: .bottom))
            EmblemShield()
                .stroke(LinearGradient(colors: [.white.opacity(0.9), .pink, .purple, .cyan.opacity(0.8)], startPoint: .topLeading, endPoint: .bottomTrailing), style: StrokeStyle(lineWidth: 2.4, lineJoin: .round))
                .shadow(color: .purple.opacity(0.75), radius: 7)
            EmblemFace()
                .stroke(LinearGradient(colors: [.pink, Color(red: 0.8, green: 0.5, blue: 1), .cyan], startPoint: .topLeading, endPoint: .bottomTrailing), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            Circle()
                .fill(Color.white)
                .frame(width: 3, height: 3)
                .shadow(color: .pink, radius: 5)
                .offset(y: 5)
        }
        .accessibilityHidden(true)
    }
}

private struct EmblemShield: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
        }
        var path = Path()
        path.move(to: point(0.08, 0.29))
        path.addLine(to: point(0.18, 0.08))
        path.addLine(to: point(0.35, 0.25))
        path.addLine(to: point(0.5, 0.11))
        path.addLine(to: point(0.65, 0.25))
        path.addLine(to: point(0.82, 0.08))
        path.addLine(to: point(0.92, 0.29))
        path.addLine(to: point(0.88, 0.67))
        path.addLine(to: point(0.5, 0.92))
        path.addLine(to: point(0.12, 0.67))
        path.closeSubpath()
        return path
    }
}

private struct EmblemFace: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
        }
        var path = Path()
        path.move(to: point(0.22, 0.4))
        path.addLine(to: point(0.40, 0.49))
        path.addLine(to: point(0.30, 0.57))
        path.move(to: point(0.78, 0.4))
        path.addLine(to: point(0.60, 0.49))
        path.addLine(to: point(0.70, 0.57))
        path.move(to: point(0.32, 0.69))
        path.addLine(to: point(0.5, 0.60))
        path.addLine(to: point(0.68, 0.69))
        return path
    }
}

struct ArcadeSpeakerPanel: View {
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                LinearGradient(colors: [Color(white: 0.08), Color(white: 0.17), Color(white: 0.06)], startPoint: .leading, endPoint: .trailing)
                VStack(spacing: max(3, geometry.size.width * 0.10)) {
                    ForEach(0..<5, id: \.self) { _ in
                        HStack(spacing: max(3, geometry.size.width * 0.10)) {
                            ForEach(0..<3, id: \.self) { _ in
                                Circle().fill(Color.black)
                                    .overlay(Circle().stroke(Color.white.opacity(0.12), lineWidth: 0.5))
                                    .frame(width: min(5, geometry.size.width * 0.1), height: min(5, geometry.size.width * 0.1))
                            }
                        }
                    }
                }
            }
            .overlay(alignment: .trailing) { Rectangle().fill(Color.purple.opacity(0.4)).frame(width: 1) }
        }
    }
}
