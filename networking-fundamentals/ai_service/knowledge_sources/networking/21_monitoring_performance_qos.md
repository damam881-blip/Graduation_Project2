# Domain 21 — Network Monitoring, Performance, and QoS

## Performance metrics
- **Bandwidth (capacity):** the maximum theoretical data rate of a link, for example 1 Gbps.
- **Throughput:** the actual rate of useful data delivered, often lower than capacity because of protocol overhead, loss, and congestion.
- **Latency:** the time for data to travel from source to destination (one-way delay) or round-trip time (RTT).
- **Jitter:** variation in packet delay; high jitter harms real-time voice and video.
- **Packet loss:** the percentage of packets that never arrive; TCP reacts by retransmitting and reducing its sending rate.
- **Bandwidth-delay product (BDP):** the amount of data that can be in flight on a path — `bandwidth × RTT`. A large BDP requires sufficiently large TCP windows or high throughput cannot be achieved.

## Monitoring protocols and telemetry
- **SNMP (Simple Network Management Protocol):** polls device MIB objects using UDP port 161 and receives traps on UDP port 162. SNMPv3 supports authentication and encryption; avoid SNMPv1/v2c community strings on untrusted networks.
- **Syslog:** sends event messages from devices to a central collector, commonly UDP/TCP port 514 (TLS commonly 6514). Syslog is used for device logs, interface events, and security audit trails.
- **NetFlow / IPFIX:** export metadata about IP flows (source/destination, ports, protocol, bytes, packets, timestamps) to a collector for traffic analysis and anomaly detection.
- **sFlow:** samples packet headers and interface counters, providing scalable traffic visibility.
- **Streaming telemetry:** devices push structured metrics continuously (for example gNMI over gRPC or vendor streaming telemetry) for near-real-time dashboards and automation.

## Metrics, logs, and traces
Modern observability uses three complementary signals:
- **Metrics:** numeric time-series measurements (interface utilization, error counters, latency, CPU, packet drops).
- **Logs:** timestamped event records (configuration changes, authentication failures, protocol adjacency resets).
- **Traces:** end-to-end request spans across services, showing where latency accumulates in distributed applications.

A **baseline** captures normal behavior (for example average and peak utilization per link) so that anomalies are visible. Dashboards and alerts should focus on symptoms that matter to users, such as increased latency or error rate, not only raw device counters. Alert thresholds should avoid false-positive fatigue and include runbooks.

## Interface counters and common bottlenecks
- Output drops / tail drops indicate congestion or insufficient queuing.
- Input errors, CRC errors, runts, and giants point to physical or duplex problems.
- High interface utilization sustained near line rate increases delay and jitter.
- Duplex mismatch can cause late collisions and very poor throughput on older Ethernet links.
- Router/switch CPU spikes may be caused by control-plane attacks, excessive routing churn, or debug logging.
- DNS, DHCP, firewall, WAN, and Wi-Fi issues can appear as "slow internet"; segment the path before blaming the ISP.

## QoS (Quality of Service)
QoS manages delay, jitter, loss, and bandwidth for different traffic classes when the network is congested. Common mechanisms:
- **Classification and marking:** identify traffic (for example by ACL, application signature, or port) and mark it using Layer 2 CoS (802.1p, 3 bits) or Layer 3 DSCP (6 bits in the IP header). **DiffServ** uses DSCP at the network edge and per-hop behaviors inside the network. Common DSCP values include EF (46, typically voice), AF41 (34, interactive video), AF31 (26), and AF21 (18); default best-effort is 0.
- **Queuing and scheduling:** priority queuing serves latency-sensitive traffic first; weighted fair queuing and class-based weighted fair queuing share bandwidth by weight. Strict priority queues must be rate-limited to avoid starving other traffic.
- **Congestion avoidance:** weighted random early detection (WRED) drops packets before queues fill completely to signal congestion to TCP.
- **Policing vs shaping:** policing drops or remarks excess traffic immediately; shaping delays (buffers) excess traffic to smooth bursts. Shaping is common on WAN egress where provider contracts limit bandwidth.

QoS is not a substitute for sufficient capacity; it decides which packets are treated better when congestion occurs. Voice requires low delay (typically well under 150 ms one-way is a common design goal), low jitter (below about 30 ms), and very low loss; interactive video has similar needs; bulk file transfers are typically assigned lower priority.

## Troubleshooting methodology with data
1. Define the user-visible symptom and scope (one user, one subnet, one application, or everyone).
2. Check the path layer by layer: physical link, MAC/ARP, IP/routing, transport ports, DNS, application.
3. Compare current metrics with baseline; check interface counters, drops, errors, and utilization.
4. Use active tests (ping, traceroute, HTTP timing) and passive telemetry (flow records, logs) together.
5. Change one variable at a time, verify the fix, and document the root cause.

## Practice questions
1. **Q:** What does the bandwidth-delay product represent? **A:** The volume of data that can be in flight on a path, equal to bandwidth multiplied by RTT.
2. **Q:** What is the difference between policing and shaping? **A:** Policing drops or remarks excess traffic; shaping buffers and delays excess traffic to smooth bursts.

## Source references
- RFC 5905 — Network Time Protocol Version 4 (https://www.rfc-editor.org/rfc/rfc5905).
- Cisco Networking Academy and vendor QoS design guidance coverage (https://www.netacad.com/).
- RFC 7011 — IP Flow Information Export (IPFIX) Protocol (https://www.rfc-editor.org/rfc/rfc7011).
- Original educational text authored for this project.
