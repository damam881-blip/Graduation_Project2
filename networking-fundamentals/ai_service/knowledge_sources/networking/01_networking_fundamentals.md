# Domain 01 — Networking Fundamentals

## What is a computer network?
A **computer network** is two or more devices connected so they can exchange data and share resources. Each device is a **node** (computer, phone, server, printer, switch, router) and each connection is a **link** (copper cable, fiber, or wireless radio). Networks exist to share files and printers, reach servers and web applications, centralize data, and let users communicate.

## Network sizes: PAN, LAN, MAN, WAN
- **PAN (Personal Area Network):** very small range around one person, for example Bluetooth earbuds or a phone hotspot.
- **LAN (Local Area Network):** one room, office, home, or building; owned and managed by one organization; high speed and low latency.
- **MAN (Metropolitan Area Network):** covers a city or campus; often operated by a service provider or city authority.
- **WAN (Wide Area Network):** spans cities, countries, or the world; usually relies on service providers. The **Internet** is the largest public WAN.

## Internet vs intranet vs extranet
The **Internet** is the global public network of interconnected networks. An **intranet** is a private network containing an organization's internal resources (for example an internal HR portal). An **extranet** is a controlled extension of an intranet shared with selected partners or customers.

## Network architectures
- **Client-server:** a client requests a service and a dedicated server provides it (web server, database server, mail server). It centralizes management and scales well but needs server capacity and creates a potential single point of failure.
- **Peer-to-peer (P2P):** devices (peers) communicate directly and can both request and provide resources. It is easy to set up for small groups, but managing security and backups is harder.

## Network components and basic communication
Common components are **end devices** (hosts), **intermediate devices** (switches, routers, access points, firewalls), and **media** (cables, fiber, wireless). Basic communication requires a source, a destination, a shared medium, a message, and agreed rules called **protocols**. A sender **encapsulates** data with protocol headers, the network forwards it, and the receiver **decapsulates** it. Addressing identifies devices (IP address) and network interfaces (MAC address).

## Common misconceptions
- "The Internet and the web are the same." The web (HTTP/HTTPS) is one service that runs over the Internet.
- "A LAN must be wired." Wi-Fi LANs are still LANs.
- "A server is only hardware." A server is a role: any device running software that provides a service can act as a server.

## Practice questions
1. **Q:** What is the difference between a LAN and a WAN? **A:** A LAN covers a small local area managed by one organization; a WAN spans large geographic areas and usually uses service provider links.
2. **Q:** Name one advantage and one disadvantage of peer-to-peer. **A:** Advantage: no dedicated server is required; disadvantage: security and consistent availability are harder to manage.

## Source references
- Cisco Networking Academy, Networking Basics / IT Essentials curriculum coverage (https://www.netacad.com/).
- Microsoft Learn, Windows networking fundamentals (https://learn.microsoft.com/).
- Original educational text authored for this project.
