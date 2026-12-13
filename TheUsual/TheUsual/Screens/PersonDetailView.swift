import SwiftUI

struct PersonDetailView: View {
    let personId: UUID
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var editingPerson = false
    @State private var editingUsual: Usual?
    @State private var addingUsual = false
    @State private var confirmDelete = false

    var body: some View {
        if let person = store.person(personId) {
            content(person)
        } else {
            Color.clear.screenBackground().onAppear { dismiss() }
        }
    }

    private func content(_ person: Person) -> some View {
        let usuals = store.usuals(for: person.id)
        return ScrollView {
            VStack(alignment: .leading, spacing: DS.sectionGap) {
                header(person)
                contactActions(person)

                if !person.flags.isEmpty || !person.noGoItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeader(title: "Diet & no-go")
                        PersonTags(person: person)
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Usuals", trailing: AnyView(
                        Button("Add") { addingUsual = true }.font(.dsButton)
                    ))
                    if usuals.isEmpty {
                        SurfaceCard {
                            Text("No usual yet. Add what \(person.name.split(separator: " ").first.map(String.init) ?? "they") gets at a coffee shop, lunch spot or bar.")
                                .font(.dsBody).foregroundStyle(DS.secondary)
                        }
                    }
                    ForEach(usuals) { usual in
                        Button { editingUsual = usual } label: { UsualRow(usual: usual) }
                            .buttonStyle(.plain)
                    }
                }

                if !person.circleIds.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeader(title: "Circles")
                        FlowLayout(spacing: 6) {
                            ForEach(store.circles.filter { person.circleIds.contains($0.id) }) { c in
                                Tag(text: c.name, systemImage: "person.3", tone: .accent)
                            }
                        }
                    }
                }

                if !person.notes.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeader(title: "Notes")
                        SurfaceCard { Text(person.notes).font(.dsBody).foregroundStyle(DS.secondary) }
                    }
                }

                Button("Delete \(person.name)", role: .destructive) { confirmDelete = true }
                    .font(.dsButton)
                    .foregroundStyle(DS.negative)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .padding(.horizontal, DS.gutter)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) { Button("Edit") { editingPerson = true } }
        }
        .sheet(isPresented: $editingPerson) { PersonEditView(person: person, isMe: store.isMe(person.id)) }
        .sheet(isPresented: $addingUsual) { UsualEditView(personId: person.id, usual: nil) }
        .sheet(item: $editingUsual) { UsualEditView(personId: person.id, usual: $0) }
        .confirmationDialog("Delete \(person.name) and all their usuals?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { store.deletePerson(person.id) }
        }
    }
}

extension PersonDetailView {
    fileprivate func header(_ person: Person) -> some View {
        let freq = store.frequency(of: person.id)
        return VStack(spacing: 12) {
            PersonAvatar(person: person, size: 112)
                .shadow(color: .black.opacity(0.35), radius: 18, y: 10)
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    Text(person.name).font(.dsTitle).foregroundStyle(DS.text).multilineTextAlignment(.center)
                    if store.isMe(person.id) { Tag(text: "You", tone: .accent) }
                }
                Text(freq == 0 ? "Not in a run this month" : "In \(freq) run\(freq == 1 ? "" : "s") this month")
                    .font(.dsCaption).foregroundStyle(DS.muted)
                if let phone = person.phone, !phone.isEmpty {
                    Text(phone).font(.dsBody.monospacedDigit()).foregroundStyle(DS.secondary)
                        .textSelection(.enabled)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .background(DS.raisedGradient, in: TicketShape(notchY: 0.72))
        .overlay(TicketShape(notchY: 0.72).stroke(Color.white.opacity(0.08)))
        .overlay(alignment: .topTrailing) {
            Button { store.toggleFavorite(person.id) } label: {
                Image(systemName: person.isFavorite ? "star.fill" : "star")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(DS.primarySolid)
                    .frame(width: 44, height: 44)
            }
            .padding(6)
            .accessibilityLabel(person.isFavorite ? "Remove from favorites" : "Add to favorites")
        }
    }

    fileprivate func contactActions(_ person: Person) -> some View {
        let phone = person.trimmedPhone
        return HStack(spacing: 10) {
            ContactActionButton(title: "Call", systemImage: "phone.fill", url: phone.flatMap { URL(string: "tel:\($0)") })
            ContactActionButton(title: "Message", systemImage: "message.fill", url: phone.flatMap { URL(string: "sms:\($0)") })
            ShareLink(item: store.shareCard(for: person.id)) {
                ContactActionLabel(title: "Share", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(.plain)
            .disabled(store.usuals(for: person.id).isEmpty)
        }
    }
}

private struct ContactActionButton: View {
    let title: String
    let systemImage: String
    let url: URL?
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button { if let url { openURL(url) } } label: {
            ContactActionLabel(title: title, systemImage: systemImage)
        }
        .buttonStyle(.plain)
        .disabled(url == nil)
        .opacity(url == nil ? 0.4 : 1)
        .accessibilityHint(url == nil ? "Add a phone number to enable" : "")
    }
}

private struct ContactActionLabel: View {
    let title: String
    let systemImage: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: systemImage).font(.system(size: 18, weight: .medium)).foregroundStyle(DS.primarySolid)
            Text(title).font(.dsCaption.weight(.medium)).foregroundStyle(DS.text)
        }
        .frame(maxWidth: .infinity, minHeight: 64)
        .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.radius))
        .overlay(RoundedRectangle(cornerRadius: DS.radius).stroke(Color.white.opacity(0.07)))
    }
}

struct UsualRow: View {
    @Environment(Store.self) private var store
    let usual: Usual

    var body: some View {
        let place = store.place(usual.placeId)
        HStack(spacing: 12) {
            Image(systemName: place?.kind.symbol ?? "bag")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(DS.primarySolid)
                .frame(width: 36, height: 36)
                .background(DS.raised, in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 3) {
                Text(place?.name ?? "Unknown place").font(.dsCaption).foregroundStyle(DS.muted)
                Text(usual.order.summary).font(.dsTicket).foregroundStyle(DS.text)
                if !usual.order.note.isEmpty {
                    Text(usual.order.note).font(.dsCaption).foregroundStyle(DS.secondary)
                }
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(DS.muted)
        }
        .padding(12)
        .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.radius))
        .overlay(RoundedRectangle(cornerRadius: DS.radius).stroke(Color.white.opacity(0.07)))
    }
}
