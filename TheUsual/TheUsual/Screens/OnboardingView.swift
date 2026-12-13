import SwiftUI

struct OnboardingView: View {
    let onFinish: () -> Void
    @Environment(Store.self) private var store
    @State private var page = 0
    @State private var loadSample = true
    @State private var finishing = false

    private let pages = 4
    private var isLast: Bool { page == pages - 1 }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                ProgressSegments(count: pages, current: page)
                Button("Skip") { withAnimation(.snappy) { page = pages - 1 } }
                    .font(.dsButton)
                    .foregroundStyle(DS.secondary)
                    .frame(minWidth: 44, minHeight: 44)
                    .opacity(isLast ? 0 : 1)
                    .disabled(isLast)
            }
            .padding(.horizontal, DS.gutter)

            TabView(selection: $page) {
                OnboardingPage(active: page == 0,
                               title: "Everyone's go-to order,\nin one place",
                               message: "Stop asking “what does everyone want again?” Save each person's usual once, read it off on every run.") { active in
                    TicketFanArt(active: active)
                }
                .tag(0)
                OnboardingPage(active: page == 1,
                               title: "Pick a place,\ntap who's in",
                               message: "Run mode builds one clean list with totals, so you can tell the barista “two oat lattes” at a glance.") { active in
                    ReceiptArt(active: active)
                }
                .tag(1)
                OnboardingPage(active: page == 2,
                               title: "Allergies never\nget lost",
                               message: "Flag allergies and no-go items once. They show up as a heads-up on every round that person is in.") { active in
                    WarningArt(active: active)
                }
                .tag(2)
                OnboardingPage(active: page == 3,
                               title: "Never miss\nthe coffee run",
                               message: "Set a reminder like “Coffee, weekdays 10:30”. One tap on it opens the run with everyone's usual ready.") { active in
                    NotificationArt(active: active)
                } footer: {
                    SampleToggle(isOn: $loadSample)
                }
                .tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            VStack(spacing: 10) {
                if isLast {
                    Button { Task { await finish(askNotifications: true) } } label: {
                        HStack(spacing: 8) { Image(systemName: "bell.fill"); Text("Turn on reminders") }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .overlay(Shimmer().clipShape(RoundedRectangle(cornerRadius: DS.buttonRadius)).allowsHitTesting(false))
                    Button("Maybe later") { Task { await finish(askNotifications: false) } }
                        .font(.dsButton)
                        .foregroundStyle(DS.secondary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                } else {
                    Button { withAnimation(.snappy) { page += 1 } } label: {
                        HStack(spacing: 8) { Text("Continue"); Image(systemName: "arrow.right") }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    // Keeps the CTA area the same height as on the last page so the art doesn't jump.
                    Color.clear.frame(height: 44)
                }
            }
            .disabled(finishing)
            .padding(.horizontal, DS.gutter)
            .padding(.bottom, 8)
        }
        .background { AmbientGlow(page: page).ignoresSafeArea() }
        .sensoryFeedback(.selection, trigger: page)
        #if DEBUG
        .onAppear { page = min(UserDefaults.standard.integer(forKey: "debugOnboardingPage"), pages - 1) }
        #endif
    }

    private func finish(askNotifications: Bool) async {
        finishing = true
        await Analytics.requestTrackingAuthorization()
        if loadSample && store.people.isEmpty { store.loadSample() }
        Analytics.start()
        Analytics.log(.onboardingCompleted)
        withAnimation(.easeInOut(duration: 0.3)) { onFinish() }
        if askNotifications {
            // Outlives this view on purpose: the push prompt lands on the main screen, not back-to-back with ATT.
            Task {
                try? await Task.sleep(for: .seconds(5))
                await Notifications.requestAuthorization()
            }
        }
    }
}

// MARK: - Chrome

private struct ProgressSegments: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { i in
                GeometryReader { geo in
                    Capsule().fill(DS.border)
                        .overlay(alignment: .leading) {
                            Capsule().fill(DS.primary)
                                .frame(width: i <= current ? geo.size.width : 0)
                        }
                }
                .frame(height: 4)
            }
        }
        .animation(.spring(duration: 0.45), value: current)
        .accessibilityElement()
        .accessibilityLabel("Step \(current + 1) of \(count)")
    }
}

/// Slow-drifting blurred color blobs; static when Reduce Motion is on.
private struct AmbientGlow: View {
    let page: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var palette: [Color] {
        switch page {
        case 0: [Color(hex: 0x3C6DB0), Color(hex: 0x2A9C8A)]
        case 1: [Color(hex: 0x4A7BC8), Color(hex: 0x7A5BC8)]
        case 2: [Color(hex: 0xA0465E), Color(hex: 0x3C6DB0)]
        default: [Color(hex: 0x2F7FA8), Color(hex: 0xB07A3C)]
        }
    }

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            let t = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                ctx.addFilter(.blur(radius: 70))
                let blobs: [(Color, CGFloat, CGFloat, Double)] = [
                    (palette[0], 0.25, 0.22, 0.13),
                    (palette[1], 0.8, 0.35, 0.09),
                    (palette[0].opacity(0.7), 0.6, 0.75, 0.11),
                ]
                for (i, blob) in blobs.enumerated() {
                    let phase = t * blob.3 + Double(i) * 2.1
                    let x = size.width * (blob.1 + 0.12 * sin(phase))
                    let y = size.height * (blob.2 + 0.08 * cos(phase * 1.3))
                    let r = size.width * 0.42
                    ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                             with: .color(blob.0.opacity(0.45)))
                }
            }
        }
        .background(DS.background)
        .animation(.easeInOut(duration: 0.8), value: page)
        .overlay(LinearGradient(colors: [.clear, DS.background.opacity(0.85), DS.background],
                                startPoint: .center, endPoint: .bottom))
    }
}

private struct Shimmer: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var x: CGFloat = -1

    var body: some View {
        GeometryReader { geo in
            LinearGradient(colors: [.clear, .white.opacity(0.45), .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: geo.size.width * 0.35)
                .rotationEffect(.degrees(18))
                .offset(x: x * geo.size.width * 1.4)
        }
        .opacity(reduceMotion ? 0 : 1)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.4).delay(0.6).repeatForever(autoreverses: false)) { x = 1 }
        }
    }
}

// MARK: - Page

private struct OnboardingPage<Art: View, Footer: View>: View {
    let active: Bool
    let title: String
    let message: String
    @ViewBuilder let art: (Bool) -> Art
    @ViewBuilder let footer: () -> Footer
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(active: Bool, title: String, message: String,
         @ViewBuilder art: @escaping (Bool) -> Art,
         @ViewBuilder footer: @escaping () -> Footer = { EmptyView() }) {
        self.active = active
        self.title = title
        self.message = message
        self.art = art
        self.footer = footer
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 8)
            art(shown)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 260)
            Spacer(minLength: 16)
            VStack(alignment: .leading, spacing: 12) {
                Text(title)
                    .font(.dsScreenTitle)
                    .foregroundStyle(DS.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .reveal(shown, delay: 0.15, reduceMotion: reduceMotion)
                Text(message)
                    .font(.dsBody)
                    .foregroundStyle(DS.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .reveal(shown, delay: 0.25, reduceMotion: reduceMotion)
                footer()
                    .padding(.top, 4)
                    .reveal(shown, delay: 0.35, reduceMotion: reduceMotion)
            }
            .padding(.bottom, 20)
        }
        .padding(.horizontal, DS.gutter)
        .onAppear { if active { shown = true } }
        .onChange(of: active) { _, isActive in
            // Reset when swiped away so the entrance replays on return.
            if isActive { shown = true } else { shown = false }
        }
    }
}

private extension View {
    func reveal(_ shown: Bool, delay: Double, reduceMotion: Bool) -> some View {
        self
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 18)
            .blur(radius: shown || reduceMotion ? 0 : 6)
            .animation(shown ? .spring(duration: 0.6).delay(delay) : .linear(duration: 0), value: shown)
    }
}

private struct SampleToggle: View {
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Start with an example").font(.dsBody.weight(.medium)).foregroundStyle(DS.text)
                Text("Three people and two places to play with.").font(.dsCaption).foregroundStyle(DS.muted)
            }
        }
        .padding(14)
        .background(DS.surface.opacity(0.85), in: RoundedRectangle(cornerRadius: DS.radius))
        .overlay(RoundedRectangle(cornerRadius: DS.radius).stroke(Color.white.opacity(0.07)))
    }
}

// MARK: - Art

/// Continuous gentle bob; returns 0 under Reduce Motion.
private struct Floating<Content: View>: View {
    var amplitude: CGFloat = 6
    var speed: Double = 1
    var phase: Double = 0
    @ViewBuilder let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { ctx in
            let t = reduceMotion ? 0 : ctx.date.timeIntervalSinceReferenceDate
            content.offset(y: amplitude * sin(t * speed + phase))
        }
    }
}

private struct MiniTicket: View {
    let name: String
    let place: String
    let order: String
    let colorIndex: Int
    let tag: (String, String, TagTone)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Avatar(name: name, colorIndex: colorIndex, size: 36)
                VStack(alignment: .leading, spacing: 1) {
                    Text(name).font(.dsBody.weight(.semibold)).foregroundStyle(DS.text)
                    Text(place).font(.dsCaption).foregroundStyle(DS.muted)
                }
            }
            DashedDivider()
            Text(order).font(.dsTicket).foregroundStyle(DS.text)
            Tag(text: tag.0, systemImage: tag.1, tone: tag.2)
        }
        .padding(16)
        .frame(width: 236, alignment: .leading)
        .background(DS.raisedGradient, in: TicketShape(notchY: 0.45))
        .overlay(TicketShape(notchY: 0.45).stroke(Color.white.opacity(0.1)))
        .shadow(color: .black.opacity(0.4), radius: 20, y: 12)
    }
}

private struct TicketFanArt: View {
    let active: Bool

    var body: some View {
        ZStack {
            card(0, MiniTicket(name: "Ben Park", place: "Corner Coffee", order: "Large Latte, Oat milk",
                               colorIndex: 1, tag: ("Nut allergy", "exclamationmark.triangle.fill", .negative)),
                 angle: -12, x: -62, y: -46)
            card(1, MiniTicket(name: "Chloe Martin", place: "Green Bowl", order: "Falafel bowl",
                               colorIndex: 2, tag: ("Gluten-free", "leaf", .positive)),
                 angle: 11, x: 62, y: -30)
            card(2, MiniTicket(name: "Ana Torres", place: "Corner Coffee", order: "Flat white, Extra shot",
                               colorIndex: 0, tag: ("Vegan", "leaf", .positive)),
                 angle: -2, x: 0, y: 34)
        }
        .accessibilityHidden(true)
    }

    private func card(_ i: Int, _ ticket: MiniTicket, angle: Double, x: CGFloat, y: CGFloat) -> some View {
        Floating(amplitude: 5, speed: 1.2, phase: Double(i) * 1.7) { ticket }
            .rotationEffect(.degrees(active ? angle : 0))
            .offset(x: active ? x : 0, y: active ? y : 60)
            .scaleEffect(active ? (i == 2 ? 1 : 0.92) : 0.8)
            .opacity(active ? (i == 2 ? 1 : 0.6) : 0)
            .blur(radius: active && i != 2 ? 1.5 : 0)
            .animation(active ? .spring(response: 0.7, dampingFraction: 0.72).delay(Double(i) * 0.08) : .linear(duration: 0), value: active)
    }
}

private struct ReceiptArt: View {
    let active: Bool
    private let rows: [(Int, String)] = [(2, "Large Latte, Oat milk"), (1, "Flat white, Extra shot"), (1, "Cappuccino")]
    @State private var counts = [0, 0, 0]
    @State private var checked = 0

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: -4) {
                ForEach(0..<4, id: \.self) { i in
                    Avatar(name: ["Ana Torres", "Ben Park", "Chloe Martin", "Dan Lee"][i], colorIndex: i, size: 46)
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 16))
                                .foregroundStyle(DS.positive, DS.background)
                                .scaleEffect(checked > i ? 1 : 0.1)
                                .opacity(checked > i ? 1 : 0)
                                .offset(x: 4, y: 4)
                        }
                        .scaleEffect(checked > i ? 1.05 : 1)
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("CORNER COFFEE", systemImage: "cup.and.saucer")
                    Spacer()
                    Text("TOTAL")
                }
                .font(.dsCaption.weight(.semibold))
                .foregroundStyle(DS.muted)
                DashedDivider()
                ForEach(rows.indices, id: \.self) { i in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(counts[i])×")
                            .font(.dsTitle.monospacedDigit())
                            .foregroundStyle(DS.primarySolid)
                            .contentTransition(.numericText(value: Double(counts[i])))
                            .frame(minWidth: 34, alignment: .leading)
                        Text(rows[i].1).font(.dsTicket).foregroundStyle(DS.text).lineLimit(1)
                    }
                    .opacity(counts[i] > 0 ? 1 : 0.15)
                    .offset(x: counts[i] > 0 ? 0 : -10)
                }
            }
            .padding(18)
            .frame(width: 290)
            .background(DS.raisedGradient, in: TicketShape(notchY: 0.24))
            .overlay(TicketShape(notchY: 0.24).stroke(Color.white.opacity(0.1)))
            .shadow(color: .black.opacity(0.4), radius: 20, y: 12)
        }
        .accessibilityHidden(true)
        .task(id: active) {
            counts = [0, 0, 0]
            checked = 0
            guard active else { return }
            for i in 1...4 {
                try? await Task.sleep(for: .milliseconds(160))
                withAnimation(.spring(duration: 0.35)) { checked = i }
            }
            for i in rows.indices {
                try? await Task.sleep(for: .milliseconds(220))
                withAnimation(.spring(duration: 0.45)) { counts[i] = rows[i].0 }
            }
        }
    }
}

private struct WarningArt: View {
    let active: Bool
    @State private var visible = 0
    @State private var pulse = 0

    private let tags: [(String, String, TagTone)] = [
        ("Ben: Nut allergy", "exclamationmark.triangle.fill", .negative),
        ("Ana: No cilantro", "hand.raised.fill", .negative),
        ("Chloe: Gluten-free", "leaf", .positive),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(DS.negative)
                    .symbolEffect(.bounce, value: pulse)
                Text("HEADS UP").font(.dsCaption.weight(.bold)).foregroundStyle(DS.negative)
            }
            ForEach(tags.indices, id: \.self) { i in
                Tag(text: tags[i].0, systemImage: tags[i].1, tone: tags[i].2)
                    .scaleEffect(visible > i ? 1 : 0.6, anchor: .leading)
                    .opacity(visible > i ? 1 : 0)
            }
        }
        .padding(22)
        .frame(width: 270, alignment: .leading)
        .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.radius))
        .overlay(RoundedRectangle(cornerRadius: DS.radius).stroke(DS.negative.opacity(visible > 0 ? 0.45 : 0.05), lineWidth: 1.5))
        .shadow(color: DS.negative.opacity(visible > 0 ? 0.25 : 0), radius: 30)
        .accessibilityHidden(true)
        .task(id: active) {
            visible = 0
            guard active else { return }
            for i in 1...tags.count {
                try? await Task.sleep(for: .milliseconds(200))
                withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) { visible = i }
            }
            while !Task.isCancelled {
                pulse += 1
                try? await Task.sleep(for: .seconds(2.2))
            }
        }
    }
}

private struct NotificationArt: View {
    let active: Bool
    @State private var showBanner = false
    @State private var ring = 0

    var body: some View {
        VStack(spacing: 22) {
            HStack(spacing: 12) {
                Image(systemName: "cup.and.saucer.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(DS.onPrimary)
                    .frame(width: 38, height: 38)
                    .background(DS.primary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text("Coffee run").font(.dsBody.weight(.semibold)).foregroundStyle(DS.text)
                        Spacer()
                        Text("now").font(.dsCaption).foregroundStyle(DS.muted)
                    }
                    Text("Corner Coffee · everyone's usual is ready").font(.dsCaption).foregroundStyle(DS.secondary)
                }
            }
            .padding(14)
            .frame(width: 310)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.white.opacity(0.12)))
            .shadow(color: .black.opacity(0.35), radius: 20, y: 10)
            .offset(y: showBanner ? 0 : -50)
            .opacity(showBanner ? 1 : 0)

            Image(systemName: "bell.badge.fill")
                .font(.system(size: 54, weight: .medium))
                .symbolRenderingMode(.palette)
                .foregroundStyle(DS.negative, DS.primarySolid)
                .symbolEffect(.bounce, value: ring)
                .frame(width: 120, height: 120)
                .background(DS.raisedGradient, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 32, style: .continuous).stroke(Color.white.opacity(0.1)))
                .scaleEffect(active ? 1 : 0.7)
                .opacity(active ? 1 : 0)
                .animation(.spring(response: 0.6, dampingFraction: 0.65), value: active)
        }
        .accessibilityHidden(true)
        .task(id: active) {
            showBanner = false
            guard active else { return }
            try? await Task.sleep(for: .milliseconds(450))
            withAnimation(.spring(response: 0.55, dampingFraction: 0.7)) { showBanner = true }
            while !Task.isCancelled {
                ring += 1
                try? await Task.sleep(for: .seconds(2.5))
            }
        }
    }
}
