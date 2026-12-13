import SwiftUI

struct PeopleListView: View {
    @Environment(Store.self) private var store
    @State private var search = ""
    @State private var editing: Person?
    @State private var showNewPerson = false
    @State private var showMeSetup = false
    #if DEBUG
    @State private var debugPersonId: UUID?
    #endif

    private var filtered: [Person] {
        let all = store.sortedPeople
        guard !search.isEmpty else { return all }
        return all.filter { p in
            p.name.localizedCaseInsensitiveContains(search)
                || (p.phone ?? "").contains(search)
                || store.usuals(for: p.id).contains { $0.order.summary.localizedCaseInsensitiveContains(search) }
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                if store.people.isEmpty {
                    EmptyState(systemImage: "person.crop.rectangle.stack",
                               title: "No one here yet",
                               message: "Add the people you usually order for. You'll type their order once and never ask again.",
                               actionTitle: "Add a person") { showNewPerson = true }
                        .padding(.top, 40)
                }
                if store.me == nil && search.isEmpty {
                    MeSetupCard { showMeSetup = true }
                }
                ForEach(filtered) { person in
                    PersonTicketCard(person: person)
                        .contextMenu {
                            Button(person.isFavorite ? "Remove from favorites" : "Add to favorites",
                                   systemImage: person.isFavorite ? "star.slash" : "star") {
                                store.toggleFavorite(person.id)
                            }
                            Button("Edit", systemImage: "pencil") { editing = person }
                            ShareLink(item: store.shareCard(for: person.id)) {
                                Label("Share their usuals", systemImage: "square.and.arrow.up")
                            }
                        }
                }
                if !search.isEmpty && filtered.isEmpty {
                    Text("No one matches “\(search)”.").font(.dsBody).foregroundStyle(DS.muted)
                        .frame(maxWidth: .infinity).padding(.top, 40)
                }
            }
            .padding(.horizontal, DS.gutter)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .navigationTitle("The Usual")
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .automatic), prompt: "Name, phone or order")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showNewPerson = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel("Add person")
            }
        }
        .navigationDestination(for: UUID.self) { PersonDetailView(personId: $0) }
        .sheet(isPresented: $showNewPerson) { PersonEditView(person: nil) }
        .sheet(isPresented: $showMeSetup) { PersonEditView(person: nil, isMe: true) }
        .sheet(item: $editing) { PersonEditView(person: $0) }
        #if DEBUG
        .navigationDestination(item: $debugPersonId) { PersonDetailView(personId: $0) }
        .onAppear {
            if UserDefaults.standard.bool(forKey: "debugOpenFirstPerson") {
                debugPersonId = store.sortedPeople.first { !store.isMe($0.id) }?.id
            }
        }
        #endif
    }
}

private struct MeSetupCard: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: "person.crop.circle.badge.plus")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(DS.onPrimary)
                    .frame(width: 48, height: 48)
                    .background(DS.primary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Add yourself").font(.dsSection).foregroundStyle(DS.text)
                    Text("Your own usual joins every run, and friends can get your order in one tap.")
                        .font(.dsCaption).foregroundStyle(DS.secondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(DS.muted)
            }
            .padding(14)
            .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.radius))
            .overlay(RoundedRectangle(cornerRadius: DS.radius)
                .stroke(DS.primarySolid.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
        }
        .buttonStyle(.plain)
    }
}

struct PersonTicketCard: View {
    @Environment(Store.self) private var store
    @Environment(\.openURL) private var openURL
    let person: Person

    var body: some View {
        let usuals = store.usuals(for: person.id)
        let headline = store.headlineUsual(for: person.id)
        let others = usuals.filter { $0.id != headline?.id }
        let isMe = store.isMe(person.id)

        NavigationLink(value: person.id) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    PersonAvatar(person: person, size: 48)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(person.name).font(.dsSection).foregroundStyle(DS.text).lineLimit(1)
                            if isMe { Tag(text: "You", tone: .accent) }
                        }
                        Text(lastRunText).font(.dsCaption).foregroundStyle(DS.muted)
                    }
                    Spacer(minLength: 0)
                    if person.isFavorite {
                        Image(systemName: "star.fill").foregroundStyle(DS.primarySolid)
                            .accessibilityLabel("Favorite")
                    }
                }

                DashedDivider()

                if let headline {
                    VStack(alignment: .leading, spacing: 4) {
                        if let place = store.place(headline.placeId) {
                            Label(place.name.uppercased(), systemImage: place.kind.symbol)
                                .font(.dsCaption.weight(.semibold)).foregroundStyle(DS.muted)
                        }
                        Text(headline.order.summary).font(.dsTicket).foregroundStyle(DS.text).lineLimit(2)
                        if !headline.order.note.isEmpty {
                            Text(headline.order.note).font(.dsCaption).foregroundStyle(DS.secondary).lineLimit(1)
                        }
                    }
                } else {
                    Text("No usual saved yet").font(.dsTicket).foregroundStyle(DS.muted)
                }

                if !others.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(others) { u in
                                if let place = store.place(u.placeId) {
                                    Label(place.name, systemImage: place.kind.symbol)
                                        .font(.dsCaption.weight(.medium))
                                        .foregroundStyle(DS.secondary)
                                        .padding(.horizontal, 8).padding(.vertical, 5)
                                        .background(DS.background.opacity(0.5), in: Capsule())
                                }
                            }
                        }
                    }
                }

                HStack(alignment: .bottom) {
                    PersonTags(person: person)
                    Spacer(minLength: person.trimmedPhone == nil || isMe ? 0 : 52)
                }
            }
            .padding(16)
            .background(person.isFavorite || isMe ? AnyShapeStyle(DS.raisedGradient) : AnyShapeStyle(DS.surface),
                        in: TicketShape(notchY: 0.3))
            .overlay(TicketShape(notchY: 0.3).stroke(Color.white.opacity(0.07)))
            .contentShape(TicketShape(notchY: 0.3))
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottomTrailing) {
            if !isMe, let phone = person.trimmedPhone, let url = URL(string: "tel:\(phone)") {
                Button { openURL(url) } label: {
                    Image(systemName: "phone.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(DS.onPrimary)
                        .frame(width: 40, height: 40)
                        .background(DS.primary, in: Circle())
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .padding(10)
                .accessibilityLabel("Call \(person.firstName)")
            }
        }
    }

    private var lastRunText: String {
        guard let date = store.lastRunDate(of: person.id) else {
            let n = store.usuals(for: person.id).count
            return n == 0 ? "Tap to add a usual" : "\(n) usual\(n == 1 ? "" : "s") saved"
        }
        return "Last run " + date.formatted(.relative(presentation: .named))
    }
}

struct PersonTags: View {
    let person: Person

    var body: some View {
        if !person.flags.isEmpty || !person.noGoItems.isEmpty {
            FlowLayout(spacing: 6) {
                ForEach(person.flags) { flag in
                    Tag(text: flag.title,
                        systemImage: flag.isAllergy ? "exclamationmark.triangle.fill" : "leaf",
                        tone: flag.isAllergy ? .negative : .positive)
                }
                ForEach(person.noGoItems, id: \.self) { item in
                    Tag(text: "No \(item)", systemImage: "hand.raised.fill", tone: .negative)
                }
            }
        }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.last.map { $0.y + $0.height } ?? 0
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = arrange(width: bounds.width, subviews: subviews)
        for row in rows {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: bounds.minY + row.y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
        }
    }

    private struct Row { var indices: [Int] = []; var y: CGFloat = 0; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for (i, sub) in subviews.enumerated() {
            let size = sub.sizeThatFits(.unspecified)
            var row = rows[rows.count - 1]
            let needed = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            if needed > width && !row.indices.isEmpty {
                let y = row.y + row.height + spacing
                rows.append(Row(indices: [i], y: y, width: size.width, height: size.height))
                continue
            }
            row.indices.append(i)
            row.width = needed
            row.height = max(row.height, size.height)
            rows[rows.count - 1] = row
        }
        return rows
    }
}
