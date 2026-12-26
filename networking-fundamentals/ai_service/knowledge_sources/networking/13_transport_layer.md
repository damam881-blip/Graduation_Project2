# Domain 13 — Transport Layer: TCP and UDP

## Transport layer role
The transport layer provides end-to-end communication between processes on hosts using **port numbers** (16-bit, 0–65535). Ports are grouped as well-known (0–1023), registered (1024–49151), and ephemeral/dynamic (typically 49152–65535 on many systems). A connection is identified by the 4-tuple: source IP, source port, destination IP, destination port.

## TCP (Transmission Control Protocol, RFC 9293)
TCP is **connection-oriented**, **reliable**, **ordered**, and **byte-stream** oriented. Each TCP segment has sequence numbers, acknowledgment numbers, flags, window size, and checksum. TCP establishes state on both ends before data transfer and gracefully closes it afterward.

### TCP three-way handshake
1. Client sends **SYN** (synchronize) with an initial sequence number (ISN).
2. Server replies **SYN-ACK** with its own ISN and acknowledgment of the client's SYN.
3. Client sends **ACK**, and the connection is established.

### TCP connection termination
Typically four steps (FIN/ACK in each direction): one side sends FIN, the other ACKs, then the other side sends FIN and the first ACKs. One side may half-close while still receiving data.

### Sequence numbers, ACKs, and retransmission
Every byte of data is numbered with a sequence number. The receiver sends **ACKs** indicating the next expected byte. If a segment is lost, the sender's retransmission timer expires (or duplicate ACKs/fast retransmit trigger) and the segment is retransmitted. TCP also reorders out-of-order segments using sequence numbers and discards duplicates.

### Reliability, flow control, congestion control
- **Reliability:** acknowledgments, retransmissions, checksums, ordering, and duplicate detection.
- **Flow control:** the receiver advertises a receive window so the sender does not overwhelm it.
- **Congestion control:** algorithms such as slow start, congestion avoidance, and fast recovery adapt sending rate to network capacity (RFC 5681 and modern algorithms like CUBIC).

## UDP (User Datagram Protocol, RFC 768)
UDP is **connectionless**, has an 8-byte header (source port, destination port, length, checksum), and provides **no built-in delivery guarantee, no acknowledgments, no automatic retransmission, and no ordering**. It is used when low overhead and low latency matter, or when the application implements its own reliability: DNS (primarily UDP 53 with TCP fallback), DHCP (67/68), TFTP (69), NTP (123), SNMP (161/162), VoIP/RTP, and online games. UDP checksum (optional in IPv4, mandatory in IPv6) detects corruption but does not recover lost data.

RFC 9868 (Transport Options for UDP) extends UDP with optional transport options in a backward-compatible way; it does not make UDP reliable or add automatic acknowledgments/retransmission.

## TCP vs UDP
| Aspect | TCP | UDP |
|---|---|---|
| Connection | Connection-oriented (handshake) | Connectionless |
| Reliability | ACKs + retransmission | None built in |
| Ordering | Preserves byte order | No ordering |
| Header size | 20 bytes minimum | 8 bytes |
| Overhead/speed | Higher overhead; not inherently slow, but extra round trips/state | Lower overhead, lower latency in many cases |
| Use cases | HTTP/HTTPS, SSH, SMTP, FTP | DNS queries, DHCP, VoIP, streaming, games |

Avoid claiming "UDP is always faster": actual performance depends on network conditions, application behavior, and loss. UDP has less protocol overhead and no handshake/retransmission delay, which suits real-time traffic tolerant of loss.

## Practice questions
1. **Q:** Does UDP guarantee delivery? **A:** No. UDP provides best-effort datagram delivery with no built-in acknowledgments or retransmission.
2. **Q:** What are the three steps of the TCP handshake? **A:** SYN, SYN-ACK, ACK.

## Source references
- RFC 9293 — Transmission Control Protocol (TCP) (https://www.rfc-editor.org/rfc/rfc9293).
- RFC 768 — User Datagram Protocol (https://www.rfc-editor.org/rfc/rfc768).
- RFC 9868 — Transport Options for UDP (https://www.rfc-editor.org/rfc/rfc9868).
- RFC 5681 — TCP Congestion Control (https://www.rfc-editor.org/rfc/rfc5681).
- Original educational text authored for this project.
