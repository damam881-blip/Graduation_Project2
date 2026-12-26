# Domain 20 — Network Automation and Programmability

## Why automate networks?
Manual configuration through a command-line interface does not scale to hundreds of devices and is prone to typos and drift. **Network automation** uses software to configure, validate, and operate network devices consistently. Benefits include faster changes, repeatable configuration, fewer human errors, consistent compliance, and auditability. Automation does not replace networking knowledge: engineers must understand protocols, failure modes, and rollback plans.

## Control plane, data plane, and management plane
- **Data plane:** forwards packets or frames (for example switching and routing lookups, ACL enforcement).
- **Control plane:** builds the forwarding state by running routing protocols (OSPF, BGP), ARP/ND, and other control protocols.
- **Management plane:** configures, monitors, and manages devices (SSH, NETCONF/RESTCONF, SNMP, APIs).

**Software-Defined Networking (SDN)** centralizes control logic in a controller that programs the data plane through southbound interfaces, while applications use northbound APIs. The control and data planes remain logically separate even when implemented on the same hardware. Examples include data-center overlay controllers and WAN controllers. SDN is an architectural approach, not a single protocol.

## Network APIs and data models
- **REST APIs:** use HTTP methods (GET, POST, PUT, PATCH, DELETE), JSON or XML payloads, status codes, and authentication (API keys, OAuth 2.0, mTLS). They are common on controllers and cloud platforms.
- **NETCONF (RFC 6241):** an XML-based protocol for configuring and retrieving device state, usually over SSH on TCP port 830. It uses operations such as `<get-config>`, `<edit-config>`, `<commit>`, and `<validate>`.
- **YANG (RFC 7950):** a data modeling language that defines the structure and constraints of configuration and state data used by NETCONF and RESTCONF.
- **RESTCONF (RFC 8040):** a RESTful HTTP interface to YANG-modeled data, typically using JSON encoding.

**Idempotency** means applying the same automation twice produces the same result without unintended changes. Configuration management tools such as Ansible, Puppet, Chef, and Salt are designed around desired-state and idempotent operations; procedural scripts must add their own checks.

## Configuration management and infrastructure as code
**Infrastructure as Code (IaC)** keeps network and cloud configuration in version-controlled files. A typical workflow is: edit a declarative definition, run validation and linting, preview changes (for example a dry run or plan), deploy through CI/CD after review, and verify with automated tests. A **source of truth** (such as a Git repository or IP Address Management system) records intended state. **GitOps** uses Git as the single source of truth and continuously reconciles deployed state with the repository.

Automation building blocks include:
- **Templates** (for example Jinja2) to generate device configuration from structured data.
- **Structured data formats** such as YAML and JSON for inventories, variables, and intended state.
- **Configuration drift detection** comparing running state against the source of truth.
- **Secrets management** so credentials and keys are never stored in plain text in Git.

## Python and network automation libraries
Python is widely used for network automation. Common HTTP libraries include `requests` and `httpx`; HTTP client libraries and SDKs call controller or cloud APIs. `Netmiko` and `Paramiko` are commonly used for SSH-based device interaction when no API exists. NAPALM and Nornir provide abstractions for multi-vendor automation. Automation scripts should use timeouts, retries with backoff for transient failures, structured logging, and explicit error handling; they should never blindly retry non-idempotent changes.

## Safe automation practices
1. **Inventory and credentials:** maintain an accurate device inventory and use a secrets vault.
2. **Least privilege:** automation accounts get only the permissions required.
3. **Test before production:** validate syntax, test in a lab or canary subset, and use a maintenance window when needed.
4. **Backups and rollback:** capture running configuration and have an automated rollback path.
5. **Post-change verification:** check interfaces, routing adjacencies, reachability, and logs after deployment.
6. **Audit trail:** log who changed what, when, and from which pipeline.

## Practice questions
1. **Q:** What is idempotency in network automation? **A:** Running the same operation repeatedly leaves the system in the same desired state without making duplicate or unintended changes.
2. **Q:** Which protocol and port does NETCONF typically use? **A:** NETCONF runs over SSH on TCP port 830.

## Source references
- RFC 6241 — Network Configuration Protocol (NETCONF) (https://www.rfc-editor.org/rfc/rfc6241).
- RFC 7950 — The YANG 1.1 Data Modeling Language (https://www.rfc-editor.org/rfc/rfc7950).
- RFC 8040 — RESTCONF Protocol (https://www.rfc-editor.org/rfc/rfc8040).
- Original educational text authored for this project.
