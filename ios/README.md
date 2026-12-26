# Zigma Free for iPhone

Native SwiftUI app for local Zigma Free control. The `ZigmaFree` iOS target uses bundle ID `de.zigmafree.spark980`, requires iOS 17 or later, and is versioned as 1.1.0 (build 46) to match the RC46 work. It talks directly to the robot's existing HTTP API on port `8765`; there is no web view, relay server, account, or cloud dependency.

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
2. Keep `192.168.2.60:8765` if the robot still has that address, or enter its current LAN address.
3. Enter the robot access password used by Zigma Free and tap **Verbinden & speichern**.
4. Allow local-network access when iOS asks.

Only private IPv4 addresses, local `.local` names, and local unqualified host names are accepted. The app does not set up remote access.

## Build an unsigned IPA

```sh
./build-unsigned-ipa.sh
```

The result is `dist/ZigmaFree-unsigned.ipa`. It has no provisioning profile or Apple signature. A regular iPhone requires the IPA to be signed for that device by the sideloading tool or an Apple development account before installation.
