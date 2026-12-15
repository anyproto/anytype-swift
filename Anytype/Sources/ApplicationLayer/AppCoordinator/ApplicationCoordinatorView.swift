import Foundation
import SwiftUI
import AnytypeCore

struct ApplicationCoordinatorView: View {
    
    @State private var model = ApplicationCoordinatorViewModel()
    @Environment(\.dismissAllPresented) private var dismissAllPresented
    
    var body: some View {
        ZStack {
            applicationView
        }
        .onAppear {
            model.setDismissAllPresented(dismissAllPresented: dismissAllPresented)
        }
        .task {
            await model.startAppStateHandler()
        }
        .task {
            await model.startAccountStateHandler()
        }
        .task {
            await model.startEncryptionKeyEventHandler()
        }
        .task {
            await model.startFileHandler()
        }
        .task(item: model.selectAccountTaskId) { accountId in
            await model.selectAccount(id: accountId)
        }
        .task(item: model.retrySelectAccountTaskId) { _ in
            await model.retrySelectAccount()
        }
        .onChange(of: dismissAllPresented) {
            model.setDismissAllPresented(dismissAllPresented: $1)
        }
        .snackbar(toastBarData: $model.toastBarData)
        .alert(Loc.Migration.Error.NotEnoughtSpace.title, isPresented: $model.showNotEnoughSpaceAlert) {
            Button(Loc.tryAgain) {
                model.onNotEnoughSpaceTryAgain()
            }
        } message: {
            Text(verbatim: model.notEnoughSpaceMessage)
        }
        // migration
        .fullScreenCover(item: $model.migrationData) {
            MigrationCoordinatorView(data: $0)
        }
    }
    
    @ViewBuilder
    private var applicationView: some View {
        switch model.applicationState {
        case .initial:
            InitialCoordinatorView()
        case .auth:
            AuthCoordinatorView()
        case .launch:
            LaunchView()
        case .home:
            SpaceHubCoordinatorView()
        case .delete:
            model.deleteAccount()
        }
    }
}
