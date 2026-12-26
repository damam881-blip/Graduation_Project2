# Domain 05 — Transmission Media and Communication

## Copper cabling: UTP and STP
**UTP (Unshielded Twisted Pair)** uses four twisted pairs of copper wires with RJ-45 connectors, commonly in Ethernet categories such as Cat5e, Cat6, and Cat6a. Twisting reduces electromagnetic interference. **STP (Shielded Twisted Pair)** adds shielding around pairs or the cable for electrically noisy environments. Common limits: twisted-pair Ethernet segments are typically limited to about 100 meters.

## Coaxial cable
A center conductor, insulation, metallic shield, and outer jacket. Used historically in bus Ethernet and currently in cable TV/Internet access networks (DOCSIS). More resistant to interference than UTP but bulkier and harder to install.

## Fiber optic cable
Carries data as light pulses through glass or plastic fiber. Provides very high bandwidth, long distances, and immunity to electromagnetic interference.
- **Single-mode fiber:** very small core (~8–10 µm), one light path, long distances (kilometers), usually laser transmitters.
- **Multimode fiber:** larger core (~50 or 62.5 µm), multiple light paths, shorter distances (hundreds of meters to a couple of km depending on speed/type), usually LED/VCSEL transmitters.

## Wireless transmission
Radio waves carry IEEE 802.11 Wi-Fi, Bluetooth, cellular, and microwave links. Wireless is convenient but shared, subject to interference, attenuation, and security risks; spectrum bands and channels are regulated.

## Performance metrics
- **Bandwidth:** maximum data rate a link can carry (capacity), e.g. 1 Gbps.
- **Throughput:** actual data delivered per second, often lower than bandwidth due to protocol overhead and conditions.
- **Latency:** time for data to travel from source to destination (often measured as round-trip time).
- **Jitter:** variation in packet delay; matters for voice and video.
- **Packet loss:** percentage of packets not delivered; causes retransmissions or quality loss.

## Duplex modes
- **Simplex:** one direction only (e.g. a microphone to a speaker system).
- **Half-duplex:** both directions but not at the same time (older hubs, some wireless scenarios); collisions possible.
- **Full-duplex:** simultaneous send and receive (modern switched Ethernet); no collisions on a point-to-point link.

## Practice questions
1. **Q:** Which medium is immune to electromagnetic interference? **A:** Fiber optic cable.
2. **Q:** What is the difference between bandwidth and throughput? **A:** Bandwidth is the theoretical capacity; throughput is the actual achieved rate.

## Source references
- Cisco Networking Academy curriculum coverage (https://www.netacad.com/).
- IEEE 802.3 Ethernet and IEEE 802.11 wireless standards.
- Original educational text authored for this project.
