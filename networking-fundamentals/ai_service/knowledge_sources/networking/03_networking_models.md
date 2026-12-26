# Domain 03 — Networking Models

## Why layered models?
Layering splits a complex communication problem into manageable responsibilities. Each layer provides services to the layer above and uses services from the layer below. This lets vendors mix protocols and hardware safely.

## The OSI seven-layer model (ISO/IEC 7498-1)
From bottom to top:
1. **Physical layer (Layer 1):** bits, cables, connectors, electrical/optical/radio signals, pinouts, and transmission timing.
2. **Data Link layer (Layer 2):** frames, MAC addressing, error detection (FCS), framing, and media access control. Devices: switches.
3. **Network layer (Layer 3):** logical addressing (IP) and routing between networks. Devices: routers.
4. **Transport layer (Layer 4):** end-to-end delivery, segmentation, ports, reliability (TCP) or connectionless delivery (UDP), flow and congestion control.
5. **Session layer (Layer 5):** establishing, managing, and terminating sessions/dialogues between applications.
6. **Presentation layer (Layer 6):** data representation, encoding, compression, and encryption formats.
7. **Application layer (Layer 7):** network services used by applications, for example HTTP, DNS, SMTP, and DHCP.

## The TCP/IP model
The practical TCP/IP model has four layers: **Network Access (Link)**, **Internet**, **Transport**, and **Application**. The Application layer combines OSI Application, Presentation, and Session concerns. TCP/IP is the model actually used by the Internet, but OSI terminology is widely used in teaching, standards, and troubleshooting.

## Encapsulation and decapsulation
As data moves down the stack, each layer adds its header (and sometimes a trailer):
- Application data.
- **Segment** (TCP) or **datagram** (UDP) at the transport layer.
- **Packet** at the network layer (IP header).
- **Frame** at the data link layer (Ethernet/MAC header and FCS trailer).
- **Bits** at the physical layer.

The receiver reverses this process. **Decapsulation** removes each header as the frame/packet/segment is processed. A PDU (protocol data unit) is named for the layer being described.

## OSI vs TCP/IP
OSI has seven theoretical layers and is a reference model; TCP/IP has four practical layers and includes concrete protocols. OSI is not obsolete as a teaching and diagnostic vocabulary: saying "Layer 3 problem" is still clear.

## Practice questions
1. **Q:** Which layer is responsible for IP routing? **A:** The Network layer (Layer 3).
2. **Q:** What is the PDU at the Data Link layer called? **A:** A frame.

## Source references
- ISO/IEC 7498-1, Information processing systems — Open Systems Interconnection — Basic Reference Model.
- RFC 1122 — Requirements for Internet Hosts — Communication Layers (https://www.rfc-editor.org/rfc/rfc1122).
- Original educational text authored for this project.
