# Domain 16 — Wireless Networking

## Wi-Fi fundamentals
Wi-Fi is based on IEEE 802.11. Devices connect through a **wireless access point (AP)** that bridges wireless traffic to a wired LAN. Wi-Fi uses radio spectrum and is shared (half-duplex medium with carrier sense); clients compete for airtime.

## SSID, BSS, and roaming
An **SSID** is the network name advertised in beacon frames. A **BSSID** identifies a specific AP radio (usually its MAC address). Extended service sets allow multiple APs with the same SSID for roaming; clients choose APs based on signal and policies.

## Frequency bands and channels
- **2.4 GHz:** longer range, better penetration, but only 3 non-overlapping channels (1, 6, 11 in North America; check local rules), more interference (microwaves, Bluetooth, neighbors).
- **5 GHz:** more channels, shorter range, less interference, good for higher speeds.
- **6 GHz:** used by Wi-Fi 6E and Wi-Fi 7; more clean spectrum, shorter range, requires compatible devices and region approval.
- **Channels** are subdivisions of a band; overlapping channels on the same band cause co-channel/adjacent-channel interference. In 5/6 GHz, 20/40/80/160 MHz channel widths trade range for throughput.

## Wi-Fi generations
- **Wi-Fi 4:** 802.11n (2.4/5 GHz, MIMO).
- **Wi-Fi 5:** 802.11ac (5 GHz, wider channels, MU-MIMO downlink).
- **Wi-Fi 6:** 802.11ax (2.4/5/6 GHz, OFDMA, target wake time, better efficiency in dense environments).
- **Wi-Fi 6E:** Wi-Fi 6 extended to 6 GHz.
- **Wi-Fi 7:** 802.11be (4096-QAM, multi-link operation, wider channels; devices/APs must support it).

## Security: WPA2 and WPA3
- **WPA2** (2004, IEEE 802.11i): uses AES-CCMP encryption; Enterprise mode uses 802.1X/EAP; Personal mode uses a pre-shared key (PSK). Weak passphrases are vulnerable to offline dictionary attacks against the handshake.
- **WPA3** (2018): replaces the PSK handshake with SAE (Simultaneous Authentication of Equals) to resist offline dictionary attacks, offers forward secrecy, and adds enhanced open (OWE) for public networks. WPA3-Enterprise offers stronger cryptographic modes. WEP and WPA (TKIP) are obsolete and insecure.

## Wireless troubleshooting
- Weak signal/RSSI: move closer, check AP placement, reduce obstacles, adjust antenna.
- Slow speeds: check channel utilization, interference, channel width, band steering, client capabilities, retransmissions.
- Intermittent drops: check roaming, DHCP/AP capacity, power settings, driver updates.
- Authentication failures: verify passphrase, WPA mode compatibility, RADIUS/802.1X configuration, client time/certificates.
- Run `netsh wlan show interfaces` (Windows) or `iw dev`/`nmcli` (Linux) to inspect signal, channel, and link rate.

## Practice questions
1. **Q:** Which band generally offers longer range? **A:** 2.4 GHz, at the cost of lower speeds and more interference.
2. **Q:** What security handshake does WPA3-Personal use? **A:** SAE (Simultaneous Authentication of Equals).

## Source references
- IEEE 802.11 wireless LAN standard.
- Wi-Fi Alliance, Wi-Fi security and generation information (https://www.wi-fi.org/).
- Original educational text authored for this project.
