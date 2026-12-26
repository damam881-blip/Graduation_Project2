# Domain 06 — Ethernet and MAC

## Ethernet overview
**Ethernet (IEEE 802.3)** is the dominant wired LAN technology. Modern Ethernet is switched, full-duplex, and operates at speeds such as 100 Mbps, 1 Gbps, 10 Gbps, and higher. Original shared-media Ethernet used CSMA/CD (Carrier Sense Multiple Access with Collision Detection); CSMA/CD is not used on modern full-duplex switched links.

## Ethernet II frame structure
Fields in order:
1. **Preamble and SFD** (8 bytes): synchronization pattern; often not counted in the frame size.
2. **Destination MAC address** (6 bytes).
3. **Source MAC address** (6 bytes).
4. **EtherType** (2 bytes, e.g. 0x0800 IPv4, 0x86DD IPv6) or length in 802.3.
5. **Payload** (46–1500 bytes for standard Ethernet; padded to 46 if needed).
6. **FCS (Frame Check Sequence)** (4 bytes): CRC-32 for error detection.

Minimum Ethernet frame size is 64 bytes (destination through FCS); maximum payload of a standard frame is 1500 bytes (MTU). Jumbo frames exceed this when configured end-to-end.

## MAC addresses
A **MAC address** is a 48-bit link-layer identifier written as 12 hexadecimal digits, e.g. `00:1A:2B:3C:4D:5E`. The first 24 bits are the Organizationally Unique Identifier (OUI) assigned to the vendor; the remaining bits identify the interface. The least significant bit of the first octet indicates unicast (0) or multicast (1); the second bit indicates locally administered (1) vs globally unique (0). **FF:FF:FF:FF:FF:FF** is the broadcast address.

## Switch MAC learning and forwarding
A switch maintains a **MAC address table** mapping MAC addresses to ports. When a frame arrives, the switch learns the source MAC on the ingress port, looks up the destination MAC, and either forwards it out the matching port, floods it out all other ports if unknown or broadcast/multicast, or filters it if the destination is on the same port. Entries age out after a period (e.g. 300 seconds on many switches).

## Unicast, multicast, broadcast
- **Unicast:** one sender to one destination MAC.
- **Multicast:** one sender to a group (IEEE 802.1 multicast MAC range 01:00:5E:00:00:00–01:00:5E:7F:FF:FF for IPv4).
- **Broadcast:** one sender to all devices in the broadcast domain (FF:FF:FF:FF:FF:FF).

## Collision and broadcast domains
A **collision domain** is a network segment where frames can collide; a switch port is its own collision domain. A **broadcast domain** is the set of devices that receive a broadcast frame; a switch (without VLANs) or a single VLAN is one broadcast domain, and routers separate broadcast domains.

## Basic Ethernet troubleshooting
- No link light: check cable, port, NIC, speed/duplex, and power.
- Intermittent errors: inspect cable quality, connectors, and interface error counters (CRC, runts, giants).
- Duplex mismatch: symptoms include late collisions and poor throughput; use auto-negotiation consistently.
- Excessive broadcasts: suspect a loop; enable STP or check for unauthorized switches.

## Practice questions
1. **Q:** What is the purpose of the FCS field? **A:** It detects transmission errors in the frame using a CRC-32 checksum.
2. **Q:** What does a switch do with a frame whose destination MAC is unknown? **A:** It floods the frame out all ports except the incoming port.

## Source references
- IEEE 802.3 Ethernet standard.
- Cisco Networking Academy curriculum coverage (https://www.netacad.com/).
- Original educational text authored for this project.
