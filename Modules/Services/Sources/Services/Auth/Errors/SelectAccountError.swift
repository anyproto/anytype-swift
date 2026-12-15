import Foundation
import ProtobufMessages

public enum SelectAccountError: Error {
    case accountIsDeleted
    case failedToFetchRemoteNodeHasIncompatibleProtoVersion
    case accountLoadIsCanceled
    case accountStoreNotMigrated
    case notEnoughFreeSpace(Int64)
}

extension Anytype_Rpc.Account.Select.Response.Error {
    var asError: SelectAccountError? {
        switch code {
        case .accountIsDeleted:
            return .accountIsDeleted
        case .failedToFetchRemoteNodeHasIncompatibleProtoVersion:
            return .failedToFetchRemoteNodeHasIncompatibleProtoVersion
        case .accountLoadIsCanceled:
            return .accountLoadIsCanceled
        case .accountStoreNotMigrated:
            return .accountStoreNotMigrated
        case .notEnoughFreeSpace:
            return .notEnoughFreeSpace(requiredSpace)
        default:
            return nil
        }
    }
}
