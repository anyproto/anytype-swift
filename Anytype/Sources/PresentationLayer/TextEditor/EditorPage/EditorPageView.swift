import Foundation
import SwiftUI
import AnytypeCore

struct EditorPageView: View {

    let data: EditorPageObject
    let output: (any EditorPageModuleOutput)?
    let showHeader: Bool

    var body: some View {
        if FeatureFlags.lexicalEditor {
            LexicalEditorView(data: data, output: output)
        } else {
            LegacyEditorPageView(data: data, output: output, showHeader: showHeader)
                .ignoresSafeArea()
        }
    }
}

private struct LegacyEditorPageView: View {
    
    @StateObject private var stateModel: EditorPageViewState
    @Environment(\.dismiss) private var dismiss
    
    private var model: EditorPageViewModel { stateModel.model }
    
    init(data: EditorPageObject, output: (any EditorPageModuleOutput)?, showHeader: Bool) {
        self._stateModel = StateObject(
            wrappedValue: Container.shared.legacyEditorPageModuleAssembly().buildStateModel(data: data, output: output, showHeader: showHeader)
        )
    }
    
    var body: some View {
        EditorSwiftUIViewContainer(viewController: stateModel.viewController)
            .anytypeStatusBar(style: .default)
            .homeBottomPanelHidden(model.bottomPanelHidden, animated: model.bottomPanelHiddenAnimated)
            .onChange(of: model.dismiss) {
                dismiss()
            }
            .anytypeSheet(isPresented: $stateModel.model.showUpdateAlert, onDismiss: { dismiss() }) {
                DocumentUpdateAlertView { dismiss() }
            }
            .anytypeSheet(isPresented: $stateModel.model.showCommonOpenError, onDismiss: { dismiss() }) {
                DocumentCommonOpenErrorView { dismiss() }
            }
    }
}
