# Domain 07 — Address Resolution

## Why address resolution?
IP packets need a destination IP address (Layer 3) but Ethernet frames need a destination MAC address (Layer 2) on the local link. **Address resolution** discovers the link-layer address that belongs to a known IP address on the same local network.

## ARP (Address Resolution Protocol, RFC 826)
ARP maps an IPv4 address to a MAC address on the local broadcast domain.
1. Host A wants to send to IPv4 address 192.168.1.20 on the same subnet but does not know its MAC.
2. A checks its **ARP cache** (`arp -a`). If absent, A broadcasts an **ARP Request**: "Who has 192.168.1.20? Tell 192.168.1.10" to FF:FF:FF:FF:FF:FF.
3. Only the owner of 192.168.1.20 replies with a **unicast ARP Reply** containing its MAC address.
4. A caches the mapping (typically minutes) and sends the frame to that MAC.

If the destination is on a different subnet, the host ARPs for its **default gateway** IP, not the remote destination.

## IPv6 Neighbor Discovery (RFC 4861)
IPv6 does not use ARP. **Neighbor Discovery Protocol (NDP)** uses ICMPv6 messages:
- **Neighbor Solicitation (NS, type 135):** "Who owns this IPv6 address?" sent to the solicited-node multicast address.
- **Neighbor Advertisement (NA, type 136):** reply with the link-layer address.
- **Router Solicitation (RS, type 133) / Router Advertisement (RA, type 134):** discover routers and prefixes, enabling **SLAAC**.
- Neighbor caches store reachability state (reachable, stale, delay, probe).

## Link-layer address resolution
Frames on a point-to-point link may not need MAC resolution at all; on Ethernet, broadcast/multicast is used for discovery. ARP and NDP are link-local mechanisms and are not forwarded by routers.

## Common ARP problems
- **ARP cache poisoning/spoofing:** an attacker sends forged ARP replies so traffic goes through them (man-in-the-middle). Mitigations: dynamic ARP inspection on managed switches, static ARP for critical hosts, monitoring.
- **Stale ARP entries:** after replacing a NIC or changing an IP, clear the cache (`arp -d` on Windows, `ip neigh flush` on Linux) or wait for timeout.
- **Duplicate IP addresses:** two hosts claim the same IP; ARP replies conflict and connectivity becomes intermittent.
- **Proxy ARP:** a router answers ARP on behalf of hosts on another network; can hide subnetting mistakes.

## Practice questions
1. **Q:** Is an ARP request unicast or broadcast? **A:** Broadcast. The ARP reply is typically unicast.
2. **Q:** What protocol replaces ARP in IPv6? **A:** Neighbor Discovery Protocol using ICMPv6 Neighbor Solicitation and Neighbor Advertisement.

## Source references
- RFC 826 — An Ethernet Address Resolution Protocol (https://www.rfc-editor.org/rfc/rfc826).
- RFC 4861 — Neighbor Discovery for IP version 6 (IPv6) (https://www.rfc-editor.org/rfc/rfc4861).
- Original educational text authored for this project.
