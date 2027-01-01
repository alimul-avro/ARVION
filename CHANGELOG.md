# Changelog

## [1.1.0] - 2027-01-01

### Added
- **Internet access** switch. ARVION makes no connection until you allow it, and contacts only GitHub, for updates only.
- **Update automatically** switch. ARVION looks for a new version once a day and installs it while you aren't using it: on Windows when you close it, on Android in the background, downloading on Wi-Fi only.
- **Check for updates** button that downloads the new version and shows what changed.
- The Android app updates itself too, and is now published as a signed APK.

### Security
- Updates are installed only when they are signed with the project's own key. A failed install leaves the old version in place.
- The Android app now has the `INTERNET` permission, which only the updater uses.

