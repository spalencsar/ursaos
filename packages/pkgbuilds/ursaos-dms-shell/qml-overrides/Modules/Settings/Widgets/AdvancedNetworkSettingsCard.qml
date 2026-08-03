pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Common
import qs.Modules.Settings.Widgets
import qs.Widgets

SettingsCard {
    id: advancedNetworkCard

    title: I18n.tr("Advanced Network Settings")
    iconName: "tune"
    settingKey: "networkAdvanced"
    tags: ["network", "advanced", "vpn", "nm", "netzwerk", "static", "bridge"]
    width: parent ? parent.width : 600

    Column {
        width: parent.width
        spacing: Theme.spacingM

        StyledText {
            text: I18n.tr("VPN, bridges, static IP and full connection profiles open the NetworkManager editor.")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
            width: parent.width
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignLeft
        }

        DankButton {
            text: I18n.tr("Open Network Editor")
            iconName: "settings_ethernet"
            iconSize: 18
            backgroundColor: Theme.primaryHover
            textColor: Theme.primary
            onClicked: Quickshell.execDetached(["nm-connection-editor"])
        }
    }
}
