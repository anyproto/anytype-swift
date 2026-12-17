import AnytypeCore
import Services
import UIKit
import DeviceKit


final class MiddlewareMerticsConfigurator: AppConfiguratorProtocol {

    @Injected(\.metricsService)
    private var metricsService: any MetricsServiceProtocol
    @Injected(\.localRepoService)
    private var localRepoService: any LocalRepoServiceProtocol

    func configure() {
        let appVersion = MetadataProvider.appVersion ?? ""
        let buildNumber = MetadataProvider.buildNumber ?? ""
        let metricsEnv = CoreEnvironment.targetType.isDebug ? "-dev" : ""
        let version = appVersion + "(\(buildNumber))" + metricsEnv
        let workdir = localRepoService.middlewareRepoURL.deletingLastPathComponent().path
        let deviceModel = Device.current.safeDescription
        let deviceKind: DeviceKind = UIDevice.isPad ? .tablet : .phone
        Task {
            try await metricsService.setInitialParameters(
                platform: "iOS",
                version: version,
                workdir: workdir,
                deviceModel: deviceModel,
                deviceKind: deviceKind
            )
        }
    }
}
