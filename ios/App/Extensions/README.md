# Extensions: signing and Info.plist files (roadmap #34)

Kept outside the targets' synced folders, so Xcode never copies them into a bundle as resources.

| File | Target | What |
| --- | --- | --- |
| `App.entitlements`, `Widgets.entitlements` | App, Widgets | the App Group `group.com.suhaasnarayanan.chessopen`: the page's forecast (`glance.json`) for the home-screen widget |
| `Watch.entitlements`, `Complication.entitlements` | Watch, Complication | the same group on the watch (a separate folder there): the watch app's forecast for its complication |
| `Widgets-Info.plist`, `Complication-Info.plist` | Widgets, Complication | the part of Info.plist that can't be a build setting: `NSExtension` says these are WidgetKit extensions; the rest is generated (`GENERATE_INFOPLIST_FILE`) |
