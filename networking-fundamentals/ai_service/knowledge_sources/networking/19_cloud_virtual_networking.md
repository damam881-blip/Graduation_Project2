# Domain 19 — Cloud and Virtual Networking

## Virtualization and hypervisors
**Virtualization** lets one physical host run multiple isolated virtual machines (VMs). A **hypervisor** creates and manages VMs: a Type 1 hypervisor runs directly on hardware (common in data centers), while a Type 2 hypervisor runs on top of a host operating system (common on desktops). Each VM has virtual CPU, memory, disk, and one or more **virtual NICs (vNICs)** connected to a **virtual switch** on the host.

**Containers** package an application and its dependencies and share the host operating system kernel. Containers are lighter and start faster than VMs but provide process-level isolation rather than full hardware virtualization; they still use virtual network interfaces, bridges, and overlay networks to communicate.

## Cloud service and deployment models
NIST SP 800-145 defines:
- **IaaS (Infrastructure as a Service):** provider supplies compute, storage, and networking; the customer manages operating systems, applications, and much of the network configuration inside the cloud.
- **PaaS (Platform as a Service):** provider manages the runtime and platform; the customer deploys applications and data.
- **SaaS (Software as a Service):** provider delivers a complete application; the customer mainly manages users and data.
- **Deployment models:** public cloud, private cloud, community cloud, and hybrid cloud.

In a **shared responsibility model**, the provider is responsible for the cloud infrastructure (physical facilities, hardware, hypervisor), while the customer remains responsible for what they put in the cloud (identity and access, data, configurations, and workload security). The exact split depends on the service model.

## Virtual networks, subnets, and routing
A cloud **virtual network** (for example an AWS VPC, Azure Virtual Network, or Google Cloud VPC) is a logically isolated network defined in software. It has an address range (CIDR), one or more **subnets**, route tables, and gateways. Subnets can be public (with a route to an internet gateway) or private (no direct inbound internet path). Cloud route tables choose the next hop for traffic leaving a subnet, similar to on-premises routing.

**Network Address Translation (NAT) gateways** allow private-subnet workloads to initiate outbound internet connections without exposing them to unsolicited inbound connections. **Internet gateways** connect a public subnet to the internet. **VPC peering**, transit gateways, and private links connect virtual networks to each other or to on-premises networks.

## Cloud security controls
- **Security groups / network ACLs:** stateful or stateless packet filters attached to network interfaces or subnets. Security groups are commonly stateful and default-deny inbound; network ACLs are stateless and evaluated in order.
- **Identity and access management (IAM):** controls who can create, change, or read cloud resources; least privilege and MFA are essential.
- **Private endpoints / PrivateLink:** expose services privately without routing traffic over the public internet.
- **Encryption in transit:** TLS for application traffic, IPsec for site-to-site tunnels, and provider-native encryption for private links.
- **Logging and flow logs:** record network traffic metadata for auditing and incident response.

## Load balancing and high availability
A **load balancer** distributes incoming traffic across multiple healthy backends using algorithms such as round robin, least connections, or hashing. Layer 4 load balancers forward TCP/UDP flows; Layer 7 load balancers understand HTTP and can route by path, host, or header. Health checks remove failed backends from rotation. High availability uses multiple **availability zones** and regions, replicated data, and automatic failover so that one zone failure does not take the whole service down.

## Hybrid connectivity and DNS
Hybrid clouds connect on-premises networks to cloud networks using **site-to-site VPNs** (IPsec over the internet) or **dedicated private circuits**. Both require correct routing (no overlapping address ranges) and consistent DNS. Cloud DNS services host public and private zones; private hosted zones resolve names only inside associated virtual networks. Common hybrid problems are overlapping CIDR ranges, missing routes, asymmetric paths, firewall rules, and split-horizon DNS.

## Cloud troubleshooting checklist
1. Verify subnet CIDR, route table entries, and gateway/NAT attachments.
2. Check security group and network ACL rules in both directions.
3. Confirm DNS resolution from the workload and public/private zone associations.
4. Test health checks and backend registration behind load balancers.
5. Inspect flow logs, VPC reachability tools, and provider status events.

## Practice questions
1. **Q:** What is the main difference between a VM and a container? **A:** A VM runs its own guest OS on virtualized hardware; a container shares the host kernel and isolates the application process.
2. **Q:** Why does a private subnet need a NAT gateway for outbound internet access? **A:** NAT translates the workload's private address to a routable address while preventing unsolicited inbound connections.

## Source references
- NIST SP 800-145 — The NIST Definition of Cloud Computing (https://csrc.nist.gov/pubs/sp/800/145/final).
- Microsoft Learn, Azure virtual network concepts (https://learn.microsoft.com/azure/virtual-network/virtual-networks-overview).
- RFC 3022 — Traditional IP Network Address Translator (https://www.rfc-editor.org/rfc/rfc3022).
- Original educational text authored for this project.
