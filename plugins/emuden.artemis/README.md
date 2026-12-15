# PC Streaming — Artemis (`emuden.artemis`)

Stream games and desktop from your Windows or Linux PC (running **Apollo**, **Sunshine**, or GeForce Experience) directly inside EmuDEN on Windows, Linux/SteamOS, and Android.

## Highlights

- **Main Menu Integration:** Appears directly on EmuDEN's main menu alongside your consoles—no manual file creation required. Open **PC Streaming** to discover PCs on your LAN, enter an IP, pair with a 4-digit PIN, or launch paired hosts.
- **Automatic Internet-Quality Tuning:** Probes baseline RTT, jitter, packet loss, and estimated throughput before streaming and automatically applies the best resolution, frame rate, codec (AV1 / HEVC / H.264), bitrate, FEC parity ratio, and frame pacing mode.
- **Dynamic Mid-Stream Adaptation:** Continuously monitors RTT gradient, jitter, packet loss, and decode latency every 500 ms using an AIMD congestion controller—ramping quality up on clean links and protecting smoothness on congested Wi-Fi or cellular links without disconnecting.
- **Artemis Warp Low-Latency Frame Pacing & GF(256) FEC:** Sub-frame decode-to-present pipeline with stale-frame drop (`warp_low_latency`) plus multi-shard Reed-Solomon-style GF(256) parity recovery.
- **Apollo Virtual Display:** Requests an exact client-matched virtual display (`virtual_display=1`) on Apollo hosts so your PC matches your handheld or monitor's native resolution and refresh rate automatically.

## Host Shortcut Files (`.artemis`)

EmuDEN creates host files automatically when you pair a PC from the in-app **PC Streaming** screen. You can also place a JSON `.artemis` file in your `artemis/` or `pcstream/` folder:

```json
{
  "name": "Gaming-PC",
  "address": "192.168.1.50",
  "http_port": 47989,
  "https_port": 47984,
  "app_name": "Desktop",
  "virtual_display": true
}
```
