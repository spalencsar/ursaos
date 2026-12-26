// UrsaOS default bottom panel.
// Order: Kickoff → 5px spacer → Kara → icon tasks → … (no stock pager).

var panel = new Panel
var panelScreen = panel.screen

panel.height = 2 * Math.ceil(gridUnit * 2.5 / 2)

const maximumAspectRatio = 21 / 9
if (panel.formFactor === "horizontal") {
    const geo = screenGeometry(panelScreen)
    const maximumWidth = Math.ceil(geo.height * maximumAspectRatio)

    if (geo.width > maximumWidth) {
        panel.alignment = "center"
        panel.minimumLength = maximumWidth
        panel.maximumLength = maximumWidth
    }
}

panel.addWidget("org.kde.plasma.kickoff")

// Fixed 5px gap between application launcher and Kara.
var karaGap = panel.addWidget("org.kde.plasma.panelspacer")
karaGap.currentConfigGroup = ["General"]
karaGap.writeConfig("expanding", false)
karaGap.writeConfig("length", 5)

var kara = panel.addWidget("org.dhruv8sh.kara")
// Match the UrsaOS appearance presets (also baked into ursaos-kara main.xml).
kara.currentConfigGroup = ["General"]
kara.writeConfig("type", 0)
kara.writeConfig("spacing", 5)
kara.writeConfig("highlightType", 4)
kara.writeConfig("showOnlyActive", false)
kara.currentConfigGroup = ["Appearance"]
kara.writeConfig("plasmaTxtColors", false)
kara.writeConfig("defaultAltTextColors", false)
kara.writeConfig("txtColor", "#4b3d8e")
kara.writeConfig("altColor", "#04415e")
kara.writeConfig("showOnlyActive", false)
kara.currentConfigGroup = ["Type1"]
kara.writeConfig("t1radius", 3)
kara.writeConfig("t1width", 30)
kara.writeConfig("t1height", 30)
kara.writeConfig("t1activeWidth", 30)
kara.writeConfig("t1activeHeight", 30)
kara.currentConfigGroup = ["Type2"]
kara.writeConfig("pillDontChangeOp", true)

panel.addWidget("org.kde.plasma.icontasks")
panel.addWidget("org.kde.plasma.marginsseparator")

var langIds = ["as", "bn", "bo", "brx", "doi", "gu", "hi", "ja", "kn", "ko",
               "kok", "ks", "lep", "mai", "ml", "mni", "mr", "ne", "or", "pa",
               "sa", "sat", "sd", "si", "ta", "te", "th", "ur", "vi", "zh_CN",
               "zh_TW"]

if (langIds.indexOf(languageId) != -1) {
    panel.addWidget("org.kde.plasma.kimpanel")
}

panel.addWidget("org.kde.plasma.systemtray")
panel.addWidget("org.kde.plasma.digitalclock")
panel.addWidget("org.kde.plasma.showdesktop")
