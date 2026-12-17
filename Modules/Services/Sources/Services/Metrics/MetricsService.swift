import ProtobufMessages
import Combine

public protocol MetricsServiceProtocol: Sendable {
    func setInitialParameters(platform: String, version: String, workdir: String, deviceModel: String, deviceKind: DeviceKind) async throws
}

final class MetricsService: MetricsServiceProtocol {

    public func setInitialParameters(platform: String, version: String, workdir: String, deviceModel: String, deviceKind: DeviceKind) async throws {
        try await ClientCommands.initialSetParameters(.with {
            $0.platform = platform
            $0.version = version
            $0.workdir = workdir
            $0.deviceModel = deviceModel
            $0.deviceKind = deviceKind
        }).invoke()
    }

}
