import StoreKit
import SwiftUI
import UserNotifications

struct SettingsView: View {
    @Environment(Store.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.requestReview) private var requestReview
    @State private var status: UNAuthorizationStatus = .notDetermined
    @State private var editingReminder: Reminder?
    @State private var showNewReminder = false
    @State private var editingProfile = false
    @State private var confirmErase = false
    @AppStorage("didCompleteOnboarding") private var didCompleteOnboarding = true

    private var inviteText: String {
        let name = store.me?.firstName
        let opener = name.map { "\($0) thinks you'd like The Usual" } ?? "Try The Usual"
        return "\(opener): save everyone's go-to coffee or lunch order once, then build the whole round in a tap.\n\(AppConfig.appStoreURL.absoluteString)"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                profileCard
                statsRow

                SettingsGroup(title: "Share") {
                    ShareLink(item: inviteText) {
                        SettingsRow(icon: "gift.fill", tint: Color(hex: 0xF5C58A), title: "Invite a friend",
                                    subtitle: "Send a link to The Usual", chevron: true)
                    }
                    .buttonStyle(.plain)
                    .simultaneousGesture(TapGesture().onEnded { Analytics.log(.inviteShared) })
                    if let me = store.me, !store.usuals(for: me.id).isEmpty {
                        RowDivider()
                        ShareLink(item: store.shareCard(for: me.id)) {
                            SettingsRow(icon: "cup.and.saucer.fill", tint: DS.primarySolid, title: "Share my usual",
                                        subtitle: "So they get your order right", chevron: true)
                        }
                        .buttonStyle(.plain)
                    }
                    RowDivider()
                    Button { requestReview() } label: {
                        SettingsRow(icon: "star.fill", tint: Color(hex: 0xF5C58A), title: "Rate The Usual", chevron: true)
                    }
                    .buttonStyle(.plain)
                }

                remindersSection

                SettingsGroup(title: "Circles", footer: store.circles.isEmpty ? "Create circles like Office or Family while editing a person." : nil) {
                    ForEach(Array(store.circles.enumerated()), id: \.element.id) { index, c in
                        if index > 0 { RowDivider() }
                        SettingsRow(icon: "person.3.fill", tint: DS.positive, title: c.name,
                                    subtitle: "\(store.members(of: c.id).count) people") {
                            Button { store.deleteCircle(c.id) } label: {
                                Image(systemName: "trash").foregroundStyle(DS.negative).frame(width: 44, height: 44)
                            }
                            .accessibilityLabel("Delete circle \(c.name)")
                        }
                    }
                }

                SettingsGroup(title: "Privacy & data", footer: "People, photos and orders are stored only on this iPhone. No account, no sync.") {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    } label: {
                        SettingsRow(icon: "bell.fill", tint: DS.primarySolid, title: "Notifications") {
                            Text(statusText).font(.dsCaption).foregroundStyle(status == .denied ? DS.negative : DS.muted)
                        }
                    }
                    .buttonStyle(.plain)
                    RowDivider()
                    Button { confirmErase = true } label: {
                        SettingsRow(icon: "trash.fill", tint: DS.negative, title: "Erase all data", titleColor: DS.negative)
                    }
                    .buttonStyle(.plain)
                }

                SettingsGroup(title: "About") {
                    Link(destination: URL(string: "https://the-usual-coffee.pages.dev/support")!) {
                        SettingsRow(icon: "questionmark.circle", tint: DS.primarySolid, title: "Support", chevron: true)
                    }
                    .buttonStyle(.plain)
                    RowDivider()
                    Button { didCompleteOnboarding = false } label: {
                        SettingsRow(icon: "sparkles", tint: DS.primarySolid, title: "Replay the intro", chevron: true)
                    }
                    .buttonStyle(.plain)
                }

                Text("The Usual \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")")
                    .font(.dsCaption).foregroundStyle(DS.muted).frame(maxWidth: .infinity)
            }
            .padding(.horizontal, DS.gutter)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .navigationTitle("Settings")
        .task { status = await Notifications.authorizationStatus() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refresh() }
        }
        .sheet(isPresented: $showNewReminder, onDismiss: refresh) { ReminderEditView(reminder: nil) }
        .sheet(item: $editingReminder, onDismiss: refresh) { ReminderEditView(reminder: $0) }
        .sheet(isPresented: $editingProfile) { PersonEditView(person: store.me, isMe: true) }
        .confirmationDialog("Erase all people, photos, places and runs?", isPresented: $confirmErase, titleVisibility: .visible) {
            Button("Erase everything", role: .destructive) {
                store.eraseAll()
                Notifications.reschedule([], places: [])
            }
        }
    }

    private var statusText: String {
        switch status {
        case .authorized, .provisional, .ephemeral: "On"
        case .denied: "Off"
        default: "Not set"
        }
    }

    private func refresh() { Task { status = await Notifications.authorizationStatus() } }

    // MARK: Profile

    private var profileCard: some View {
        Button { editingProfile = true } label: {
            HStack(spacing: 14) {
                if let me = store.me {
                    PersonAvatar(person: me, size: 64)
                } else {
                    Image(systemName: "person.fill")
                        .font(.system(size: 26, weight: .medium))
                        .foregroundStyle(DS.muted)
                        .frame(width: 64, height: 64)
                        .background(DS.surface, in: RoundedRectangle(cornerRadius: 19, style: .continuous))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.me?.name ?? "Set up your profile").font(.dsTitle).foregroundStyle(DS.text)
                    Text(profileSubtitle).font(.dsCaption).foregroundStyle(DS.secondary).lineLimit(2)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(DS.muted)
            }
            .padding(16)
            .background(DS.raisedGradient, in: TicketShape(notchY: 0.5))
            .overlay(TicketShape(notchY: 0.5).stroke(Color.white.opacity(0.08)))
        }
        .buttonStyle(.plain)
    }

    private var profileSubtitle: String {
        guard let me = store.me else { return "Add your name, photo and your own usual" }
        if let u = store.headlineUsual(for: me.id) { return "Your usual: \(u.order.summary)" }
        return "Tap to add your own usual"
    }

    private var statsRow: some View {
        HStack(spacing: 10) {
            StatTile(value: store.people.count, label: "People") { router.tab = .people }
            StatTile(value: store.places.count, label: "Places") { router.tab = .places }
            StatTile(value: store.runsThisMonth(), label: "Runs / 30d") { router.tab = .run }
        }
    }

    // MARK: Reminders

    private var remindersSection: some View {
        SettingsGroup(title: "Run reminders",
                      footer: store.reminders.isEmpty ? "Get a nudge before the regular run, e.g. “Coffee, weekdays 10:30”." : nil) {
            if status == .denied && !store.reminders.isEmpty {
                SettingsRow(icon: "bell.slash.fill", tint: DS.negative, title: "Notifications are off",
                            subtitle: "Reminders won't fire until you allow them")
                RowDivider()
            }
            ForEach(store.reminders) { r in
                ReminderRow(reminder: r) { editingReminder = r }
                RowDivider()
            }
            Button { showNewReminder = true } label: {
                SettingsRow(icon: "plus", tint: DS.primarySolid, title: "Add reminder", titleColor: DS.primarySolid)
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Settings components

private struct StatTile: View {
    let value: Int
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(value)").font(.system(size: 26, weight: .semibold).monospacedDigit()).foregroundStyle(DS.text)
                    .contentTransition(.numericText())
                Text(label).font(.dsCaption).foregroundStyle(DS.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.radius))
            .overlay(RoundedRectangle(cornerRadius: DS.radius).stroke(Color.white.opacity(0.07)))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

struct SettingsGroup<Content: View>: View {
    let title: String
    var footer: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased()).font(.dsCaption.weight(.semibold)).foregroundStyle(DS.muted)
                .padding(.leading, 4)
            VStack(spacing: 0) { content }
                .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.radius))
                .overlay(RoundedRectangle(cornerRadius: DS.radius).stroke(Color.white.opacity(0.07)))
            if let footer {
                Text(footer).font(.dsCaption).foregroundStyle(DS.muted).padding(.horizontal, 4)
            }
        }
    }
}

struct RowDivider: View {
    var body: some View { Rectangle().fill(DS.border.opacity(0.7)).frame(height: 1).padding(.leading, 56) }
}

struct SettingsRow<Trailing: View>: View {
    let icon: String
    let tint: Color
    let title: String
    var subtitle: String? = nil
    var titleColor: Color = DS.text
    var chevron = false
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 32, height: 32)
                .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.dsBody.weight(.medium)).foregroundStyle(titleColor)
                if let subtitle { Text(subtitle).font(.dsCaption).foregroundStyle(DS.muted) }
            }
            Spacer(minLength: 0)
            trailing
            if chevron {
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(DS.muted)
            }
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
    }
}

extension SettingsRow where Trailing == EmptyView {
    init(icon: String, tint: Color, title: String, subtitle: String? = nil, titleColor: Color = DS.text, chevron: Bool = false) {
        self.init(icon: icon, tint: tint, title: title, subtitle: subtitle, titleColor: titleColor, chevron: chevron) { EmptyView() }
    }
}

private struct ReminderRow: View {
    @Environment(Store.self) private var store
    let reminder: Reminder
    let onTap: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(String(format: "%02d:%02d", reminder.hour, reminder.minute))
                    .font(.dsTitle.monospacedDigit()).foregroundStyle(reminder.isEnabled ? DS.text : DS.muted)
                Text(subtitle).font(.dsCaption).foregroundStyle(DS.muted)
            }
            Spacer()
            Toggle("", isOn: Binding(get: { reminder.isEnabled }, set: { on in
                var r = reminder
                r.isEnabled = on
                store.upsert(r)
                Notifications.reschedule(store.reminders, places: store.places)
            }))
            .labelsHidden()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
    }

    private var subtitle: String {
        let place = reminder.placeId.flatMap { store.place($0)?.name }
        return [reminder.title, place, WeekdayPicker.describe(reminder.weekdays)].compactMap { $0 }.joined(separator: " · ")
    }
}

struct ReminderEditView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Reminder
    @State private var time: Date
    @State private var confirmDelete = false
    private let isNew: Bool

    init(reminder: Reminder?) {
        isNew = reminder == nil
        let r = reminder ?? Reminder(title: "Coffee run", placeId: nil, hour: 10, minute: 30, weekdays: [2, 3, 4, 5, 6])
        _draft = State(initialValue: r)
        _time = State(initialValue: Calendar.current.date(from: DateComponents(hour: r.hour, minute: r.minute)) ?? .now)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.sectionGap) {
                    DSTextField(label: "Title", text: $draft.title, prompt: "Coffee run")
                    DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
                        .font(.dsBody).foregroundStyle(DS.text)
                        .padding(14)
                        .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.radius))
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Repeat").font(.dsCaption).foregroundStyle(DS.muted)
                        WeekdayPicker(selection: $draft.weekdays)
                    }
                    if !store.places.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Open the run at").font(.dsCaption).foregroundStyle(DS.muted)
                            FlowLayout(spacing: 8) {
                                SelectChip(title: "Ask me", isOn: draft.placeId == nil) { draft.placeId = nil }
                                ForEach(store.places) { p in
                                    SelectChip(title: p.name, isOn: draft.placeId == p.id) { draft.placeId = p.id }
                                }
                            }
                        }
                    }
                    if !isNew {
                        Button("Delete reminder", role: .destructive) { confirmDelete = true }
                            .font(.dsButton).foregroundStyle(DS.negative)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
                .padding(DS.gutter)
            }
            .screenBackground()
            .navigationTitle(isNew ? "New reminder" : "Edit reminder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }.disabled(draft.weekdays.isEmpty)
                }
            }
            .confirmationDialog("Delete this reminder?", isPresented: $confirmDelete) {
                Button("Delete", role: .destructive) {
                    store.deleteReminder(draft.id)
                    Notifications.reschedule(store.reminders, places: store.places)
                    dismiss()
                }
            }
        }
        .presentationBackground(DS.background)
    }

    private func save() async {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: time)
        draft.hour = comps.hour ?? 10
        draft.minute = comps.minute ?? 30
        if draft.title.trimmingCharacters(in: .whitespaces).isEmpty { draft.title = "Run" }
        store.upsert(draft)
        if await Notifications.authorizationStatus() == .notDetermined {
            await Notifications.requestAuthorization()
        }
        Notifications.reschedule(store.reminders, places: store.places)
        if isNew { Analytics.log(.reminderCreated) }
        dismiss()
    }
}

struct WeekdayPicker: View {
    @Binding var selection: [Int]

    /// Monday-first order of Calendar weekday numbers.
    static let order = [2, 3, 4, 5, 6, 7, 1]

    static func describe(_ days: [Int]) -> String {
        let set = Set(days)
        if set == Set(1...7) { return "Every day" }
        if set == Set(2...6) { return "Weekdays" }
        if set == [1, 7] { return "Weekends" }
        let symbols = Calendar.current.shortWeekdaySymbols
        return order.filter(set.contains).map { symbols[$0 - 1] }.joined(separator: ", ")
    }

    var body: some View {
        let symbols = Calendar.current.veryShortWeekdaySymbols
        let full = Calendar.current.weekdaySymbols
        HStack(spacing: 6) {
            ForEach(Self.order, id: \.self) { day in
                let isOn = selection.contains(day)
                Button {
                    if isOn { selection.removeAll { $0 == day } } else { selection.append(day) }
                } label: {
                    Text(symbols[day - 1])
                        .font(.dsBody.weight(.semibold))
                        .foregroundStyle(isOn ? DS.onPrimary : DS.secondary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(isOn ? AnyShapeStyle(DS.primary) : AnyShapeStyle(DS.surface), in: RoundedRectangle(cornerRadius: DS.chipRadius))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(full[day - 1])
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }
}
