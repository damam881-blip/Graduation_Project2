# Domain 02 — Network Topologies

## What is a topology?
A **network topology** is the arrangement of nodes and links. **Physical topology** describes how devices are cabled; **logical topology** describes how data flows between them.

## Bus topology
All nodes connect to one shared backbone cable. It is simple and inexpensive for a small number of nodes, but a break in the backbone affects the whole network, and performance degrades as more devices share the medium (collisions in classic Ethernet). Bus topologies are largely historical in modern LANs.

## Star topology
Every node connects to a central device, usually a **switch**. It is easy to manage and troubleshoot, and a failing cable or host does not isolate the others. The central switch is a single point of failure for the LAN, although redundant designs exist. Most home and office Ethernet LANs are star topologies.

## Ring topology
Each node connects to two neighbors forming a closed loop, and data typically travels in one direction. A single break can stop the ring unless a dual ring or recovery mechanism exists. Examples include older Token Ring and FDDI networks; modern **ring topologies in provider backbones** are often dual-ring for resilience.

## Mesh topology
Every node connects to every other node in a **full mesh**, or several redundant links provide backup paths in a **partial mesh**. Mesh designs offer high redundancy and multiple paths but cost more in cabling and configuration. The Internet's core routers are interconnected in a mesh-like structure.

## Hybrid and point-to-point
- **Hybrid topology:** combines two or more topologies, for example star networks joined by mesh links.
- **Point-to-point topology:** a direct dedicated link between exactly two nodes; simple and predictable.

## Failure scenarios
- Bus: backbone break fails the whole segment.
- Star: central switch failure disconnects all attached nodes (unless redundant).
- Ring: single link break disrupts a single ring.
- Mesh: multiple paths reroute traffic if one link fails.

## Practice questions
1. **Q:** Which topology is most common in modern Ethernet LANs? **A:** Star topology with a central switch.
2. **Q:** Why is a full mesh expensive? **A:** Every node needs a link to every other node, so the number of links grows rapidly and configuration/management effort increases.

## Source references
- Cisco Networking Academy networking curriculum coverage (https://www.netacad.com/).
- Original educational text authored for this project.
