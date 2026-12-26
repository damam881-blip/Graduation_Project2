# Domain 18 — Network Troubleshooting

## Systematic methodology
Use a repeatable approach:
1. **Identify** the problem and its symptoms; gather information from the user.
2. **Establish a theory** of probable cause (start with the simplest/most likely).
3. **Test the theory** with targeted commands or checks.
4. **Plan of action** and implement the fix.
5. **Verify** full functionality and, where appropriate, document the change.

Alternative approaches: **bottom-up** (physical → application), **top-down** (application → physical), or **divide-and-conquer** (start at a middle layer). Always change one variable at a time and record results.

## Command reference (Windows vs Linux/macOS)

### ping
- Purpose: test reachability and round-trip time using ICMP echo.
- Windows: `ping 8.8.8.8`, `ping example.com`, `ping -t 192.168.1.1` (continuous).
- Linux/macOS: `ping -c 4 8.8.8.8`, `ping example.com`.
- Output: replies with TTL and time; "Destination Host Unreachable" or timeouts indicate a path/ARP/firewall issue. Ping success to gateway but not Internet suggests upstream/DNS/routing issue.

### traceroute / tracert
- Purpose: show the router path and where delays/loss occur.
- Windows: `tracert example.com`.
- Linux/macOS: `traceroute example.com` (or `tracepath`).
- Output: hop list with times; `* * *` hops may be filtered/ICMP-limited, not necessarily broken.

### ipconfig / ifconfig / ip
- Windows: `ipconfig`, `ipconfig /all`, `ipconfig /release`, `ipconfig /renew`, `ipconfig /flushdns`.
- Linux: `ip addr show`, `ip link show`, `ip route show`, `ip neigh show`.
- macOS: `ifconfig`, `netstat -rn` (older), `route -n get default`.
- Interpret: verify IP, mask/prefix, default gateway, link state, and errors.

### arp
- Windows: `arp -a`.
- Linux: `ip neigh show` (or `arp -n` with net-tools).
- Shows IP-to-MAC mapping; missing/incomplete entries can indicate Layer 2 reachability problems.

### nslookup / dig
- Windows/Linux/macOS: `nslookup example.com`, `nslookup example.com 8.8.8.8`.
- Linux/macOS: `dig example.com`, `dig @8.8.8.8 example.com +short`.
- Interpret: NXDOMAIN = name does not exist; SERVFAIL = resolver/server failure; timeout = DNS reachability/firewall issue.

### netstat / ss
- Windows: `netstat -ano`, `netstat -an | findstr :443`.
- Linux: `ss -tulpn`, `ss -tn state established`.
- Shows listening ports and active connections; map PIDs to processes.

## Ad-hoc diagnostics by symptom
- **DNS issue:** ping IP works but name fails → check DNS server config, `nslookup`, flush DNS cache, test alternate resolver.
- **DHCP issue:** APIPA `169.254.x.x` → check physical link, switch port, DHCP service/scope/relay, renew lease.
- **Routing problem:** gateway reachable but remote network unreachable → check routing table/default route, traceroute, ACLs.
- **Cable/interface failure:** no link light or interface down → swap cable/port, check speed/duplex, inspect error counters.
- **Wi-Fi problem:** weak signal, channel interference, authentication failures, AP capacity.
- **IP conflict:** intermittent connectivity, duplicate address detected, check `arp -a` and DHCP leases.
- **APIPA diagnosis:** see DHCP issue above.

## Practice questions
1. **Q:** Which command shows the path packets take to a destination? **A:** `traceroute` on Linux/macOS or `tracert` on Windows.
2. **Q:** Ping to the gateway works but `ping example.com` fails with "unknown host". What is the likely issue? **A:** DNS resolution or DNS server configuration.

## Source references
- Microsoft Learn, Windows networking commands (https://learn.microsoft.com/).
- Linux man pages ip(8), ss(8), ip-neighbour(8), dig(1) and DNS documentation (https://www.kernel.org/doc/man-pages/).
- Original educational text authored for this project.
