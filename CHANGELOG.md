# Changelog

## [1.2.0] - 2027-01-02

### Added
- **Local sync** switch, off at first. Your own PCs and Android phones keep each other up to date over your Wi-Fi or network, encrypted, without internet or an account. You allow each new device on both sides after comparing a 6-digit number.
- Shared: products, stock, sales, purchases, customers, suppliers, accounts and the business profile.
- Stays on each device: the app lock PIN, language, theme, backups and the audit log.
- Synced devices **stay connected in the background** and reconnect by themselves: on the PC in the tray next to the clock, on the phone with a quiet notification. A small notice shows when changes arrive. You can turn this off, or let ARVION start with Windows.
- Automatic updates, when you allow them, also install while ARVION stays in the background.
- With an app lock, ARVION asks for the PIN again after its window was closed, also when sync goes on.
- Opening ARVION again shows the window that is already open instead of a second one.

### Good to know
- The Android app can update a copy that was built on the owner's PC, and keeps its data.
- At least one of the devices must be a Windows PC, and all of them need version 1.2.0 or newer.
- Sync is not a backup. What you delete on one device is deleted on the others too.

### Security
- While the switch is off, ARVION opens no port and sends nothing. While it is on, ARVION talks only to devices that you allowed, at private network addresses.

## [1.1.0] - 2027-01-01

### Added
- **Internet access** switch. ARVION makes no connection until you allow it, and contacts only GitHub, for updates only.
- **Update automatically** switch. ARVION looks for a new version once a day and installs it while you aren't using it: on Windows when you close it, on Android in the background, downloading on Wi-Fi only.
- **Check for updates** button that downloads the new version and shows what changed.
- The Android app updates itself too, and is now published as a signed APK.

### Security
- Updates are installed only when they are signed with the project's own key. A failed install leaves the old version in place.
- The Android app now has the `INTERNET` permission, which only the updater uses.

