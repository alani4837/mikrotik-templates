# MikroTik ISP CPE (Customer Premise Equipment) Configuration
# Suitable for ISP-managed customer equipment

# System Identity
/system identity
set name="CPE-<CUSTOMER-ID>"

# Add CPE Management User
/user add name=isp-admin group=full password="<ISP-ADMIN-PASSWORD>"
/user set admin password="<CUSTOMER-ADMIN-PASSWORD>"

# Secure Services
/ip service
set telnet disabled=yes
set ftp disabled=yes
set www address=<ISP-MGMT-NETWORK>
set ssh address=<ISP-MGMT-NETWORK>
set winbox address=<ISP-MGMT-NETWORK>

# SNMP for monitoring
/snmp community
add addresses=<ISP-MONITORING-NETWORK> name=<SNMP-COMMUNITY>
/snmp
set enabled=yes contact="<ISP-NOC-CONTACT>" location="<CUSTOMER-LOCATION>" trap-community=<SNMP-COMMUNITY>

# Interface Configuration
/interface ethernet
set [ find default-name=ether1 ] comment="ISP-UPLINK"
set [ find default-name=ether2 ] comment="CUSTOMER-LAN"

# VLAN Configuration
/interface vlan
add interface=ether1 name=vlan-service vlan-id=<SERVICE-VLAN-ID>
add interface=ether1 name=vlan-mgmt vlan-id=<MGMT-VLAN-ID>

# IP Configuration
# WAN Service VLAN
/ip address
add address=<SERVICE-IP>/30 interface=vlan-service network=<SERVICE-NETWORK>

# Management VLAN
/ip address
add address=<MGMT-IP>/24 interface=vlan-mgmt network=<MGMT-NETWORK>

# LAN Side
/ip address
add address=192.168.88.1/24 interface=ether2 network=192.168.88.0

# DNS Configuration
/ip dns
set servers=<ISP-PRIMARY-DNS>,<ISP-SECONDARY-DNS>
set allow-remote-requests=yes

# DHCP Server for Customer LAN
/ip pool
add name=customer-pool ranges=192.168.88.10-192.168.88.250
/ip dhcp-server network
add address=192.168.88.0/24 gateway=192.168.88.1 dns-server=<ISP-DNS-SERVERS>
/ip dhcp-server
add address-pool=customer-pool interface=ether2 name=customer-dhcp disabled=no

# Firewall Base Configuration
/ip firewall filter
# Default Drop Rule
add chain=input action=drop comment="Drop all incoming not explicitly allowed"

# Allow Established Connections
add chain=input connection-state=established,related action=accept
add chain=forward connection-state=established,related action=accept

# Allow ICMP
add chain=input protocol=icmp action=accept

# Allow Management Access
add chain=input src-address=<ISP-MGMT-NETWORK> dst-port=22,8291 protocol=tcp action=accept comment="Management Access"
add chain=input src-address=<ISP-MONITORING-NETWORK> protocol=udp dst-port=161 action=accept comment="SNMP"

# NAT Configuration
/ip firewall nat
add chain=srcnat out-interface=vlan-service action=masquerade comment="NAT for Customer LAN"

# QoS Configuration
/queue type
add kind=pcq name=pcq-up-customer pcq-rate=<UPLOAD-LIMIT>k pcq-classifier=src-address
add kind=pcq name=pcq-down-customer pcq-rate=<DOWNLOAD-LIMIT>k pcq-classifier=dst-address

/queue simple
add name="Customer-Plan" target=192.168.88.0/24 queue=pcq-up-customer/pcq-down-customer

# Traffic Monitoring
/tool graphing interface
add interface=ether1
add interface=ether2

/tool graphing queue
add simple-queue="Customer-Plan"

# Remote Logging
/system logging action
add name=remote remote=<ISP-SYSLOG-SERVER> target=remote
/system logging
add action=remote topics=error,info,warning

# Automatic Updates
/system package update
set channel=stable

# Scheduled Tasks
/system scheduler
add interval=1d name=daily-backup on-event="/system backup save name=backup_daily"
add interval=5m name=monitoring on-event="/tool graphing queue refresh"

# Backup Configuration
/system backup
save name=initial-config

# Export Configuration
/export file=cpe-config