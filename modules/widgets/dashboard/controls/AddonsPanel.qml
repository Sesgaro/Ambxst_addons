pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import qs.modules.theme
import qs.modules.components
import qs.modules.globals
import qs.config

Item {
    id: root

    property int maxContentWidth: 480
    readonly property int contentWidth: Math.min(width, maxContentWidth)
    readonly property real sideMargin: (width - contentWidth) / 2

    //Animation durations
    readonly property int dur: Config.animDuration > 0 ? Config.animDuration : 200
    readonly property int durFast: Math.round(dur * 0.6)
    readonly property int durSlow: Math.round(dur * 1.4)

    // Navigation
    property string currentSection: ""   // "" | "detail"
    property int tabIndex: 0             // 0 = Explore  |  1 = Installed
    property var selectedAddon: null

    // Track previous section for slide direction
    property string _prevSection: ""
    onCurrentSectionChanged: {
        _prevSection = currentSection
    }

    // Status
    property string statusMessage: ""
    property bool statusIsError: false

    property var addonList: []
    property string selectedCategory: "All"
    readonly property var categories: ["All", "widget", "theme", "utility", "other"]
    readonly property var filteredList: {
        if (root.selectedCategory === "All") return root.addonList
        return root.addonList.filter(a => (a.category || "other") === root.selectedCategory)
    }

    // Paths
    readonly property string addonsDir: Quickshell.env("HOME") + "/.config/ambxst/addons/"
    readonly property string configFile: addonsDir + "addons.json"
    readonly property string scriptsDir: Quickshell.env("HOME") + "/.local/src/ambxst/scripts/"

    // SectionButton
    component SectionButton: StyledRect {
        id: sectionBtn
        required property string text
        required property string sectionId
        property string badge: ""
        property bool isHovered: false

        variant: isHovered ? "focus" : "pane"
        Layout.fillWidth: true
        Layout.preferredHeight: 56
        radius: Styling.radius(0)

        // Press scale
        scale: pressHandler.pressed ? 0.98 : 1
        Behavior on scale {
            NumberAnimation { duration: root.durFast; easing.type: Easing.OutCubic }
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 16

            Text {
                text: sectionBtn.text
                font.family: Config.theme.font
                font.pixelSize: Styling.fontSize(0)
                font.bold: true
                color: Colors.overBackground
                Layout.fillWidth: true
            }

            StyledRect {
                visible: sectionBtn.badge !== ""
                variant: "common"
                width: badgeText.implicitWidth + 14
                height: 22
                radius: 6

                Text {
                    id: badgeText
                    anchors.centerIn: parent
                    text: sectionBtn.badge
                    font.family: Config.theme.font
                    font.pixelSize: Styling.fontSize(-2)
                    color: Colors.overSurfaceVariant
                }
            }

            Text {
                text: Icons.caretRight
                font.family: Icons.font
                font.pixelSize: 20
                color: Colors.overSurfaceVariant

                // Arrow slides on hover
                transform: Translate {
                    x: sectionBtn.isHovered ? 3 : 0
                    Behavior on x {
                        NumberAnimation { duration: root.durFast; easing.type: Easing.OutCubic }
                    }
                }
            }
        }

        HoverHandler { onHoveredChanged: sectionBtn.isHovered = hovered }
        TapHandler {
            id: pressHandler
            onTapped: root.currentSection = sectionBtn.sectionId
        }
    }

    // AddonTabButton
    component AddonTabButton: StyledRect {
        id: tabBtn
        property string label: ""
        property string icon: ""
        property bool isSelected: false
        signal clicked

        readonly property color contentColor: isSelected ? Colors.overPrimary : Colors.overSurfaceVariant

        variant: isSelected ? "primary" : (tabHover.hovered ? "focus" : "common")
        Layout.preferredWidth: 140
        Layout.preferredHeight: 36
        radius: isSelected ? Styling.radius(0) / 2 : Styling.radius(0)
        enableShadow: true

        scale: tabPress.pressed ? 0.96 : 1
        Behavior on scale {
            NumberAnimation { duration: root.durFast; easing.type: Easing.OutCubic }
        }

        HoverHandler { id: tabHover }
        TapHandler {
            id: tabPress
            onTapped: tabBtn.clicked()
        }

        RowLayout {
            anchors.centerIn: parent
            spacing: 8

            Text {
                visible: tabBtn.icon !== ""
                text: tabBtn.icon
                font.family: Icons.font
                font.pixelSize: 14
                color: tabBtn.contentColor
            }

            Text {
                text: tabBtn.label
                font.family: Config.theme.font
                font.pixelSize: Styling.fontSize(0)
                font.bold: true
                color: tabBtn.contentColor
            }
        }
    }

    // ToggleRow
    component ToggleRow: RowLayout {
        id: toggleRowRoot
        property string label: ""
        property bool checked: false
        signal toggled(bool value)

        property bool _updating: false

        onCheckedChanged: {
            if (!_updating && toggleSwitch.checked !== checked) {
                _updating = true
                toggleSwitch.checked = checked
                _updating = false
            }
        }

        Layout.fillWidth: true
        spacing: 8

        Text {
            text: toggleRowRoot.label
            font.family: Config.theme.font
            font.pixelSize: Styling.fontSize(0)
            color: Colors.overBackground
            Layout.fillWidth: true
        }

        Switch {
            id: toggleSwitch
            checked: toggleRowRoot.checked

            onCheckedChanged: {
                if (!toggleRowRoot._updating && checked !== toggleRowRoot.checked) {
                    toggleRowRoot.toggled(checked)
                }
            }

            indicator: Rectangle {
                implicitWidth: 40
                implicitHeight: 20
                x: toggleSwitch.leftPadding
                y: parent.height / 2 - height / 2
                radius: height / 2
                color: toggleSwitch.checked ? Styling.srItem("overprimary") : Colors.surfaceBright
                border.color: toggleSwitch.checked ? Styling.srItem("overprimary") : Colors.outline

                Behavior on color {
                    enabled: Config.animDuration > 0
                    ColorAnimation { duration: root.durFast }
                }

                Rectangle {
                    x: toggleSwitch.checked ? parent.width - width - 2 : 2
                    y: 2
                    width: parent.height - 4
                    height: width
                    radius: width / 2
                    color: toggleSwitch.checked ? Colors.background : Colors.overSurfaceVariant

                    Behavior on x {
                        enabled: Config.animDuration > 0
                        NumberAnimation { duration: root.durFast; easing.type: Easing.OutCubic }
                    }
                }
            }
            background: null
        }
    }

    // Init
    Component.onCompleted: {
        ensureAddonsDirProcess.running = true
    }

    //Processes
    Process {
        id: ensureAddonsDirProcess
        command: ["bash", "-c", "mkdir -p '" + root.addonsDir + "'"]
        running: false
        onExited: (exitCode) => { if (exitCode === 0) loadAddonListProcess.running = true }
    }

    Process {
        id: loadAddonListProcess
        command: ["bash", "-c",
            "[ -f '" + root.configFile + "' ] && cat '" + root.configFile + "' || echo '[]'"]
        running: false
        stdout: SplitParser {
            splitMarker: ""
            onRead: (data) => {
                try {
                    const parsed = JSON.parse(data.trim())
                    root.addonList = Array.isArray(parsed) ? parsed : []
                } catch(e) { root.addonList = [] }
            }
        }
    }
    
  
    Process {
        id: installProcess
        running: false
        stdout: SplitParser {
            splitMarker: ""
            onRead: (data) => {
                try {
                    const entry = JSON.parse(data.trim())
                    if (entry.error) { root.setStatus("Error: " + entry.error, true); return }
                    let list = root.addonList.slice()
                    const idx = list.findIndex(a => a.id === entry.id)
                    if (idx >= 0) list[idx] = entry; else list.push(entry)
                    root.addonList = list
                    root.setStatus("Addon installed: " + entry.name, false)
                    AddonBus.reloadRequested()
                } catch(e) { root.setStatus("Install error: " + e, true) }
            }
        }
        onExited: (code) => { if (code !== 0) root.setStatus("Failed to install addon.", true) }
    }

    Process {
        id: removeProcess
        running: false
        stdout: SplitParser {
            splitMarker: ""
            onRead: (data) => {
                try {
                    root.addonList = JSON.parse(data.trim())
                    root.currentSection = ""
                    root.tabIndex = 1
                    root.selectedAddon = null
                    root.setStatus("Addon removed.", false)
                    AddonBus.reloadRequested()
                } catch(e) {}
            }
        }
    }

    Process {
        id: toggleProcess
        running: false
        stdout: SplitParser {
            splitMarker: ""
            onRead: (data) => {
                try { root.addonList = JSON.parse(data.trim()) } catch(e) {}
                AddonBus.reloadRequested()
            }
        }
    }

    // Functions
    function installFromZip(zipPath) {
        installProcess.command = [root.scriptsDir + "addon-install.sh", zipPath]
        installProcess.running = true
    }

    function uninstallAddon(addonId) {
        removeProcess.command = [root.scriptsDir + "addon-remove.sh", addonId]
        removeProcess.running = true
    }

    function toggleAddon(addonId, enabled) {
        toggleProcess.command = [root.scriptsDir + "addon-toggle.sh", addonId, enabled ? "true" : "false"]
        toggleProcess.running = true
        root.setStatus(enabled ? "Addon enabled" : "Addon disabled", false)
    }

    function setStatus(msg, isError) {
        root.statusMessage = msg
        root.statusIsError = isError
        statusClearTimer.restart()
    }

    Timer {
        id: statusClearTimer
        interval: 3500
        onTriggered: root.statusMessage = ""
    }

    QtObject {
        id: fileDialog
        function open() { fileDialogProcess.running = true }
    }

    Process {
        id: fileDialogProcess
        command: ["bash", "-c",
            "zenity --file-selection --title='Select addon .zip' " +
            "--file-filter='ZIP files (*.zip) | *.zip' 2>/dev/null || " +
            "kdialog --getopenfilename '' '*.zip' 2>/dev/null || echo ''"]
        running: false
        stdout: SplitParser {
            onRead: (data) => {
                const path = data.trim()
                if (path && path.endsWith(".zip")) root.installFromZip(path)
            }
        }
    }

    // Main Flickable
    Flickable {
        id: mainFlickable
        anchors.fill: parent
        contentHeight: mainColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: mainColumn
            width: mainFlickable.width
            spacing: 8

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: titlebar.height

                PanelTitlebar {
                    id: titlebar
                    width: root.contentWidth
                    anchors.horizontalCenter: parent.horizontalCenter

                    title: {
                        if (root.currentSection === "detail" && root.selectedAddon)
                            return root.selectedAddon.name || "Addon"
                        return "Addons"
                    }

                    statusText: root.statusMessage
                    statusColor: root.statusIsError ? Colors.error : Styling.srItem("primary")

                    actions: {
                        if (root.currentSection === "detail") {
                            return [{
                                icon: Icons.arrowLeft,
                                tooltip: "Back",
                                onClicked: function() {
                                    root.currentSection = ""
                                    root.selectedAddon = null
                                }
                            }]
                        }
                        if (root.tabIndex === 1) {
                            return [{
                                icon: Icons.plus,
                                tooltip: "Install addon",
                                onClicked: function() { fileDialog.open() }
                            }]
                        }
                        return []
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: contentCol.implicitHeight

                Behavior on Layout.preferredHeight {
                    NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic }
                }

                ColumnLayout {
                    id: contentCol
                    width: root.contentWidth
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8

                    // ROOT VIEW
                    Item {
                        visible: root.currentSection === ""
                        Layout.fillWidth: true
                        Layout.preferredHeight: rootViewCol.implicitHeight

                        opacity: root.currentSection === "" ? 1 : 0
                        Behavior on opacity {
                            NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic }
                        }

                        transform: Translate {
                            x: root.currentSection === "" ? 0 : -18
                            Behavior on x {
                                NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic }
                            }
                        }

                        ColumnLayout {
                            id: rootViewCol
                            width: parent.width
                            spacing: 8

                            // Tabs
                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 40

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 8

                                    AddonTabButton {
                                        label: "Explore"
                                        icon: Icons.globe
                                        isSelected: root.tabIndex === 0
                                        onClicked: root.tabIndex = 0
                                    }

                                    AddonTabButton {
                                        label: "Installed"
                                        icon: Icons.squaresFour
                                        isSelected: root.tabIndex === 1
                                        onClicked: root.tabIndex = 1
                                    }
                                }
                            }

                            // Explore
                            Item {
                                visible: root.tabIndex === 0
                                Layout.fillWidth: true
                                Layout.preferredHeight: exploreCol.implicitHeight

                                opacity: root.tabIndex === 0 ? 1 : 0
                                Behavior on opacity {
                                    NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic }
                                }
                                transform: Translate {
                                    x: root.tabIndex === 0 ? 0 : -14
                                    Behavior on x {
                                        NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic }
                                    }
                                }

                                ColumnLayout {
                                    id: exploreCol
                                    width: parent.width
                                    spacing: 8

                                    Text {
                                        text: "Manual installation"
                                        font.family: Config.theme.font
                                        font.pixelSize: Styling.fontSize(-1)
                                        font.weight: Font.Medium
                                        color: Colors.overSurfaceVariant
                                        Layout.bottomMargin: -4
                                    }

                                    StyledRect {
                                        variant: "pane"
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: exploreInstallCol.implicitHeight + 24
                                        radius: Styling.radius(0)

                                        ColumnLayout {
                                            id: exploreInstallCol
                                            anchors.fill: parent
                                            anchors.margins: 16
                                            spacing: 12

                                            Text {
                                                text: "Addons are distributed as .zip files containing the manifest, QML code and icon."
                                                font.family: Config.theme.font
                                                font.pixelSize: Styling.fontSize(-1)
                                                color: Colors.overSurfaceVariant
                                                wrapMode: Text.WordWrap
                                                Layout.fillWidth: true
                                            }

                                            StyledRect {
                                                variant: installDropHover.containsMouse ? "focus" : "common"
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 44
                                                radius: Styling.radius(-2)

                                                scale: installDropPress.pressed ? 0.97 : 1
                                                Behavior on scale {
                                                    NumberAnimation { duration: root.durFast; easing.type: Easing.OutCubic }
                                                }

                                                RowLayout {
                                                    anchors.centerIn: parent
                                                    spacing: 8

                                                    Text {
                                                        text: Icons.arrowUp
                                                        font.family: Icons.font
                                                        font.pixelSize: 15
                                                        color: Styling.srItem("primary")
                                                    }

                                                    Text {
                                                        text: "Select .zip file"
                                                        font.family: Config.theme.font
                                                        font.pixelSize: Styling.fontSize(0)
                                                        font.bold: true
                                                        color: Colors.overBackground
                                                    }
                                                }

                                                MouseArea {
                                                    id: installDropHover
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: fileDialog.open()
                                                }
                                                TapHandler { id: installDropPress }
                                            }
                                        }
                                    }

                                    Text {
                                        text: "manifest.json format"
                                        font.family: Config.theme.font
                                        font.pixelSize: Styling.fontSize(-1)
                                        font.weight: Font.Medium
                                        color: Colors.overSurfaceVariant
                                        Layout.topMargin: 4
                                        Layout.bottomMargin: -4
                                    }

                                    StyledRect {
                                        variant: "pane"
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: manifestInner.implicitHeight + 24
                                        radius: Styling.radius(0)

                                        ColumnLayout {
                                            id: manifestInner
                                            anchors.fill: parent
                                            anchors.margins: 16
                                            spacing: 10

                                            Repeater {
                                                model: [
                                                    { field: "id",          desc: "Unique identifier, no spaces",     req: true  },
                                                    { field: "name",        desc: "Human-readable name",              req: true  },
                                                    { field: "entry",       desc: "Main QML file (e.g. shell.qml)",   req: true  },
                                                    { field: "description", desc: "Short description",                req: false },
                                                    { field: "version",     desc: "Semantic version, e.g. 1.0.0",     req: false },
                                                    { field: "author",      desc: "Author name",                      req: false },
                                                    { field: "icon",        desc: "Icon filename",                    req: false },
                                                    { field: "category",    desc: "widget | theme | utility | other", req: false },
                                                ]

                                                delegate: RowLayout {
                                                    required property var modelData
                                                    Layout.fillWidth: true
                                                    spacing: 10

                                                    StyledRect {
                                                        variant: "common"
                                                        width: mfField.implicitWidth + 14
                                                        height: 22
                                                        radius: 4

                                                        Text {
                                                            id: mfField
                                                            anchors.centerIn: parent
                                                            text: modelData.field
                                                            font.family: Config.theme.font
                                                            font.pixelSize: Styling.fontSize(-2)
                                                            font.bold: true
                                                            color: modelData.req
                                                                ? Styling.srItem("primary") : Colors.overSurfaceVariant
                                                        }
                                                    }

                                                    Text {
                                                        text: modelData.desc
                                                        font.family: Config.theme.font
                                                        font.pixelSize: Styling.fontSize(-2)
                                                        color: Colors.overSurfaceVariant
                                                        Layout.fillWidth: true
                                                        wrapMode: Text.WordWrap
                                                    }

                                                    Text {
                                                        text: modelData.req ? "required" : "optional"
                                                        font.family: Config.theme.font
                                                        font.pixelSize: Styling.fontSize(-3)
                                                        color: modelData.req
                                                            ? Styling.srItem("primary") : Colors.surfaceVariant
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        text: "Available categories"
                                        font.family: Config.theme.font
                                        font.pixelSize: Styling.fontSize(-1)
                                        font.weight: Font.Medium
                                        color: Colors.overSurfaceVariant
                                        Layout.topMargin: 4
                                        Layout.bottomMargin: -4
                                    }

                                    StyledRect {
                                        variant: "pane"
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: catsInner.implicitHeight + 24
                                        radius: Styling.radius(0)

                                        ColumnLayout {
                                            id: catsInner
                                            anchors.fill: parent
                                            anchors.margins: 16
                                            spacing: 10

                                            Repeater {
                                                model: [
                                                    { name: "widget",  desc: "Visual elements on screen (clocks, bars, etc.)" },
                                                    { name: "theme",   desc: "Modifies colors, fonts or visual style" },
                                                    { name: "utility", desc: "System tools and functionality" },
                                                    { name: "other",   desc: "Doesn't fit other categories" },
                                                ]

                                                delegate: RowLayout {
                                                    required property var modelData
                                                    Layout.fillWidth: true
                                                    spacing: 10

                                                    StyledRect {
                                                        variant: "common"
                                                        width: catName.implicitWidth + 14
                                                        height: 22
                                                        radius: 4

                                                        Text {
                                                            id: catName
                                                            anchors.centerIn: parent
                                                            text: modelData.name
                                                            font.family: Config.theme.font
                                                            font.pixelSize: Styling.fontSize(-2)
                                                            font.bold: true
                                                            color: Styling.srItem("primary")
                                                        }
                                                    }

                                                    Text {
                                                        text: modelData.desc
                                                        font.family: Config.theme.font
                                                        font.pixelSize: Styling.fontSize(-2)
                                                        color: Colors.overSurfaceVariant
                                                        Layout.fillWidth: true
                                                        wrapMode: Text.WordWrap
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Installed
                            Item {
                                visible: root.tabIndex === 1
                                Layout.fillWidth: true
                                Layout.preferredHeight: installedCol.implicitHeight

                                opacity: root.tabIndex === 1 ? 1 : 0
                                Behavior on opacity {
                                    NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic }
                                }
                                transform: Translate {
                                    x: root.tabIndex === 1 ? 0 : 14
                                    Behavior on x {
                                        NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic }
                                    }
                                }

                                ColumnLayout {
                                    id: installedCol
                                    width: parent.width
                                    spacing: 8

                                    // Summary bar
                                    StyledRect {
                                        visible: root.addonList.length > 0
                                        variant: "pane"
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 44
                                        radius: Styling.radius(0)

                                        opacity: root.addonList.length > 0 ? 1 : 0
                                        Behavior on opacity {
                                            NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic }
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.margins: 16
                                            spacing: 12

                                            Text {
                                                text: root.addonList.length + " addon" + (root.addonList.length !== 1 ? "s" : "") + " installed"
                                                font.family: Config.theme.font
                                                font.pixelSize: Styling.fontSize(-1)
                                                color: Colors.overSurfaceVariant
                                                Layout.fillWidth: true
                                            }

                                            Text {
                                                text: root.addonList.filter(a => a.enabled !== false).length + " active"
                                                font.family: Config.theme.font
                                                font.pixelSize: Styling.fontSize(-1)
                                                color: Styling.srItem("primary")
                                            }
                                        }
                                    }

                                    // Category filter chips
                                    Row {
                                        visible: root.addonList.length > 0
                                        spacing: 6
                                        Layout.fillWidth: true

                                        Repeater {
                                            model: root.categories

                                            delegate: StyledRect {
                                                required property string modelData
                                                variant: root.selectedCategory === modelData ? "focus" : "pane"
                                                width: chipLabel.implicitWidth + 20
                                                height: 28
                                                radius: Styling.radius(-2)

                                                scale: chipPress.pressed ? 0.94 : 1
                                                Behavior on scale {
                                                    NumberAnimation { duration: root.durFast; easing.type: Easing.OutCubic }
                                                }

                                                Text {
                                                    id: chipLabel
                                                    anchors.centerIn: parent
                                                    text: modelData.charAt(0).toUpperCase() + modelData.slice(1)
                                                    font.family: Config.theme.font
                                                    font.pixelSize: Styling.fontSize(-2)
                                                    font.bold: root.selectedCategory === modelData
                                                    color: root.selectedCategory === modelData
                                                        ? Styling.srItem("primary") : Colors.overSurfaceVariant
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.selectedCategory = modelData
                                                }
                                                TapHandler { id: chipPress }
                                            }
                                        }
                                    }

                                    // Empty state
                                    Item {
                                        visible: root.filteredList.length === 0
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 180

                                        opacity: root.filteredList.length === 0 ? 1 : 0
                                        Behavior on opacity {
                                            NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic }
                                        }

                                        ColumnLayout {
                                            anchors.centerIn: parent
                                            spacing: 12

                                            Text {
                                                text: Icons.squaresFour
                                                font.family: Icons.font
                                                font.pixelSize: 48
                                                color: Colors.surfaceVariant
                                                Layout.alignment: Qt.AlignHCenter
                                            }

                                            Text {
                                                text: root.addonList.length === 0
                                                    ? "No addons installed"
                                                    : "No addons in this category"
                                                font.family: Config.theme.font
                                                font.pixelSize: Styling.fontSize(0)
                                                font.bold: true
                                                color: Colors.overBackground
                                                Layout.alignment: Qt.AlignHCenter
                                            }

                                            Text {
                                                text: "Use the Explore tab to install a .zip."
                                                font.family: Config.theme.font
                                                font.pixelSize: Styling.fontSize(-1)
                                                color: Colors.overSurfaceVariant
                                                Layout.alignment: Qt.AlignHCenter
                                            }
                                        }
                                    }

                                    // Addon cards
                                    Repeater {
                                        model: root.filteredList.length

                                        delegate: AddonCard {
                                            id: cardDelegate
                                            required property int index
                                            Layout.fillWidth: true
                                            addon: root.filteredList[index] ?? {}

                                            opacity: 0
                                            Component.onCompleted: {
                                                entranceTimer.interval = index * 45
                                                entranceTimer.start()
                                            }

                                            Timer {
                                                id: entranceTimer
                                                onTriggered: {
                                                    fadeIn.start()
                                                    slideIn.start()
                                                }
                                            }

                                            NumberAnimation {
                                                id: fadeIn
                                                target: cardDelegate
                                                property: "opacity"
                                                from: 0; to: 1
                                                duration: root.dur
                                                easing.type: Easing.OutCubic
                                            }

                                            transform: Translate {
                                                id: cardSlide
                                                y: 14
                                            }
                                            NumberAnimation {
                                                id: slideIn
                                                target: cardSlide
                                                property: "y"
                                                from: 14; to: 0
                                                duration: root.dur
                                                easing.type: Easing.OutCubic
                                            }

                                            onToggleRequested: (id, enabled) => root.toggleAddon(id, enabled)
                                            onDetailRequested: (a) => {
                                                root.selectedAddon = a
                                                root.currentSection = "detail"
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // DETAIL VIEW
                    Item {
                        visible: root.currentSection === "detail" && root.selectedAddon !== null
                        Layout.fillWidth: true
                        Layout.preferredHeight: detailCol.implicitHeight

                        // Slide in from right
                        opacity: root.currentSection === "detail" ? 1 : 0
                        Behavior on opacity {
                            NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic }
                        }
                        transform: Translate {
                            x: root.currentSection === "detail" ? 0 : 20
                            Behavior on x {
                                NumberAnimation { duration: root.dur; easing.type: Easing.OutQuart }
                            }
                        }

                        ColumnLayout {
                            id: detailCol
                            width: parent.width
                            spacing: 8

                            StyledRect {
                                variant: "pane"
                                Layout.fillWidth: true
                                Layout.preferredHeight: 96
                                radius: Styling.radius(0)

                                scale: root.currentSection === "detail" ? 1 : 0.96
                                Behavior on scale {
                                    NumberAnimation { duration: root.durSlow; easing.type: Easing.OutCubic }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 16
                                    spacing: 10

                                    StyledRect {
                                        variant: "common"
                                        Layout.preferredWidth: 64
                                        Layout.preferredHeight: 64
                                        radius: 12

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 10
                                            clip: true
                                            color: "transparent"

                                            Image {
                                                anchors.fill: parent
                                                source: (root.selectedAddon && root.selectedAddon.icon)
                                                    ? root.selectedAddon.icon : ""
                                                fillMode: Image.PreserveAspectCrop
                                                smooth: true
                                                mipmap: true
                                                asynchronous: true
                                            }
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 4

                                        Text {
                                            text: (root.selectedAddon && root.selectedAddon.name)
                                                ? root.selectedAddon.name : ""
                                            font.family: Config.theme.font
                                            font.pixelSize: Styling.fontSize(1)
                                            font.bold: true
                                            color: Colors.overBackground
                                        }

                                        RowLayout {
                                            spacing: 8

                                            Text {
                                                text: root.selectedAddon
                                                    ? ("by " + (root.selectedAddon.author || "?") +
                                                       "  ·  v" + (root.selectedAddon.version || "?"))
                                                    : ""
                                                font.family: Config.theme.font
                                                font.pixelSize: Styling.fontSize(-1)
                                                color: Colors.overSurfaceVariant
                                            }

                                            StyledRect {
                                                visible: root.selectedAddon
                                                    ? (root.selectedAddon.category !== undefined && root.selectedAddon.category !== "")
                                                    : false
                                                variant: "common"
                                                width: detailCatText.implicitWidth + 12
                                                height: 20
                                                radius: 4

                                                Text {
                                                    id: detailCatText
                                                    anchors.centerIn: parent
                                                    text: (root.selectedAddon && root.selectedAddon.category)
                                                        ? root.selectedAddon.category : ""
                                                    font.family: Config.theme.font
                                                    font.pixelSize: Styling.fontSize(-3)
                                                    font.bold: true
                                                    color: Styling.srItem("primary")
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Info label
                            Text {
                                text: "Information"
                                font.family: Config.theme.font
                                font.pixelSize: Styling.fontSize(-1)
                                font.weight: Font.Medium
                                color: Colors.overSurfaceVariant
                                Layout.bottomMargin: -4
                            }

                            // Description
                            StyledRect {
                                variant: "pane"
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.max(56, detailDesc.implicitHeight + 32)
                                radius: Styling.radius(0)

                                Text {
                                    id: detailDesc
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.leftMargin: 16
                                    anchors.rightMargin: 16
                                    text: (root.selectedAddon && root.selectedAddon.description)
                                        ? root.selectedAddon.description : "No description."
                                    font.family: Config.theme.font
                                    font.pixelSize: Styling.fontSize(0)
                                    color: Colors.overBackground
                                    wrapMode: Text.WordWrap
                                }
                            }

                            // Path
                            StyledRect {
                                variant: "common"
                                Layout.fillWidth: true
                                Layout.preferredHeight: 38
                                radius: Styling.radius(-2)

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 8

                                    Text {
                                        text: Icons.folder
                                        font.family: Icons.font
                                        font.pixelSize: 13
                                        color: Colors.overSurfaceVariant
                                    }

                                    Text {
                                        text: (root.selectedAddon && root.selectedAddon.path)
                                            ? root.selectedAddon.path : ""
                                        font.family: Config.theme.font
                                        font.pixelSize: Styling.fontSize(-2)
                                        color: Colors.overSurfaceVariant
                                        elide: Text.ElideLeft
                                        Layout.fillWidth: true
                                    }
                                }
                            }

                            // Controls label
                            Text {
                                text: "Controls"
                                font.family: Config.theme.font
                                font.pixelSize: Styling.fontSize(-1)
                                font.weight: Font.Medium
                                color: Colors.overSurfaceVariant
                                Layout.topMargin: 4
                                Layout.bottomMargin: -4
                            }

                            // Enable toggle
                            StyledRect {
                                variant: "pane"
                                Layout.fillWidth: true
                                Layout.preferredHeight: 52
                                radius: Styling.radius(0)

                                RowLayout {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.leftMargin: 16
                                    anchors.rightMargin: 16

                                    ToggleRow {
                                        label: "Enabled"
                                        checked: root.selectedAddon ? root.selectedAddon.enabled !== false : false

                                        onToggled: (value) => {
                                            if (root.selectedAddon) {
                                                root.toggleAddon(root.selectedAddon.id, value)
                                                root.selectedAddon = Object.assign({}, root.selectedAddon, { enabled: value })
                                            }
                                        }
                                    }
                                }
                            }

                            // Uninstall
                            StyledRect {
                                variant: uninstallHover.hovered ? "focus" : "pane"
                                Layout.fillWidth: true
                                Layout.preferredHeight: 56
                                radius: Styling.radius(0)

                                scale: uninstallPress.pressed ? 0.98 : 1
                                Behavior on scale {
                                    NumberAnimation { duration: root.durFast; easing.type: Easing.OutCubic }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 16
                                    spacing: 16

                                    Text {
                                        text: "Uninstall"
                                        font.family: Config.theme.font
                                        font.pixelSize: Styling.fontSize(0)
                                        font.bold: true
                                        color: Colors.error
                                        Layout.fillWidth: true
                                    }

                                    Text {
                                        text: Icons.caretRight
                                        font.family: Icons.font
                                        font.pixelSize: 20
                                        color: Colors.error
                                        opacity: uninstallHover.hovered ? 1 : 0.5
                                        Behavior on opacity {
                                            NumberAnimation { duration: root.durFast }
                                        }
                                        transform: Translate {
                                            x: uninstallHover.hovered ? 3 : 0
                                            Behavior on x {
                                                NumberAnimation { duration: root.durFast; easing.type: Easing.OutCubic }
                                            }
                                        }
                                    }
                                }

                                HoverHandler { id: uninstallHover }
                                TapHandler {
                                    id: uninstallPress
                                    onTapped: {
                                        if (root.selectedAddon) root.uninstallAddon(root.selectedAddon.id)
                                    }
                                    cursorShape: Qt.PointingHandCursor
                                }
                            }
                        }
                    }

                    // Bottom padding
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 16
                    }
                }
            }
        }
    }

    // Inline component: AddonCard
    component AddonCard: StyledRect {
        id: card

        required property var addon

        signal toggleRequested(string id, bool enabled)
        signal detailRequested(var addon)

        variant: cardHover.containsMouse ? "focus" : "pane"
        Layout.preferredHeight: 72
        radius: Styling.radius(0)

        scale: cardPress.pressed ? 0.98 : 1
        Behavior on scale {
            NumberAnimation { duration: root.durFast; easing.type: Easing.OutCubic }
        }

        MouseArea {
            id: cardHover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            z: 0
            onClicked: (mouse) => {
                if (mouse.x < parent.width - 62) {
                    card.detailRequested(card.addon)
                }
            }
        }
        TapHandler { id: cardPress }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.topMargin: 10
            anchors.bottomMargin: 10
            spacing: 12

            StyledRect {
                variant: "common"
                Layout.preferredWidth: 48
                Layout.preferredHeight: 48
                radius: 10

                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    clip: true
                    color: "transparent"

                    Image {
                        anchors.fill: parent
                        source: (card.addon && card.addon.icon) ? card.addon.icon : ""
                        fillMode: Image.PreserveAspectCrop
                        smooth: true
                        mipmap: true
                        asynchronous: true
                    }
                }
            }

            // Name + description
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    text: card.addon ? (card.addon.name || card.addon.id || "") : ""
                    font.family: Config.theme.font
                    font.pixelSize: Styling.fontSize(0)
                    font.bold: true
                    color: Colors.overBackground
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Text {
                    text: (card.addon && card.addon.description)
                        ? card.addon.description : "No description"
                    font.family: Config.theme.font
                    font.pixelSize: Styling.fontSize(-2)
                    color: Colors.overSurfaceVariant
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            // Category badge
            StyledRect {
                visible: card.addon
                    ? (card.addon.category !== undefined && card.addon.category !== "")
                    : false
                variant: "common"
                Layout.preferredWidth: cardCatText.implicitWidth + 10
                Layout.preferredHeight: 20
                Layout.alignment: Qt.AlignVCenter
                radius: 3

                Text {
                    id: cardCatText
                    anchors.centerIn: parent
                    text: (card.addon && card.addon.category) ? card.addon.category : ""
                    font.family: Config.theme.font
                    font.pixelSize: Styling.fontSize(-3)
                    color: Styling.srItem("primary")
                }
            }

            Item {
                id: cardToggle
                Layout.preferredWidth: 42
                Layout.preferredHeight: 48
                Layout.alignment: Qt.AlignVCenter
                z: 1

                property bool checked: card.addon ? card.addon.enabled !== false : false
                property bool _syncing: false

                Component.onCompleted: {
                    _syncing = true
                    checked = card.addon ? card.addon.enabled !== false : false
                    _syncing = false
                }

                Connections {
                    target: card
                    function onAddonChanged() {
                        cardToggle._syncing = true
                        cardToggle.checked = card.addon ? card.addon.enabled !== false : false
                        cardToggle._syncing = false
                    }
                }

                Rectangle {
                    width: 36
                    height: 18
                    anchors.centerIn: parent
                    radius: height / 2
                    color: cardToggle.checked ? Styling.srItem("overprimary") : Colors.surfaceBright
                    border.color: cardToggle.checked ? Styling.srItem("overprimary") : Colors.outline

                    Behavior on color {
                        enabled: Config.animDuration > 0
                        ColorAnimation { duration: root.durFast }
                    }

                    Rectangle {
                        x: cardToggle.checked ? parent.width - width - 2 : 2
                        y: 2
                        width: parent.height - 4
                        height: width
                        radius: width / 2
                        color: cardToggle.checked ? Colors.background : Colors.overSurfaceVariant

                        Behavior on x {
                            enabled: Config.animDuration > 0
                            NumberAnimation { duration: root.durFast; easing.type: Easing.OutCubic }
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    z: 1
                    onClicked: {
                        if (!cardToggle._syncing && card.addon) {
                            cardToggle.checked = !cardToggle.checked
                            card.toggleRequested(card.addon.id, cardToggle.checked)
                        }
                    }
                }
            }

            Text {
                text: Icons.caretRight
                font.family: Icons.font
                font.pixelSize: 20
                color: Colors.overSurfaceVariant
                opacity: cardHover.containsMouse ? 1 : 0.4

                Behavior on opacity {
                    NumberAnimation { duration: root.durFast }
                }

                transform: Translate {
                    x: cardHover.containsMouse ? 2 : 0
                    Behavior on x {
                        NumberAnimation { duration: root.durFast; easing.type: Easing.OutCubic }
                    }
                }
            }
        }
    }
}
