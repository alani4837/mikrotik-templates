# MikroTik Wireless ISP (WISP) Configuration
# Suitable for wireless internet service provider equipment

# System Identity
/system identity
set name="WISP-AP-<LOCATION>"

# System Clock
/system clock
set time-zone-name=<TIMEZONE>

# Add Management Users
/user add name=noc-admin group=full password="<NOC-ADMIN-PASSWORD>"
/user set admin password="<ADMIN-PASSWORD>"

# Secure Services
/ip service
set telnet disabled=yes
set ftp disabled=yes
set www-ssl certificate=<SSL-CERT-NAME> disabled=no
set api disabled=yes
set api-ssl disabled=yes

# SNMP Configuration
/snmp community
add addresses=<NOC-NETWORK> name=<SNMP-COMMUNITY>
/snmp
set enabled=yes contact="<NOC-CONTACT>" location="<TOWER-LOCATION>" trap-community=<SNMP-COMMUNITY>

# Interface Configuration
/interface ethernet
set [ find default-name=ether1 ] comment="BACKBONE"
set [ find default-name=ether2 ] comment="LOCAL-MGMT"

# Wireless Configuration
/interface wireless security-profiles
add authentication-types=wpa2-psk mode=dynamic-keys name=client-security \
    wpa2-pre-shared-key="<CLIENT-KEY>"
add authentication-types=wpa2-psk mode=dynamic-keys name=backbone-security \
    wpa2-pre-shared-key="<BACKBONE-KEY>"

# Main AP Interface
/interface wireless
add disabled=no name=sector1 mode=ap-bridge ssid="WISP-<SECTOR1-NAME>" \
    frequency=<FREQ> installation=outdoor band=5ghz-onlyn \
    country=<COUNTRY-CODE> security-profile=client-security \
    wireless-protocol=nv2 comment="Sector 1"

# Additional Sectors (if needed)
add disabled=no name=sector2 mode=ap-bridge ssid="WISP-<SECTOR2-NAME>" \
    frequency=<FREQ2> installation=outdoor band=5ghz-onlyn \
    country=<COUNTRY-CODE> security-profile=client-security \
    wireless-protocol=nv2 comment="Sector 2"

# Backbone Link (if needed)
add disabled=no name=backbone1 mode=station-bridge ssid="BACKBONE-<NAME>" \
    frequency=<BACKBONE-FREQ> band=5ghz-onlyn security-profile=backbone-security \
    wireless-protocol=nv2 comment="Backbone Link"

# Bridge Configuration
/interface bridge
add name=bridge1
/interface bridge port
add bridge=bridge1 interface=sector1
add bridge=bridge1 interface=sector2
add bridge=bridge1 interface=ether1

# IP Configuration
# Backbone
/ip address
add address=<BACKBONE-IP>/30 interface=backbone1 network=<BACKBONE-NETWORK>

# Management
/ip address
add address=<MGMT-IP>/24 interface=ether2 network=<MGMT-NETWORK>

# Client Network
/ip address
add address=<CLIENT-NETWORK-IP>/24 interface=bridge1 network=<CLIENT-NETWORK>

# Routing Configuration
/routing ospf instance
set [ find default=yes ] router-id=<ROUTER-ID>
/routing ospf network
add area=backbone network=<BACKBONE-NETWORK>
add area=backbone network=<CLIENT-NETWORK>

# Firewall Configuration
/ip firewall filter
# Default Drop Rules
add chain=input action=drop comment="Drop all incoming not explicitly allowed"
add chain=forward action=drop comment="Drop all forward not explicitly allowed"

# Allow Established Connections
add chain=input connection-state=established,related action=accept
add chain=forward connection-state=established,related action=accept

# Allow ICMP
add chain=input protocol=icmp action=accept

# Allow Management Access
add chain=input src-address=<NOC-NETWORK> dst-port=22,8291 protocol=tcp action=accept \
    comment="NOC Access"
add chain=input src-address=<NOC-NETWORK> protocol=udp dst-port=161 action=accept \
    comment="SNMP"

# Access List Configuration
/interface wireless access-list
add interface=sector1 authentication=yes signal-range=-75..120 \
    comment="Minimum Signal Requirements"
add interface=sector2 authentication=yes signal-range=-75..120 \
    comment="Minimum Signal Requirements"

# Queue Configuration
# Types for Different Service Plans
/queue type
add kind=pcq name=pcq-up-basic pcq-rate=5M
add kind=pcq name=pcq-down-basic pcq-rate=15M
add kind=pcq name=pcq-up-premium pcq-rate=10M
add kind=pcq name=pcq-down-premium pcq-rate=30M

# Simple Queue Templates
/queue simple
add name="Basic-Plan-Template" target=0.0.0.0/32 queue=pcq-up-basic/pcq-down-basic
add name="Premium-Plan-Template" target=0.0.0.0/32 queue=pcq-up-premium/pcq-down-premium

# Traffic Monitoring
/tool graphing interface
add interface=sector1
add interface=sector2
add interface=backbone1

# Remote Logging
/system logging action
add name=remote remote=<SYSLOG-SERVER> target=remote
/system logging
add action=remote topics=error,info,warning,wireless

# NTP Client
/system ntp client
set enabled=yes primary-ntp=<PRIMARY-NTP> secondary-ntp=<SECONDARY-NTP>

# Automatic Updates
/system package update
set channel=stable

# Scheduled Tasks
/system scheduler
add interval=1d name=daily-backup on-event="/system backup save name=backup_daily"
add interval=5m name=signal-monitor on-event="/interface wireless monitor sector1"

# Email Alerts
/tool e-mail
set address=<SMTP-SERVER> from=<FROM-EMAIL> password=<SMTP-PASSWORD> \
    port=587 start-tls=yes user=<SMTP-USER>

# Backup Configuration
/system backup
save name=wisp-config

# Export Configuration
/export file=wisp-config