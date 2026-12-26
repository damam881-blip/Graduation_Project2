# Domain 12 — Switching and LAN Technologies

## Switch operation
A Layer 2 switch learns source MAC addresses per port, builds a MAC address table, and forwards frames toward the destination port. Unknown unicast, multicast, and broadcast frames are flooded within the VLAN.

## Access and trunk ports (IEEE 802.1Q)
- **Access port:** carries traffic for one VLAN, usually connected to an end device. Frames are untagged toward the host.
- **Trunk port:** carries traffic for multiple VLANs between switches or to a router/firewall, tagging frames with a 4-byte IEEE 802.1Q tag containing a 12-bit VLAN ID. The native VLAN is usually untagged.

## VLANs
A **VLAN (Virtual LAN)** logically segments a switch into separate broadcast domains. Devices in different VLANs cannot communicate at Layer 2 and require a Layer 3 device (router or Layer 3 switch) for **inter-VLAN routing**. VLANs improve security, reduce broadcast traffic, and allow flexible grouping independent of physical location.

## Inter-VLAN routing
Two common approaches:
1. **Router-on-a-stick:** a router connects via a trunk to the switch and uses subinterfaces, one per VLAN, each with an IP address acting as that VLAN's default gateway.
2. **Layer 3 switch (SVI):** the switch has switched virtual interfaces for each VLAN and routes between them internally.

## Spanning Tree Protocol (STP)
Redundant Layer 2 links create loops: broadcast frames circulate forever, MAC tables flap, and the network can fail. **STP (IEEE 802.1D)** and **RSTP (IEEE 802.1w)** detect loops by electing a root bridge and placing redundant ports into blocking/discarding state, creating a loop-free tree topology. Modern enhancements include Rapid PVST+ and MSTP. Configure root bridge placement deliberately and enable loop-protection features such as BPDU Guard on access ports.

## Broadcast containment and LAN segmentation
Routers and VLANs divide broadcast domains. Smaller broadcast domains reduce unnecessary traffic and limit fault propagation. For larger LANs, use a hierarchical design (access, distribution, core layers) and segment by function or department.

## Basic switch configuration concepts
Typical configuration tasks (syntax varies by vendor):
- Set hostname and management IP.
- Create VLANs and assign access ports.
- Configure trunk ports with allowed VLANs and native VLAN.
- Configure default gateway and management access (SSH, not Telnet).
- Enable STP and port security features.
- Save configuration.

## Practice questions
1. **Q:** What is the purpose of an 802.1Q tag? **A:** It identifies the VLAN a frame belongs to on a trunk link.
2. **Q:** Why is STP needed? **A:** To prevent Layer 2 loops caused by redundant links from creating broadcast storms and unstable MAC tables.

## Source references
- IEEE 802.1Q — Bridges and Bridged Networks (VLAN tagging).
- IEEE 802.1D / 802.1w — Spanning Tree Protocol / Rapid STP.
- Cisco Networking Academy switching curriculum coverage (https://www.netacad.com/).
- Original educational text authored for this project.
