// Generated using Sourcery 2.2.6 — https://github.com/krzysztofzablocki/Sourcery
// DO NOT EDIT

// swiftlint:disable file_length

public extension FeatureFlags {

    // Static value reader
    static var showUploadStatusIndicator: Bool {
        value(for: .showUploadStatusIndicator)
    }

    static var homePage: Bool {
        value(for: .homePage)
    }

    static var discussionButton: Bool {
        value(for: .discussionButton)
    }

    static var qrCodeCircularText: Bool {
        value(for: .qrCodeCircularText)
    }

    static var fixChannelHomeBackNavigation: Bool {
        value(for: .fixChannelHomeBackNavigation)
    }

    static var fixAvatarTapFreeze: Bool {
        value(for: .fixAvatarTapFreeze)
    }

    static var muteAndHide: Bool {
        value(for: .muteAndHide)
    }

    static var preferredSpaceOnColdStart: Bool {
        value(for: .preferredSpaceOnColdStart)
    }

    static var virtualTrailingBlock: Bool {
        value(for: .virtualTrailingBlock)
    }

    static var forkEmptyBlockOnFill: Bool {
        value(for: .forkEmptyBlockOnFill)
    }

    static var quickCapture: Bool {
        value(for: .quickCapture)
    }

    static var quickCaptureTypeSuggestions: Bool {
        value(for: .quickCaptureTypeSuggestions)
    }

    static var nativeLocalDiscovery: Bool {
        value(for: .nativeLocalDiscovery)
    }

    static var chatActivity: Bool {
        value(for: .chatActivity)
    }

    static var renderLatexBlocks: Bool {
        value(for: .renderLatexBlocks)
    }

    static var setKanbanView: Bool {
        value(for: .setKanbanView)
    }

    static var fullInlineSetImpl: Bool {
        value(for: .fullInlineSetImpl)
    }

    static var dndOnCollectionsAndSets: Bool {
        value(for: .dndOnCollectionsAndSets)
    }

    static var matchedTransitionSource: Bool {
        value(for: .matchedTransitionSource)
    }

    static var unifiedSearch: Bool {
        value(for: .unifiedSearch)
    }

    static var rainbowViews: Bool {
        value(for: .rainbowViews)
    }

    static var showAlertOnAssert: Bool {
        value(for: .showAlertOnAssert)
    }

    static var analytics: Bool {
        value(for: .analytics)
    }

    static var analyticsAlerts: Bool {
        value(for: .analyticsAlerts)
    }

    static var nonfatalAlerts: Bool {
        value(for: .nonfatalAlerts)
    }

    static var resetTips: Bool {
        value(for: .resetTips)
    }

    static var showAllTips: Bool {
        value(for: .showAllTips)
    }

    static var sharingExtensionShowContentTypes: Bool {
        value(for: .sharingExtensionShowContentTypes)
    }

    static var membershipTestTiers: Bool {
        value(for: .membershipTestTiers)
    }

    static var failReceiptValidation: Bool {
        value(for: .failReceiptValidation)
    }

    static var showGlobalSearchScore: Bool {
        value(for: .showGlobalSearchScore)
    }

    static var networkHTTPSRequestsLogger: Bool {
        value(for: .networkHTTPSRequestsLogger)
    }

    static var logMiddlewareRequests: Bool {
        value(for: .logMiddlewareRequests)
    }

    static var showPushMessagesInForeground: Bool {
        value(for: .showPushMessagesInForeground)
    }

    static var spaceHubAlwaysShowLoading: Bool {
        value(for: .spaceHubAlwaysShowLoading)
    }

    static var showHangedObjects: Bool {
        value(for: .showHangedObjects)
    }

    static var pressureDebugReports: Bool {
        value(for: .pressureDebugReports)
    }

    // All toggles
    static let features: [FeatureDescription] = [
        .showUploadStatusIndicator,
        .homePage,
        .discussionButton,
        .qrCodeCircularText,
        .fixChannelHomeBackNavigation,
        .fixAvatarTapFreeze,
        .muteAndHide,
        .preferredSpaceOnColdStart,
        .virtualTrailingBlock,
        .forkEmptyBlockOnFill,
        .quickCapture,
        .quickCaptureTypeSuggestions,
        .nativeLocalDiscovery,
        .chatActivity,
        .renderLatexBlocks,
        .setKanbanView,
        .fullInlineSetImpl,
        .dndOnCollectionsAndSets,
        .matchedTransitionSource,
        .unifiedSearch,
        .rainbowViews,
        .showAlertOnAssert,
        .analytics,
        .analyticsAlerts,
        .nonfatalAlerts,
        .resetTips,
        .showAllTips,
        .sharingExtensionShowContentTypes,
        .membershipTestTiers,
        .failReceiptValidation,
        .showGlobalSearchScore,
        .networkHTTPSRequestsLogger,
        .logMiddlewareRequests,
        .showPushMessagesInForeground,
        .spaceHubAlwaysShowLoading,
        .showHangedObjects,
        .pressureDebugReports
    ]
}
