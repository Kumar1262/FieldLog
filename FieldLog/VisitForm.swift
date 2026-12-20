import PhotosUI
import SwiftUI

struct VisitForm: View {
    let store: VisitStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var shop = ""
    @State private var note = ""
    @State private var outcome: Outcome?
    @State private var selection: PhotosPickerItem?
    @State private var photo: Data?
    @State private var loading = false
    @State private var error: String?
    @State private var confirmDiscard = false
    @FocusState private var editing: Bool

    private var trimmedShop: String { shop.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var dirty: Bool { !shop.isEmpty || !note.isEmpty || outcome != nil || photo != nil }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Log visit").font(.title.bold()).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Cancel") {
                    if dirty { confirmDiscard = true } else { dismiss() }
                }.frame(minHeight: 44)
            }.padding(.horizontal, 20).padding(.top, 18)
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 9) {
                        Text("Shop name").font(.headline)
                        TextField("Enter shop name", text: $shop)
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .focused($editing)
                            .fieldStyle()
                    }
                    outcomes
                    VStack(alignment: .leading, spacing: 9) {
                        HStack { Text("Note").font(.headline); Text("Optional").font(.subheadline).foregroundStyle(Color.fog) }
                        TextField("Anything to remember?", text: $note, axis: .vertical)
                            .lineLimit(3...6).focused($editing).fieldStyle()
                    }
                    photoPicker
                    Label("Visits are saved on this phone, even offline.", systemImage: "iphone")
                        .font(.footnote).foregroundStyle(Color.fog)
                }.padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            ActionBar(title: "Save visit", icon: "checkmark", enabled: !trimmedShop.isEmpty && outcome != nil && !loading) {
                guard let outcome else { return }
                do {
                    try store.save(Visit(shop: trimmedShop, outcome: outcome,
                                         note: note.trimmingCharacters(in: .whitespacesAndNewlines), photo: photo))
                    dismiss()
                } catch {
                    self.error = "Couldn’t save this visit. Check your free space and try again."
                }
            }
        }
        .background(Color.paper)
        .foregroundStyle(Color.ink)
        .tint(.pine)
        .interactiveDismissDisabled(dirty)
        .confirmationDialog("Discard this visit?", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("Discard visit", role: .destructive) { dismiss() }
            Button("Keep editing", role: .cancel) {}
        }
        .alert("Something went wrong", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK") {}
        } message: { Text(error ?? "") }
    }

    private var outcomes: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Outcome").font(.headline)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10),
                                     count: typeSize >= .xxLarge ? 1 : 2), spacing: 10) {
                ForEach(Outcome.allCases, id: \.self) { option in
                    let selected = outcome == option
                    Button {
                        outcome = option
                        editing = false
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: selected ? "checkmark.circle.fill" : option.icon)
                                .foregroundStyle(selected ? .white : option.tint)
                            Text(option.rawValue)
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(selected ? Color.white : .ink)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, minHeight: 55)
                        .background(selected ? Color.pine : .white, in: RoundedRectangle(cornerRadius: 15))
                        .overlay(RoundedRectangle(cornerRadius: 15).stroke(Color.ink.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(option.rawValue)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }

    private var photoPicker: some View {
        let title = photo == nil ? "Add shop photo" : "Change photo"
        return HStack {
            if let photo, let image = UIImage(data: photo) {
                Image(uiImage: image).resizable().scaledToFill()
                    .frame(width: 52, height: 52).clipShape(RoundedRectangle(cornerRadius: 10))
            }
            if loading { ProgressView() }
            PhotosPicker(selection: $selection, matching: .images) {
                Label(title, systemImage: "photo.badge.plus")
                    .font(.subheadline.bold()).frame(minHeight: 44)
            }.disabled(loading)
            Spacer()
            if photo != nil {
                Button("Remove photo", systemImage: "trash", role: .destructive) {
                    selection = nil
                    photo = nil
                }.labelStyle(.iconOnly).frame(width: 44, height: 44).disabled(loading)
            }
        }
        .task(id: selection) {
            guard let selection else { return }
            loading = true
            defer { loading = false }
            do {
                guard let source = try await selection.loadTransferable(type: Data.self),
                      let jpeg = await Self.thumbnail(source) else { throw CocoaError(.fileReadCorruptFile) }
                photo = jpeg
            } catch {
                self.error = "Couldn’t load that photo. Pick a photo stored on this phone or save without it."
            }
        }
    }

    nonisolated private static func thumbnail(_ source: Data) async -> Data? {
        guard let image = UIImage(data: source) else { return nil }
        return await image.byPreparingThumbnail(ofSize: CGSize(width: 1200, height: 1200))?.jpegData(compressionQuality: 0.78)
    }
}

private extension View {
    func fieldStyle() -> some View {
        padding(16)
            .background(.white, in: RoundedRectangle(cornerRadius: 15))
            .overlay(RoundedRectangle(cornerRadius: 15).stroke(Color.ink.opacity(0.12)))
    }
}
