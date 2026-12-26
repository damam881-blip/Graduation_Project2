# Domain 11 — Routing

## Purpose of routing
Routing is the process of choosing a path for packets between different IP networks. A router receives a packet on one interface, checks the destination IP address against its **routing table**, and forwards the packet out the appropriate next-hop interface.

## Packet forwarding and routing tables
Each routing table entry typically contains destination network/prefix, next hop or outgoing interface, metric, and administrative distance (preference). A router looks for the **longest prefix match** (most specific route) among matching entries. If no specific route matches, the **default route** `0.0.0.0/0` (or `::/0`) is used; if none exists, the packet is dropped and often an ICMP unreachable message is returned.

## Static vs dynamic routing
- **Static routing:** routes configured manually. Simple, predictable, secure, but does not automatically adapt to failures or topology changes. Good for stub networks and default routes.
- **Dynamic routing:** routers exchange route information via protocols and recalculate paths when topology changes.

## Metrics and next hop
A **metric** is the cost a routing protocol uses to compare paths (hop count, bandwidth, delay, cost). The **next hop** is the neighboring router IP to which the packet should be sent for a particular destination.

## RIP, OSPF, BGP
- **RIP:** distance-vector interior gateway protocol using hop count (maximum 15 hops). Simple, small networks, slow convergence.
- **OSPF (RFC 2328 for OSPFv2):** link-state interior gateway protocol using Dijkstra's shortest-path-first algorithm and link cost. Runs directly over IP protocol 89 (not TCP/UDP). Supports hierarchical areas (area 0 backbone). Fast convergence, common in enterprise networks.
- **BGP (RFC 4271):** path-vector exterior gateway protocol used between autonomous systems on the Internet. Runs over **TCP port 179**. Its decision process uses path attributes such as AS-path, local preference, and MED.

## Routing troubleshooting
- Check the routing table (`route print` on Windows, `ip route` on Linux) for the expected destination and default route.
- Use `traceroute`/`tracert` to see where packets stop or loop.
- Verify interface status, IP addressing, and next-hop reachability (`ping` the gateway).
- Check for asymmetric routes, missing default routes, or routing loops.
- Confirm that dynamic routing adjacencies are established.

## Practice questions
1. **Q:** How does a router choose between two matching routes? **A:** It uses the longest prefix match; if tied, it uses administrative distance/metric.
2. **Q:** Which transport protocol and port does BGP use? **A:** TCP port 179.

## Source references
- RFC 2328 — OSPF Version 2 (https://www.rfc-editor.org/rfc/rfc2328).
- RFC 4271 — A Border Gateway Protocol 4 (BGP-4) (https://www.rfc-editor.org/rfc/rfc4271).
- RFC 2453 — RIP Version 2 (https://www.rfc-editor.org/rfc/rfc2453).
- Original educational text authored for this project.
