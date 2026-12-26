# Domain 22 — IoT, Edge, and Modern Converged Networks

## Internet of Things (IoT) basics
The **Internet of Things** connects physical devices embedded with sensors, actuators, and network interfaces so they can collect and exchange data. Typical IoT components include **constrained devices** (limited CPU, memory, and battery), **gateways** that aggregate and translate protocols, **edge** processing, and cloud platforms for storage and analytics.

Constraints shape protocol choices: low-power devices may use small frames, long sleep intervals, and low data rates. The network must provide secure onboarding, authentication, firmware update delivery, and lifecycle management.

## IoT protocols
- **MQTT:** a lightweight publish/subscribe messaging protocol. Clients connect to a **broker** and publish messages to **topics**; subscribers receive messages for topics they subscribe to. Common ports are TCP 1883 (plaintext) and TCP 8883 (TLS). MQTT is widely used for telemetry because it is efficient over constrained links.
- **CoAP (Constrained Application Protocol, RFC 7252):** a REST-like request/response protocol over UDP for constrained devices and networks. It supports methods such as GET, POST, PUT, and DELETE and includes a simple message layer with confirmable messages.
- **6LoWPAN (RFC 4944):** adaptation layer that carries IPv6 packets over low-power IEEE 802.15.4 links using header compression and fragmentation.
- **Zigbee and Thread:** low-power mesh networking technologies commonly used in smart-home and building automation; Thread uses IPv6 and 6LoWPAN and is designed for IoT mesh networks.
- **LoRaWAN:** low-power, long-range wide-area wireless for sensors; it trades data rate for range and battery life and uses gateway backhaul to a network server.

## Edge and fog computing
**Edge computing** processes data close to where it is generated rather than sending everything to a distant cloud data center. Benefits include lower latency, reduced WAN bandwidth use, local operation during cloud outages, and keeping sensitive data on site. An edge gateway may run protocol translation (for example MQTT to HTTPS), local filtering, caching, and lightweight analytics. Edge devices still need secure boot, signed updates, monitoring, and physical security.

## IT/OT convergence and industrial networks
Operational technology (OT) controls physical processes in factories, utilities, and transport; IT manages enterprise data systems. **IT/OT convergence** connects these environments for analytics and automation, which expands the attack surface. Common protections include segmented **zones and conduits** (for example the Purdue model), unidirectional gateways or firewalls between levels, strict change control, and monitoring for unusual industrial protocol traffic. Legacy industrial protocols such as Modbus and PROFINET often lacked strong security and must be protected by network segmentation rather than exposed directly.

## SD-WAN and modern WAN
**SD-WAN (Software-Defined Wide Area Network)** centrally manages and automates WAN connectivity across multiple links (MPLS, broadband, LTE/5G). It can steer application traffic by policy, use IPsec tunnels, improve availability through multiple paths, and simplify branch provisioning. It does not remove the need for underlay connectivity and routing design; certificate management, tunnel security, and consistent policy across sites remain critical.

## 5G and wireless convergence
5G networks target enhanced mobile broadband, ultra-reliable low-latency communication (URLLC), and massive machine-type communication (mMTC). Network slicing logically partitions network resources for different service requirements. Fixed wireless access and private 5G can provide connectivity where cabling is impractical. Security still depends on mutual authentication, encryption, and segmented access; a new radio technology does not automatically make applications secure.

## Securing IoT deployments
1. Inventory every device and track firmware and end-of-support status.
2. Put IoT devices on a dedicated VLAN/SSID/subnet with least-privilege firewall rules.
3. Change default credentials, disable unused services, and use unique credentials or certificates per device.
4. Encrypt management and telemetry traffic (TLS, MQTT over TLS, VPNs where appropriate).
5. Automate signed firmware updates and monitor device behavior for anomalies.
6. Plan for device failure and offline operation; do not depend on a single cloud link for safety-critical functions.

## Practice questions
1. **Q:** What is the role of an MQTT broker? **A:** It receives published messages from clients and delivers them to clients subscribed to matching topics.
2. **Q:** Why is network segmentation important for IoT devices? **A:** It limits lateral movement if a weakly secured device is compromised and separates IoT traffic from critical systems.

## Source references
- RFC 7252 — The Constrained Application Protocol (CoAP) (https://www.rfc-editor.org/rfc/rfc7252).
- RFC 4944 — Transmission of IPv6 Packets over IEEE 802.15.4 Networks (https://www.rfc-editor.org/rfc/rfc4944).
- NISTIR 8259 — Foundational Cybersecurity Activities for IoT Device Manufacturers (https://csrc.nist.gov/pubs/ir/8259/final).
- CISA, Internet of Things security resources (https://www.cisa.gov/).
- Original educational text authored for this project.
