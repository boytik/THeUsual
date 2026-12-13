import SwiftUI

struct PlacesView: View {
    @Environment(Store.self) private var store
    @State private var filter: PlaceKind?
    @State private var newPlaceKind: PlaceKind?
    @State private var showNew = false
    #if DEBUG
    @State private var debugPlaceId: UUID?
    #endif

    private var kindsInUse: [PlaceKind] { PlaceKind.allCases.filter { k in store.places.contains { $0.kind == k } } }
    private var shown: [Place] { store.sortedPlaces.filter { filter == nil || $0.kind == filter } }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                if store.places.isEmpty {
                    emptyState
                } else {
                    if kindsInUse.count > 1 { filterBar }
                    ForEach(shown) { place in
                        NavigationLink(value: place.id) { PlaceCard(place: place) }
                            .buttonStyle(.plain)
                    }
                    quickAdd
                }
            }
            .padding(.horizontal, DS.gutter)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .navigationTitle("Places")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showNew = true } label: { Image(systemName: "plus") }.accessibilityLabel("Add place")
            }
        }
        .navigationDestination(for: UUID.self) { PlaceDetailView(placeId: $0) }
        .sheet(isPresented: $showNew) { PlaceEditView(place: nil) }
        .sheet(item: $newPlaceKind) { PlaceEditView(place: nil, kind: $0) }
        .onChange(of: kindsInUse) { _, kinds in if let f = filter, !kinds.contains(f) { filter = nil } }
        #if DEBUG
        .navigationDestination(item: $debugPlaceId) { PlaceDetailView(placeId: $0) }
        .onAppear {
            if UserDefaults.standard.bool(forKey: "debugOpenFirstPlace") { debugPlaceId = store.sortedPlaces.first?.id }
        }
        #endif
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                SelectChip(title: "All · \(store.places.count)", isOn: filter == nil) { filter = nil }
                ForEach(kindsInUse) { kind in
                    let n = store.places.filter { $0.kind == kind }.count
                    SelectChip(title: "\(kind.title) · \(n)", isOn: filter == kind) { filter = filter == kind ? nil : kind }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 20) {
            EmptyState(systemImage: "mappin.and.ellipse", title: "Where do you usually go?",
                       message: "Add the coffee shop, lunch spot or bar you order from. Everyone can have a different usual at each one.")
            VStack(spacing: 10) {
                ForEach(PlaceKind.allCases) { kind in
                    Button { newPlaceKind = kind } label: {
                        HStack(spacing: 12) {
                            PlaceIcon(kind: kind, size: 40)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Add a \(kind == .other ? "place" : kind.title.lowercased() + " spot")")
                                    .font(.dsBody.weight(.semibold)).foregroundStyle(DS.text)
                                Text("e.g. \(kind.placeholderName)").font(.dsCaption).foregroundStyle(DS.muted)
                            }
                            Spacer()
                            Image(systemName: "plus.circle.fill").font(.system(size: 22)).foregroundStyle(DS.kindColor(kind))
                        }
                        .padding(12)
                        .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.radius))
                        .overlay(RoundedRectangle(cornerRadius: DS.radius).stroke(Color.white.opacity(0.07)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.top, 20)
    }

    private var quickAdd: some View {
        let missing = PlaceKind.allCases.filter { $0 != .other && !kindsInUse.contains($0) }
        return Group {
            if !missing.isEmpty && filter == nil {
                VStack(alignment: .leading, spacing: 8) {
                    Text("ADD ANOTHER").font(.dsCaption.weight(.semibold)).foregroundStyle(DS.muted).padding(.leading, 4)
                    HStack(spacing: 8) {
                        ForEach(missing) { kind in
                            Button { newPlaceKind = kind } label: {
                                Label(kind.title, systemImage: kind.symbol)
                                    .font(.dsBody.weight(.medium))
                                    .foregroundStyle(DS.kindColor(kind))
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.chipRadius))
                                    .overlay(RoundedRectangle(cornerRadius: DS.chipRadius)
                                        .stroke(DS.kindColor(kind).opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.top, 8)
            }
        }
    }
}

struct PlaceIcon: View {
    let kind: PlaceKind
    var size: CGFloat = 44

    var body: some View {
        let color = DS.kindColor(kind)
        Image(systemName: kind.filledSymbol)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous).stroke(color.opacity(0.25)))
            .accessibilityHidden(true)
    }
}

struct AvatarStack: View {
    @Environment(Store.self) private var store
    let people: [Person]
    var size: CGFloat = 30
    var limit = 5

    var body: some View {
        HStack(spacing: -size * 0.16) {
            ForEach(people.prefix(limit)) { p in
                PersonAvatar(person: p, size: size)
                    .overlay(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).stroke(DS.surface, lineWidth: 2))
            }
            if people.count > limit {
                Text("+\(people.count - limit)")
                    .font(.system(size: size * 0.36, weight: .semibold))
                    .foregroundStyle(DS.text)
                    .frame(width: size, height: size)
                    .background(DS.selected, in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).stroke(DS.surface, lineWidth: 2))
            }
        }
        .accessibilityElement()
        .accessibilityLabel(people.map(\.name).joined(separator: ", "))
    }
}

struct PlaceCard: View {
    @Environment(Store.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(\.openURL) private var openURL
    let place: Place

    var body: some View {
        let usuals = store.usuals(at: place.id)
        let people = usuals.compactMap { store.person($0.personId) }
        let runs = store.runs(at: place.id)
        let top = store.popularItems(at: place.id).first
        let color = DS.kindColor(place.kind)

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                PlaceIcon(kind: place.kind, size: 48)
                VStack(alignment: .leading, spacing: 3) {
                    Text(place.name).font(.dsSection).foregroundStyle(DS.text).lineLimit(1)
                    HStack(spacing: 4) {
                        Text(place.kind.title).foregroundStyle(color)
                        if let address = place.trimmedAddress {
                            Text("·")
                            Text(address).lineLimit(1)
                        }
                    }
                    .font(.dsCaption)
                    .foregroundStyle(DS.muted)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(DS.muted)
            }

            DashedDivider()

            if people.isEmpty {
                Text("No one has a usual here yet").font(.dsTicket).foregroundStyle(DS.muted)
            } else {
                HStack(spacing: 10) {
                    AvatarStack(people: people)
                    Text("\(people.count) usual\(people.count == 1 ? "" : "s")")
                        .font(.dsCaption.weight(.medium)).foregroundStyle(DS.secondary)
                    Spacer(minLength: 0)
                }
            }

            if let top {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("TOP").font(.system(size: 10, weight: .bold)).foregroundStyle(color)
                        .padding(.horizontal, 6).padding(.vertical, 3)
                        .background(color.opacity(0.14), in: Capsule())
                    Text(top.order.summary).font(.dsTicket).foregroundStyle(DS.text).lineLimit(1)
                    Spacer(minLength: 0)
                    Text("×\(top.count)").font(.dsCaption.monospacedDigit()).foregroundStyle(DS.muted)
                }
            }

            HStack(spacing: 8) {
                Label(lastRunText(runs), systemImage: "clock")
                    .font(.dsCaption).foregroundStyle(DS.muted)
                Spacer(minLength: 0)
                if let url = place.mapsURL {
                    Button { openURL(url) } label: {
                        Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(DS.text)
                            .frame(width: 40, height: 36)
                            .background(DS.raised, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .frame(minHeight: 44)
                    .accessibilityLabel("Directions to \(place.name)")
                }
                Button {
                    router.pendingRunPlaceId = place.id
                    router.tab = .run
                } label: {
                    Label("Run", systemImage: "play.fill")
                        .font(.dsButton).foregroundStyle(DS.onPrimary)
                        .padding(.horizontal, 16).frame(minHeight: 36)
                        .background(DS.primary, in: Capsule())
                }
                .buttonStyle(.plain)
                .frame(minHeight: 44)
                .disabled(usuals.isEmpty)
                .opacity(usuals.isEmpty ? 0.4 : 1)
                .accessibilityLabel("Start a run at \(place.name)")
            }
        }
        .padding(16)
        .background {
            ZStack(alignment: .topTrailing) {
                DS.surface
                RadialGradient(colors: [color.opacity(0.16), .clear], center: .topTrailing, startRadius: 0, endRadius: 220)
            }
            .clipShape(TicketShape(notchY: 0.36))
        }
        .overlay(TicketShape(notchY: 0.36).stroke(Color.white.opacity(0.07)))
        .contentShape(TicketShape(notchY: 0.36))
    }

    private func lastRunText(_ runs: [Run]) -> String {
        guard let last = runs.first else { return "No runs yet" }
        return "\(runs.count) run\(runs.count == 1 ? "" : "s") · last \(last.date.formatted(.relative(presentation: .named)))"
    }
}

// MARK: - Detail

struct PlaceDetailView: View {
    let placeId: UUID
    @Environment(Store.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var editing = false
    @State private var confirmDelete = false
    @State private var editingUsual: Usual?
    @State private var addingFor: Person?
    @State private var pickingPerson = false

    var body: some View {
        if let place = store.place(placeId) {
            content(place)
        } else {
            Color.clear.screenBackground().onAppear { dismiss() }
        }
    }

    private func content(_ place: Place) -> some View {
        let usuals = store.usuals(at: place.id)
        let runs = store.runs(at: place.id)
        let popular = store.popularItems(at: place.id)
        let without = store.sortedPeople.filter { p in !usuals.contains { $0.personId == p.id } }
        let color = DS.kindColor(place.kind)

        return ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header(place, color: color)

                HStack(spacing: 10) {
                    statTile("\(usuals.count)", "Usuals")
                    statTile("\(runs.count)", "Runs")
                    statTile(runs.first.map { $0.date.formatted(.relative(presentation: .named, unitsStyle: .abbreviated)) } ?? "—", "Last run")
                }

                Button {
                    router.pendingRunPlaceId = place.id
                    router.tab = .run
                } label: {
                    HStack(spacing: 8) { Image(systemName: "play.fill"); Text("Start a run here") }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(usuals.isEmpty)

                // Who orders here
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Who orders here", trailing: without.isEmpty ? nil : AnyView(
                        Button("Add") { pickingPerson = true }.font(.dsButton)
                    ))
                    if usuals.isEmpty {
                        SurfaceCard {
                            Text(store.people.isEmpty ? "Add people first, then save what they get here."
                                                      : "Nobody has a usual here yet. Tap Add to save someone's order.")
                                .font(.dsBody).foregroundStyle(DS.secondary)
                        }
                    }
                    ForEach(usuals) { usual in
                        if let person = store.person(usual.personId) {
                            Button { editingUsual = usual } label: { personUsualRow(person, usual) }
                                .buttonStyle(.plain)
                        }
                    }
                }

                // Menu
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Menu", trailing: AnyView(Button("Edit") { editing = true }.font(.dsButton)))
                    if place.menuItems.isEmpty {
                        SurfaceCard {
                            Text("Add the items people order here. They'll show up as quick picks when you save a usual.")
                                .font(.dsBody).foregroundStyle(DS.secondary)
                        }
                    } else {
                        FlowLayout(spacing: 8) {
                            ForEach(place.menuItems, id: \.self) { item in
                                Text(item).font(.dsBody).foregroundStyle(DS.text)
                                    .padding(.horizontal, 12).frame(minHeight: 34)
                                    .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.chipRadius))
                                    .overlay(RoundedRectangle(cornerRadius: DS.chipRadius).stroke(DS.border))
                            }
                        }
                    }
                }

                // Popular
                if !popular.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeader(title: "Popular here")
                        let maxCount = popular.first?.count ?? 1
                        VStack(spacing: 10) {
                            ForEach(popular.prefix(5)) { t in
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(t.order.summary).font(.dsTicket).foregroundStyle(DS.text).lineLimit(1)
                                        Spacer()
                                        Text("×\(t.count)").font(.dsCaption.monospacedDigit().weight(.semibold)).foregroundStyle(color)
                                    }
                                    GeometryReader { geo in
                                        Capsule().fill(DS.border)
                                            .overlay(alignment: .leading) {
                                                Capsule().fill(color.opacity(0.8))
                                                    .frame(width: geo.size.width * CGFloat(t.count) / CGFloat(maxCount))
                                            }
                                    }
                                    .frame(height: 4)
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                        .padding(14)
                        .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.radius))
                    }
                }

                // Recent runs
                if !runs.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeader(title: "Recent runs")
                        ForEach(runs.prefix(3)) { run in
                            let totals = Round(placeId: run.placeId, lines: run.lines).totals
                            let people = run.lines.compactMap { store.person($0.personId) }
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(run.date.formatted(date: .abbreviated, time: .shortened))
                                        .font(.dsCaption.weight(.semibold)).foregroundStyle(DS.muted)
                                    Spacer()
                                    AvatarStack(people: people, size: 22, limit: 4)
                                }
                                ForEach(totals) { t in
                                    Text("\(t.count)× \(t.order.summary)").font(.dsTicket).foregroundStyle(DS.secondary)
                                }
                            }
                            .padding(14)
                            .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.radius))
                        }
                    }
                }

                Button("Delete \(place.name)", role: .destructive) { confirmDelete = true }
                    .font(.dsButton).foregroundStyle(DS.negative)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .padding(.horizontal, DS.gutter)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .primaryAction) { Button("Edit") { editing = true } } }
        .sheet(isPresented: $editing) { PlaceEditView(place: place) }
        .sheet(item: $editingUsual) { UsualEditView(personId: $0.personId, usual: $0) }
        .sheet(item: $addingFor) { UsualEditView(personId: $0.id, usual: nil, placeId: place.id) }
        .sheet(isPresented: $pickingPerson) {
            PersonPickerSheet(people: without) { person in
                pickingPerson = false
                Task { try? await Task.sleep(for: .milliseconds(350)); addingFor = person }
            }
        }
        .confirmationDialog("Delete \(place.name)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete place and its usuals", role: .destructive) { store.deletePlace(place.id) }
        } message: {
            Text("Everyone's usual at this place and its run history will be removed.")
        }
    }

    private func header(_ place: Place, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                PlaceIcon(kind: place.kind, size: 64)
                VStack(alignment: .leading, spacing: 4) {
                    Text(place.name).font(.dsTitle).foregroundStyle(DS.text)
                    Text(place.kind.title.uppercased()).font(.dsCaption.weight(.bold)).foregroundStyle(color)
                }
                Spacer(minLength: 0)
            }
            if let address = place.trimmedAddress {
                HStack(spacing: 10) {
                    Image(systemName: "mappin").foregroundStyle(DS.muted)
                    Text(address).font(.dsBody).foregroundStyle(DS.secondary).textSelection(.enabled)
                    Spacer(minLength: 0)
                    if let url = place.mapsURL {
                        Button { openURL(url) } label: {
                            Label("Directions", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                                .font(.dsCaption.weight(.semibold)).foregroundStyle(DS.text)
                                .padding(.horizontal, 12).frame(minHeight: 34)
                                .background(DS.raised, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .frame(minHeight: 44)
                    }
                }
            }
            if let note = place.note, !note.isEmpty {
                DashedDivider()
                Label(note, systemImage: "lightbulb").font(.dsCaption).foregroundStyle(DS.secondary)
            }
        }
        .padding(18)
        .background {
            ZStack(alignment: .topTrailing) {
                DS.raisedGradient
                RadialGradient(colors: [color.opacity(0.22), .clear], center: .topTrailing, startRadius: 0, endRadius: 260)
            }
            .clipShape(TicketShape(notchY: 0.55))
        }
        .overlay(TicketShape(notchY: 0.55).stroke(Color.white.opacity(0.08)))
    }

    private func statTile(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(size: 22, weight: .semibold).monospacedDigit()).foregroundStyle(DS.text)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.dsCaption).foregroundStyle(DS.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.radius))
        .overlay(RoundedRectangle(cornerRadius: DS.radius).stroke(Color.white.opacity(0.07)))
        .accessibilityElement(children: .combine)
    }

    private func personUsualRow(_ person: Person, _ usual: Usual) -> some View {
        HStack(spacing: 12) {
            PersonAvatar(person: person, size: 40)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(person.name).font(.dsCaption.weight(.semibold)).foregroundStyle(DS.secondary)
                    if person.hasWarnings {
                        Image(systemName: "exclamationmark.triangle.fill").font(.caption2).foregroundStyle(DS.negative)
                            .accessibilityLabel("Has allergies or no-go items")
                    }
                }
                Text(usual.order.summary).font(.dsTicket).foregroundStyle(DS.text)
                if !usual.order.note.isEmpty {
                    Text(usual.order.note).font(.dsCaption).foregroundStyle(DS.muted)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "pencil").font(.caption).foregroundStyle(DS.muted)
        }
        .padding(12)
        .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.radius))
        .overlay(RoundedRectangle(cornerRadius: DS.radius).stroke(Color.white.opacity(0.07)))
    }
}

struct PersonPickerSheet: View {
    let people: [Person]
    let onPick: (Person) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(people) { p in
                        Button { onPick(p) } label: {
                            HStack(spacing: 12) {
                                PersonAvatar(person: p, size: 36)
                                Text(p.name).font(.dsBody.weight(.semibold)).foregroundStyle(DS.text)
                                Spacer()
                                Image(systemName: "plus.circle.fill").foregroundStyle(DS.primarySolid)
                            }
                            .padding(.horizontal, 12)
                            .frame(minHeight: 56)
                            .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.radius))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(DS.gutter)
            }
            .screenBackground()
            .navigationTitle("Whose usual?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(DS.background)
    }
}

// MARK: - Edit

struct PlaceEditView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Place
    @State private var menuText = ""
    private let isNew: Bool

    init(place: Place?, kind: PlaceKind = .coffee) {
        isNew = place == nil
        _draft = State(initialValue: place ?? Place(name: "", kind: kind))
    }

    private var addressBinding: Binding<String> {
        Binding(get: { draft.address ?? "" }, set: { draft.address = $0.isEmpty ? nil : $0 })
    }
    private var noteBinding: Binding<String> {
        Binding(get: { draft.note ?? "" }, set: { draft.note = $0.isEmpty ? nil : $0 })
    }
    private var suggestions: [String] { draft.kind.suggestedMenu.filter { !draft.menuItems.contains($0) } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.sectionGap) {
                    HStack(spacing: 12) {
                        PlaceIcon(kind: draft.kind, size: 52)
                        DSTextField(label: "Name", text: $draft.name, prompt: "e.g. \(draft.kind.placeholderName)")
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Type").font(.dsCaption).foregroundStyle(DS.muted)
                        SegmentedPicker(options: PlaceKind.allCases, selection: $draft.kind) { $0.title }
                    }
                    DSTextField(label: "Address (optional)", text: addressBinding, prompt: "Street, area or mall")
                        .textContentType(.fullStreetAddress)
                    DSTextField(label: "Note (optional)", text: noteBinding, prompt: "e.g. Cash only, ask for a carrier", axis: .vertical)

                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeader(title: "Menu")
                        Text("Items people order here. Used as quick picks when saving a usual.")
                            .font(.dsCaption).foregroundStyle(DS.muted)
                        if !draft.menuItems.isEmpty {
                            FlowLayout(spacing: 8) {
                                ForEach(draft.menuItems, id: \.self) { item in
                                    Button { draft.menu?.removeAll { $0 == item } } label: {
                                        HStack(spacing: 6) {
                                            Text(item)
                                            Image(systemName: "xmark").font(.caption2.weight(.bold))
                                        }
                                        .font(.dsBody.weight(.medium)).foregroundStyle(DS.text)
                                        .padding(.horizontal, 12).frame(minHeight: 36)
                                        .background(DS.selected, in: RoundedRectangle(cornerRadius: DS.chipRadius))
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Remove \(item)")
                                }
                            }
                        }
                        HStack(spacing: 8) {
                            DSTextField(label: "Add item", text: $menuText, prompt: "e.g. Oat latte").onSubmit(addMenuItem)
                            Button(action: addMenuItem) {
                                Image(systemName: "plus").frame(width: 44, height: 44)
                                    .background(DS.raised, in: RoundedRectangle(cornerRadius: DS.fieldRadius))
                            }
                            .padding(.top, 18)
                            .disabled(menuText.trimmingCharacters(in: .whitespaces).isEmpty)
                            .accessibilityLabel("Add menu item")
                        }
                        if !suggestions.isEmpty {
                            Text("Suggestions").font(.dsCaption).foregroundStyle(DS.muted)
                            FlowLayout(spacing: 8) {
                                ForEach(suggestions, id: \.self) { item in
                                    Button { add(item) } label: {
                                        Label(item, systemImage: "plus").font(.dsBody).foregroundStyle(DS.secondary)
                                            .padding(.horizontal, 12).frame(minHeight: 36)
                                            .overlay(RoundedRectangle(cornerRadius: DS.chipRadius)
                                                .stroke(DS.border, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                .padding(DS.gutter)
            }
            .screenBackground()
            .navigationTitle(isNew ? "New place" : "Edit place")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        addMenuItem()
                        draft.name = draft.name.trimmingCharacters(in: .whitespaces)
                        store.upsert(draft)
                        dismiss()
                    }
                    .disabled(draft.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationBackground(DS.background)
    }

    private func add(_ item: String) {
        guard !draft.menuItems.contains(where: { $0.caseInsensitiveCompare(item) == .orderedSame }) else { return }
        draft.menu = draft.menuItems + [item]
    }

    private func addMenuItem() {
        let item = menuText.trimmingCharacters(in: .whitespaces)
        guard !item.isEmpty else { return }
        add(item)
        menuText = ""
    }
}
