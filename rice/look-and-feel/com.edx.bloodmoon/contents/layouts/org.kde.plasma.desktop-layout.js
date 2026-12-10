// E_DX "Blood Moon" layout for KDE Plasma 6
// Top bar: launcher | clock | desktops I-IV | ... | now playing | tray
// Left: floating icon dock.  Desktop: Blood Moon Clock top-right, CPU/RAM rings bottom-right.

function safe(fn) { try { fn(); } catch (e) { print("edx-layout: " + e); } }

// use an extra widget if it's installed, otherwise Plasma's own one
function have(plugin) {
    try { return knownWidgetTypes.indexOf(plugin) !== -1; } catch (e) { return false; }
}

// start clean
panels().forEach(function (p) { p.remove(); });

// ---------------- top bar ----------------
var top = new Panel;
top.location = "top";
top.height = Math.round(gridUnit * 2);
safe(function () { top.floating = true; });
safe(function () { top.hiding = "none"; });

var kickoff = top.addWidget("org.kde.plasma.kickoff");
safe(function () {
    kickoff.currentConfigGroup = ["General"];
    kickoff.writeConfig("icon", "/usr/share/pixmaps/edx-bloodmoon.png");   // the blood moon
});

var barClock = top.addWidget("org.kde.plasma.digitalclock");
barClock.currentConfigGroup = ["Appearance"];
barClock.writeConfig("showDate", true);
barClock.writeConfig("dateDisplayFormat", "BelowTime");
barClock.writeConfig("dateFormat", "shortDate");

top.addWidget("org.kde.plasma.panelspacer");

var pager = top.addWidget("org.kde.plasma.pager");
pager.currentConfigGroup = ["General"];
pager.writeConfig("displayedText", "Name");   // desktop names, e.g. "🌒 I" (set by edx-apply-rice)
pager.writeConfig("showWindowIcons", false);

top.addWidget("org.kde.plasma.panelspacer");

// now playing: scrolling title + prev/play/next, like the old bar (PlasMusic Toolbar from the AUR)
if (have("plasmusic-toolbar")) {
    top.addWidget("plasmusic-toolbar");
} else {
    top.addWidget("org.kde.plasma.mediacontroller");
}
top.addWidget("org.kde.plasma.systemtray");

// ---------------- left dock ----------------
var dock = new Panel;
dock.location = "left";
dock.height = Math.round(gridUnit * 3);
safe(function () { dock.floating = true; });
safe(function () { dock.lengthMode = "fit"; });
safe(function () { dock.alignment = "center"; });

var tasks = dock.addWidget("org.kde.plasma.icontasks");
tasks.currentConfigGroup = ["General"];
tasks.writeConfig("launchers", [
    "applications:org.kde.dolphin.desktop",
    "applications:com.spotify.Client.desktop",
    "applications:brave-browser.desktop",
    "applications:steam.desktop",
    "applications:kitty.desktop"
]);
tasks.writeConfig("showOnlyCurrentDesktop", false);
tasks.writeConfig("iconSpacing", 2);

// ---------------- desktop ----------------
var allDesktops = desktops();
for (var i = 0; i < allDesktops.length; i++) {
    var d = allDesktops[i];
    d.wallpaperPlugin = "org.kde.image";
    d.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    d.writeConfig("Image", "file:///usr/share/wallpapers/EdxBloodMoon/");
    d.writeConfig("FillMode", 2);

    if (i !== 0) continue;   // widgets only on the main screen
    var geo = screenGeometry(d.screen);
    var W = geo.width, H = geo.height;

    // big clock, top right: Blood Moon Clock (outlined time, script day, serif date)
    if (have("com.edx.bloodmoon.clock")) {
        d.addWidget("com.edx.bloodmoon.clock", W - 640, 50, 600, 320);
    } else {
        var clock = d.addWidget("org.kde.plasma.digitalclock", W - 620, 70, 560, 260);
        clock.currentConfigGroup = ["Appearance"];
        clock.writeConfig("autoFontAndSize", false);
        clock.writeConfig("fontFamily", "Inter");
        clock.writeConfig("fontWeight", 200);
        clock.writeConfig("fontSize", 72);
        clock.writeConfig("showDate", true);
        clock.writeConfig("dateDisplayFormat", "BelowTime");
        clock.writeConfig("dateFormat", "custom");
        clock.writeConfig("customDateFormat", "dddd  ·  dd MMMM yyyy");
        clock.writeConfig("use24hFormat", 2);
        safe(function () { clock.currentConfigGroup = []; clock.writeConfig("UserBackgroundHints", "ShadowBackground"); });
    }

    // CPU + RAM rings, bottom right
    var monitors = [
        ["org.kde.plasma.systemmonitor.cpu",    "cpu/all/usage",                "CPU", W - 420],
        ["org.kde.plasma.systemmonitor.memory", "memory/physical/usedPercent", "RAM", W - 220]
    ];
    for (var m = 0; m < monitors.length; m++) {
        var mon = d.addWidget(monitors[m][0], monitors[m][3], H - 300, 190, 210);
        mon.currentConfigGroup = ["Appearance"];
        mon.writeConfig("chartFace", "org.kde.ksysguard.piechart");
        mon.writeConfig("title", monitors[m][2]);
        mon.currentConfigGroup = ["SensorColors"];
        mon.writeConfig(monitors[m][1], "217,138,143");
        safe(function () { mon.currentConfigGroup = []; mon.writeConfig("UserBackgroundHints", "NoBackground"); });
    }
}
