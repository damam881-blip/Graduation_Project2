# Domain 09 — Subnetting

## Binary, decimal, and CIDR basics
Each IPv4 octet is 8 bits with place values 128, 64, 32, 16, 8, 4, 2, 1. A prefix length `/n` means the first `n` bits are the network portion. Subnet mask for `/24` is `255.255.255.0`; `/25` is `255.255.255.128`; `/26` is `255.255.255.192`; `/27` is `255.255.255.224`; `/30` is `255.255.255.252`. **CIDR** provides a compact way to write the prefix, e.g. `192.168.1.0/26`.

## Formulas
- Total addresses in a subnet: `2^(32 - prefix)`.
- Usable host addresses: total minus 2 for the network address and broadcast address (for prefixes shorter than /31).
- Block size in the last octet: `256 - last octet of mask`.
- Number of subnets when borrowing bits: `2^(borrowed bits)`.

## Verified worked examples
- **/24** — mask `255.255.255.0`, block size 256, total 256 addresses, **254 usable hosts**. Example `192.168.1.0/24`: network `192.168.1.0`, broadcast `192.168.1.255`, usable `192.168.1.1`–`192.168.1.254`.
- **/25** — mask `255.255.255.128`, block size 128, total 128 addresses, **126 usable hosts**. Example `192.168.1.0/25`: network `.0`, broadcast `.127`, usable `.1`–`.126`. Second subnet `192.168.1.128/25`: network `.128`, broadcast `.255`, usable `.129`–`.254`.
- **/26** — mask `255.255.255.192`, block size 64, total 64 addresses, **62 usable hosts**. Example `192.168.1.0/26`: network `.0`, broadcast `.63`, usable `.1`–`.62`.
- **/27** — mask `255.255.255.224`, block size 32, total 32 addresses, **30 usable hosts**. Example `192.168.1.0/27`: network `.0`, broadcast `.31`, usable `.1`–`.30`.
- **/30** — mask `255.255.255.252`, block size 4, total 4 addresses, **2 usable hosts**. Example `192.168.1.0/30`: network `.0`, broadcast `.3`, usable `.1`–`.2`. Commonly used for point-to-point links.

## Finding the subnet for an address
Example: `192.168.1.70/26`. Block size 64. Subnets start at multiples of 64: `.0`, `.64`, `.128`, `.192`. So `192.168.1.70/26` is in subnet `192.168.1.64/26`; network `.64`, broadcast `.127`, usable `.65`–`.126`.

## VLSM (Variable Length Subnet Masking)
VLSM allows different prefix lengths within the same address block by allocating subnets from largest host requirement to smallest. Example: divide `192.168.1.0/24` for needs of 100, 50, 20, and 2 hosts:
- 100 hosts needs `/25` (126 usable) → `192.168.1.0/25`.
- 50 hosts needs `/26` (62 usable) → `192.168.1.128/26`.
- 20 hosts needs `/27` (30 usable) → `192.168.1.192/27`.
- 2 hosts needs `/30` (2 usable) → `192.168.1.224/30`.
Remaining space: `192.168.1.228`–`.255`.

## Practice questions
1. **Q:** How many usable hosts are in a /27? **A:** 30.
2. **Q:** What is the broadcast address of `10.0.0.0/26`? **A:** `10.0.0.63`.

## Source references
- RFC 4632 — Classless Inter-domain Routing (CIDR) (https://www.rfc-editor.org/rfc/rfc4632).
- Cisco Networking Academy subnetting curriculum coverage (https://www.netacad.com/).
- Original educational text authored for this project; calculations verified independently.
