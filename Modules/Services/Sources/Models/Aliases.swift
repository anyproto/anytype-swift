import SwiftProtobuf
import ProtobufMessages

public typealias BlockFields = [String : Google_Protobuf_Value]

public typealias SpaceSyncStatus = Anytype_Event.Space.Status
public typealias SpaceSyncStatusInfo = Anytype_Event.Space.SyncStatus.Update
public typealias P2PStatusInfo = Anytype_Event.P2PStatus.Update
public typealias P2PStatus = Anytype_Event.P2PStatus.Status
public typealias InternalFlag = Anytype_Model_InternalFlag.Value
public typealias SyncStatus = Anytype_Model_SyncStatus
public typealias SyncError = Anytype_Model_SyncError
public typealias DeviceKind = Anytype_Model_DeviceStatus.Kind
