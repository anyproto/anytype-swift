import Services
import UIKit

/// What the "…" object menu asks of the editor, answered the way the legacy editor's router answers it.
@MainActor
final class LexicalSettingsOutput: ObjectSettingsCoordinatorOutput {

    @Injected(\.legacyToastPresenter)
    private var toastPresenter: any ToastPresenterProtocol
    @Injected(\.legacySetObjectCreationSettingsCoordinator)
    private var objectCreationSettingsCoordinator: any SetObjectCreationSettingsCoordinatorProtocol
    @Injected(\.templatesService)
    private var templateService: any TemplatesServiceProtocol
    @Injected(\.openedDocumentProvider)
    private var documentProvider: any OpenedDocumentsProviderProtocol

    private let data: EditorPageObject
    private weak var output: (any EditorPageModuleOutput)?

    init(data: EditorPageObject, output: (any EditorPageModuleOutput)?) {
        self.data = data
        self.output = output
    }

    func closeEditor() {
        output?.closeEditor()
    }

    func showEditorScreen(data: ScreenData) {
        output?.showEditorScreen(data: data)
    }

    func didCreateLinkToItself(selfName: String, data: ScreenData) {
        guard let objectId = data.objectId else { return }
        UIApplication.shared.hideKeyboard()
        toastPresenter.showObjectName(selfName, middleAction: Loc.Editor.Toast.linkedTo, secondObjectId: objectId, spaceId: data.spaceId) { [weak self] in
            self?.showEditorScreen(data: data)
        }
    }

    func didCreateTemplate(templateId: String) {
        guard let objectType = document.details?.objectType else { return }
        let setting = ObjectCreationSetting(objectTypeId: objectType.id, spaceId: document.spaceId, templateId: templateId)
        objectCreationSettingsCoordinator.showTemplateEditing(
            setting: setting,
            onTemplateSelection: nil,
            onSetAsDefaultTemplate: { [weak self] in self?.didTapUseTemplateAsDefault(templateId: $0) },
            completion: { [weak self] in
                self?.toastPresenter.showObjectCompositeAlert(
                    prefixText: Loc.Templates.Popup.wasAddedTo,
                    objectId: objectType.id,
                    spaceId: objectType.spaceId,
                    tapHandler: {}
                )
            }
        )
    }

    func didTapUseTemplateAsDefault(templateId: String) {
        guard let typeId = document.details?.type else { return }
        Task {
            try await templateService.setTemplateAsDefaultForType(objectTypeId: typeId, templateId: templateId)
            toastPresenter.show(message: templateId.isEmpty ? Loc.unsetAsDefault : Loc.Templates.Popup.default)
        }
    }

    func didUndoRedo() {
        output?.didUndoRedo()
    }

    func versionRestored(_ text: String) {
        output?.versionRestored(text)
    }

    private var document: any BaseDocumentProtocol {
        documentProvider.document(objectId: data.objectId, spaceId: data.spaceId, mode: data.mode)
    }
}
