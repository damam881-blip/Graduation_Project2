# Domain 04 — Network Devices

## Router
A **router** connects different IP networks and forwards packets based on IP destination addresses using a routing table. It separates broadcast domains. Routers often provide NAT, DHCP, firewall features, and WAN connectivity in home devices.

## Switch
A **switch** forwards Ethernet frames within a LAN based on MAC addresses, learning which MAC addresses appear on each port (MAC address table). Each switch port is a separate collision domain; a switch is one broadcast domain unless VLANs are configured.

## Hub
A **hub** is a Layer 1 repeater that sends received signals out all ports. All devices share one collision domain, and traffic is flooded to everyone. Hubs are obsolete; switches replaced them.

## Bridge
A **bridge** is a Layer 2 device that connects two LAN segments and forwards frames by MAC address. Modern switches are multi-port bridges.

## Repeater
A **repeater** regenerates and amplifies signals to extend the physical distance of a segment. It operates at Layer 1.

## Modem
A **modem** (modulator-demodulator) converts between digital signals used by a network and the signal format used by the provider access line (for example cable or DSL). A modem connects the home to the ISP; a router distributes the connection to local devices.

## Wireless Access Point (WAP)
A **wireless access point** bridges wireless clients (IEEE 802.11) to a wired LAN, announcing an SSID and authenticating/encrypting traffic with WPA2/WPA3.

## NIC
A **network interface card** is the hardware (or virtual interface) providing a network connection. Each Ethernet interface has a MAC address (48-bit, usually written as six hex octets).

## Firewall
A **firewall** filters traffic based on rules (addresses, ports, protocol, application state). Packet-filtering firewalls inspect headers; stateful firewalls track connections; next-generation firewalls add application awareness.

## Gateway
A **gateway** is a device that connects networks using different protocols or serves as the exit point from a local network. In IP networking, the **default gateway** is usually the router IP address that hosts use for destinations outside their subnet.

## Comparison: router vs switch vs hub
- Hub: Layer 1, repeats all frames, one collision domain, obsolete.
- Switch: Layer 2, forwards by MAC address, per-port collision domains, many ports.
- Router: Layer 3, forwards by IP address, separates broadcast domains, connects networks.

## Practice questions
1. **Q:** Which device separates broadcast domains? **A:** A router (or a VLAN-capable Layer 3 switch).
2. **Q:** What address does a switch use to forward frames? **A:** The destination MAC address.

## Source references
- IEEE 802.3 Ethernet standard and IEEE 802.11 wireless LAN standard.
- Cisco Networking Academy curriculum coverage (https://www.netacad.com/).
- Original educational text authored for this project.
