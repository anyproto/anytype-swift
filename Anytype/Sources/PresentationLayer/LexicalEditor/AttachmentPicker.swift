import PhotosUI
import UIKit
import UniformTypeIdentifiers

/// The system photo and file pickers behind one call, which only comes back when something was picked.
@MainActor
final class AttachmentPicker: NSObject, PHPickerViewControllerDelegate, UIDocumentPickerDelegate {
    enum Source {
        case photos, files
    }

    private var picked: ((FileUploadingSource) -> Void)?

    func pick(_ source: Source, from presenter: UIViewController, picked: @escaping (FileUploadingSource) -> Void) {
        self.picked = picked
        switch source {
        case .photos:
            var configuration = PHPickerConfiguration()
            configuration.filter = .any(of: [.images, .videos])
            let picker = PHPickerViewController(configuration: configuration)
            picker.delegate = self
            presenter.present(picker, animated: true)
        case .files:
            let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: true)
            picker.delegate = self
            presenter.present(picker, animated: true)
        }
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        if let item = results.first?.itemProvider {
            picked?(.itemProvider(item))
        }
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        if let url = urls.first {
            picked?(.path(url.path))
        }
    }
}
