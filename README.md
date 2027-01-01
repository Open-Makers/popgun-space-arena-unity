# PopGun Space Arena (Unity)

Standalone **Unity 6000.3+** multiplayer space combat demo powered by the [PopGun Unity SDK](https://github.com/Open-Makers/popgun-unity-sdk).

Connect to a hosted PopGun server from your PopGun Server Panel (`<YOUR_SERVER_HOST>:<PORT>`). This repository contains only the game client.

## Quick Start

1. Install the pinned PopGun Unity SDK into `Packages/com.popgun.sdk/`:
   ```bash
   ./scripts/install-sdk.sh
   ```
2. Open this repository in **Unity 6000.3+**, run **PopGun → Setup Space Arena**, and press **Play**.

## Releases

Prebuilt packages for macOS, Windows, and Linux are published on [GitHub Releases](https://github.com/Open-Makers/popgun-space-arena-unity/releases) with `SHA256SUMS.txt`.

## License

Source code is licensed under the **MIT License** (see [`LICENSE`](LICENSE)).

## Notes

- Maps are downloaded from the server over FastDL after Welcome.
- Carriers are not yet rendered in the Unity demo.
