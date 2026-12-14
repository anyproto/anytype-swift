// swiftlint:disable all

import Foundation
import SwiftProtobuf
import AnytypeCore

public typealias ObjectId = String

public protocol BundledPropertiesValueProvider {

    var tag: [ObjectId] { get }
    var camera: String { get }
    var heightInPixels: Int? { get }
    var createdDate: Date? { get }
    var toBeDeletedDate: Date? { get }
    var relationFormatObjectTypes: [ObjectId] { get }
    var relationKey: String { get }
    var relationOptionColor: String { get }
    var latestAclHeadId: String { get }
    var done: Bool { get }
    var mediaArtistURL: AnytypeURL? { get }
    var templateIsBundled: Bool { get }
    var restrictions: [Int] { get }
    var readersLimit: Int? { get }
    var writersLimit: Int? { get }
    var sharedSpacesLimit: Int? { get }
    var isHighlighted: Bool { get }
    var tasks: [ObjectId] { get }
    var snippet: String { get }
    var relationFormat: Int? { get }
    var relationReadonlyValue: Bool { get }
    var iconImage: ObjectId { get }
    var ingredients: String { get }
    var genre: [ObjectId] { get }
    var releasedYear: Int? { get }
    var coverScale: Int? { get }
    var relationDefaultValue: String { get }
    var linkedProjects: [ObjectId] { get }
    var audioAlbum: String { get }
    var layoutAlign: Int? { get }
    var status: ObjectId? { get }
    var isHidden: Bool { get }
    var isDraft: Bool { get }
    var isHiddenDiscovery: Bool { get }
    var mediaArtistName: String { get }
    var email: String? { get }
    var company: ObjectId { get }
    var aperture: String { get }
    var lastModifiedDate: Date? { get }
    var recommendedRelations: [ObjectId] { get }
    var creator: ObjectId { get }
    var recommendedLayout: Int? { get }
    var lastOpenedDate: Date? { get }
    var author: [ObjectId] { get }
    var artist: String { get }
    var dueDate: Date? { get }
    var iconEmoji: Emoji? { get }
    var coverType: Int? { get }
    var coverY: Int? { get }
    var time: Int? { get }
    var sizeInBytes: Int? { get }
    var collectionOf: [ObjectId] { get }
    var isReadonly: Bool { get }
    var addedDate: Date? { get }
    var assignee: [ObjectId] { get }
    var exposure: String { get }
    var targetObjectType: ObjectId { get }
    var isFavorite: Bool { get }
    var spaceId: ObjectId { get }
    var audioGenre: String { get }
    var name: String { get }
    var mood: [ObjectId] { get }
    var audioLyrics: String { get }
    var focalRatio: Int? { get }
    var priority: Int? { get }
    var fileMimeType: String { get }
    var type: ObjectId { get }
    var layout: Int? { get }
    var audioAlbumTrackNumber: Int? { get }
    var internalFlags: [Int] { get }
    var coverX: Int? { get }
    var description: String { get }
    var picture: ObjectId { get }
    var id: ObjectId { get }
    var url: AnytypeURL? { get }
    var cameraIso: Int? { get }
    var isDeleted: Bool { get }
    var links: [ObjectId] { get }
    var coverId: String { get }
    var lastModifiedBy: ObjectId { get }
    var lastModifiedVia: String { get }
    var relationMaxCount: Int? { get }
    var widthInPixels: Int? { get }
    var progress: Int? { get }
    var setOf: [ObjectId] { get }
    var isArchived: Bool { get }
    var fileExt: String { get }
    var featuredRelations: [ObjectId] { get }
    var phone: String? { get }
    var smartblockTypes: [Int] { get }
    var source: AnytypeURL? { get }
    var sourceObject: ObjectId { get }
    var oldAnytypeID: String { get }
    var spaceDashboardId: ObjectId { get }
    var iconOption: Int? { get }
    var spaceAccessibility: Int? { get }
    var spaceAccessType: Int? { get }
    var spaceUxType: Int? { get }
    var sourceFilePath: String { get }
    var fileSyncStatus: Int? { get }
    var fileBackupStatus: Int? { get }
    var fileIndexingStatus: Int? { get }
    var lastChangeId: String { get }
    var starred: Bool { get }
    var defaultTemplateId: ObjectId { get }
    var uniqueKey: String { get }
    var backlinks: [ObjectId] { get }
    var isUninstalled: Bool { get }
    var origin: Int? { get }
    var spaceLocalStatus: Int? { get }
    var spaceRemoteStatus: Int? { get }
    var spaceShareableStatus: Int? { get }
    var isAclShared: Bool { get }
    var spaceAccountStatus: Int? { get }
    var spaceInviteFileCid: String { get }
    var spaceInviteFileKey: String { get }
    var spaceInviteType: Int? { get }
    var spaceInviteGuestFileCid: String { get }
    var spaceInviteGuestFileKey: String { get }
    var guestKey: String { get }
    var participantPermissions: Int? { get }
    var spaceInvitePermissions: Int? { get }
    var spaceInviteHeldByOwner: Bool { get }
    var identity: String { get }
    var participantStatus: Int? { get }
    var myParticipantStatus: Int? { get }
    var identityProfileLink: ObjectId { get }
    var profileOwnerIdentity: String { get }
    var targetSpaceId: String { get }
    var fileId: [String] { get }
    var lastUsedDate: Date? { get }
    var revision: Int? { get }
    var imageKind: Int? { get }
    var createdInContext: ObjectId { get }
    var createdInContextRef: String { get }
    var createdInContextIgnored: Bool { get }
    var importType: Int? { get }
    var globalName: String { get }
    var syncStatus: Int? { get }
    var syncDate: Date? { get }
    var syncError: Int? { get }
    var hasChat: Bool { get }
    var chatId: ObjectId { get }
    var discussionId: ObjectId { get }
    var mentions: [ObjectId] { get }
    var timestamp: Date? { get }
    var layoutWidth: Int? { get }
    var resolvedLayout: Int? { get }
    var fileVariantIds: [String] { get }
    var fileVariantPaths: [String] { get }
    var fileVariantKeys: [String] { get }
    var fileVariantWidths: [Int] { get }
    var fileVariantChecksums: [String] { get }
    var fileVariantMills: [String] { get }
    var fileVariantOptions: [String] { get }
    var fileSourceChecksum: String { get }
    var spaceOrder: String { get }
    var orderId: String { get }
    var oneToOneIdentity: String { get }
    var oneToOneInboxSentStatus: Int? { get }
    var oneToOneRequestMetadataKey: String { get }
    var iconName: String { get }
    var recommendedFeaturedRelations: [ObjectId] { get }
    var recommendedHiddenRelations: [ObjectId] { get }
    var recommendedFileRelations: [ObjectId] { get }
    var defaultViewType: Int? { get }
    var defaultTypeId: ObjectId { get }
    var pluralName: String { get }
    var headerRelationsLayout: Int? { get }
    var apiObjectKey: String { get }
    var relationFormatIncludeTime: [Bool] { get }
    var spacePushNotificationMode: Int? { get }
    var spacePushNotificationForceAllIds: [String] { get }
    var spacePushNotificationForceMuteIds: [String] { get }
    var spacePushNotificationForceMentionIds: [String] { get }
    var spacePushNotificationKey: String { get }
    var spacePushNotificationEncryptionKey: String { get }
    var spaceJoinDate: Date? { get }
    var widgetLayout: Int? { get }
    var widgetLimit: Int? { get }
    var widgetViewId: String { get }
    var isMainChat: Bool { get }
    var lastMessageDate: Date? { get }
    var notificationSubscribers: [ObjectId] { get }
    var unreadMessageCount: Int? { get }
    var unreadMentionCount: Int? { get }
    var fileAvailableOffline: Bool { get }
    var analyticsChatId: String { get }
    var analyticsSpaceId: String { get }
    var score: Int? { get }
    var finalScore: Int? { get }
    var migrationObjectContext: Int? { get }
    var templateNamePrefillType: Int? { get }
    var spaceType: Int? { get }
    var homepage: String { get }
    var templatePlaceholders: [String: [RelationPlaceholder]]? { get }
    var deletedBy: ObjectId { get }
    var deletedDate: Date? { get }
    var deletionChangeId: String { get }
    var deletedSnapshot: [String: [RelationPlaceholder]]? { get }
} 

public extension BundledPropertiesValueProvider where Self: PropertyValueProvider {
    var tag: [ObjectId] {
        return value(for: BundledPropertyKey.tag.rawValue)
    }
    /// Camera used to capture image or video
    var camera: String {
        return value(for: BundledPropertyKey.camera.rawValue)
    }
    /// Height of image/video in pixels
    var heightInPixels: Int? {
        return value(for: BundledPropertyKey.heightInPixels.rawValue)
    }
    /// Date when the object was initially created
    var createdDate: Date? {
        return value(for: BundledPropertyKey.createdDate.rawValue)
    }
    /// Date when the object will be deleted from your device
    var toBeDeletedDate: Date? {
        return value(for: BundledPropertyKey.toBeDeletedDate.rawValue)
    }
    /// Prioritized target types for the relation's value
    var relationFormatObjectTypes: [ObjectId] {
        return value(for: BundledPropertyKey.relationFormatObjectTypes.rawValue)
    }
    /// Relation key
    var relationKey: String {
        return value(for: BundledPropertyKey.relationKey.rawValue)
    }
    /// Relation option color
    var relationOptionColor: String {
        return value(for: BundledPropertyKey.relationOptionColor.rawValue)
    }
    /// Latest Acl head id
    var latestAclHeadId: String {
        return value(for: BundledPropertyKey.latestAclHeadId.rawValue)
    }
    /// Done checkbox used to render action layout. 
    var done: Bool {
        return value(for: BundledPropertyKey.done.rawValue)
    }
    /// Artist URL
    var mediaArtistURL: AnytypeURL? {
        return value(for: BundledPropertyKey.mediaArtistURL.rawValue)
    }
    /// Specifies whether template is provided by anytype
    var templateIsBundled: Bool {
        return value(for: BundledPropertyKey.templateIsBundled.rawValue)
    }
    /// Object restrictions list
    var restrictions: [Int] {
        return value(for: BundledPropertyKey.restrictions.rawValue)
    }
    /// Readers limit
    var readersLimit: Int? {
        return value(for: BundledPropertyKey.readersLimit.rawValue)
    }
    /// Writers limit
    var writersLimit: Int? {
        return value(for: BundledPropertyKey.writersLimit.rawValue)
    }
    /// Shared spaces limit
    var sharedSpacesLimit: Int? {
        return value(for: BundledPropertyKey.sharedSpacesLimit.rawValue)
    }
    /// Adds the object to the highlighted dataview in space
    var isHighlighted: Bool {
        return value(for: BundledPropertyKey.isHighlighted.rawValue)
    }
    /// List of related tasks
    var tasks: [ObjectId] {
        return value(for: BundledPropertyKey.tasks.rawValue)
    }
    /// Plaintext extracted from the object's blocks 
    var snippet: String {
        return value(for: BundledPropertyKey.snippet.rawValue)
    }
    /// Type of the underlying value
    var relationFormat: Int? {
        return value(for: BundledPropertyKey.relationFormat.rawValue)
    }
    /// Indicates whether the relation value is readonly
    var relationReadonlyValue: Bool {
        return value(for: BundledPropertyKey.relationReadonlyValue.rawValue)
    }
    /// Image icon
    var iconImage: ObjectId {
        return value(for: BundledPropertyKey.iconImage.rawValue)
    }
    var ingredients: String {
        return value(for: BundledPropertyKey.ingredients.rawValue)
    }
    var genre: [ObjectId] {
        return value(for: BundledPropertyKey.genre.rawValue)
    }
    /// Year when this object were released
    var releasedYear: Int? {
        return value(for: BundledPropertyKey.releasedYear.rawValue)
    }
    /// Option that contains scale of Cover the image
    var coverScale: Int? {
        return value(for: BundledPropertyKey.coverScale.rawValue)
    }
    var relationDefaultValue: String {
        return value(for: BundledPropertyKey.relationDefaultValue.rawValue)
    }
    var linkedProjects: [ObjectId] {
        return value(for: BundledPropertyKey.linkedProjects.rawValue)
    }
    /// Audio record's album name
    var audioAlbum: String {
        return value(for: BundledPropertyKey.audioAlbum.rawValue)
    }
    /// Specify visual align of the layout
    var layoutAlign: Int? {
        return value(for: BundledPropertyKey.layoutAlign.rawValue)
    }
    /// Task status
    var status: ObjectId? {
        return value(for: BundledPropertyKey.status.rawValue)
    }
    /// Specify if object is hidden
    var isHidden: Bool {
        return value(for: BundledPropertyKey.isHidden.rawValue)
    }
    /// Specify if object is a draft created by a client and not yet finalized
    var isDraft: Bool {
        return value(for: BundledPropertyKey.isDraft.rawValue)
    }
    /// Specify if object discovery is hidden
    var isHiddenDiscovery: Bool {
        return value(for: BundledPropertyKey.isHiddenDiscovery.rawValue)
    }
    /// Artist name
    var mediaArtistName: String {
        return value(for: BundledPropertyKey.mediaArtistName.rawValue)
    }
    var email: String? {
        return value(for: BundledPropertyKey.email.rawValue)
    }
    var company: ObjectId {
        return value(for: BundledPropertyKey.company.rawValue)
    }
    var aperture: String {
        return value(for: BundledPropertyKey.aperture.rawValue)
    }
    /// Date when the object was modified last time
    var lastModifiedDate: Date? {
        return value(for: BundledPropertyKey.lastModifiedDate.rawValue)
    }
    /// List of recommended relations
    var recommendedRelations: [ObjectId] {
        return value(for: BundledPropertyKey.recommendedRelations.rawValue)
    }
    /// Human which created this object
    var creator: ObjectId {
        return value(for: BundledPropertyKey.creator.rawValue)
    }
    /// Recommended layout for new templates and objects of specific objec
    var recommendedLayout: Int? {
        return value(for: BundledPropertyKey.recommendedLayout.rawValue)
    }
    /// Date when the object was modified last opened
    var lastOpenedDate: Date? {
        return value(for: BundledPropertyKey.lastOpenedDate.rawValue)
    }
    var author: [ObjectId] {
        return value(for: BundledPropertyKey.author.rawValue)
    }
    /// Name of artist
    var artist: String {
        return value(for: BundledPropertyKey.artist.rawValue)
    }
    var dueDate: Date? {
        return value(for: BundledPropertyKey.dueDate.rawValue)
    }
    /// 1 emoji(can contains multiple UTF symbols) used as an icon
    var iconEmoji: Emoji? {
        return value(for: BundledPropertyKey.iconEmoji.rawValue)
    }
    /// 1-image, 2-color, 3-gradient, 4-prebuilt bg image, 5 - unsplash image. Value stored in coverId
    var coverType: Int? {
        return value(for: BundledPropertyKey.coverType.rawValue)
    }
    /// Image y offset of the provided image
    var coverY: Int? {
        return value(for: BundledPropertyKey.coverY.rawValue)
    }
    var time: Int? {
        return value(for: BundledPropertyKey.time.rawValue)
    }
    /// Size of file/image in bytes
    var sizeInBytes: Int? {
        return value(for: BundledPropertyKey.sizeInBytes.rawValue)
    }
    /// Point to the object types that can be added to collection. Empty means any object type can be added to the collection
    var collectionOf: [ObjectId] {
        return value(for: BundledPropertyKey.collectionOf.rawValue)
    }
    /// Indicates whether the object is read-only. Means it can't be edited and archived
    var isReadonly: Bool {
        return value(for: BundledPropertyKey.isReadonly.rawValue)
    }
    /// Date when the file were added into the anytype
    var addedDate: Date? {
        return value(for: BundledPropertyKey.addedDate.rawValue)
    }
    /// Person who is responsible for this task or object
    var assignee: [ObjectId] {
        return value(for: BundledPropertyKey.assignee.rawValue)
    }
    var exposure: String {
        return value(for: BundledPropertyKey.exposure.rawValue)
    }
    /// Type that is used for templating
    var targetObjectType: ObjectId {
        return value(for: BundledPropertyKey.targetObjectType.rawValue)
    }
    /// Adds the object to the home dashboard
    var isFavorite: Bool {
        return value(for: BundledPropertyKey.isFavorite.rawValue)
    }
    /// Space belongs to
    var spaceId: ObjectId {
        return value(for: BundledPropertyKey.spaceId.rawValue)
    }
    /// Audio record's genre name
    var audioGenre: String {
        return value(for: BundledPropertyKey.audioGenre.rawValue)
    }
    /// Name of the object
    var name: String {
        return value(for: BundledPropertyKey.name.rawValue)
    }
    var mood: [ObjectId] {
        return value(for: BundledPropertyKey.mood.rawValue)
    }
    /// The text lyrics of the music record
    var audioLyrics: String {
        return value(for: BundledPropertyKey.audioLyrics.rawValue)
    }
    var focalRatio: Int? {
        return value(for: BundledPropertyKey.focalRatio.rawValue)
    }
    /// Used to order tasks in list/canban
    var priority: Int? {
        return value(for: BundledPropertyKey.priority.rawValue)
    }
    /// Mime type of object
    var fileMimeType: String {
        return value(for: BundledPropertyKey.fileMimeType.rawValue)
    }
    /// Relation that stores the object's type
    var type: ObjectId {
        return value(for: BundledPropertyKey.type.rawValue)
    }
    /// Anytype layout ID(from pb enum)
    var layout: Int? {
        return value(for: BundledPropertyKey.layout.rawValue)
    }
    /// Number of the track in the
    var audioAlbumTrackNumber: Int? {
        return value(for: BundledPropertyKey.audioAlbumTrackNumber.rawValue)
    }
    /// Set of internal flags
    var internalFlags: [Int] {
        return value(for: BundledPropertyKey.internalFlags.rawValue)
    }
    /// Image x offset of the provided image
    var coverX: Int? {
        return value(for: BundledPropertyKey.coverX.rawValue)
    }
    var description: String {
        return value(for: BundledPropertyKey.description.rawValue)
    }
    /// An image is an artifact that depicts visual perception, such as a photograph or other two-dimensional picture
    var picture: ObjectId {
        return value(for: BundledPropertyKey.picture.rawValue)
    }
    /// Link to itself. Used in databases
    var id: ObjectId {
        return value(for: BundledPropertyKey.id.rawValue)
    }
    /// Web address, a reference to a web resource that specifies its location on a computer network and a mechanism for retrieving it
    var url: AnytypeURL? {
        return value(for: BundledPropertyKey.url.rawValue)
    }
    var cameraIso: Int? {
        return value(for: BundledPropertyKey.cameraIso.rawValue)
    }
    /// Relation that indicates document has been deleted
    var isDeleted: Bool {
        return value(for: BundledPropertyKey.isDeleted.rawValue)
    }
    /// Outgoing links
    var links: [ObjectId] {
        return value(for: BundledPropertyKey.links.rawValue)
    }
    /// Can contains image hash, color or prebuild bg id, depends on coverType relation
    var coverId: String {
        return value(for: BundledPropertyKey.coverId.rawValue)
    }
    /// Human who updated the object last time
    var lastModifiedBy: ObjectId {
        return value(for: BundledPropertyKey.lastModifiedBy.rawValue)
    }
    /// Name of the app that made the last change through the local API. Empty when the last change was made in an Anytype app
    var lastModifiedVia: String {
        return value(for: BundledPropertyKey.lastModifiedVia.rawValue)
    }
    /// Relation allows multi values
    var relationMaxCount: Int? {
        return value(for: BundledPropertyKey.relationMaxCount.rawValue)
    }
    /// Width of image/video in pixels
    var widthInPixels: Int? {
        return value(for: BundledPropertyKey.widthInPixels.rawValue)
    }
    var progress: Int? {
        return value(for: BundledPropertyKey.progress.rawValue)
    }
    /// Point to the object types or realtions used to aggregate the set. Empty means object of all types will be aggregated 
    var setOf: [ObjectId] {
        return value(for: BundledPropertyKey.setOf.rawValue)
    }
    /// Hides the object
    var isArchived: Bool {
        return value(for: BundledPropertyKey.isArchived.rawValue)
    }
    var fileExt: String {
        return value(for: BundledPropertyKey.fileExt.rawValue)
    }
    /// Important relations that always appear at the top of the object
    var featuredRelations: [ObjectId] {
        return value(for: BundledPropertyKey.featuredRelations.rawValue)
    }
    var phone: String? {
        return value(for: BundledPropertyKey.phone.rawValue)
    }
    /// Stored for object type. Contains tge list of smartblock types used to create the object
    var smartblockTypes: [Int] {
        return value(for: BundledPropertyKey.smartblockTypes.rawValue)
    }
    var source: AnytypeURL? {
        return value(for: BundledPropertyKey.source.rawValue)
    }
    var sourceObject: ObjectId {
        return value(for: BundledPropertyKey.sourceObject.rawValue)
    }
    var oldAnytypeID: String {
        return value(for: BundledPropertyKey.oldAnytypeID.rawValue)
    }
    /// Space Dashboard object ID
    var spaceDashboardId: ObjectId {
        return value(for: BundledPropertyKey.spaceDashboardId.rawValue)
    }
    /// Choose one of our pre-installed icons during On-boarding
    var iconOption: Int? {
        return value(for: BundledPropertyKey.iconOption.rawValue)
    }
    /// There are two options of accessibility of workspace - private (0) or public (1)
    var spaceAccessibility: Int? {
        return value(for: BundledPropertyKey.spaceAccessibility.rawValue)
    }
    /// Space access type, see enum model.SpaceAccessType
    var spaceAccessType: Int? {
        return value(for: BundledPropertyKey.spaceAccessType.rawValue)
    }
    /// Space UX type, see enum model.SpaceUxType
    var spaceUxType: Int? {
        return value(for: BundledPropertyKey.spaceUxType.rawValue)
    }
    /// File path or url with original object
    var sourceFilePath: String {
        return value(for: BundledPropertyKey.sourceFilePath.rawValue)
    }
    /// File sync status
    var fileSyncStatus: Int? {
        return value(for: BundledPropertyKey.fileSyncStatus.rawValue)
    }
    /// File backup status
    var fileBackupStatus: Int? {
        return value(for: BundledPropertyKey.fileBackupStatus.rawValue)
    }
    /// File indexing status
    var fileIndexingStatus: Int? {
        return value(for: BundledPropertyKey.fileIndexingStatus.rawValue)
    }
    /// Last change ID
    var lastChangeId: String {
        return value(for: BundledPropertyKey.lastChangeId.rawValue)
    }
    var starred: Bool {
        return value(for: BundledPropertyKey.starred.rawValue)
    }
    /// ID of template chosen as default for particular object type
    var defaultTemplateId: ObjectId {
        return value(for: BundledPropertyKey.defaultTemplateId.rawValue)
    }
    /// Unique key used to ensure object uniqueness within the space
    var uniqueKey: String {
        return value(for: BundledPropertyKey.uniqueKey.rawValue)
    }
    /// List of links coming to object
    var backlinks: [ObjectId] {
        return value(for: BundledPropertyKey.backlinks.rawValue)
    }
    /// Relation that indicates document has been uninstalled
    var isUninstalled: Bool {
        return value(for: BundledPropertyKey.isUninstalled.rawValue)
    }
    /// Source of objects in Anytype (clipboard, import)
    var origin: Int? {
        return value(for: BundledPropertyKey.origin.rawValue)
    }
    /// Relation that indicates the local status of space. Possible values: models.SpaceStatus
    var spaceLocalStatus: Int? {
        return value(for: BundledPropertyKey.spaceLocalStatus.rawValue)
    }
    /// Relation that indicates the remote status of space. Possible values: models.SpaceStatus
    var spaceRemoteStatus: Int? {
        return value(for: BundledPropertyKey.spaceRemoteStatus.rawValue)
    }
    /// Specify if the space is shareable
    var spaceShareableStatus: Int? {
        return value(for: BundledPropertyKey.spaceShareableStatus.rawValue)
    }
    /// Specify if access control list is shared
    var isAclShared: Bool {
        return value(for: BundledPropertyKey.isAclShared.rawValue)
    }
    /// Relation that indicates the status of space that the user is set. Possible values: models.SpaceStatus
    var spaceAccountStatus: Int? {
        return value(for: BundledPropertyKey.spaceAccountStatus.rawValue)
    }
    /// CID of invite file for current space. It stored in SpaceView
    var spaceInviteFileCid: String {
        return value(for: BundledPropertyKey.spaceInviteFileCid.rawValue)
    }
    /// Encoded encryption key of invite file for current space. It stored in SpaceView
    var spaceInviteFileKey: String {
        return value(for: BundledPropertyKey.spaceInviteFileKey.rawValue)
    }
    /// Encoded encryption key of invite file for current space. It stored in SpaceView
    var spaceInviteType: Int? {
        return value(for: BundledPropertyKey.spaceInviteType.rawValue)
    }
    /// CID of invite file for  for guest user in the current space. It's stored in SpaceView
    var spaceInviteGuestFileCid: String {
        return value(for: BundledPropertyKey.spaceInviteGuestFileCid.rawValue)
    }
    /// Encoded encryption key of invite file for guest user in the current space. It's stored in SpaceView
    var spaceInviteGuestFileKey: String {
        return value(for: BundledPropertyKey.spaceInviteGuestFileKey.rawValue)
    }
    /// Guest key to read public space
    var guestKey: String {
        return value(for: BundledPropertyKey.guestKey.rawValue)
    }
    /// Participant permissions. Possible values: models.ParticipantPermissions
    var participantPermissions: Int? {
        return value(for: BundledPropertyKey.participantPermissions.rawValue)
    }
    /// Invite permissions. Possible values: models.ParticipantPermissions
    var spaceInvitePermissions: Int? {
        return value(for: BundledPropertyKey.spaceInvitePermissions.rawValue)
    }
    /// Set when the space invite is kept in the owner's account instead of the space, so that only the owner can share it
    var spaceInviteHeldByOwner: Bool {
        return value(for: BundledPropertyKey.spaceInviteHeldByOwner.rawValue)
    }
    /// Identity
    var identity: String {
        return value(for: BundledPropertyKey.identity.rawValue)
    }
    /// Participant status. Possible values: models.ParticipantStatus
    var participantStatus: Int? {
        return value(for: BundledPropertyKey.participantStatus.rawValue)
    }
    /// Current account status in space. Possible values: models.ParticipantStatus
    var myParticipantStatus: Int? {
        return value(for: BundledPropertyKey.myParticipantStatus.rawValue)
    }
    /// Link to the profile attached to Anytype Identity
    var identityProfileLink: ObjectId {
        return value(for: BundledPropertyKey.identityProfileLink.rawValue)
    }
    /// Link the profile object to specific Identity
    var profileOwnerIdentity: String {
        return value(for: BundledPropertyKey.profileOwnerIdentity.rawValue)
    }
    /// Relation that indicates the real space id on the spaceView
    var targetSpaceId: String {
        return value(for: BundledPropertyKey.targetSpaceId.rawValue)
    }
    var fileId: [String] {
        return value(for: BundledPropertyKey.fileId.rawValue)
    }
    /// Last time object type was used
    var lastUsedDate: Date? {
        return value(for: BundledPropertyKey.lastUsedDate.rawValue)
    }
    /// Revision of system object
    var revision: Int? {
        return value(for: BundledPropertyKey.revision.rawValue)
    }
    /// Describes how this image is used
    var imageKind: Int? {
        return value(for: BundledPropertyKey.imageKind.rawValue)
    }
    /// Object ID where the object was initially created
    var createdInContext: ObjectId {
        return value(for: BundledPropertyKey.createdInContext.rawValue)
    }
    /// BlockID/RelationKey/MessageId where the object was initially created
    var createdInContextRef: String {
        return value(for: BundledPropertyKey.createdInContextRef.rawValue)
    }
    /// Ignore this object's createdInContext link: it is excluded from cleanup suggestions and from automatic context-driven archival
    var createdInContextIgnored: Bool {
        return value(for: BundledPropertyKey.createdInContextIgnored.rawValue)
    }
    /// Import type, used to create object (notion, md and etc)
    var importType: Int? {
        return value(for: BundledPropertyKey.importType.rawValue)
    }
    /// Name of profile that the user could be mentioned by
    var globalName: String {
        return value(for: BundledPropertyKey.globalName.rawValue)
    }
    /// Object sync status
    var syncStatus: Int? {
        return value(for: BundledPropertyKey.syncStatus.rawValue)
    }
    /// Object sync date
    var syncDate: Date? {
        return value(for: BundledPropertyKey.syncDate.rawValue)
    }
    /// Object sync error
    var syncError: Int? {
        return value(for: BundledPropertyKey.syncError.rawValue)
    }
    /// Object has a chat
    var hasChat: Bool {
        return value(for: BundledPropertyKey.hasChat.rawValue)
    }
    /// Chat id
    var chatId: ObjectId {
        return value(for: BundledPropertyKey.chatId.rawValue)
    }
    /// Discussion id
    var discussionId: ObjectId {
        return value(for: BundledPropertyKey.discussionId.rawValue)
    }
    /// Objects that are mentioned in blocks of this object
    var mentions: [ObjectId] {
        return value(for: BundledPropertyKey.mentions.rawValue)
    }
    /// Unix time representation of date object
    var timestamp: Date? {
        return value(for: BundledPropertyKey.timestamp.rawValue)
    }
    /// Width of object's layout
    var layoutWidth: Int? {
        return value(for: BundledPropertyKey.layoutWidth.rawValue)
    }
    /// Layout resolved based on object self layout and type recommended layout
    var resolvedLayout: Int? {
        return value(for: BundledPropertyKey.resolvedLayout.rawValue)
    }
    var fileVariantIds: [String] {
        return value(for: BundledPropertyKey.fileVariantIds.rawValue)
    }
    var fileVariantPaths: [String] {
        return value(for: BundledPropertyKey.fileVariantPaths.rawValue)
    }
    var fileVariantKeys: [String] {
        return value(for: BundledPropertyKey.fileVariantKeys.rawValue)
    }
    var fileVariantWidths: [Int] {
        return value(for: BundledPropertyKey.fileVariantWidths.rawValue)
    }
    var fileVariantChecksums: [String] {
        return value(for: BundledPropertyKey.fileVariantChecksums.rawValue)
    }
    var fileVariantMills: [String] {
        return value(for: BundledPropertyKey.fileVariantMills.rawValue)
    }
    var fileVariantOptions: [String] {
        return value(for: BundledPropertyKey.fileVariantOptions.rawValue)
    }
    var fileSourceChecksum: String {
        return value(for: BundledPropertyKey.fileSourceChecksum.rawValue)
    }
    /// Space order
    var spaceOrder: String {
        return value(for: BundledPropertyKey.spaceOrder.rawValue)
    }
    /// Lexicographic id for object ordering
    var orderId: String {
        return value(for: BundledPropertyKey.orderId.rawValue)
    }
    /// OneToOne other participant identity
    var oneToOneIdentity: String {
        return value(for: BundledPropertyKey.oneToOneIdentity.rawValue)
    }
    /// OneToOne Inbox invite sent status
    var oneToOneInboxSentStatus: Int? {
        return value(for: BundledPropertyKey.oneToOneInboxSentStatus.rawValue)
    }
    /// OneToOne (second) participant RequestMetadata (key)
    var oneToOneRequestMetadataKey: String {
        return value(for: BundledPropertyKey.oneToOneRequestMetadataKey.rawValue)
    }
    /// Choose icon for the type among custom Anytype icons
    var iconName: String {
        return value(for: BundledPropertyKey.iconName.rawValue)
    }
    /// List of recommended featured relations
    var recommendedFeaturedRelations: [ObjectId] {
        return value(for: BundledPropertyKey.recommendedFeaturedRelations.rawValue)
    }
    /// List of recommended relations that are hidden in layout
    var recommendedHiddenRelations: [ObjectId] {
        return value(for: BundledPropertyKey.recommendedHiddenRelations.rawValue)
    }
    /// List of recommended file-specific relations
    var recommendedFileRelations: [ObjectId] {
        return value(for: BundledPropertyKey.recommendedFileRelations.rawValue)
    }
    /// Default view type that will be used for new sets/collections
    var defaultViewType: Int? {
        return value(for: BundledPropertyKey.defaultViewType.rawValue)
    }
    /// Default object type id that will be set to new sets/collections
    var defaultTypeId: ObjectId {
        return value(for: BundledPropertyKey.defaultTypeId.rawValue)
    }
    /// Name of Object type in plural form
    var pluralName: String {
        return value(for: BundledPropertyKey.pluralName.rawValue)
    }
    /// Layout of header relations. Line or column
    var headerRelationsLayout: Int? {
        return value(for: BundledPropertyKey.headerRelationsLayout.rawValue)
    }
    /// Identifier to use in intergrations with Anytype API
    var apiObjectKey: String {
        return value(for: BundledPropertyKey.apiObjectKey.rawValue)
    }
    /// Should time be shown for relation values with date format
    var relationFormatIncludeTime: [Bool] {
        return value(for: BundledPropertyKey.relationFormatIncludeTime.rawValue)
    }
    /// Push notification mode - mute/all/mentions/custom (see model.SpacePushNotificationMode)
    var spacePushNotificationMode: Int? {
        return value(for: BundledPropertyKey.spacePushNotificationMode.rawValue)
    }
    /// Push notification all ids
    var spacePushNotificationForceAllIds: [String] {
        return value(for: BundledPropertyKey.spacePushNotificationForceAllIds.rawValue)
    }
    /// Push notification muted ids
    var spacePushNotificationForceMuteIds: [String] {
        return value(for: BundledPropertyKey.spacePushNotificationForceMuteIds.rawValue)
    }
    /// Push notification mention ids
    var spacePushNotificationForceMentionIds: [String] {
        return value(for: BundledPropertyKey.spacePushNotificationForceMentionIds.rawValue)
    }
    /// Push notifications space key (base64)
    var spacePushNotificationKey: String {
        return value(for: BundledPropertyKey.spacePushNotificationKey.rawValue)
    }
    /// Push notifications encryption key (base64)
    var spacePushNotificationEncryptionKey: String {
        return value(for: BundledPropertyKey.spacePushNotificationEncryptionKey.rawValue)
    }
    /// Space join date
    var spaceJoinDate: Date? {
        return value(for: BundledPropertyKey.spaceJoinDate.rawValue)
    }
    /// Widget layout
    var widgetLayout: Int? {
        return value(for: BundledPropertyKey.widgetLayout.rawValue)
    }
    /// Widget limit
    var widgetLimit: Int? {
        return value(for: BundledPropertyKey.widgetLimit.rawValue)
    }
    /// Widget view ID
    var widgetViewId: String {
        return value(for: BundledPropertyKey.widgetViewId.rawValue)
    }
    /// Is this the main chat
    var isMainChat: Bool {
        return value(for: BundledPropertyKey.isMainChat.rawValue)
    }
    /// Date of the last message in a chat
    var lastMessageDate: Date? {
        return value(for: BundledPropertyKey.lastMessageDate.rawValue)
    }
    /// Participants subscribed to notifications on this discussion
    var notificationSubscribers: [ObjectId] {
        return value(for: BundledPropertyKey.notificationSubscribers.rawValue)
    }
    /// Number of unread messages in a discussion for the current user
    var unreadMessageCount: Int? {
        return value(for: BundledPropertyKey.unreadMessageCount.rawValue)
    }
    /// Number of unread mentions in a discussion for the current user
    var unreadMentionCount: Int? {
        return value(for: BundledPropertyKey.unreadMentionCount.rawValue)
    }
    /// Is file available offline
    var fileAvailableOffline: Bool {
        return value(for: BundledPropertyKey.fileAvailableOffline.rawValue)
    }
    /// Anonymous chat analytics id
    var analyticsChatId: String {
        return value(for: BundledPropertyKey.analyticsChatId.rawValue)
    }
    /// Anonymous space analytics id
    var analyticsSpaceId: String {
        return value(for: BundledPropertyKey.analyticsSpaceId.rawValue)
    }
    /// Fulltext search score
    var score: Int? {
        return value(for: BundledPropertyKey.score.rawValue)
    }
    /// Fulltext search final score (BM25 + recency + name boost)
    var finalScore: Int? {
        return value(for: BundledPropertyKey.finalScore.rawValue)
    }
    /// Version of file context migration completed for this space
    var migrationObjectContext: Int? {
        return value(for: BundledPropertyKey.migrationObjectContext.rawValue)
    }
    /// Controls whether a template's name should be applied to newly created objects
    var templateNamePrefillType: Int? {
        return value(for: BundledPropertyKey.templateNamePrefillType.rawValue)
    }
    /// Space type derived from space header, see spacedomain.SpaceType
    var spaceType: Int? {
        return value(for: BundledPropertyKey.spaceType.rawValue)
    }
    /// Homepage of regular spaces. Could handle either object id or special constant
    var homepage: String {
        return value(for: BundledPropertyKey.homepage.rawValue)
    }
    /// Dynamic placeholder mappings for template relation default values
    var templatePlaceholders: [String: [RelationPlaceholder]]? {
        return value(for: BundledPropertyKey.templatePlaceholders.rawValue)
    }
    /// Human who permanently deleted this object
    var deletedBy: ObjectId {
        return value(for: BundledPropertyKey.deletedBy.rawValue)
    }
    /// Date when the object was permanently deleted
    var deletedDate: Date? {
        return value(for: BundledPropertyKey.deletedDate.rawValue)
    }
    /// Id of the space settings tree change that deleted this object. Objects deleted in one operation share it
    var deletionChangeId: String {
        return value(for: BundledPropertyKey.deletionChangeId.rawValue)
    }
    /// What the object was, captured when it was deleted. Nested so its keys stay out of the objectstore indexes
    var deletedSnapshot: [String: [RelationPlaceholder]]? {
        return value(for: BundledPropertyKey.deletedSnapshot.rawValue)
    }
}
