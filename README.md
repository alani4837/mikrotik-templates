# MikroTik Scripts Repository

RouterOS templates and scripts for common network setups: basic configurations, security, VPN, monitoring and backups.

- **RouterOS version:** 7.20 or later. The syntax follows the manual for the 7.24 long-term and 7.25 stable versions. RouterOS v6 is not supported.
- **These are templates.** Every file has values in `<BRACKETS>` that you must replace. Test on a spare router or a free [CHR](https://mikrotik.com/download) virtual machine before you use them on a real network.

## Repository Structure

```
mikrotik-templates/
├── BasicConfigurations/          Start here: one complete configuration per router
│   ├── base-config.rsc           Simple router with one local network
│   ├── soho-config.rsc           Small office: staff and guest networks, WiFi
│   ├── enterprise-branch.rsc     Branch office: two lines, VLANs, OSPF, BGP, IPsec
│   ├── isp-cpe.rsc               Customer router managed by a provider
│   └── wisp-config.rsc           Wireless provider tower (Nv2)
├── SecurityScripts/              Add-ons for a router that already works
│   ├── firewall-template.rsc     Flood and SSH protection, DMZ, IoT and guest rules
│   ├── address-lists.rsc         Daily blocklist, bogons, port scanner list
│   ├── auth-control.rsc          User groups, password rules, SSH keys, RADIUS
│   ├── layer7-filters.rsc        Block, limit or prioritise services by name
│   └── vpn-configs.rsc           WireGuard, IPsec, IKEv2 and OpenVPN
└── MonitoringMaintenance/        Scheduled scripts
    ├── backup-script.rsc         Encrypted backups, exports, cleanup of old files
    ├── bandwidth-monitor.rsc     Traffic reports and alerts, email settings
    ├── health-check.rsc          CPU, memory, ports, DNS, temperature, ping quality
    └── log-management.rsc        Remote and disk logs, exports, daily summary
```

## Before You Import

1. **Make a backup and copy it to your computer.**
   ```
   /system backup save name=before-import password="a-strong-password"
   /export file=before-import
   ```
2. **Replace every value in `<BRACKETS>`,** and check the interface names, such as `ether1`. In VS Code, search for `<[A-Z]` with regular expressions on to find what is left.
3. **Upload the file.** Drag it into **Files** in WinBox or WebFig, or copy it with SFTP:
   ```
   scp base-config.rsc admin@192.168.88.1:/
   ```
4. **Check the file.** This finds syntax errors and changes nothing:
   ```
   /import base-config.rsc verbose=yes dry-run
   ```

## Importing

### Basic configurations

These files configure a whole router, so they need an empty one. On a router with the MikroTik default configuration, the import stops halfway or leaves you with two mixed firewalls.

> **This erases the router, including its users.** Be next to it, and connect with WinBox through the MAC address.

```
/system reset-configuration no-defaults=yes skip-backup=yes run-after-reset=base-config.rsc
```

The router restarts and runs the file. Afterwards, look in the log for `error while running run-after-reset script`.

### Security and monitoring scripts

Import these on a router that already works. Turn on **Safe Mode** first, with `Ctrl+X` in the terminal or the button in WinBox. If a rule cuts you off, the router undoes the changes.

```
/import firewall-template.rsc
```

Suggested order:

1. One file from `BasicConfigurations`
2. `firewall-template.rsc`, with only the sections you need
3. `address-lists.rsc`
4. `auth-control.rsc`
5. `vpn-configs.rsc` and `layer7-filters.rsc`, if you need them
6. `bandwidth-monitor.rsc`, which has the email settings, and then the other monitoring scripts

Importing the same file twice fails with "already have such item", because the entries are there already.

## Add-on Chains

RouterOS checks firewall rules from top to bottom, and `/import` puts new rules at the end. The basic firewalls end with a rule that drops everything, so a rule added after it would never run.

That is why the basic firewalls jump to the empty chains `input-custom` and `forward-custom` near the top. The security scripts put their rules in those chains, so they always run at the right place. A script stops with an error if the chains are missing.

To use the security scripts with the **MikroTik default firewall**, add the jumps once:

```
/ip firewall filter
add chain=input action=jump jump-target=input-custom place-before=[find comment="defconf: accept ICMP"]
add chain=forward action=jump jump-target=forward-custom place-before=[find comment="defconf: drop all from WAN not DSTNATed"]
```

With your own firewall, put both jumps after the rules for established and invalid connections, and before the first other accept or drop rule.

## Device Mode

RouterOS can block the scheduler, email and fetch, and home routers do this from the factory. The scripts are then imported but do not run. Check it with:

```
/system device-mode print
```

If one of them says `no`, allow it. You must confirm at the router with a button press or by unplugging the power, and the router restarts:

```
/system device-mode update scheduler=yes email=yes fetch=yes
```

## Troubleshooting

### The import fails
- The error shows the line number in the file. Lines before it have already been applied.
- A value in `<BRACKETS>` that was not replaced gives a syntax or "invalid value" error.
- `bad command name wireless` means that the `wireless` package is not installed. It is only needed for `wisp-config.rsc`.

### No internet after the import
- `/ip dhcp-client print` must show `bound`, and `/ip route print` a default route.
- The internet port must be on the `WAN` interface list: `/interface list member print`
- `/ip firewall filter print stats` shows which drop rule is counting.

### A VPN tunnel stays down
- **WireGuard:** `/interface wireguard peers print detail` shows `last-handshake`. If it is empty, check the keys, the endpoint and UDP port 13231.
- **IPsec:** `/ip ipsec active-peers print` must show `established`. If the tunnel is up without traffic, check that the NAT rule has `ipsec-policy=out,none`.
- **All scripts:** `/system script run vpn-status` writes the state of every VPN to the log.

### No emails arrive
- Send a test, then read the log:
  ```
  /tool e-mail send to="you@example.com" subject="Test" body="Test"
  /log print where topics~"e-mail"
  ```
- Many providers need an app password instead of your normal password.

### A scheduled script does not run
- Check device mode, as described above.
- `/system scheduler print` shows `run-count` and `next-run`.
- Run it by hand and read the log: `/system script run health-check`

## Security Notes

- Exports made with `/export` leave out passwords and keys. Backup files contain everything, so the scripts encrypt them. Keep the backup password somewhere else than on the router.
- Passwords inside scripts, such as the backup password, can be read by every user with the `sensitive` right.
- The templates turn IPv6 off, because they contain IPv4 firewall rules only. Add IPv6 firewall rules before you turn it on.

## Contributing

1. Fork the repository and create a branch.
2. Check your change with `/import <file> verbose=yes dry-run`.
3. Open a pull request, and say which RouterOS version and device you tested on.

Found a mistake? Please open an issue with the RouterOS version and the error message.
