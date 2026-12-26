# Zigma Free for iPhone

Native SwiftUI app for local Zigma Free control. The `ZigmaFree` iOS target uses bundle ID `de.zigmafree.spark980`, requires iOS 17 or later, and is versioned as 1.2.0 (build 51), targeting the RC51 web interface. It talks directly to the robot's existing HTTP API on port `8765`; the dashboard and live map are native.

## Hybrid controls

Open **Mehr** for rooms, zones, saved maps, schedules and settings. The app loads the robot homepage in an ephemeral WKWebView and selects an existing RC51 navigation item. **Gesamte Weboberfläche** opens the homepage directly. Use Back to return or Reload to retry. Available tools depend on firmware.

The robot page receives the saved key in session storage. Only connect to a trusted robot on a trusted LAN. HTTP is unencrypted. Navigation is restricted to the configured origin. Address entry is manual, with no network scan or Bonjour browsing. If access fails, check the iOS Local Network permission.

## Included

- Robot state, freshness, battery, cleaning time, area, Wi-Fi signal, and accessory status.
- Start, resume, pause, return-to-dock, suction level, and water flow controls.
- Y-pattern and Do Not Disturb switches when the robot API reports that those settings are editable.
- Current map, path, dock, and reported robot position when those values are present.
- Local address and password setup. The password stays in the iOS Keychain; requests use the API's Bearer token and `X-Zigma-Request` headers.
- Reuses its local API session and the `/api/map` ETag so unchanged map data does not need to be downloaded every poll.
- Light and dark appearance, native navigation, Dynamic Type-friendly scrolling, and VoiceOver labels.

## Connect

1. Install the app on the iPhone and open **Einstellungen**.
2. Enter the robot’s LAN address or its actual .local hostname. The default port is 8765.
3. Enter the robot access password used by Zigma Free and tap **Verbinden & speichern**.
4. Allow local-network access when iOS asks.

Only private IPv4 addresses, local `.local` names, and local unqualified host names are accepted. The app does not set up remote access.

## Build an unsigned IPA

```sh
./build-unsigned-ipa.sh
```

The result is `dist/ZigmaFree-unsigned.ipa`. It has no provisioning profile or Apple signature. A regular iPhone requires the IPA to be signed for that device by the sideloading tool or an Apple development account before installation.
