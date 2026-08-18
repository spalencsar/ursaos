// First-time Plasma shell layout for UrsaOS (new users / clean look apply).
loadTemplate("org.ursaos.plasma.desktop.panel")

var desktopsArray = desktopsForActivity(currentActivity())
for (var j = 0; j < desktopsArray.length; j++) {
    desktopsArray[j].wallpaperPlugin = "org.kde.image"
}
