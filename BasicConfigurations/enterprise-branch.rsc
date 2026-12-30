# MikroTik Enterprise Branch Office Configuration
# Two internet lines, VLANs, OSPF, optional BGP, and an IPsec tunnel to HQ
# For RouterOS 7.20 or later
#
# Before you import:
#   1. Replace every value in <BRACKETS>.
#   2. Start from an empty router:
#        /system reset-configuration no-defaults=yes skip-backup=yes \
#            run-after-reset=enterprise-branch.rsc
#   3. Ports: ether1 = main internet line, ether2 = backup line,
#      ether3 = trunk to the core switch (tagged), ether4 = data devices,
#      ether5 = management.
#   4. Delete the BGP section if your providers do not run BGP with you.

######## Identity and time ########
/system identity
set name="BRANCH-ROUTER-01"

/system clock
set time-zone-name="<YOUR-TIMEZONE>"

/system ntp client
set enabled=yes servers=pool.ntp.org,time.cloudflare.com

######## Interfaces ########
/interface ethernet
set [ find default-name=ether1 ] comment="WAN-PRIMARY"
set [ find default-name=ether2 ] comment="WAN-BACKUP"
set [ find default-name=ether3 ] comment="LAN-CORE"
set [ find default-name=ether4 ] comment="LAN-ACCESS"
set [ find default-name=ether5 ] comment="MGMT"

######## Bridge and VLANs ########
# VLAN filtering is turned on at the end, when everything is in place
/interface bridge
add name=bridge-core vlan-filtering=no

/interface bridge port
add bridge=bridge-core interface=ether3 frame-types=admit-only-vlan-tagged
add bridge=bridge-core interface=ether4 pvid=10 \
    frame-types=admit-only-untagged-and-priority-tagged
add bridge=bridge-core interface=ether5 pvid=99 \
    frame-types=admit-only-untagged-and-priority-tagged

/interface bridge vlan
add bridge=bridge-core tagged=bridge-core,ether3 vlan-ids=10
add bridge=bridge-core tagged=bridge-core,ether3 vlan-ids=20
add bridge=bridge-core tagged=bridge-core,ether3 vlan-ids=30
add bridge=bridge-core tagged=bridge-core,ether3 vlan-ids=99

/interface vlan
add interface=bridge-core name=vlan-data vlan-id=10
add interface=bridge-core name=vlan-voice vlan-id=20
add interface=bridge-core name=vlan-guest vlan-id=30
add interface=bridge-core name=vlan-mgmt vlan-id=99

/interface list
add name=WAN comment="Internet lines"
add name=LAN comment="Data and voice"
add name=GUEST comment="Guest network"
add name=MGMT comment="Management network"

/interface list member
add list=WAN interface=ether1
add list=WAN interface=ether2
add list=LAN interface=vlan-data
add list=LAN interface=vlan-voice
add list=GUEST interface=vlan-guest
add list=MGMT interface=vlan-mgmt

######## Addresses ########
# The backup line is used only while the main line has no address.
# check-gateway also moves traffic over when the main gateway stops answering.
/ip dhcp-client
add interface=ether1 default-route-distance=1 check-gateway=ping \
    use-peer-dns=no use-peer-ntp=no disabled=no comment="Primary WAN"
add interface=ether2 default-route-distance=2 check-gateway=ping \
    use-peer-dns=no use-peer-ntp=no disabled=no comment="Backup WAN"

/ip address
add address=10.10.10.1/24 interface=vlan-data comment="Data VLAN"
add address=10.10.20.1/24 interface=vlan-voice comment="Voice VLAN"
add address=10.10.30.1/24 interface=vlan-guest comment="Guest VLAN"
add address=10.10.99.1/24 interface=vlan-mgmt comment="Management VLAN"

######## DNS and DHCP ########
/ip dns
set servers=1.1.1.1,8.8.8.8 allow-remote-requests=yes

/ip pool
add name=data-pool ranges=10.10.10.100-10.10.10.200
add name=voice-pool ranges=10.10.20.100-10.10.20.200
add name=guest-pool ranges=10.10.30.100-10.10.30.200

/ip dhcp-server network
add address=10.10.10.0/24 gateway=10.10.10.1 dns-server=10.10.10.1
add address=10.10.20.0/24 gateway=10.10.20.1 dns-server=10.10.20.1
add address=10.10.30.0/24 gateway=10.10.30.1 dns-server=10.10.30.1

/ip dhcp-server
add name=data-dhcp interface=vlan-data address-pool=data-pool disabled=no
add name=voice-dhcp interface=vlan-voice address-pool=voice-pool disabled=no
add name=guest-dhcp interface=vlan-guest address-pool=guest-pool \
    lease-time=2h disabled=no

######## OSPF (internal routing) ########
# OSPF talks to other routers on the management VLAN only. The data and voice
# networks are advertised, but passive: no OSPF packets are sent to users.
/routing ospf instance
add name=ospf-branch version=2 router-id=10.10.99.1

/routing ospf area
add name=backbone area-id=0.0.0.0 instance=ospf-branch

/routing ospf interface-template
add area=backbone interfaces=vlan-mgmt
add area=backbone interfaces=vlan-data,vlan-voice passive

######## BGP (optional, provider redundancy) ########
# Advertises your own public prefix to both providers and accepts only a
# default route from them, so a full routing table cannot fill the memory.
/ip firewall address-list
add list=bgp-networks address="<YOUR-PUBLIC-PREFIX>" comment="Advertised with BGP"
add list=bgp-peers address="<PRIMARY-ISP-IP>" comment="Primary provider"
add list=bgp-peers address="<BACKUP-ISP-IP>" comment="Backup provider"

/routing filter rule
add chain=bgp-in rule="if (dst == 0.0.0.0/0) { accept } else { reject }"

/routing bgp instance
add name=bgp-branch as=<YOUR-AS-NUMBER> router-id=10.10.99.1

/routing bgp connection
add name=upstream1 instance=bgp-branch local.role=ebgp \
    remote.address=<PRIMARY-ISP-IP> remote.as=<PRIMARY-ISP-AS> \
    input.filter=bgp-in output.network=bgp-networks \
    output.network-blackhole=yes
add name=upstream2 instance=bgp-branch local.role=ebgp \
    remote.address=<BACKUP-ISP-IP> remote.as=<BACKUP-ISP-AS> \
    input.filter=bgp-in output.network=bgp-networks \
    output.network-blackhole=yes

######## IPsec tunnel to HQ ########
# HQ must use the same algorithms and the same pre-shared key
/ip ipsec profile
add name=hq-profile hash-algorithm=sha256 enc-algorithm=aes-256 \
    dh-group=ecp256,modp2048

/ip ipsec proposal
add name=hq-proposal auth-algorithms=sha256 enc-algorithms=aes-256-cbc \
    pfs-group=modp2048

/ip ipsec peer
add name=HQ-VPN address=<HQ-VPN-IP>/32 exchange-mode=ike2 profile=hq-profile

/ip ipsec identity
add peer=HQ-VPN auth-method=pre-shared-key secret="<IPSEC-PRE-SHARED-KEY>"

/ip ipsec policy
add peer=HQ-VPN tunnel=yes src-address=10.10.10.0/24 \
    dst-address=<HQ-SUBNET> proposal=hq-proposal

######## Firewall ########
# Rules run from top to bottom, so the drop rules must stay last.
# The scripts in SecurityScripts add their rules to the "-custom" chains.
/ip firewall filter
add chain=input action=accept connection-state=established,related,untracked \
    comment="input: accept established"
add chain=input action=drop connection-state=invalid \
    comment="input: drop invalid"
add chain=input action=jump jump-target=input-custom \
    comment="input: add-on rules"
add chain=input action=accept protocol=icmp \
    comment="input: accept ICMP"
add chain=input action=accept protocol=udp dst-port=500,4500 \
    src-address=<HQ-VPN-IP> comment="input: accept IKE from HQ"
add chain=input action=accept protocol=ipsec-esp \
    src-address=<HQ-VPN-IP> comment="input: accept ESP from HQ"
add chain=input action=accept protocol=tcp dst-port=179 \
    src-address-list=bgp-peers comment="input: accept BGP from providers"
add chain=input action=accept in-interface-list=MGMT \
    comment="input: accept management VLAN and OSPF"
add chain=input action=accept protocol=tcp dst-port=22,8291 \
    src-address=<HQ-MANAGEMENT-SUBNET> ipsec-policy=in,ipsec \
    comment="input: accept HQ management through the tunnel"
add chain=input action=accept protocol=udp dst-port=161 \
    src-address=<MONITORING-SERVER> comment="input: accept SNMP"
add chain=input action=accept protocol=udp dst-port=53 \
    in-interface-list=!WAN comment="input: accept DNS (UDP)"
add chain=input action=accept protocol=tcp dst-port=53 \
    in-interface-list=!WAN comment="input: accept DNS (TCP)"
add chain=input action=drop \
    comment="input: drop everything else"

# The last rule also keeps guests away from the data, voice and management VLANs
add chain=forward action=accept connection-state=established,related,untracked \
    comment="forward: accept established"
add chain=forward action=drop connection-state=invalid \
    comment="forward: drop invalid"
add chain=forward action=jump jump-target=forward-custom \
    comment="forward: add-on rules"
add chain=forward action=accept src-address=<HQ-SUBNET> \
    ipsec-policy=in,ipsec comment="forward: accept HQ through the tunnel"
add chain=forward action=accept in-interface-list=LAN out-interface-list=WAN \
    comment="forward: accept LAN to internet and HQ"
add chain=forward action=accept in-interface-list=GUEST out-interface-list=WAN \
    comment="forward: accept guests to internet"
add chain=forward action=accept in-interface-list=MGMT \
    comment="forward: accept management to everywhere"
add chain=forward action=drop \
    comment="forward: drop everything else"

# Only the private branch networks are translated, not your public BGP prefix.
# ipsec-policy keeps the HQ tunnel out of the NAT.
/ip firewall nat
add chain=srcnat action=masquerade src-address=10.10.0.0/16 \
    out-interface-list=WAN ipsec-policy=out,none comment="NAT for internet traffic"

# This template has no IPv6 firewall, so IPv6 is off.
# Add /ipv6 firewall filter rules before you turn it on.
/ipv6 settings
set disable-ipv6=yes

######## QoS (voice first) ########
# Set the limits a little below the real line speed, for example 45M.
# Do not add a FastTrack rule: it bypasses queues.
/ip firewall mangle
add chain=forward action=mark-packet new-packet-mark=voice-up passthrough=no \
    in-interface=vlan-voice out-interface-list=WAN comment="Voice upload"
add chain=forward action=mark-packet new-packet-mark=other-up passthrough=no \
    out-interface-list=WAN comment="Other upload"
add chain=forward action=mark-packet new-packet-mark=voice-down passthrough=no \
    in-interface-list=WAN out-interface=vlan-voice comment="Voice download"
add chain=forward action=mark-packet new-packet-mark=other-down passthrough=no \
    in-interface-list=WAN comment="Other download"

/queue tree
add name=QOS-UP parent=global max-limit=<WAN-UPLOAD-LIMIT>
add name=VOICE-UP parent=QOS-UP packet-mark=voice-up priority=1 \
    limit-at=2M max-limit=<WAN-UPLOAD-LIMIT> queue=default
add name=OTHER-UP parent=QOS-UP packet-mark=other-up priority=8 \
    max-limit=<WAN-UPLOAD-LIMIT> queue=pcq-upload-default
add name=QOS-DOWN parent=global max-limit=<WAN-DOWNLOAD-LIMIT>
add name=VOICE-DOWN parent=QOS-DOWN packet-mark=voice-down priority=1 \
    limit-at=2M max-limit=<WAN-DOWNLOAD-LIMIT> queue=default
add name=OTHER-DOWN parent=QOS-DOWN packet-mark=other-down priority=8 \
    max-limit=<WAN-DOWNLOAD-LIMIT> queue=pcq-download-default

######## SNMP ########
# SNMPv3 with login and encryption. The default "public" community is turned off.
/snmp community
set [ find default=yes ] disabled=yes
add name="<SNMP-USER>" addresses=<MONITORING-SERVER>/32 security=private \
    authentication-protocol=SHA1 authentication-password="<SNMP-AUTH-PASSWORD>" \
    encryption-protocol=AES encryption-password="<SNMP-ENCRYPTION-PASSWORD>" \
    read-access=yes write-access=no

/snmp
set enabled=yes trap-version=3 trap-community="<SNMP-USER>"

######## Remote logging ########
# "remote" is a built-in action, so it is changed and not added.
# One rule per topic: topics=error,warning would only match messages with both.
/system logging action
set [ find name=remote ] remote=<SYSLOG-SERVER>

/system logging
add action=remote topics=critical
add action=remote topics=error
add action=remote topics=warning
add action=remote topics=info

######## Router access ########
/ip service
set telnet disabled=yes
set ftp disabled=yes
set www disabled=yes
set www-ssl disabled=yes
set api disabled=yes
set api-ssl disabled=yes
set ssh address=10.10.99.0/24,<HQ-MANAGEMENT-SUBNET>
set winbox address=10.10.99.0/24,<HQ-MANAGEMENT-SUBNET>

/ip ssh
set strong-crypto=yes

/ip neighbor discovery-settings
set discover-interface-list=MGMT
/tool mac-server
set allowed-interface-list=MGMT
/tool mac-server mac-winbox
set allowed-interface-list=MGMT

/user
add name=admin-backup group=full password="<BACKUP-ADMIN-PASSWORD>"
set [ find name=admin ] password="<STRONG-ADMIN-PASSWORD>"

######## Turn on VLAN filtering ########
/interface bridge
set [ find name=bridge-core ] vlan-filtering=yes

######## Backups ########
# The daily backup replaces the one from the day before.
# MonitoringMaintenance/backup-script.rsc keeps several days and sends copies away.
/system scheduler
add name=daily-backup interval=1d start-time=23:00:00 \
    on-event="/system backup save name=daily-backup password=\"<BACKUP-PASSWORD>\""

/system backup save name=branch-config password="<BACKUP-PASSWORD>"
/export file=branch-config
