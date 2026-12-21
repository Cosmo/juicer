import Foundation

/// Every switch Juicer offers.
enum Catalog {
    static let all: [Switch] = visualEffects + animations + indexing + assistants + background + continuity + safari + power

    static func item(_ id: String) -> Switch? { all.first { $0.id == id } }

    static func items(in category: Category) -> [Switch] { all.filter { $0.category == category } }

    static let solidWallpaperDirectory = "/System/Library/Desktop Pictures/Solid Colors"

    // MARK: - Visual effects

    static let visualEffects: [Switch] = [
        Switch(
            id: "reduce-transparency", title: "Reduce transparency", summary: "Use solid backgrounds instead of blur and glass.", category: .visualEffects,
            saves: [.gpu],
            savesDetail: "No blur or redraws of what's behind windows, menus, the Dock and sidebars. The biggest single saving with Liquid Glass.",
            loses: "The translucent look", risk: .low, level: .lite,
            mechanism: .prefs([PrefKey(domain: "com.apple.universalaccess", key: "reduceTransparency", value: .bool(true))]),
            followUp: .logOut,
            note: "If it doesn't change, allow Juicer in Full Disk Access. Early macOS 26 releases ignored it."),
        Switch(
            id: "reduce-motion", title: "Reduce motion", summary: "Use fades instead of zooming and sliding.", category: .visualEffects,
            saves: [.gpu],
            savesDetail: "Cross-fades instead of zooms and slides in Spaces, Mission Control and app launches.",
            loses: "Motion effects", risk: .low, level: .lite,
            mechanism: .prefs([PrefKey(domain: "com.apple.universalaccess", key: "reduceMotion", value: .bool(true))]),
            followUp: .logOut,
            note: "If it doesn't change, allow Juicer in Full Disk Access."),
        Switch(
            id: "no-wallpaper-tinting", title: "Turn off wallpaper tinting", summary: "Keep window backgrounds neutral instead of tinted by the wallpaper.", category: .visualEffects,
            saves: [.gpu],
            savesDetail: "Windows stop sampling the wallpaper colour.",
            loses: "Tinted window backgrounds", risk: .low, level: .lite,
            mechanism: .prefs([PrefKey(domain: "NSGlobalDomain", key: "AppleReduceDesktopTinting", value: .bool(true))]),
            followUp: .relaunchApps),
        Switch(
            id: "solid-wallpaper", title: "Use a plain colour wallpaper", summary: "Replace dynamic and video wallpapers with a solid colour.", category: .visualEffects,
            saves: [.gpu, .cpu, .io, .network],
            savesDetail: "No dynamic wallpaper, no aerial video decoding and no aerial downloads by idleassetsd.",
            loses: "Your wallpaper picture", risk: .low, level: .lite,
            mechanism: .solidWallpaper("Space Gray.png"),
            note: "Applies to the current Space on each display."),
        Switch(
            id: "no-screensaver", title: "Turn off screen saver", summary: "Includes aerial videos and their downloads.", category: .visualEffects,
            saves: [.gpu, .network],
            savesDetail: "No aerial screen saver video. idleassetsd has been reported downloading 60–126 GB of 4K video.",
            loses: "The screen saver", risk: .low, level: .lite,
            mechanism: .prefs([PrefKey(domain: "com.apple.screensaver", key: "idleTime", currentHost: true, value: .int(0))])),
        Switch(
            id: "hide-desktop-widgets", title: "Hide desktop widgets", summary: "Stop widgets on the desktop from refreshing.", category: .visualEffects,
            saves: [.cpu, .network],
            savesDetail: "chronod stops refreshing widget timelines. One report went from 14–20 % to 2–4 % CPU.",
            loses: "Widgets on the desktop", risk: .low, level: .lite,
            mechanism: .prefs([
                PrefKey(domain: "com.apple.WindowManager", key: "StandardHideWidgets", value: .bool(true)),
                PrefKey(domain: "com.apple.WindowManager", key: "StageManagerHideWidgets", value: .bool(true)),
            ])),
        Switch(
            id: "widget-services-off", title: "Stop widget services", summary: "Widgets stop updating in the background.",
            category: .visualEffects,
            saves: [.cpu, .memory, .network],
            savesDetail: "Hiding desktop widgets leaves chronod running. On a Pi 500+, chronod and weatherd held about 88 MB and used 6 s of processor time at every start.",
            loses: "All widgets, including those in Notification Center", risk: .low, level: .max,
            mechanism: .launchAgents(["com.apple.chronod", "com.apple.weatherd"]),
            note: "After turning this off again, the services start when you next log in."),
        Switch(
            id: "news-tv-widgets-off", title: "Stop News, TV, Sports and Live Activities", summary: "Stop background News, TV Up Next, Sports, Live Activities and Shazam services.",
            category: .visualEffects,
            saves: [.memory, .cpu, .network],
            savesDetail: "Stops newsd, watchlistd, sportsd, liveactivitiesd and ShazamKit recognition agents from running in the background.",
            loses: "Apple News feeds, TV Up Next, Sports scores, Live Activities and Music Recognition", risk: .low, level: .max,
            mechanism: .launchAgents([
                "com.apple.newsd", "com.apple.watchlistd", "com.apple.sportsd",
                "com.apple.liveactivitiesd", "com.apple.shazamd", "com.apple.shazameventsd",
            ]),
            note: "After turning this off again, the services start when you next log in."),
        Switch(
            id: "stage-manager-off", title: "Turn off Stage Manager", summary: "No live previews of window groups.", category: .visualEffects,
            saves: [.gpu],
            savesDetail: "No live window thumbnails.",
            loses: "Stage Manager", risk: .low, level: .lite,
            mechanism: .prefs([PrefKey(domain: "com.apple.WindowManager", key: "GloballyEnabled", value: .bool(false))])),
        Switch(
            id: "dock-magnification-off", title: "Turn off Dock magnification", summary: "Keep Dock icons the same size under the pointer.", category: .visualEffects,
            saves: [.gpu],
            savesDetail: "No Dock re-renders while the pointer moves over it.",
            loses: "Magnification", risk: .low, level: .lite,
            mechanism: .prefs([PrefKey(domain: "com.apple.dock", key: "magnification", value: .bool(false))]),
            followUp: .restartDock),
        Switch(
            id: "dock-minimize-scale", title: "Minimise with scale effect", summary: "A simpler animation than Genie.", category: .visualEffects,
            saves: [.gpu],
            savesDetail: "A cheaper minimise animation than Genie.",
            loses: "The Genie effect", risk: .low, level: .lite,
            mechanism: .prefs([PrefKey(domain: "com.apple.dock", key: "mineffect", value: .string("scale"))]),
            followUp: .restartDock),
        Switch(
            id: "display-integer-scale", title: "Avoid scaled resolutions", summary: "Use a resolution that doesn't need extra scaling.", category: .visualEffects,
            saves: [.gpu],
            savesDetail: "Other \"Looks like\" modes draw larger than the screen and shrink every frame.",
            loses: "Some text-size choices", risk: .low, level: .lite,
            mechanism: .display(.integerScale),
            note: "Changes the main display only."),
        Switch(
            id: "display-lower-resolution", title: "Limit display to 1080p", summary: "Send 1080p to the display instead of a higher resolution.", category: .visualEffects,
            saves: [.gpu],
            savesDetail: "4K has four times the pixels of 1080p to fill.",
            loses: "Screen space and sharpness", risk: .medium, level: .optIn,
            mechanism: .display(.resolution(width: 1920, height: 1080)),
            note: "Changes the main display only."),
    ]

    // MARK: - Animations

    private static func animation(
        _ id: String, _ title: String, _ detail: String,
        _ keys: [PrefKey], followUp: FollowUp
    ) -> Switch {
        Switch(
            id: id, title: title, summary: detail, category: .animations, saves: [.gpu], savesDetail: detail,
            loses: "The animation", risk: .low, level: .lite, mechanism: .prefs(keys), followUp: followUp)
    }

    static let animations: [Switch] = [
        animation(
            "window-animations-off", "Turn off window animations", "Windows and sheets appear without zooming.",
            [PrefKey(domain: "NSGlobalDomain", key: "NSAutomaticWindowAnimationsEnabled", value: .bool(false))],
            followUp: .relaunchApps),
        animation(
            "window-resize-instant", "Resize windows instantly", "Sheets and resizes happen instantly.",
            [PrefKey(domain: "NSGlobalDomain", key: "NSWindowResizeTime", value: .float(0.001))],
            followUp: .relaunchApps),
        animation(
            "smooth-scroll-off", "Turn off smooth scrolling", "Page scrolls jump instead of animating.",
            [PrefKey(domain: "NSGlobalDomain", key: "NSScrollAnimationEnabled", value: .bool(false))],
            followUp: .relaunchApps),
        animation(
            "quicklook-instant", "Open Quick Look instantly", "Quick Look opens without an animation.",
            [PrefKey(domain: "NSGlobalDomain", key: "QLPanelAnimationDuration", value: .float(0))],
            followUp: .relaunchApps),
        animation(
            "finder-animations-off", "Turn off Finder animations", "Finder windows and Get Info open without animating.",
            [PrefKey(domain: "com.apple.finder", key: "DisableAllAnimations", value: .bool(true))],
            followUp: .restartFinder),
        animation(
            "dock-launch-bounce-off", "Don't bounce Dock icons", "Apps open without bouncing in the Dock.",
            [PrefKey(domain: "com.apple.dock", key: "launchanim", value: .bool(false))],
            followUp: .restartDock),
        animation(
            "mission-control-fast", "Speed up Mission Control", "A much shorter Mission Control animation.",
            [PrefKey(domain: "com.apple.dock", key: "expose-animation-duration", value: .float(0.1))],
            followUp: .restartDock),
        animation(
            "dock-autohide-instant", "Show a hidden Dock instantly", "An auto-hidden Dock appears without delay.",
            [
                PrefKey(domain: "com.apple.dock", key: "autohide-delay", value: .float(0)),
                PrefKey(domain: "com.apple.dock", key: "autohide-time-modifier", value: .float(0)),
            ],
            followUp: .restartDock),
    ]

    // MARK: - Indexing and analysis

    static let indexing: [Switch] = [
        Switch(
            id: "spotlight-index-off", title: "Turn off Spotlight indexing", summary: "Stop Spotlight from indexing your files.", category: .indexing,
            saves: [.cpu, .io],
            savesDetail: "mds_stores has been reported writing hundreds of GB. Turning it back on rebuilds the index, which is heavy.",
            loses: "Spotlight file search, and Finder and Mail searches that use the index", risk: .medium, level: .max,
            mechanism: .spotlightIndexing),
        Switch(
            id: "photos-analysis-off", title: "Turn off Photos analysis", summary: "Stop Photos from analysing your library in the background.", category: .indexing,
            saves: [.cpu, .io],
            savesDetail: "photoanalysisd can work for hours on a large library.",
            loses: "Faces, Memories and object search in Photos", risk: .medium, level: .max,
            mechanism: .launchAgents(["com.apple.photoanalysisd"])),
        Switch(
            id: "live-text-off", title: "Turn off Live Text", summary: "Stop recognising text in images.", category: .indexing,
            saves: [.cpu],
            savesDetail: "No text recognition when images are opened.",
            loses: "Selecting text in images", risk: .low, level: .max,
            mechanism: .settingsPane(SettingsPane(
                location: "General › Language & Region",
                url: "x-apple.systempreferences:com.apple.Localization-Settings.extension",
                instruction: "Turn off Live Text."))),
        Switch(
            id: "media-analysis-off", title: "Stop media analysis", summary: "Stop analysing photos and videos in the background.",
            category: .indexing,
            saves: [.cpu, .memory, .io],
            savesDetail: "mediaanalysisd held about 144 MB and used 15 s of processor time at every start on a Pi 500+.",
            loses: "Live Text, Visual Look Up, and people and scene recognition in Photos", risk: .medium, level: .max,
            mechanism: .launchAgents(["com.apple.mediaanalysisd"]),
            note: "After turning this off again, the services start when you next log in."),
        Switch(
            id: "corespotlight-off", title: "Stop in-app search indexing", summary: "Apps stop adding their content to search.",
            category: .indexing,
            saves: [.cpu, .memory, .io],
            savesDetail: "Turning off Spotlight indexing leaves corespotlightd running. On a Pi 500+ it held about 93 MB and used 6 s of processor time at every start.",
            loses: "Search inside Mail, Notes, Messages and other apps", risk: .medium, level: .max,
            mechanism: .launchAgents(["com.apple.corespotlightd"]),
            note: "Contacts logs that it can't reach search for a few seconds after each start. That costs no measurable processor time. After turning this off again, the service starts when you next log in."),
        Switch(
            id: "spotlight-importers-off", title: "Stop Spotlight importers and semantic search", summary: "Stop remaining Spotlight knowledge, vector search and importer workers.",
            category: .indexing,
            saves: [.cpu, .memory, .io],
            savesDetail: "Even with Spotlight indexing and corespotlightd off, spotlightknowledged, hybridsearchd and mdworker importers still consume CPU and memory.",
            loses: "File-content importing and semantic search in Spotlight, Mail, Messages and Notes", risk: .medium, level: .max,
            mechanism: .launchAgents([
                "com.apple.spotlightknowledged", "com.apple.spotlightknowledged.importer",
                "com.apple.spotlightknowledged.updater", "com.apple.hybridsearchd",
                "com.apple.searchtoold", "com.apple.managedcorespotlightd",
                "com.apple.corespotlightservice", "com.apple.coreimportd",
                "com.apple.metadata.mdbulkimport", "com.apple.mdworker.shared",
                "com.apple.mdworker.single.arm64", "com.apple.mdworker.mail",
                "com.apple.mdworker.application",
            ]),
            note: "After turning this off again, the services start when you next log in."),
    ]

    // MARK: - Siri and Apple Intelligence

    static let assistants: [Switch] = [
        Switch(
            id: "siri-off", title: "Turn off Siri", summary: "Siri stops listening and answering.", category: .assistants,
            saves: [.cpu, .memory],
            savesDetail: "Siri stops listening and answering. Some Siri daemons keep running because SIP protects them.",
            loses: "Siri", risk: .low, level: .lite,
            mechanism: .prefs([PrefKey(domain: "com.apple.assistant.support", key: "Assistant Enabled", value: .bool(false))]),
            followUp: .logOut),
        Switch(
            id: "apple-intelligence-off", title: "Turn off Apple Intelligence", summary: "No model downloads or on-device processing.", category: .assistants,
            saves: [.storage, .cpu, .network],
            savesDetail: "No model downloads (several GB) and no on-device inference.",
            loses: "Writing Tools, Genmoji and Image Playground", risk: .low, level: .lite,
            mechanism: .settingsPane(SettingsPane(
                location: "Apple Intelligence & Siri",
                url: "x-apple.systempreferences:com.apple.Siri-Settings.extension",
                instruction: "Turn off Apple Intelligence.")),
            requirement: .appleSilicon),
        Switch(
            id: "siri-services-off", title: "Stop Siri's background services", summary: "Siri and Siri AI stop running in the background.",
            category: .assistants,
            saves: [.memory, .cpu],
            savesDetail: "Siri AI and its helpers keep running even when Siri is turned off. On a Pi 500+ they held about 340 MB and used 18 s of processor time at every start.",
            loses: "Siri and Siri AI", risk: .medium, level: .lite,
            mechanism: .launchAgents([
                "com.apple.campo", "com.apple.assistantd", "com.apple.siriinferenced",
                "com.apple.siriknowledged", "com.apple.sirittsd",
                "com.apple.assistant_cdmd", "com.apple.assistant_service", "com.apple.SiriTTSTrainingAgent",
            ]),
            note: "After turning this off again, the services start when you next log in."),
        Switch(
            id: "ai-services-off", title: "Stop Apple Intelligence services", summary: "This computer can't use Apple Intelligence, but its services run anyway.",
            category: .assistants,
            saves: [.memory, .cpu, .network],
            savesDetail: "Apple Intelligence, Private Cloud Compute, Image Playground and generative helpers still run on machines without Apple Intelligence.",
            loses: "Nothing on a computer without Apple Intelligence", risk: .low, level: .lite,
            mechanism: .launchAgents([
                "com.apple.intelligenceplatformd", "com.apple.intelligencetasksd", "com.apple.generativeexperiencesd",
                "com.apple.intelligenceflowd", "com.apple.intelligencecontextd", "com.apple.visualintelligenced",
                "com.apple.imageplaygroundd", "com.apple.privatecloudcomputed", "com.apple.GenerativeFunctions.agentstored",
                "com.apple.ModelCatalogAgent", "com.apple.knowledgeconstructiond", "com.apple.textcomposerd",
                "com.apple.siriusergroundingd",
            ]),
            requirement: .noAppleSilicon,
            note: "After turning this off again, the services start when you next log in."),
        Switch(
            id: "suggestions-off", title: "Stop suggestions and learning", summary: "Stop learning from how you use this computer.",
            category: .assistants,
            saves: [.cpu, .memory],
            savesDetail: "On a Pi 500+ these five services held about 248 MB and used 16 s of processor time at every start.",
            loses: "Siri Suggestions, app and contact predictions, Spotlight web suggestions and Significant Locations", risk: .medium, level: .max,
            mechanism: .launchAgents(["com.apple.duetexpertd", "com.apple.suggestd", "com.apple.knowledge-agent", "com.apple.parsecd", "com.apple.routined"]),
            note: "After turning this off again, the services start when you next log in."),
        Switch(
            id: "suggestions-more-off", title: "Stop proactive, Biome sync and ML helpers", summary: "Stop cross-device activity sync, proactive predictions and background ML jobs.",
            category: .assistants,
            saves: [.cpu, .memory, .network],
            savesDetail: "Stops biomesyncd, ContextStoreAgent, proactive trackers, text understanding and background machine-learning runners.",
            loses: "Proactive Focus and commute suggestions, Smart Replies, cross-device activity sync and background ML tasks", risk: .medium, level: .max,
            mechanism: .launchAgents([
                "com.apple.biomesyncd", "com.apple.ContextStoreAgent", "com.apple.parsec-fbf",
                "com.apple.proactived", "com.apple.proactiveeventtrackerd", "com.apple.reversetemplated",
                "com.apple.contacts.donation-agent", "com.apple.maps.destinationd", "com.apple.navd",
                "com.apple.sensingpredictd", "com.apple.textunderstandingd",
                "com.apple.mlhostd", "com.apple.mlruntimed",
            ]),
            note: "After turning this off again, the services start when you next log in."),
        Switch(
            id: "speech-translation-off", title: "Stop translation and dictation services", summary: "Stop on-device translation, keyboard Dictation and speech asset downloads.",
            category: .assistants,
            saves: [.memory, .cpu, .storage, .network],
            savesDetail: "Stops translationd, DictationIM, corespeechd and speech model installers while leaving VoiceOver speech synthesis working.",
            loses: "System and Safari translation, keyboard Dictation, Voice Control and Personal Voice", risk: .medium, level: .max,
            mechanism: .launchAgents([
                "com.apple.translationd", "com.apple.DictationIM", "com.apple.corespeechd",
                "com.apple.speech.speechdatainstallerd", "com.apple.speechmaintenanced",
                "com.apple.voicebankingd", "com.apple.languageassetd",
            ]),
            note: "After turning this off again, the services start when you next log in."),
        Switch(
            id: "shortcuts-services-off", title: "Stop Shortcuts services", summary: "Shortcuts and automations stop running.",
            category: .assistants,
            saves: [.cpu, .memory],
            savesDetail: "siriactionsd was the busiest service after a restart on a Pi 500+: 22 s of processor time and about 125 MB together with siriappintentsd.",
            loses: "The Shortcuts app, automations and Siri actions", risk: .medium, level: .optIn,
            mechanism: .launchAgents(["com.apple.siriactionsd", "com.apple.siriappintentsd"]),
            note: "After turning this off again, the services start when you next log in."),
    ]

    // MARK: - Downloads, sync and analytics

    static let background: [Switch] = [
        Switch(
            id: "analytics-off", title: "Don't share analytics", summary: "Stop sending diagnostics and usage data to Apple.", category: .background,
            saves: [.cpu, .network],
            savesDetail: "Stops automatic crash, beta seed and third-party diagnostic submissions.",
            loses: "Automatic diagnostic, beta and third-party crash submissions", risk: .low, level: .lite,
            mechanism: .prefs([
                PrefKey(
                    domain: "/Library/Application Support/CrashReporter/DiagnosticMessagesHistory",
                    key: "AutoSubmit", value: .bool(false)),
                PrefKey(
                    domain: "/Library/Application Support/CrashReporter/DiagnosticMessagesHistory",
                    key: "ThirdPartyDataSubmit", value: .bool(false)),
                PrefKey(
                    domain: "/Library/Application Support/CrashReporter/DiagnosticMessagesHistory",
                    key: "SeedAutoSubmit", value: .bool(false)),
            ])),
        Switch(
            id: "analytics-services-off", title: "Stop analytics and telemetry services", summary: "Stop background diagnostics, Differential Privacy and usage reporting.", category: .background,
            saves: [.cpu, .memory, .network],
            savesDetail: "analyticsagent, diagnostics_agent and other telemetry helpers run periodic checks and submissions even when analytics sharing is off.",
            loses: "Diagnostics, Differential Privacy and usage telemetry submissions", risk: .low, level: .lite,
            mechanism: .launchAgents([
                "com.apple.analyticsagent", "com.apple.dprivacyd", "com.apple.diagnostics_agent",
                "com.apple.metrickitd", "com.apple.geoanalyticsd", "com.apple.inputanalyticsd",
                "com.apple.appleseed.seedusaged", "com.apple.loginwindow.LWWeeklyMessageTracer",
            ]),
            note: "After turning this off again, the services start when you next log in."),
        Switch(
            id: "ad-privacy-off", title: "Stop ad privacy and attribution services", summary: "Stop Apple advertising and promoted-content background agents.", category: .background,
            saves: [.cpu, .io, .network],
            savesDetail: "adprivacyd and promotedcontentd run periodic ad-attribution and disk housekeeping tasks in the background.",
            loses: "Personalised ads and ad attribution in Apple apps", risk: .low, level: .lite,
            mechanism: .launchAgents([
                "com.apple.ap.adprivacyd", "com.apple.ap.promotedcontentd",
            ]),
            note: "After turning this off again, the services start when you next log in."),
        Switch(
            id: "personalized-ads-off", title: "Turn off personalised Apple ads", summary: "Turn off ad personalisation and the advertising identifier.", category: .background,
            saves: [.network],
            savesDetail: "Stops Apple apps from requesting personalised ad profiles.",
            loses: "Personalised ads in Apple apps", risk: .low, level: .lite,
            mechanism: .prefs([
                PrefKey(domain: "com.apple.AdLib", key: "allowApplePersonalizedAdvertising", value: .bool(false)),
                PrefKey(domain: "com.apple.AdLib", key: "allowIdentifierForAdvertising", value: .bool(false)),
            ])),
        Switch(
            id: "tips-off", title: "Stop Tips service", summary: "Stop the Tips app from fetching tips in the background.", category: .background,
            saves: [.memory, .cpu, .network],
            savesDetail: "tipsd runs periodic content updates in the background even when you never open Tips.",
            loses: "The Tips app and tip suggestions", risk: .low, level: .lite,
            mechanism: .launchAgents(["com.apple.tipsd"]),
            note: "After turning this off again, the service starts when you next log in."),
        Switch(
            id: "game-center-off", title: "Stop Game Center services", summary: "Stop Game Center sync and Game Mode monitoring.", category: .background,
            saves: [.memory, .cpu, .network],
            savesDetail: "gamed, gamesaved and GamePolicyAgent keep running for Game Center sync and Game Mode.",
            loses: "Game Center sign-in, leaderboards, saved-game sync and Game Mode", risk: .low, level: .lite,
            mechanism: .launchAgents(["com.apple.gamed", "com.apple.gamesaved", "com.apple.GamePolicyAgent"]),
            note: "After turning this off again, the services start when you next log in."),
        Switch(
            id: "store-engagement-off", title: "Stop App Store campaign services", summary: "Stop App Store promotional campaigns and Home Sharing.", category: .background,
            saves: [.memory, .cpu, .network],
            savesDetail: "amsengagementd, amsondevicestoraged and mediasharingd stay resident while idle. App Store downloads and updates keep working.",
            loses: "App Store promotional campaigns and Home Sharing", risk: .low, level: .lite,
            mechanism: .launchAgents(["com.apple.amsengagementd", "com.apple.amsondevicestoraged", "com.apple.amp.mediasharingd"]),
            note: "After turning this off again, the services start when you next log in."),
        Switch(
            id: "auto-update-download-off", title: "Turn off automatic macOS updates", summary: "Updates are no longer downloaded or installed automatically.", category: .background,
            saves: [.network, .io, .storage],
            savesDetail: "No multi-GB update downloads and preparation in the background.",
            loses: "Automatic updates. You need to update by hand.", risk: .high, level: .optIn,
            mechanism: .prefs([
                PrefKey(domain: "/Library/Preferences/com.apple.SoftwareUpdate", key: "AutomaticDownload", value: .bool(false)),
                PrefKey(domain: "/Library/Preferences/com.apple.SoftwareUpdate", key: "AutomaticallyInstallMacOSUpdates", value: .bool(false)),
            ])),
        Switch(
            id: "app-store-auto-update-off", title: "Turn off automatic app updates", summary: "Apps from the App Store are no longer updated automatically.", category: .background,
            saves: [.network, .io],
            savesDetail: "No app downloads in the background.",
            loses: "Automatic app updates", risk: .medium, level: .max,
            mechanism: .prefs([PrefKey(domain: "/Library/Preferences/com.apple.commerce", key: "AutoUpdate", value: .bool(false))])),
        Switch(
            id: "time-machine-off", title: "Turn off Time Machine", summary: "Stop automatic backups and local snapshots.", category: .background,
            saves: [.io, .storage],
            savesDetail: "No backups or local snapshots.",
            loses: "Backups", risk: .high, level: .optIn,
            mechanism: .timeMachine),
        Switch(
            id: "icloud-sync-limit", title: "Limit iCloud sync", summary: "Stop syncing Desktop, Documents and Photos with iCloud.", category: .background,
            saves: [.cpu, .io, .network],
            savesDetail: "bird and cloudd stop hashing and uploading Desktop, Documents and Photos.",
            loses: "Sync of those folders and Photos", risk: .high, level: .optIn,
            mechanism: .settingsPane(SettingsPane(
                location: "Apple Account › iCloud",
                url: "x-apple.systempreferences:com.apple.systempreferences.AppleIDSettings",
                instruction: "Turn off iCloud Drive's Desktop & Documents Folders, and iCloud Photos."))),
        Switch(
            id: "screen-time-off", title: "Turn off Screen Time", summary: "Stop tracking app and website usage.", category: .background,
            saves: [.cpu],
            savesDetail: "No usage tracking.",
            loses: "Usage reports and limits", risk: .low, level: .max,
            mechanism: .settingsPane(SettingsPane(
                location: "Screen Time",
                url: "x-apple.systempreferences:com.apple.Screen-Time-Settings.extension",
                instruction: "Turn off App & Website Activity."))),
        Switch(
            id: "screentime-services-off", title: "Stop Screen Time services", summary: "Stop Screen Time and usage-tracking background agents.", category: .background,
            saves: [.cpu, .memory, .io],
            savesDetail: "Stops ScreenTimeAgent, ScreenTimeSettingsAgent and UsageTrackingAgent from collecting hourly app, web and media activity.",
            loses: "Screen Time usage tracking, reports and limits", risk: .low, level: .max,
            mechanism: .launchAgents([
                "com.apple.ScreenTimeAgent", "com.apple.ScreenTimeSettingsAgent",
                "com.apple.UsageTrackingAgent",
            ]),
            note: "After turning this off again, the services start when you next log in."),
        Switch(
            id: "family-controls-off", title: "Stop Family and parental control services", summary: "Stop Ask to Buy, Family notifications and parental-control helpers.", category: .background,
            saves: [.memory, .cpu, .network],
            savesDetail: "Stops Ask to Buy, parental controls and ClassKit background helpers while leaving Apple Account settings working.",
            loses: "Ask to Buy, parental controls, Family notifications and ClassKit", risk: .low, level: .max,
            mechanism: .launchAgents([
                "com.apple.askpermissiond", "com.apple.AskPermissionUI", "com.apple.asktod",
                "com.apple.familynotificationd", "com.apple.FamilyControlsAgent",
                "com.apple.familycontrols.useragent", "com.apple.parentalcontrols.check",
                "com.apple.progressd",
            ]),
            note: "After turning this off again, the services start when you next log in."),
        Switch(
            id: "social-stickers-off", title: "Stop stickers, Shared with You and call transcription", summary: "Stop Shared with You syndication, sticker indexing and call transcription helpers.", category: .background,
            saves: [.cpu, .memory, .io],
            savesDetail: "Stops sociallayerd, stickersd, avatarsd, callintelligenced and facetimemessagestored. Mail, Messages and FaceTime still open and work normally.",
            loses: "Shared with You links, stickers, Memoji, call transcription and FaceTime voicemail indexing", risk: .low, level: .max,
            mechanism: .launchAgents([
                "com.apple.sociallayerd", "com.apple.stickersd", "com.apple.avatarsd",
                "com.apple.callintelligenced", "com.apple.facetimemessagestored",
            ]),
            note: "After turning this off again, the services start when you next log in."),
        Switch(
            id: "trial-experiments-off", title: "Stop Apple experiment rollouts", summary: "Stop background A/B configuration downloads from triald.", category: .background,
            saves: [.cpu, .memory, .network, .storage],
            savesDetail: "triald downloads and evaluates background feature rollout assets and experiments.",
            loses: "Apple background feature rollouts and A/B configuration updates", risk: .medium, level: .max,
            mechanism: .launchAgents(["com.apple.triald"]),
            note: "After turning this off again, the service starts when you next log in."),
        Switch(
            id: "media-library-services-off", title: "Stop Music, TV, Books and device sync services", summary: "Stop Apple Media library agents and Finder iOS device sync.", category: .background,
            saves: [.memory, .cpu, .io],
            savesDetail: "AMPLibraryAgent, AMPArtworkAgent, itunescloudd and Books agents stay resident even while those apps are closed.",
            loses: "Music, TV, Podcasts, Books and syncing iPhones or iPads in Finder", risk: .medium, level: .optIn,
            mechanism: .launchAgents([
                "com.apple.AMPLibraryAgent", "com.apple.AMPArtworkAgent",
                "com.apple.AMPDeviceDiscoveryAgent", "com.apple.AMPDevicesAgent",
                "com.apple.itunescloudd", "com.apple.bookassetd",
                "com.apple.bookdatastored", "com.apple.videosubscriptionsd",
            ]),
            note: "After turning this off again, the services start when you next log in."),
        Switch(
            id: "cloud-photos-services-off", title: "Stop iCloud Photos sync services", summary: "Stop iCloud Photos and Shared Albums background sync.", category: .background,
            saves: [.cpu, .memory, .io, .network],
            savesDetail: "Stops cloudphotod and mstreamd while keeping photolibraryd running so local Photos libraries still open.",
            loses: "iCloud Photos and Shared Albums sync", risk: .medium, level: .optIn,
            mechanism: .launchAgents(["com.apple.cloudphotod", "com.apple.mediastream.mstreamd"]),
            note: "After turning this off again, the services start when you next log in."),
        Switch(
            id: "mail-background-off", title: "Stop Mail background services", summary: "Stop Mail and iCloud Mail background agents.", category: .background,
            saves: [.memory, .cpu, .network],
            savesDetail: "maild stays resident even when Mail is closed. Disabling it also stops Mail from opening its store until turned back on.",
            loses: "The Mail app and background mail checks until turned back on", risk: .medium, level: .optIn,
            mechanism: .launchAgents(["com.apple.email.maild", "com.apple.icloudmailagent"]),
            note: "After turning this off again, the services start when you next log in."),
    ]

    // MARK: - Continuity and sharing

    static let continuity: [Switch] = [
        Switch(
            id: "handoff-off", title: "Turn off Handoff", summary: "Stop offering activities to your other devices.", category: .continuity,
            saves: [.cpu],
            savesDetail: "No Bluetooth LE advertising for Handoff.",
            loses: "Handoff and Universal Control", risk: .low, level: .lite,
            mechanism: .prefs([
                PrefKey(domain: "com.apple.coreservices.useractivityd", key: "ActivityAdvertisingAllowed", currentHost: true, value: .bool(false)),
                PrefKey(domain: "com.apple.coreservices.useractivityd", key: "ActivityReceivingAllowed", currentHost: true, value: .bool(false)),
            ]),
            followUp: .logOut),
        Switch(
            id: "airplay-receiver-off", title: "Turn off AirPlay Receiver", summary: "Stop accepting AirPlay from other devices.", category: .continuity,
            saves: [.cpu, .network],
            savesDetail: "One less service listening on the network.",
            loses: "AirPlay to this computer", risk: .low, level: .lite,
            // "Reciever" is Apple's spelling of the key.
            mechanism: .prefs([PrefKey(domain: "com.apple.controlcenter", key: "AirplayRecieverEnabled", currentHost: true, value: .bool(false))])),
        Switch(
            id: "airdrop-off", title: "Turn off AirDrop", summary: "Make this computer invisible to AirDrop.", category: .continuity,
            saves: [.cpu],
            savesDetail: "No AirDrop discovery.",
            loses: "AirDrop", risk: .low, level: .lite,
            mechanism: .prefs([PrefKey(domain: "com.apple.sharingd", key: "DiscoverableMode", value: .string("Off"))])),
        Switch(
            id: "continuity-services-off", title: "Stop Continuity background services", summary: "Stop Continuity Camera, Sidecar and iPhone Mirroring helpers.", category: .continuity,
            saves: [.memory, .cpu, .network],
            savesDetail: "Stops Continuity Capture, Sidecar relay, iPhone Mirroring and companion device agents from staying resident.",
            loses: "Continuity Camera, Sidecar, iPhone Mirroring and Universal Control", risk: .low, level: .lite,
            mechanism: .launchAgents([
                "com.apple.cmio.ContinuityCaptureAgent", "com.apple.mediacontinuityd",
                "com.apple.sidecar-relay", "com.apple.replicatord",
                "com.apple.companiond", "com.apple.ensemble",
            ]),
            note: "After turning this off again, the services start when you next log in."),
        Switch(
            id: "home-off", title: "Stop HomeKit", summary: "Stop the Home services in the background.",
            category: .continuity,
            saves: [.cpu, .memory, .network],
            savesDetail: "homed held about 85 MB and used 8 s of processor time at every start on a Pi 500+, alongside homeenergyd and homeeventsd.",
            loses: "The Home app, HomeKit accessories and Home energy data", risk: .low, level: .max,
            mechanism: .launchAgents(["com.apple.homed", "com.apple.homeenergyd", "com.apple.homeeventsd"]),
            note: "After turning this off again, the services start when you next log in."),
        Switch(
            id: "find-my-services-off", title: "Stop Find My user services", summary: "Stop Find My location, AirTag and search-party user agents.", category: .continuity,
            saves: [.memory, .cpu, .network],
            savesDetail: "Stops Find My and search-party user agents that stay resident in the background.",
            loses: "The Find My app, locating this computer and AirTag alerts", risk: .medium, level: .optIn,
            mechanism: .launchAgents([
                "com.apple.findmy.findmylocateagent",
                "com.apple.icloud.searchpartyuseragent",
                "com.apple.icloud.findmydeviced.findmydevice-user-agent",
                "com.apple.findmymacmessenger",
            ]),
            note: "After turning this off again, the services start when you next log in."),
        Switch(
            id: "messages-facetime-off", title: "Stop Messages and FaceTime services", summary: "Stop Messages, FaceTime and call-history background agents.", category: .continuity,
            saves: [.memory, .cpu, .network],
            savesDetail: "imagent, callservicesd and call-history helpers stay resident while Messages and FaceTime are closed.",
            loses: "Messages, FaceTime and Phone calls until turned back on", risk: .medium, level: .optIn,
            mechanism: .launchAgents([
                "com.apple.imagent", "com.apple.imautomatichistorydeletionagent",
                "com.apple.messagesescrowd", "com.apple.telephonyutilities.callservicesd",
                "com.apple.callhistoryd", "com.apple.CallHistorySyncHelper",
                "com.apple.CallHistoryPluginHelper", "com.apple.cmfsyncagent",
            ]),
            note: "After turning this off again, the services start when you next log in."),
    ]

    // MARK: - Safari

    static let safari: [Switch] = [
        Switch(
            id: "safari-preload-off", title: "Don't preload Top Hit", summary: "Stop Safari from loading the top search result before you press Return.",
            category: .safari,
            saves: [.cpu, .memory, .network],
            savesDetail: "Stops Safari from opening a hidden page and fetching its assets while you type in the address bar.",
            loses: "Preloading the top search result before you press Return", risk: .low, level: .lite,
            mechanism: .prefs([PrefKey(domain: "com.apple.Safari", key: "PreloadTopHit", value: .bool(false))]),
            followUp: .relaunchApps,
            note: "If it doesn't change, allow Juicer in Full Disk Access."),
        Switch(
            id: "safari-suggestions-off", title: "Turn off Safari search suggestions", summary: "Stop live Safari and search-engine suggestions while typing.",
            category: .safari,
            saves: [.cpu, .network],
            savesDetail: "Stops per-keystroke network lookups to Apple's suggestion service and your search engine.",
            loses: "Live search engine and Safari suggestions while typing in the address bar", risk: .low, level: .lite,
            mechanism: .prefs([
                PrefKey(domain: "com.apple.Safari", key: "UniversalSearchEnabled", value: .bool(false)),
                PrefKey(domain: "com.apple.Safari", key: "SuppressSearchSuggestions", value: .bool(true)),
            ]),
            followUp: .relaunchApps,
            note: "If it doesn't change, allow Juicer in Full Disk Access."),
        Switch(
            id: "safari-startpage-previews-off", title: "Turn off Start Page previews and background", summary: "Stop Safari from rendering website snapshots and Start Page artwork.",
            category: .safari,
            saves: [.gpu, .memory, .io],
            savesDetail: "Avoids rendering and caching website thumbnails, Frequently Visited tiles and Start Page background images.",
            loses: "Website snapshot previews, Frequently Visited sites and background images on Safari's Start Page", risk: .low, level: .lite,
            mechanism: .prefs([
                PrefKey(domain: "com.apple.Safari", key: "ShowFrecentsAsSnapshotsInStartPage", value: .bool(false)),
                PrefKey(domain: "com.apple.Safari", key: "ShowFrequentlyVisitedSites", value: .bool(false)),
                PrefKey(domain: "com.apple.Safari", key: "ShowBackgroundImageInFavorites", value: .bool(false)),
            ]),
            followUp: .relaunchApps,
            note: "If it doesn't change, allow Juicer in Full Disk Access. Start Page sections customised inside Safari may also need turning off in Safari's Start Page settings."),
        Switch(
            id: "safari-highlights-off", title: "Turn off Safari Highlights and Siri suggestions", summary: "Hide Highlights and Siri suggestions on Safari's Start Page.",
            category: .safari,
            saves: [.cpu, .network],
            savesDetail: "Stops Safari from populating Start Page Highlights and Siri suggestion cards.",
            loses: "Highlights and Siri suggestions on Safari's Start Page", risk: .low, level: .lite,
            mechanism: .prefs([
                PrefKey(domain: "com.apple.Safari", key: "ShowHighlightsInFavorites", value: .bool(false)),
                PrefKey(domain: "com.apple.Safari", key: "ShowSiriSuggestionsPreference", value: .bool(false)),
            ]),
            followUp: .relaunchApps,
            note: "If it doesn't change, allow Juicer in Full Disk Access. Start Page sections customised inside Safari may also need turning off in Safari's Start Page settings."),
        Switch(
            id: "safari-quick-search-off", title: "Turn off Quick Website Search", summary: "Stop Safari from recording site search forms as you browse.",
            category: .safari,
            saves: [.cpu, .io],
            savesDetail: "Stops Safari from indexing website search fields for address-bar shortcuts.",
            loses: "Quick Website Search shortcuts in Safari's address bar", risk: .low, level: .max,
            mechanism: .prefs([PrefKey(domain: "com.apple.Safari", key: "WebsiteSpecificSearchEnabled", value: .bool(false))]),
            followUp: .relaunchApps,
            note: "If it doesn't change, allow Juicer in Full Disk Access."),
        Switch(
            id: "safari-tile-retention-off", title: "Release background Safari tab tiles", summary: "Stop WebKit from keeping offscreen tab tiles cached in GPU memory.",
            category: .safari,
            saves: [.memory, .gpu],
            savesDetail: "Lets WebKit discard backing tiles for hidden tabs instead of holding them in graphics memory.",
            loses: "Instant redraws when switching back to background Safari tabs", risk: .low, level: .max,
            mechanism: .prefs([PrefKey(
                domain: "com.apple.Safari",
                key: "com.apple.Safari.ContentPageGroupIdentifier.WebKit2AggressiveTileRetentionEnabled",
                value: .bool(false))]),
            followUp: .relaunchApps,
            note: "If it doesn't change, allow Juicer in Full Disk Access."),
        Switch(
            id: "safari-webpush-off", title: "Stop Safari web push services", summary: "Stop background website push-notification daemons.",
            category: .safari,
            saves: [.memory, .cpu, .network],
            savesDetail: "Stops webpushd and SafariNotificationAgent from staying resident for website notifications.",
            loses: "Website push notifications while Safari is closed", risk: .low, level: .max,
            mechanism: .launchAgents(["com.apple.webkit.webpushd", "com.apple.SafariNotificationAgent"]),
            note: "After turning this off again, the services start when you next log in."),
        Switch(
            id: "safari-safe-browsing-off", title: "Stop Safari Safe Browsing service", summary: "Stop the background phishing and malware database service.",
            category: .safari,
            saves: [.memory, .cpu, .io, .network],
            savesDetail: "Safari.SafeBrowsing.Service stays resident even while Safari is closed and updates its database every few minutes.",
            loses: "Phishing and malware warnings when opening fraudulent websites in Safari", risk: .high, level: .optIn,
            mechanism: .launchAgents(["com.apple.Safari.SafeBrowsing.Service"]),
            note: "After turning this off again, the service starts when you next log in."),
        Switch(
            id: "safari-password-breach-off", title: "Stop Safari password breach checks", summary: "Stop background checks for compromised saved passwords.",
            category: .safari,
            saves: [.cpu, .memory, .network],
            savesDetail: "Stops Safari.PasswordBreachAgent from running periodic credential-breach lookups.",
            loses: "Warnings when a saved password appears in a known data breach", risk: .medium, level: .optIn,
            mechanism: .launchAgents(["com.apple.Safari.PasswordBreachAgent"]),
            note: "After turning this off again, the service starts when you next log in."),
    ]

    // MARK: - Power and sleep

    static let power: [Switch] = [
        Switch(
            id: "hibernation-off", title: "Skip hibernation", summary: "Sleep without writing memory to disk.", category: .power,
            saves: [.io, .storage],
            savesDetail: "No RAM dump to a slow disk at every sleep, and no sleepimage file the size of RAM.",
            loses: "The session, if power is lost while asleep", risk: .medium, level: .lite,
            mechanism: .pmset([
                PmsetSetting(name: "hibernatemode", value: 0),
                PmsetSetting(name: "standby", value: 0),
                PmsetSetting(name: "autopoweroff", value: 0),
            ]),
            requirement: .sleep),
        Switch(
            id: "powernap-off", title: "Turn off Power Nap", summary: "Stay asleep instead of waking to check for updates.", category: .power,
            saves: [.cpu, .network],
            savesDetail: "No background wakes for Mail, iCloud and Time Machine.",
            loses: "Being up to date right after waking", risk: .low, level: .lite,
            mechanism: .pmset([PmsetSetting(name: "powernap", value: 0)]),
            requirement: .sleep),
        Switch(
            id: "wake-on-network-off", title: "Turn off wake for network access", summary: "Stay asleep when another device tries to reach this computer.", category: .power,
            saves: [.cpu],
            savesDetail: "Fewer wakes.",
            loses: "Remote wake", risk: .low, level: .max,
            mechanism: .pmset([PmsetSetting(name: "womp", value: 0)]),
            requirement: .sleep),
    ]
}
