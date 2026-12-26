# Domain 14 — Application Layer Protocols

## HTTP and HTTPS
**HTTP (Hypertext Transfer Protocol)** is a request/response application protocol for transferring resources (HTML, images, APIs). It is stateless: each request is independent unless state is carried by cookies, tokens, or sessions. **RFC 9110** defines HTTP semantics (methods such as GET, POST, PUT, DELETE; status codes such as 200, 404, 500; headers) shared across HTTP versions. Wire details differ: HTTP/1.1 is **RFC 9112** (text-based, persistent connections, pipelining limited), HTTP/2 is **RFC 9113** (binary framing, multiplexing over TCP), and HTTP/3 is **RFC 9114** (runs over QUIC/UDP). Default ports: HTTP 80, HTTPS 443. **HTTPS** is HTTP over TLS, providing confidentiality, integrity, and server authentication.

## FTP and SFTP
- **FTP (File Transfer Protocol)** uses TCP port **21** for control and TCP port **20** (active mode) or a negotiated port (passive mode) for data. It sends credentials and data in plaintext; prefer SFTP/FTPS.
- **SFTP (SSH File Transfer Protocol)** runs over SSH on TCP port **22** and encrypts both authentication and data. Despite the name, SFTP is not FTP over TLS (that is FTPS).

## SSH
**SSH (Secure Shell)** provides encrypted remote login, command execution, and tunneling over TCP port **22**. It replaces insecure Telnet (TCP 23), which sends everything in plaintext. Key-based authentication is preferred over passwords.

## Email protocols
- **SMTP (Simple Mail Transfer Protocol):** sends mail and relays between servers; TCP port **25** (server relay), **587** (submission with STARTTLS), **465** (implicit TLS). RFC 5321.
- **POP3 (Post Office Protocol v3):** downloads mail to one device and often deletes it from the server; TCP port **110** (plain), **995** (TLS). RFC 1939.
- **IMAP (Internet Message Access Protocol):** keeps mail on the server and synchronizes across devices; TCP port **143** (plain), **993** (TLS). RFC 3501.

## DNS
**DNS (Domain Name System)** maps domain names to IP addresses and other records. It mainly uses **UDP port 53** for ordinary queries and **TCP port 53** for large responses (historically >512 bytes without EDNS0), zone transfers, and when required. DNS supports both UDP and TCP; newer DNS privacy transports include DoT (TCP 853) and DoH (HTTPS 443). RFC 1034/1035, RFC 7766, RFC 9210.

## DHCP
**DHCP (Dynamic Host Configuration Protocol, RFC 2131)** automatically provides IP address, subnet mask, default gateway, DNS servers, and other options to clients. Server uses **UDP port 67**, client **UDP port 68**. It uses the DORA exchange (Discover, Offer, Request, Acknowledge) and leases addresses with a duration.

## NTP and SNMP
- **NTP (Network Time Protocol, RFC 5905):** synchronizes clocks; **UDP port 123**.
- **SNMP (Simple Network Management Protocol):** monitors and manages network devices; agent **UDP port 161**, traps **UDP port 162**. SNMPv3 adds authentication and encryption; v1/v2c use community strings in plaintext and should be avoided.

## Practice questions
1. **Q:** Which ports does DNS use? **A:** UDP 53 for most queries and TCP 53 for large responses, zone transfers, and other cases.
2. **Q:** What is the difference between POP3 and IMAP? **A:** POP3 downloads mail and typically removes it from the server; IMAP keeps and synchronizes mail on the server across devices.

## Source references
- RFC 9110 — HTTP Semantics (https://www.rfc-editor.org/rfc/rfc9110).
- RFC 9112 — HTTP/1.1 (https://www.rfc-editor.org/rfc/rfc9112), RFC 9113 — HTTP/2 (https://www.rfc-editor.org/rfc/rfc9113), RFC 9114 — HTTP/3 (https://www.rfc-editor.org/rfc/rfc9114).
- RFC 5321 — SMTP (https://www.rfc-editor.org/rfc/rfc5321), RFC 1939 — POP3 (https://www.rfc-editor.org/rfc/rfc1939), RFC 3501 — IMAP (https://www.rfc-editor.org/rfc/rfc3501).
- RFC 2131 — DHCP (https://www.rfc-editor.org/rfc/rfc2131).
- RFC 5905 — NTP (https://www.rfc-editor.org/rfc/rfc5905).
- Original educational text authored for this project.
