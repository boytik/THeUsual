import SwiftUI

struct OrderFields: View {
    @Binding var order: OrderItem
    var menu: [String] = []
    @State private var modifierText = ""

    static let commonModifiers = ["Oat milk", "Skim milk", "Extra shot", "Decaf", "Iced", "No sugar", "Extra hot", "No ice"]
    static let sizes = ["Small", "Regular", "Large"]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            DSTextField(label: "Item", text: $order.item, prompt: "e.g. Latte, Falafel bowl, IPA")

            if !menu.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("From the menu").font(.dsCaption).foregroundStyle(DS.muted)
                    FlowLayout(spacing: 8) {
                        ForEach(menu, id: \.self) { item in
                            SelectChip(title: item, isOn: order.item.caseInsensitiveCompare(item) == .orderedSame) {
                                order.item = item
                            }
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Size").font(.dsCaption).foregroundStyle(DS.muted)
                FlowLayout(spacing: 8) {
                    ForEach(Self.sizes, id: \.self) { size in
                        SelectChip(title: size, isOn: order.size == size) {
                            order.size = order.size == size ? "" : size
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Modifiers").font(.dsCaption).foregroundStyle(DS.muted)
                FlowLayout(spacing: 8) {
                    ForEach(allModifierOptions, id: \.self) { mod in
                        SelectChip(title: mod, isOn: order.modifiers.contains(mod)) {
                            if let i = order.modifiers.firstIndex(of: mod) { order.modifiers.remove(at: i) } else { order.modifiers.append(mod) }
                        }
                    }
                }
                HStack(spacing: 8) {
                    DSTextField(label: "Custom modifier", text: $modifierText, prompt: "e.g. Half sweet")
                        .onSubmit(addModifier)
                    Button(action: addModifier) {
                        Image(systemName: "plus").frame(width: 44, height: 44)
                            .background(DS.raised, in: RoundedRectangle(cornerRadius: DS.fieldRadius))
                    }
                    .padding(.top, 18)
                    .disabled(modifierText.trimmingCharacters(in: .whitespaces).isEmpty)
                    .accessibilityLabel("Add modifier")
                }
            }

            DSTextField(label: "Note (not counted in totals)", text: $order.note, prompt: "e.g. Dressing on the side", axis: .vertical)
        }
    }

    private var allModifierOptions: [String] {
        Self.commonModifiers + order.modifiers.filter { !Self.commonModifiers.contains($0) }
    }

    private func addModifier() {
        let mod = modifierText.trimmingCharacters(in: .whitespaces)
        guard !mod.isEmpty else { return }
        if !order.modifiers.contains(mod) { order.modifiers.append(mod) }
        modifierText = ""
    }
}

struct UsualEditView: View {
    let personId: UUID
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Usual
    @State private var newPlaceName = ""
    @State private var newPlaceKind: PlaceKind = .coffee
    @State private var confirmDelete = false
    private let isNew: Bool

    init(personId: UUID, usual: Usual?, placeId: UUID? = nil) {
        self.personId = personId
        isNew = usual == nil
        _draft = State(initialValue: usual ?? Usual(personId: personId, placeId: placeId ?? UUID(), order: OrderItem(item: "")))
    }

    private var hasValidPlace: Bool { store.place(draft.placeId) != nil || !newPlaceName.trimmingCharacters(in: .whitespaces).isEmpty }
    private var canSave: Bool { hasValidPlace && !draft.order.isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.sectionGap) {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeader(title: "Place")
                        if !store.places.isEmpty {
                            FlowLayout(spacing: 8) {
                                ForEach(store.places) { place in
                                    SelectChip(title: place.name, isOn: draft.placeId == place.id) {
                                        draft.placeId = place.id
                                        newPlaceName = ""
                                    }
                                }
                            }
                        }
                        DSTextField(label: store.places.isEmpty ? "Place name" : "…or a new place",
                                    text: $newPlaceName, prompt: "e.g. Corner Coffee")
                        if !newPlaceName.isEmpty {
                            SegmentedPicker(options: PlaceKind.allCases, selection: $newPlaceKind) { $0.title }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeader(title: "Order")
                        OrderFields(order: $draft.order, menu: store.place(draft.placeId)?.menuItems ?? [])
                    }

                    if !isNew {
                        Button("Delete this usual", role: .destructive) { confirmDelete = true }
                            .font(.dsButton).foregroundStyle(DS.negative)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
                .padding(DS.gutter)
            }
            .screenBackground()
            .navigationTitle(isNew ? "New usual" : "Edit usual")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(!canSave) }
            }
            .confirmationDialog("Delete this usual?", isPresented: $confirmDelete) {
                Button("Delete", role: .destructive) { store.deleteUsual(draft.id); dismiss() }
            }
            .onAppear {
                if isNew, store.place(draft.placeId) == nil, let first = store.places.first(where: { store.usual(personId: personId, placeId: $0.id) == nil }) {
                    draft.placeId = first.id
                }
            }
        }
        .presentationBackground(DS.background)
    }

    private func save() {
        if !newPlaceName.trimmingCharacters(in: .whitespaces).isEmpty {
            draft.placeId = store.findOrCreatePlace(name: newPlaceName, kind: newPlaceKind).id
        }
        draft.order.item = draft.order.item.trimmingCharacters(in: .whitespaces)
        store.upsert(draft)
        dismiss()
    }
}
