# Domain 17 — Network Security

## Firewalls
A **firewall** enforces a traffic policy between networks:
- **Packet-filtering / stateless:** checks headers (source/destination IP, port, protocol).
- **Stateful:** tracks connection state and permits return traffic for established connections.
- **Next-generation (NGFW):** adds application identification, intrusion prevention, and TLS inspection where appropriate.
Default-deny policies are safer than default-allow. Place firewalls at network boundaries and between security zones (segmentation).

## IDS and IPS
- **IDS (Intrusion Detection System):** monitors traffic (network IDS) or host activity (HIDS), detects suspicious patterns/anomalies, and alerts; it is passive and does not block traffic.
- **IPS (Intrusion Prevention System):** sits inline and can block or drop malicious traffic in addition to detecting it.
Signature-based detection matches known patterns; anomaly-based detection flags deviations from a baseline. Both have false positives and require tuning.

## Authentication, authorization, and accounting
**Authentication** verifies identity (passwords, certificates, biometrics, MFA). **Authorization** determines what an authenticated identity may do (roles, ACLs). **Accounting** logs activity. **AAA** protocols include RADIUS (UDP 1812/1813) and TACACS+ (TCP 49). Principle of least privilege and multi-factor authentication are core practices.

## Encryption and TLS
Encryption protects confidentiality in transit. **TLS 1.3 (current specification RFC 9846, published July 2026, obsoletes RFC 8446)** provides:
- **Confidentiality** via AEAD ciphers (e.g. AES-GCM, ChaCha20-Poly1305).
- **Integrity** via authenticated encryption.
- **Authentication** of the server via X.509 certificates (optionally mutual/client authentication).
- **Forward secrecy** via ephemeral key exchange (ECDHE/DHE).
- A 1-RTT handshake (and 0-RTT resumption with caveats). Static RSA key exchange and older ciphers were removed from TLS 1.3.

## Segmentation
Dividing a network into zones/VLANs/subnets (users, servers, guest Wi-Fi, management) limits lateral movement after a compromise. Segment with VLANs, ACLs, firewalls, and zero-trust principles.

## Common network threats
- **Eavesdropping/sniffing:** capturing unencrypted traffic.
- **Man-in-the-middle (MITM):** intercepting/altering traffic (ARP spoofing, rogue AP, DNS spoofing).
- **DoS/DDoS:** overwhelming services or links.
- **Spoofing:** forging source addresses, MAC, or DNS responses.
- **Phishing and social engineering:** tricking users into revealing credentials.
- **Malware and ransomware:** malicious software spreading over the network.
- **Unauthorized access:** weak credentials, exposed management interfaces.

## Secure networking practices
- Use strong authentication (MFA) and least privilege.
- Patch systems and network devices; disable unused services.
- Segment networks and apply default-deny firewall rules.
- Encrypt management and data traffic (SSH, HTTPS, TLS, VPN).
- Monitor logs, centralize logging, segment management plane.
- Back up and test restore; train users against phishing.
- Keep educational/defensive context; do not use these techniques against systems without authorization.

## Practice questions
1. **Q:** What is the difference between an IDS and an IPS? **A:** An IDS detects and alerts (passive); an IPS can also block/deny traffic inline.
2. **Q:** Name three security goals provided by TLS 1.3. **A:** Confidentiality, integrity, and authentication (plus forward secrecy).

## Source references
- RFC 9846 — The Transport Layer Security (TLS) Protocol Version 1.3 (https://www.rfc-editor.org/rfc/rfc9846); obsoletes RFC 8446.
- NIST Cybersecurity Framework and SP 800 series (https://www.nist.gov/cyberframework).
- CISA, network security resources (https://www.cisa.gov/).
- Original educational text authored for this project.
