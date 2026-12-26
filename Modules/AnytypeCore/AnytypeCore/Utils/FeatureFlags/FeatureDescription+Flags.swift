import Foundation

// Call `make generate` to update FeatureFlags helper

public extension FeatureDescription {

    static let showUploadStatusIndicator = FeatureDescription(
        title: "Show visual indicator for uploading files - IOS-5054",
        category: .productFeature(author: "vova@anytype.io", targetRelease: "?"),
        defaultValue: false
    )
    
    static let homePage = FeatureDescription(
        title: "Home Page",
        category: .productFeature(author: "vova@anytype.io", targetRelease: "18"),
        defaultValue: true
    )

    static let discussionButton = FeatureDescription(
        title: "Discussion button in bottom navigation - IOS-5913",
        category: .productFeature(author: "vova@anytype.io", targetRelease: "18"),
        defaultValue: true
    )

    static let qrCodeCircularText = FeatureDescription(
        title: "QR Code Circular Text - IOS-5580",
        category: .productFeature(author: "vova@anytype.io", targetRelease: "?"),
        defaultValue: false,
        debugValue: true
    )

    static let fixChannelHomeBackNavigation = FeatureDescription(
        title: "Fix channel home back navigation - IOS-6067",
        category: .productFeature(author: "k@anytype.io", targetRelease: "18"),
        defaultValue: true
    )

    static let fixAvatarTapFreeze = FeatureDescription(
        title: "Fix avatar tap freeze in chat - IOS-5998",
        category: .productFeature(author: "k@anytype.io", targetRelease: "18"),
        defaultValue: true
    )

    static let muteAndHide = FeatureDescription(
        title: "Mute and hide notification setting - IOS-5809",
        category: .productFeature(author: "k@anytype.io", targetRelease: "18"),
        defaultValue: true
    )

    static let preferredSpaceOnColdStart = FeatureDescription(
        title: "Preferred space on cold start - IOS-6409",
        category: .productFeature(author: "requilence@gmail.com", targetRelease: "0.48.0"),
        defaultValue: true
    )

    static let virtualTrailingBlock = FeatureDescription(
        title: "Virtual trailing block instead of empty block on tap below content",
        category: .productFeature(author: "requilence@gmail.com", targetRelease: "0.49.0"),
        defaultValue: true
    )

    static let forkEmptyBlockOnFill = FeatureDescription(
        title: "Fork block identity (BlockReplace) on first content into an empty block",
        category: .productFeature(author: "requilence@gmail.com", targetRelease: "0.49.0"),
        defaultValue: true
    )

    static let quickCapture = FeatureDescription(
        title: "Quick Capture from Space Hub - IOS-6617",
        category: .productFeature(author: "requilence@gmail.com", targetRelease: "0.49.0"),
        defaultValue: true
    )

    static let quickCaptureTypeSuggestions = FeatureDescription(
        title: "Quick Capture - on-device AI type suggestions - IOS-6617",
        category: .productFeature(author: "requilence@gmail.com", targetRelease: "0.49.1"),
        defaultValue: true
    )

    static let nativeLocalDiscovery = FeatureDescription(
        title: "LAN discovery through system Bonjour (DNS-SD), applied on relaunch - GO-7576",
        category: .productFeature(author: "requilence@gmail.com", targetRelease: "?"),
        defaultValue: false,
        debugValue: true
    )

    static let chatActivity = FeatureDescription(
        title: "Live typing and agent tool-call activity in chats and discussions - IOS-6626",
        category: .productFeature(author: "requilence@gmail.com", targetRelease: "?"),
        defaultValue: true
    )

    static let renderLatexBlocks = FeatureDescription(
        title: "Render LaTeX embed blocks offline",
        category: .productFeature(author: "zel0th", targetRelease: "?"),
        defaultValue: false,
        debugValue: true
    )

    // MARK: - Experemental
    
    static let setKanbanView = FeatureDescription(
        title: "Set kanban view",
        category: .productFeature(author: "requilence@gmail.com", targetRelease: "0.49.0"),
        defaultValue: true
    )
    
    static let fullInlineSetImpl = FeatureDescription(
        title: "Full inline set impl (IOS-790)",
        category: .productFeature(author: "joe_pusya@anytype.io", targetRelease: "?"),
        defaultValue: false
    )
    
    static let dndOnCollectionsAndSets = FeatureDescription(
        title: "Dnd on collections and sets (kanban only)",
        category: .productFeature(author: "requilence@gmail.com", targetRelease: "0.49.0"),
        defaultValue: true
    )
    
    static let matchedTransitionSource = FeatureDescription(
        title: "iOS 26 - matchedTransitionSource (source view may disappear)",
        category: .productFeature(author: "vova@anytype.io", targetRelease: "?"),
        defaultValue: false
    )

    static let unifiedSearch = FeatureDescription(
        title: "Unified search - cross-space + scope tokens - IOS-6619",
        category: .productFeature(author: "requilence@gmail.com", targetRelease: "0.50.0"),
        defaultValue: true
    )

    // MARK: - Debug
    
    static let rainbowViews = FeatureDescription(
        title: "Paint editor views 🌈",
        category: .developerTool,
        defaultValue: false
    )
    
    static let showAlertOnAssert = FeatureDescription(
        title: "Show alerts on asserts\n(only for test builds)",
        category: .developerTool,
        defaultValue: true
    )
    
    static let analytics = FeatureDescription(
        title: "Analytics - send events to Amplitude (only for test builds)",
        category: .developerTool,
        defaultValue: false
    )
    
    static let analyticsAlerts = FeatureDescription(
        title: "Analytics - show alerts",
        category: .developerTool,
        defaultValue: false
    )
    
    static let nonfatalAlerts = FeatureDescription(
        title: "Show non fatal alerts",
        category: .developerTool,
        defaultValue: false,
        debugValue: CoreEnvironment.isSimulator
    )
    
    static let resetTips = FeatureDescription(
        title: "Tips 💭 - reset on launch",
        category: .developerTool,
        defaultValue: false
    )
    
    static let showAllTips = FeatureDescription(
        title: "Tips 💭 - show immediate (ignore time rules)",
        category: .developerTool,
        defaultValue: false
    )
    
    static let sharingExtensionShowContentTypes = FeatureDescription(
        title: "Sharing extension - Show content types",
        category: .developerTool,
        defaultValue: false,
        debugValue: true
    )
    
    static let membershipTestTiers = FeatureDescription(
        title: "Show test Membership tiers 💸",
        category: .developerTool,
        defaultValue: false,
        debugValue: true
    )
    
    static let failReceiptValidation = FeatureDescription(
        title: "Fail receipt validaton of Memebership",
        category: .developerTool,
        defaultValue: false
    )
    
    static let showGlobalSearchScore = FeatureDescription(
        title: "Show global search score",
        category: .developerTool,
        defaultValue: false
    )
    
    // Pulse handles URLSession on main thread.
    // Enable only if you needs to handle session requests.
    static let networkHTTPSRequestsLogger = FeatureDescription(
        title: "Enable network requests logger for images and other https requests",
        category: .developerTool,
        defaultValue: false
    )
    
    static let logMiddlewareRequests = FeatureDescription(
        title: "Log middleware requests",
        category: .developerTool,
        defaultValue: false,
        debugValue: true
    )
    
    static let showPushMessagesInForeground = FeatureDescription(
        title: "Show push messages in foreground",
        category: .developerTool,
        defaultValue: false
    )
    
    static let spaceHubAlwaysShowLoading = FeatureDescription(
        title: "Space Hub - Always show loading",
        category: .developerTool,
        defaultValue: false
    )

    static let showHangedObjects = FeatureDescription(
        title: "Show hanged objects",
        category: .developerTool,
        defaultValue: false
    )

    static let pressureDebugReports = FeatureDescription(
        title: "Detect thermal/memory pressure and send debug reports - IOS-5994",
        category: .developerTool,
        defaultValue: false,
        debugValue: true
    )
}
