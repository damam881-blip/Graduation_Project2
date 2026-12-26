# Domain 08 — IPv4 Addressing

## IPv4 address structure
An IPv4 address is 32 bits long, written as four decimal octets separated by dots, e.g. `192.168.1.10`. Each octet is 0–255. The address is logically split by a **subnet mask** into a **network portion** (network ID) and a **host portion** (host ID).

## Public and private addresses (RFC 1918)
Private IPv4 ranges are not routed on the public Internet and are commonly used with NAT:
- `10.0.0.0/8` (10.0.0.0 – 10.255.255.255)
- `172.16.0.0/12` (172.16.0.0 – 172.31.255.255)
- `192.168.0.0/16` (192.168.0.0 – 192.168.255.255)

Public addresses are globally unique and routable on the Internet.

## Subnet mask and default gateway
A subnet mask such as `255.255.255.0` has 24 leading ones (prefix `/24`). The host performs a bitwise AND of its IP address and mask to find the network ID. A host sends traffic destined for its own subnet directly via ARP; traffic to other networks is sent to the **default gateway** (usually the local router interface).

## Special-use addresses
- `0.0.0.0/8` "this network"; `0.0.0.0` often means unspecified address.
- `127.0.0.0/8` loopback (commonly `127.0.0.1` for localhost).
- `169.254.0.0/16` link-local (APIPA) — assigned automatically when DHCP fails.
- `224.0.0.0/4` multicast.
- `240.0.0.0/4` reserved; `255.255.255.255` limited broadcast.
- `192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24` documentation ranges.

## APIPA diagnosis
If a Windows host shows an address in `169.254.x.x`, it could not reach a DHCP server. Check the cable/Wi-Fi connection, switch port, DHCP server service, and VLAN/relay configuration. A static APIPA address can communicate only with other link-local hosts on the same segment.

## Basic address configuration
A host needs an IP address, subnet mask/prefix, default gateway (for off-subnet traffic), and DNS server addresses. These can be assigned statically or dynamically via DHCP. Ensure no duplicate IP addresses exist on the LAN.

## Practice questions
1. **Q:** Which private range is `172.20.5.1` in? **A:** `172.16.0.0/12` (172.16.0.0–172.31.255.255).
2. **Q:** What does an address starting with 169.254 indicate? **A:** APIPA/link-local autoconfiguration, usually because DHCP failed.

## Source references
- RFC 791 — Internet Protocol (https://www.rfc-editor.org/rfc/rfc791).
- RFC 1918 — Address Allocation for Private Internets (https://www.rfc-editor.org/rfc/rfc1918).
- RFC 3927 — Dynamic Configuration of IPv4 Link-Local Addresses (https://www.rfc-editor.org/rfc/rfc3927).
- Original educational text authored for this project.
