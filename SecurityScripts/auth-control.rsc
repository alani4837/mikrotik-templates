# MikroTik Authentication and Access Control Template

######## System Identity and NTP ########
/system identity
set name="<ROUTER-NAME>"

/system ntp client
set enabled=yes primary-ntp=pool.ntp.org secondary-ntp=time.google.com

######## User Groups Configuration ########
# Define user groups with specific access levels
/user group
# Super Admin - Full access
add name=super-admin policy=\
    local,telnet,ssh,ftp,reboot,read,write,policy,test,winbox,password,web,\
    sniff,sensitive,api,romon,dude,tikapp

# Network Admin - Can configure network settings but no system level access
add name=network-admin policy=\
    local,ssh,read,write,winbox,web,!sensitive,!policy

# Security Admin - Can configure security settings
add name=security-admin policy=\
    local,ssh,read,write,winbox,web,policy,!sensitive

# Monitoring - Read-only access for monitoring
add name=monitoring policy=\
    local,ssh,read,winbox,web,!write,!policy,!sensitive

# Support Staff - Limited troubleshooting access
add name=support policy=\
    local,ssh,read,winbox,web,!write,!policy,!sensitive

######## Local User Management ########
# Create users with strong passwords and specific groups
/user
add name=admin-super group=super-admin password="<STRONG-PASS-1>" \
    comment="Super Administrator"
add name=admin-network group=network-admin password="<STRONG-PASS-2>" \
    comment="Network Administrator"
add name=admin-security group=security-admin password="<STRONG-PASS-3>" \
    comment="Security Administrator"
add name=monitor group=monitoring password="<STRONG-PASS-4>" \
    comment="Monitoring User"
add name=support1 group=support password="<STRONG-PASS-5>" \
    comment="Support Staff"

######## SSH Key Authentication ########
/ip ssh
set strong-crypto=yes always-allow-password-login=no

# Import SSH keys for users (prepare these beforehand)
/user ssh-keys
import public-key-file=admin-super.pub user=admin-super
import public-key-file=admin-network.pub user=admin-network
import public-key-file=admin-security.pub user=admin-security

######## RADIUS Authentication ########
# Configure RADIUS servers for centralized authentication
/radius
add address=<PRIMARY-RADIUS-IP> secret="<RADIUS-SECRET>" service=login,ppp,dhcp
add address=<BACKUP-RADIUS-IP> secret="<RADIUS-SECRET>" service=login,ppp,dhcp

/radius incoming
set accept=yes default-group=monitoring

######## Access Control Lists ########
# Define management access networks
/ip firewall address-list
add list=management-networks address=<MGMT-NETWORK-1>/24 comment="NOC Network"
add list=management-networks address=<MGMT-NETWORK-2>/24 comment="IT Office"
add list=vpn-networks address=<VPN-NETWORK>/24 comment="VPN Users"

######## Service Access Rules ########
# Secure access to management services
/ip service
set telnet disabled=yes
set ftp disabled=yes
set www address=<MGMT-NETWORK-1>/24,<MGMT-NETWORK-2>/24
set ssh address=<MGMT-NETWORK-1>/24,<MGMT-NETWORK-2>/24
set api disabled=yes
set api-ssl disabled=yes
set winbox address=<MGMT-NETWORK-1>/24,<MGMT-NETWORK-2>/24

######## Firewall Management Access ########
/ip firewall filter
# Allow established connections
add chain=input connection-state=established,related action=accept \
    comment="Allow Established Connections"

# Allow specific ICMP types
add chain=input protocol=icmp icmp-options=8:0 action=accept \
    comment="Allow Ping" src-address-list=management-networks

# SSH Access Control
add chain=input protocol=tcp dst-port=22 src-address-list=management-networks \
    action=accept comment="Allow SSH from Management"
add chain=input protocol=tcp dst-port=22 action=drop \
    comment="Drop SSH from Everywhere Else"

# Winbox Access Control
add chain=input protocol=tcp dst-port=8291 src-address-list=management-networks \
    action=accept comment="Allow Winbox from Management"
add chain=input protocol=tcp dst-port=8291 action=drop \
    comment="Drop Winbox from Everywhere Else"

# Web Access Control
add chain=input protocol=tcp dst-port=80,443 src-address-list=management-networks \
    action=accept comment="Allow Web Access from Management"
add chain=input protocol=tcp dst-port=80,443 action=drop \
    comment="Drop Web Access from Everywhere Else"

######## Brute Force Prevention ########
# SSH brute force prevention
add chain=input protocol=tcp dst-port=22 connection-state=new \
    src-address-list=ssh-blacklist action=drop comment="Drop SSH Blacklist"

add chain=input protocol=tcp dst-port=22 connection-state=new \
    src-address-list=ssh-stage3 action=add-src-to-address-list \
    address-list=ssh-blacklist address-list-timeout=1d comment="SSH Blacklist"

add chain=input protocol=tcp dst-port=22 connection-state=new \
    src-address-list=ssh-stage2 action=add-src-to-address-list \
    address-list=ssh-stage3 address-list-timeout=1m comment="SSH Stage 3"

add chain=input protocol=tcp dst-port=22 connection-state=new \
    src-address-list=ssh-stage1 action=add-src-to-address-list \
    address-list=ssh-stage2 address-list-timeout=1m comment="SSH Stage 2"

add chain=input protocol=tcp dst-port=22 connection-state=new \
    action=add-src-to-address-list address-list=ssh-stage1 \
    address-list-timeout=1m comment="SSH Stage 1"

######## Login Attempt Monitoring ########
/system logging
add action=disk topics=error,info,warning
add action=disk topics=account

######## Password Policies ########
/user settings
set minimum-password-length=12
set password-must-contain-capitals=yes
set password-must-contain-numbers=yes
set password-must-contain-lowercase=yes
set password-must-contain-special=yes

######## Session Management ########
/ip hotspot active
:foreach i in=[find] do={
    :if ([get $i uptime] > 8:00:00) do={
        remove $i
    }
}

######## Audit Logging ########
/system logging action
add name=remote target=remote remote=<SYSLOG-SERVER> \
    remote-port=514 src-address=<ROUTER-IP>

/system logging
add action=remote topics=account
add action=remote topics=error
add action=remote topics=info
add action=remote topics=warning
add action=remote topics=system

######## Backup Configuration ########
/system backup
save name=auth-config-backup

######## Export Configuration ########
/export file=auth-control-config