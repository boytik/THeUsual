import PhotosUI
import SwiftUI

struct PersonEditView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Person
    @State private var noGoText = ""
    @State private var newCircleName = ""
    @State private var photoItem: PhotosPickerItem?
    @State private var pickedPhoto: UIImage?
    @State private var photoRemoved = false
    private let isNew: Bool
    private let isMe: Bool

    init(person: Person?, isMe: Bool = false) {
        isNew = person == nil
        self.isMe = isMe
        _draft = State(initialValue: person ?? Person(name: "", colorIndex: 0))
    }

    private var shownPhoto: UIImage? {
        if let pickedPhoto { return pickedPhoto }
        return photoRemoved ? nil : store.photo(for: draft.id)
    }

    private var phoneBinding: Binding<String> {
        Binding(get: { draft.phone ?? "" }, set: { draft.phone = $0.isEmpty ? nil : $0 })
    }

    private var canSave: Bool { !draft.name.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.sectionGap) {
                    photoHeader

                    DSTextField(label: isMe ? "Your name" : "Name", text: $draft.name,
                                prompt: isMe ? "What friends call you" : "e.g. Ana Torres")
                        .textContentType(isMe ? .name : nil)

                    DSTextField(label: "Phone (optional)", text: phoneBinding, prompt: "+1 555 010 2030")
                        .keyboardType(.phonePad)
                        .textContentType(.telephoneNumber)

                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeader(title: "Diet & allergies")
                        FlowLayout(spacing: 8) {
                            ForEach(DietaryFlag.allCases) { flag in
                                SelectChip(title: flag.title, isOn: draft.flags.contains(flag)) {
                                    if let i = draft.flags.firstIndex(of: flag) { draft.flags.remove(at: i) } else { draft.flags.append(flag) }
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeader(title: "No-go items")
                        Text("Things they can't stand or can't have. Shown as a warning in every run.")
                            .font(.dsCaption).foregroundStyle(DS.muted)
                        HStack(spacing: 8) {
                            DSTextField(label: "Add item", text: $noGoText, prompt: "e.g. cilantro")
                                .onSubmit(addNoGo)
                            Button(action: addNoGo) {
                                Image(systemName: "plus").frame(width: 44, height: 44)
                                    .background(DS.raised, in: RoundedRectangle(cornerRadius: DS.fieldRadius))
                            }
                            .padding(.top, 18)
                            .disabled(noGoText.trimmingCharacters(in: .whitespaces).isEmpty)
                            .accessibilityLabel("Add no-go item")
                        }
                        FlowLayout(spacing: 6) {
                            ForEach(draft.noGoItems, id: \.self) { item in
                                Button { draft.noGoItems.removeAll { $0 == item } } label: {
                                    Tag(text: "No \(item)", systemImage: "xmark", tone: .negative)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Remove \(item)")
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeader(title: "Circles")
                        Text("Groups you order for together, like Office or Family.")
                            .font(.dsCaption).foregroundStyle(DS.muted)
                        FlowLayout(spacing: 8) {
                            ForEach(store.circles) { c in
                                SelectChip(title: c.name, isOn: draft.circleIds.contains(c.id)) {
                                    if let i = draft.circleIds.firstIndex(of: c.id) { draft.circleIds.remove(at: i) } else { draft.circleIds.append(c.id) }
                                }
                            }
                        }
                        HStack(spacing: 8) {
                            DSTextField(label: "New circle", text: $newCircleName, prompt: "e.g. Office")
                                .onSubmit(addCircle)
                            Button(action: addCircle) {
                                Image(systemName: "plus").frame(width: 44, height: 44)
                                    .background(DS.raised, in: RoundedRectangle(cornerRadius: DS.fieldRadius))
                            }
                            .padding(.top, 18)
                            .disabled(newCircleName.trimmingCharacters(in: .whitespaces).isEmpty)
                            .accessibilityLabel("Create circle")
                        }
                    }

                    DSTextField(label: "Notes", text: $draft.notes, prompt: "Anything else worth remembering", axis: .vertical)

                    Toggle("Favorite", isOn: $draft.isFavorite)
                        .font(.dsBody).foregroundStyle(DS.text)
                        .padding(14)
                        .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.radius))
                }
                .padding(DS.gutter)
            }
            .screenBackground()
            .navigationTitle(isMe ? "Your profile" : isNew ? "New person" : "Edit person")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(!canSave) }
            }
            .onAppear { if isNew { draft.colorIndex = store.nextColorIndex() } }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        pickedPhoto = image.scaledDown(maxSide: 600)
                        photoRemoved = false
                    }
                    photoItem = nil
                }
            }
        }
        .presentationBackground(DS.background)
    }

    private var photoHeader: some View {
        VStack(spacing: 10) {
            PhotosPicker(selection: $photoItem, matching: .images) {
                Avatar(name: draft.name, colorIndex: draft.colorIndex, size: 96, image: shownPhoto)
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(DS.onPrimary)
                            .frame(width: 32, height: 32)
                            .background(DS.primary, in: Circle())
                            .overlay(Circle().stroke(DS.background, lineWidth: 3))
                            .offset(x: 6, y: 6)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(shownPhoto == nil ? "Add photo" : "Change photo")

            HStack(spacing: 16) {
                PhotosPicker(shownPhoto == nil ? "Add photo" : "Change photo", selection: $photoItem, matching: .images)
                if shownPhoto != nil {
                    Button("Remove", role: .destructive) { pickedPhoto = nil; photoRemoved = true }
                        .foregroundStyle(DS.negative)
                }
            }
            .font(.dsButton)

            if shownPhoto == nil {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(DS.avatarPalette.indices, id: \.self) { i in
                            Button { draft.colorIndex = i } label: {
                                SwiftUI.Circle().fill(DS.avatarPalette[i]).frame(width: 28, height: 28)
                                    .overlay(SwiftUI.Circle().stroke(DS.text, lineWidth: draft.colorIndex % DS.avatarPalette.count == i ? 2 : 0).padding(-3))
                                    .frame(width: 44, height: 44)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Avatar color \(i + 1)")
                            .accessibilityAddTraits(draft.colorIndex % DS.avatarPalette.count == i ? .isSelected : [])
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func addNoGo() {
        let item = noGoText.trimmingCharacters(in: .whitespaces)
        guard !item.isEmpty, !draft.noGoItems.contains(where: { $0.caseInsensitiveCompare(item) == .orderedSame }) else { return }
        draft.noGoItems.append(item)
        noGoText = ""
    }

    private func addCircle() {
        let name = newCircleName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        let circle = store.circles.first { $0.name.caseInsensitiveCompare(name) == .orderedSame } ?? PeopleGroup(name: name)
        store.upsert(circle)
        if !draft.circleIds.contains(circle.id) { draft.circleIds.append(circle.id) }
        newCircleName = ""
    }

    private func save() {
        addNoGo()
        draft.name = draft.name.trimmingCharacters(in: .whitespaces)
        if let pickedPhoto { store.setPhoto(pickedPhoto, for: draft.id) } else if photoRemoved { store.setPhoto(nil, for: draft.id) }
        if isMe { store.setMe(draft) } else { store.upsert(draft) }
        if isNew { Analytics.log(.personAdded) }
        dismiss()
    }
}
