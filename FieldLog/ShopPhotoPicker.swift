import AVFoundation
import PhotosUI
import SwiftUI

struct ShopPhotoPicker: View {
    @Binding var photo: Data?
    @Binding var loading: Bool

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.openURL) private var openURL
    @State private var selection: PhotosPickerItem?
    @State private var showCamera = false
    @State private var problem: PhotoProblem?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Shop photo").font(.headline)
                Text("Optional").font(.subheadline).foregroundStyle(Color.fog)
                if loading { ProgressView() }
            }
            if let photo, let image = UIImage(data: photo) {
                HStack {
                    Image(uiImage: image).resizable().scaledToFit()
                        .frame(maxHeight: 120).clipShape(RoundedRectangle(cornerRadius: 12))
                        .accessibilityLabel("Attached shop photo")
                    Spacer()
                    Button("Remove", role: .destructive) { self.photo = nil }
                        .frame(minHeight: 44)
                }
            }
            let layout = typeSize >= .xxLarge ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout())
            layout {
                Button {
                    Task { await requestCamera() }
                } label: {
                    Label("Take photo", systemImage: "camera.fill").photoAction()
                }
                .accessibilityLabel("Take photo")
                PhotosPicker(selection: $selection, matching: .images) {
                    Label("Choose photo", systemImage: "photo").photoAction()
                }
                .accessibilityLabel("Choose photo")
            }
        }
        .disabled(loading)
        .fullScreenCover(isPresented: $showCamera) {
            ShopCamera { image in
                showCamera = false
                guard let image else { return }
                loading = true
                Task {
                    defer { loading = false }
                    await attach(image)
                }
            }
            .ignoresSafeArea()
        }
        .task(id: selection) {
            guard let selection else { return }
            loading = true
            defer {
                loading = false
                self.selection = nil
            }
            guard let data = try? await selection.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                problem = .unreadable
                return
            }
            await attach(image)
        }
        .alert(item: $problem) { problem in
            if problem == .denied, let settings = URL(string: UIApplication.openSettingsURLString) {
                return Alert(title: Text("Camera access is off"),
                             message: Text("Enable camera access in Settings or choose a photo instead."),
                             primaryButton: .default(Text("Open Settings")) { openURL(settings) },
                             secondaryButton: .cancel())
            }
            return Alert(title: Text(problem == .unreadable ? "Can’t load photo" : "Camera unavailable"),
                         message: Text("Choose a photo stored on this phone or save the visit without one."),
                         dismissButton: .default(Text("OK")))
        }
    }

    private var hasCamera: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-noCamera") { return false }
        #endif
        return UIImagePickerController.isSourceTypeAvailable(.camera)
            && AVCaptureDevice.default(for: .video) != nil
    }

    private func requestCamera() async {
        guard hasCamera else {
            problem = .unavailable
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            showCamera = true
        case .notDetermined:
            if await AVCaptureDevice.requestAccess(for: .video) {
                showCamera = true
            } else {
                problem = .denied
            }
        case .denied:
            problem = .denied
        default:
            problem = .unavailable
        }
    }

    private func attach(_ image: UIImage) async {
        guard let data = await Self.jpeg(from: image) else {
            problem = .unreadable
            return
        }
        photo = data
    }

    nonisolated static func jpeg(from image: UIImage) async -> Data? {
        let size = CGSize(width: 1200, height: 1200)
        return await image.byPreparingThumbnail(ofSize: size)?.jpegData(compressionQuality: 0.78)
    }

    private enum PhotoProblem: Int, Identifiable {
        case denied, unavailable, unreadable
        var id: Int { rawValue }
    }
}

private extension View {
    nonisolated func photoAction() -> some View {
        font(.subheadline.bold())
            .foregroundStyle(Color.pine)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(Color.pine.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
    }
}

// UIKit provides the live preview, shutter, retake and confirmation controls.
private struct ShopCamera: UIViewControllerRepresentable {
    let finish: (UIImage?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(finish: finish) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let finish: (UIImage?) -> Void

        init(finish: @escaping (UIImage?) -> Void) { self.finish = finish }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            finish(nil)
        }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            finish(info[.originalImage] as? UIImage)
        }
    }
}
