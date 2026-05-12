//@ pragma UseQApplication
//@ pragma ShellId ambxst
//@ pragma DataDir $BASE/ambxst
//@ pragma StateDir $BASE/ambxst

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import qs.modules.bar
import qs.modules.bar.workspaces
import qs.modules.notifications
import qs.modules.widgets.dashboard.wallpapers
import qs.modules.widgets.dashboard.controls
import qs.modules.notch
import qs.modules.widgets.overview
import qs.modules.widgets.presets
import qs.modules.services
import qs.modules.corners
import qs.modules.frame
import qs.modules.components
import qs.modules.desktop
import qs.modules.lockscreen
import qs.modules.dock
import qs.modules.globals
import qs.modules.shell
import qs.config
import qs.modules.shell.osd
import "modules/tools"

ShellRoot {
    id: root

    // ADDON INJECTION SYSTEM
    //
    // Reads ~/.config/ambxst/addons/addons.json on startup and after any change
    // triggered by AddonBus.reloadRequested() from AddonsPanel.
    //
    // Each addon with a valid path + entry is loaded via Variants + Loader.
    // The Loader's `active` property controls hot enable/disable without
    // destroying the model entry.

    readonly property string addonsConfigPath: Quickshell.env("HOME") + "/.config/ambxst/addons/addons.json"
    property var loadedAddons: []

    function reloadAddons() {
        addonConfigReader.running = false
        addonConfigReader.running = true
    }

    // Listen for hot-reload requests from AddonsPanel via AddonBus singleton
    Connections {
        target: AddonBus
        function onReloadRequested() {
            console.log("[Ambxst Addons] Hot reload triggered")
            root.reloadAddons()
        }
    }

    // Read addons.json — deferred 1.5s so shell UI loads first
    Timer {
        interval: 1500
        running: true
        onTriggered: root.reloadAddons()
    }

    Process {
        id: addonConfigReader
        command: ["bash", "-c",
            "[ -f '" + root.addonsConfigPath + "' ] && cat '" + root.addonsConfigPath + "' || echo '[]'"]
        running: false

        stdout: SplitParser {
            splitMarker: ""
            onRead: (data) => {
                try {
                    const list = JSON.parse(data.trim())
                    // Load ALL valid addons — active: modelData.enabled controls hot toggle
                    root.loadedAddons = Array.isArray(list)
                        ? list.filter(a => a.path && a.entry)
                        : []
                } catch(e) {
                    console.warn("[Ambxst Addons] Failed to parse addons.json:", e)
                    root.loadedAddons = []
                }
            }
        }
    }

    // Addon instances — Variants reacts to model changes automatically
    Variants {
        id: addonVariants
        model: root.loadedAddons

        Loader {
            required property var modelData

            source: modelData.path + modelData.entry
            // active drives hot enable/disable without recreating the model
            active: modelData.enabled !== false
            asynchronous: false

            onStatusChanged: {
                if (status === Loader.Error)
                    console.warn("[Ambxst Addons] Failed to load addon:", modelData.id, "from", source)
                if (status === Loader.Ready)
                    console.log("[Ambxst Addons] Loaded addon:", modelData.id, "(", modelData.name, ")")
            }
            onActiveChanged: {
                console.log("[Ambxst Addons]", modelData.id, active ? "enabled" : "disabled")
            }
        }
    }

    // ══════════════════════════════════════════════════════════════════════════
    // ORIGINAL SHELL COMPONENTS
    // ══════════════════════════════════════════════════════════════════════════

    ContextMenu {
        id: contextMenu
        screen: Quickshell.screens[0]
        Component.onCompleted: Visibilities.setContextMenu(contextMenu)
    }

    Variants {
        model: Quickshell.screens

        Loader {
            id: wallpaperLoader
            active: true
            required property ShellScreen modelData
            sourceComponent: Wallpaper {
                screen: wallpaperLoader.modelData
            }
        }
    }

    Variants {
        model: Quickshell.screens

        Loader {
            id: desktopLoader
            active: Config.desktop.enabled && SuspendManager.wakeReady
            required property ShellScreen modelData
            sourceComponent: Desktop {
                screen: desktopLoader.modelData
            }
        }
    }

    Variants {
        model: Quickshell.screens

        Item {
            id: screenShellContainer
            required property ShellScreen modelData

            UnifiedShellPanel {
                id: unifiedPanel
                targetScreen: screenShellContainer.modelData
            }

            Loader {
                active: Config.theme.enableCorners && Config.roundness > 0
                sourceComponent: ScreenCorners {
                    screen: screenShellContainer.modelData
                }
            }

            ReservationWindows {
                screen: screenShellContainer.modelData

                barEnabled: {
                    const list = (Config.bar && Config.bar.screenList !== undefined ? Config.bar.screenList : []);
                    return (!list || list.length === 0 || list.indexOf(screen.name) !== -1);
                }
                barPosition: unifiedPanel.barPosition
                barPinned: unifiedPanel.pinned
                barSize: (unifiedPanel.barPosition === "left" || unifiedPanel.barPosition === "right")
                    ? unifiedPanel.barTargetWidth : unifiedPanel.barTargetHeight
                barOuterMargin: unifiedPanel.barOuterMargin

                dockEnabled: {
                    if (!((Config.dock && Config.dock.enabled !== undefined ? Config.dock.enabled : false))
                        || (Config.dock && Config.dock.theme !== undefined ? Config.dock.theme : "default") === "integrated")
                        return false;
                    const list = (Config.dock && Config.dock.screenList !== undefined ? Config.dock.screenList : []);
                    if (!list || list.length === 0) return true;
                    return list.indexOf(screenShellContainer.modelData.name) !== -1;
                }
                dockPosition: unifiedPanel.dockPosition
                dockPinned: unifiedPanel.dockPinned
                dockHeight: unifiedPanel.dockHeight
                containBar: unifiedPanel.containBar

                frameEnabled: (Config.bar && Config.bar.frameEnabled !== undefined ? Config.bar.frameEnabled : false)
                frameThickness: (Config.bar && Config.bar.frameThickness !== undefined ? Config.bar.frameThickness : 6)

                sidebarEnabled: GlobalStates.assistantVisible && screenShellContainer.modelData.name === GlobalStates.assistantScreenName
                sidebarPinned: GlobalStates.assistantPinned
                sidebarWidth: GlobalStates.assistantWidth
                sidebarPosition: GlobalStates.assistantPosition
            }
        }
    }

    Variants {
        model: {
            const screens = Quickshell.screens;
            const list = (Config.bar && Config.bar.screenList !== undefined ? Config.bar.screenList : []);
            if (!list || list.length === 0) return screens;
            return screens.filter(screen => list.indexOf(screen.name) !== -1);
        }

        Loader {
            id: overviewLoader
            active: ((Config.overview && Config.overview.enabled !== undefined ? Config.overview.enabled : true))
                && SuspendManager.wakeReady
                && (Visibilities.getForScreen(modelData.name) ? Visibilities.getForScreen(modelData.name).overview : false)
            required property ShellScreen modelData
            sourceComponent: OverviewPopup {
                screen: overviewLoader.modelData
            }
        }
    }

    Variants {
        model: {
            const screens = Quickshell.screens;
            const list = (Config.bar && Config.bar.screenList !== undefined ? Config.bar.screenList : []);
            if (!list || list.length === 0) return screens;
            return screens.filter(screen => list.indexOf(screen.name) !== -1);
        }

        Loader {
            id: presetsLoader
            active: SuspendManager.wakeReady
                && (Visibilities.getForScreen(modelData.name) ? Visibilities.getForScreen(modelData.name).presets : false)
            required property ShellScreen modelData
            sourceComponent: PresetsPopup {
                screen: presetsLoader.modelData
            }
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: GlobalStates.lockscreenVisible
        LockScreen {}
    }

    CompositorConfig {
        id: compositorConfig
    }

    Variants {
        model: Quickshell.screens

        Loader {
            id: screenshotLoader
            active: GlobalStates.screenshotToolVisible
            required property ShellScreen modelData
            sourceComponent: ScreenshotTool {
                targetScreen: screenshotLoader.modelData
            }
        }
    }

    Variants {
        model: Quickshell.screens

        Loader {
            id: screenshotOverlayLoader
            active: SuspendManager.wakeReady
            required property ShellScreen modelData
            sourceComponent: ScreenshotOverlay {
                targetScreen: screenshotOverlayLoader.modelData
            }
        }
    }

    Loader {
        id: screenRecordLoader
        active: SuspendManager.wakeReady && GlobalStates.screenRecordToolVisible
        source: "modules/tools/ScreenrecordTool.qml"

        onLoaded: {
            if (GlobalStates.screenRecordToolVisible && item) item.open()
        }

        Connections {
            target: GlobalStates
            function onScreenRecordToolVisibleChanged() {
                if (screenRecordLoader.status === Loader.Ready) {
                    if (GlobalStates.screenRecordToolVisible) screenRecordLoader.item.open()
                    else screenRecordLoader.item.close()
                }
            }
        }

        Connections {
            target: screenRecordLoader.item
            ignoreUnknownSignals: true
            function onVisibleChanged() {
                if (!screenRecordLoader.item.visible && GlobalStates.screenRecordToolVisible)
                    GlobalStates.screenRecordToolVisible = false
            }
        }
    }

    Loader {
        id: mirrorLoader
        active: SuspendManager.wakeReady && GlobalStates.mirrorWindowVisible
        source: "modules/tools/MirrorWindow.qml"
    }

    Loader {
        id: settingsWindowLoader
        active: SuspendManager.wakeReady && GlobalStates.settingsWindowVisible
        source: "modules/widgets/config/SettingsWindow.qml"
    }

    Variants {
        model: Quickshell.screens

        Loader {
            id: osdLoader
            active: SuspendManager.wakeReady
            required property ShellScreen modelData
            sourceComponent: OSD {
                targetScreen: osdLoader.modelData
            }
        }
    }

    Connections {
        target: ClipboardService
        function onListCompleted() {}
    }

    QtObject {
        id: serviceInitializer
        Component.onCompleted: {
            Qt.callLater(() => {
                let _ = CaffeineService.inhibit
                _ = IdleService.lockCmd
                _ = GlobalShortcuts.appId
            })
        }
    }

    Timer {
        interval: 2000
        running: true
        onTriggered: {
            let _ = NightLightService.active
            _ = GameModeService.toggled
        }
    }
}
