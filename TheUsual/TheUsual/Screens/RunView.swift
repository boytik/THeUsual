import SwiftUI

struct RunView: View {
    @Environment(Store.self) private var store
    @Environment(AppRouter.self) private var router
    @State private var placeId: UUID?
    @State private var selected: [UUID] = []
    @State private var overrides: [UUID: OrderItem] = [:]
    @State private var editingPerson: Person?
    @State private var showBarista = false
    @State private var copied = false
    @State private var showHistory = false

    private var peopleById: [UUID: Person] { Dictionary(uniqueKeysWithValues: store.people.map { ($0.id, $0) }) }

    private func order(for personId: UUID, at placeId: UUID) -> OrderItem {
        overrides[personId] ?? store.usual(personId: personId, placeId: placeId)?.order ?? OrderItem(item: "")
    }

    private func round(at placeId: UUID) -> Round {
        Round(placeId: placeId, lines: selected.map { RunLine(personId: $0, order: order(for: $0, at: placeId)) })
    }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: DS.sectionGap) {
                if store.places.isEmpty || store.people.isEmpty {
                    EmptyState(systemImage: "list.bullet.rectangle",
                               title: "Nothing to run yet",
                               message: "Add a person and their usual at a place. Then come back here to build the round.",
                               actionTitle: "Go to People") { router.tab = .people }
                        .padding(.top, 60)
                } else {
                    placePicker
                    if let placeId {
                        peoplePicker(placeId)
                        if !selected.isEmpty { receipt(placeId) }
                    }
                }
            }
            .padding(.horizontal, DS.gutter)
            .padding(.bottom, 24)
        }
        #if DEBUG
        .task {
            guard UserDefaults.standard.bool(forKey: "debugSelectLastRun") else { return }
            try? await Task.sleep(for: .milliseconds(400))
            proxy.scrollTo("receipt", anchor: .top)
        }
        #endif
        }
        .screenBackground()
        .navigationTitle("Run")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showHistory = true } label: { Image(systemName: "clock.arrow.circlepath") }
                    .accessibilityLabel("Past runs")
                    .disabled(store.runs.isEmpty)
            }
        }
        .onAppear(perform: consumePendingPlace)
        .onChange(of: router.pendingRunPlaceId) { _, _ in consumePendingPlace() }
        .onChange(of: placeId) { _, _ in overrides = [:] }
        .sheet(item: $editingPerson) { person in
            if let placeId {
                OneOffOrderSheet(person: person, placeId: placeId, initial: order(for: person.id, at: placeId)) { newOrder in
                    overrides[person.id] = newOrder
                }
            }
        }
        .sheet(isPresented: $showHistory) { RunHistoryView() }
        .fullScreenCover(isPresented: $showBarista) {
            if let placeId { BaristaView(placeName: store.place(placeId)?.name ?? "", totals: round(at: placeId).totals) }
        }
    }

    private func consumePendingPlace() {
        #if DEBUG
        defer {
            if UserDefaults.standard.bool(forKey: "debugSelectLastRun"), selected.isEmpty,
               let placeId, let last = store.lastRun(at: placeId) {
                selected = last.lines.map(\.personId).filter { peopleById[$0] != nil }
            }
        }
        #endif
        if let pending = router.pendingRunPlaceId, store.place(pending) != nil {
            placeId = pending
            router.pendingRunPlaceId = nil
        } else if placeId == nil || store.place(placeId!) == nil {
            placeId = store.runs.first?.placeId ?? store.places.first?.id
        }
    }

    // MARK: Place

    private var placePicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "1. Where to?")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(store.places) { place in
                        Button { placeId = place.id } label: {
                            HStack(spacing: 6) {
                                Image(systemName: place.kind.symbol)
                                Text(place.name)
                            }
                            .font(.dsBody.weight(.medium))
                            .foregroundStyle(placeId == place.id ? DS.text : DS.secondary)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(placeId == place.id ? DS.selected : DS.surface, in: RoundedRectangle(cornerRadius: DS.chipRadius))
                            .overlay(RoundedRectangle(cornerRadius: DS.chipRadius).stroke(placeId == place.id ? DS.primarySolid.opacity(0.5) : DS.border))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(placeId == place.id ? .isSelected : [])
                    }
                }
            }
        }
    }

    // MARK: People

    private func peoplePicker(_ placeId: UUID) -> some View {
        let people = store.sortedPeople
        let withUsual = people.filter { store.usual(personId: $0.id, placeId: placeId) != nil }
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "2. Who's in?", trailing: AnyView(
                Text("\(selected.count) selected").font(.dsCaption).foregroundStyle(DS.muted)
            ))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    if let last = store.lastRun(at: placeId) {
                        SelectChip(title: "Same as last time", isOn: false) {
                            selected = last.lines.map(\.personId).filter { peopleById[$0] != nil }
                            overrides = [:]
                        }
                    }
                    if !withUsual.isEmpty {
                        SelectChip(title: "Everyone with a usual here", isOn: false) {
                            selected = withUsual.map(\.id)
                        }
                    }
                    ForEach(store.circles) { circle in
                        SelectChip(title: circle.name, isOn: false) {
                            for m in store.members(of: circle.id) where !selected.contains(m.id) { selected.append(m.id) }
                        }
                    }
                    if !selected.isEmpty {
                        SelectChip(title: "Clear", isOn: false) { selected = []; overrides = [:] }
                    }
                }
            }
            ForEach(people) { person in
                let usual = store.usual(personId: person.id, placeId: placeId)
                let isIn = selected.contains(person.id)
                Button {
                    if isIn { selected.removeAll { $0 == person.id }; overrides[person.id] = nil } else { selected.append(person.id) }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: isIn ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 22))
                            .foregroundStyle(isIn ? DS.primarySolid : DS.muted)
                        PersonAvatar(person: person, size: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(person.name).font(.dsBody.weight(.semibold)).foregroundStyle(DS.text)
                            Text(usual?.order.summary ?? "No usual here")
                                .font(.dsCaption).foregroundStyle(usual == nil ? DS.muted : DS.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        if person.hasWarnings {
                            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(DS.negative)
                                .accessibilityLabel("Has allergies or no-go items")
                        }
                    }
                    .padding(.horizontal, 12)
                    .frame(minHeight: 56)
                    .background(isIn ? DS.raised : DS.surface, in: RoundedRectangle(cornerRadius: DS.radius))
                    .overlay(RoundedRectangle(cornerRadius: DS.radius).stroke(isIn ? DS.primarySolid.opacity(0.35) : Color.white.opacity(0.06)))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isIn ? .isSelected : [])
            }
        }
    }

    // MARK: Receipt

    private func receipt(_ placeId: UUID) -> some View {
        let round = round(at: placeId)
        let totals = round.totals
        let warnings = round.warnings(people: peopleById)
        let placeName = store.place(placeId)?.name ?? ""
        let text = round.shareText(placeName: placeName, people: peopleById)

        return VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "3. The round").id("receipt")

            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(placeName.uppercased()).font(.dsCaption.weight(.semibold)).foregroundStyle(DS.muted)
                    Spacer()
                    Text(Date.now.formatted(date: .omitted, time: .shortened)).font(.dsCaption.monospacedDigit()).foregroundStyle(DS.muted)
                }

                if totals.isEmpty {
                    Text("No orders yet. Tap a name below to add one for today.").font(.dsBody).foregroundStyle(DS.secondary)
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(totals) { t in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text("\(t.count)×").font(.dsTitle.monospacedDigit()).foregroundStyle(DS.primarySolid)
                                    .frame(minWidth: 36, alignment: .leading)
                                Text(t.order.summary).font(.dsTicket).foregroundStyle(DS.text)
                            }
                        }
                    }
                }

                if !warnings.isEmpty {
                    DashedDivider()
                    VStack(alignment: .leading, spacing: 6) {
                        Text("HEADS UP").font(.dsCaption.weight(.semibold)).foregroundStyle(DS.negative)
                        ForEach(warnings) { w in
                            Label("\(w.personName): \(w.text)", systemImage: "exclamationmark.triangle.fill")
                                .font(.dsCaption).foregroundStyle(DS.negative)
                        }
                    }
                }

                DashedDivider()

                VStack(alignment: .leading, spacing: 10) {
                    Text("WHO GETS WHAT · tap to change for today").font(.dsCaption.weight(.semibold)).foregroundStyle(DS.muted)
                    ForEach(round.lines, id: \.personId) { line in
                        if let p = peopleById[line.personId] {
                            Button { editingPerson = p } label: {
                                HStack(alignment: .top, spacing: 10) {
                                    PersonAvatar(person: p, size: 26)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(p.name).font(.dsCaption.weight(.semibold)).foregroundStyle(DS.secondary)
                                        if line.order.isEmpty {
                                            Text("Needs an order").font(.dsTicket).foregroundStyle(DS.negative)
                                        } else {
                                            Text(line.order.summary).font(.dsTicket).foregroundStyle(DS.text)
                                            if !line.order.note.isEmpty {
                                                Text(line.order.note).font(.dsCaption).foregroundStyle(DS.muted)
                                            }
                                        }
                                    }
                                    Spacer()
                                    if overrides[p.id] != nil { Tag(text: "Today only", tone: .accent) }
                                    Image(systemName: "pencil").font(.caption).foregroundStyle(DS.muted)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(18)
            .background(DS.raisedGradient, in: TicketShape(notchY: 0.08))
            .overlay(TicketShape(notchY: 0.08).stroke(Color.white.opacity(0.08)))

            HStack(spacing: 10) {
                Button {
                    UIPasteboard.general.string = text
                    copied = true
                    Analytics.log(.roundShared, ["method": "copy", "people": round.filledLines.count])
                    Task { try? await Task.sleep(for: .seconds(1.5)); copied = false }
                } label: {
                    Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(SecondaryButtonStyle())

                ShareLink(item: text) { Label("Share", systemImage: "square.and.arrow.up") }
                    .buttonStyle(SecondaryButtonStyle())
                    .simultaneousGesture(TapGesture().onEnded {
                        Analytics.log(.roundShared, ["method": "share", "people": round.filledLines.count])
                    })
            }
            .disabled(totals.isEmpty)

            Button { showBarista = true } label: {
                Label("Show to barista", systemImage: "rectangle.expand.vertical")
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(totals.isEmpty)

            Button {
                store.save(Run(placeId: placeId, lines: round.filledLines))
                selected = []
                overrides = [:]
            } label: {
                HStack { Image(systemName: "checkmark.seal"); Text("Done, save this run") }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(totals.isEmpty)

            if !round.missing().isEmpty {
                Text("\(round.missing().count) without an order won't be included.")
                    .font(.dsCaption).foregroundStyle(DS.muted)
            }
        }
    }
}

struct OneOffOrderSheet: View {
    let person: Person
    let placeId: UUID
    let onApply: (OrderItem) -> Void
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: OrderItem
    @State private var saveAsUsual = false

    init(person: Person, placeId: UUID, initial: OrderItem, onApply: @escaping (OrderItem) -> Void) {
        self.person = person
        self.placeId = placeId
        self.onApply = onApply
        _draft = State(initialValue: initial)
        _saveAsUsual = State(initialValue: initial.isEmpty)
    }

    var body: some View {
        let otherUsuals = store.usuals(for: person.id).filter { $0.placeId != placeId }
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.sectionGap) {
                    if !otherUsuals.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionHeader(title: "From their other usuals")
                            ForEach(otherUsuals) { u in
                                Button { draft = u.order } label: { UsualRow(usual: u) }.buttonStyle(.plain)
                            }
                        }
                    }
                    OrderFields(order: $draft, menu: store.place(placeId)?.menuItems ?? [])
                    Toggle("Also save as \(person.name.split(separator: " ").first.map(String.init) ?? "their")'s usual here", isOn: $saveAsUsual)
                        .font(.dsBody).foregroundStyle(DS.text)
                        .padding(14)
                        .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.radius))
                }
                .padding(DS.gutter)
            }
            .screenBackground()
            .navigationTitle(person.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        if saveAsUsual && !draft.isEmpty {
                            let existing = store.usual(personId: person.id, placeId: placeId)
                            store.upsert(Usual(id: existing?.id ?? UUID(), personId: person.id, placeId: placeId, order: draft))
                        }
                        onApply(draft)
                        dismiss()
                    }
                    .disabled(draft.isEmpty)
                }
            }
        }
        .presentationBackground(DS.background)
    }
}

struct BaristaView: View {
    let placeName: String
    let totals: [Round.Total]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(placeName).font(.dsSection).foregroundStyle(DS.muted)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(DS.text).frame(width: 44, height: 44)
                        .background(DS.surface, in: Circle())
                }
                .accessibilityLabel("Close")
            }
            .padding(.bottom, 16)
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    ForEach(totals) { t in
                        HStack(alignment: .firstTextBaseline, spacing: 16) {
                            Text("\(t.count)×").font(.dsHero).foregroundStyle(DS.primarySolid)
                            Text(t.order.summary).font(.system(.title, design: .monospaced, weight: .semibold)).foregroundStyle(DS.text)
                        }
                    }
                }
            }
        }
        .padding(DS.gutter)
        .screenBackground()
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}

struct RunHistoryView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.runs) { run in
                    let round = Round(placeId: run.placeId, lines: run.lines)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(store.place(run.placeId)?.name ?? "Place").font(.dsBody.weight(.semibold)).foregroundStyle(DS.text)
                            Spacer()
                            Text(run.date.formatted(date: .abbreviated, time: .shortened)).font(.dsCaption).foregroundStyle(DS.muted)
                        }
                        ForEach(round.totals) { t in
                            Text("\(t.count)× \(t.order.summary)").font(.dsTicket).foregroundStyle(DS.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                    .listRowBackground(DS.surface)
                    .swipeActions {
                        Button("Delete", role: .destructive) { store.deleteRun(run.id) }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .screenBackground()
            .navigationTitle("Past runs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationBackground(DS.background)
    }
}
