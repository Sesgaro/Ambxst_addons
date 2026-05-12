pragma Singleton

import QtQuick

// ══════════════════════════════════════════════════════════════════════════════
// AddonBus.qml
// Located at: modules/widgets/dashboard/controls/AddonBus.qml
//
// Singleton signal bus for addon hot-reload communication.
// AddonsPanel emits reloadRequested() after any install/remove/toggle.
// shell.qml listens via Connections { target: AddonBus } and calls reloadAddons().
//
// Registration in qmldir (modules/widgets/dashboard/controls/qmldir):
//   singleton AddonBus 1.0 AddonBus.qml
// ══════════════════════════════════════════════════════════════════════════════

QtObject {
    id: bus
    signal reloadRequested()
}
