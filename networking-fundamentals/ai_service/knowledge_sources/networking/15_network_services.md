# Domain 15 — Network Services

## DNS resolution
DNS is a hierarchical, distributed database. A **recursive resolver** (often provided by the ISP or a public resolver) accepts queries from clients and does the work of finding the answer. It queries **root servers** (.), then **TLD servers** (e.g. `.com`), then the **authoritative name servers** for the domain, and returns the answer (with caching/TTL). **Authoritative servers** hold the actual zone records and answer for their domains. Common record types: A (IPv4), AAAA (IPv6), CNAME (alias), MX (mail), NS (name server), TXT (verification/policy), PTR (reverse lookup), SRV (service location). DNS uses **both UDP and TCP on port 53**: UDP for most queries, TCP for large responses, zone transfers, and fallback when truncation occurs. RFC 1034, RFC 1035, RFC 7766, RFC 9210.

## DHCP address allocation
DHCP uses the **DORA** process:
1. **Discover:** client broadcasts (UDP 68→67) to find DHCP servers.
2. **Offer:** server offers an IP address, mask, gateway, DNS, lease time.
3. **Request:** client requests the offered configuration.
4. **Acknowledge:** server confirms the lease; client configures its interface.

Addresses come from a pool/scope with exclusions, reservations (static mapping by MAC), and lease durations. Relay agents (Option 82) forward DHCP between VLANs. Updates to RFC 2131 include RFC 3396 (option concatenation), RFC 4361 (node-specific client identifiers), RFC 5494 (IANA considerations), and RFC 6842 (client identifier in server replies).

## NAT and PAT
**NAT (Network Address Translation)** translates private IPv4 addresses to public addresses. **PAT (Port Address Translation / NAPT)** also translates source ports so many private hosts share one public IP. NAT/PAT conserves IPv4 addresses but can complicate end-to-end connectivity, peer-to-peer, and logs; port forwarding maps inbound traffic to internal hosts.

## Proxy servers
A **proxy** sits between clients and servers, forwarding requests. Forward proxies can filter content, log traffic, and cache responses; reverse proxies load-balance, terminate TLS, and protect backend servers. Proxies differ from NAT because they operate at the application layer.

## VPN fundamentals
A **VPN (Virtual Private Network)** creates an encrypted tunnel over an untrusted network (e.g. IPsec, OpenVPN, WireGuard, TLS-based VPNs). **Site-to-site VPNs** connect networks; **remote-access VPNs** connect individual users. A VPN provides confidentiality and integrity in transit; it does not by itself make a device secure or anonymous.

## Services working together
When a user opens `https://example.com`: DHCP gives the host IP/gateway/DNS → DNS resolves the name via resolver recursion → TCP handshake to port 443 → TLS handshake authenticates and encrypts → HTTP request/response → data rendered. Troubleshooting should check each dependency in order.

## Practice questions
1. **Q:** What are the four DHCP messages? **A:** Discover, Offer, Request, Acknowledge (DORA).
2. **Q:** What is the difference between NAT and PAT? **A:** NAT translates addresses; PAT also translates ports so multiple hosts share one public IP.

## Source references
- RFC 1034 / RFC 1035 — DNS (https://www.rfc-editor.org/rfc/rfc1034, https://www.rfc-editor.org/rfc/rfc1035).
- RFC 7766 — DNS Transport over TCP (https://www.rfc-editor.org/rfc/rfc7766); RFC 9210 — DNS Transport over TCP: Operational Requirements (https://www.rfc-editor.org/rfc/rfc9210).
- RFC 2131 — DHCP (https://www.rfc-editor.org/rfc/rfc2131).
- RFC 3022 — Traditional IP Network Address Translator (https://www.rfc-editor.org/rfc/rfc3022).
- Original educational text authored for this project.
