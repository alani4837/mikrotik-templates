# MikroTik Authentication and Access Control Template
# For RouterOS 7.20 or later
#
# Before you import:
#   1. Replace every value in <BRACKETS>.
#   2. Connect from one of the management networks, or you lose access.
#      Turn on Safe Mode first (Ctrl+X in the terminal, or the WinBox button).
#   3. For SSH keys, upload the .pub files first. Missing files are skipped.
#   4. Delete the RADIUS section if you have no RADIUS server.
#
# Needs the add-on chains from BasicConfigurations or firewall-template.rsc.

:if ([:len [/ip firewall filter find where jump-target="input-custom"]] = 0) do={
    :error "The add-on chain input-custom is missing. See the README, section Add-on chains."
}

######## System Identity and NTP ########
/system identity
set name="<ROUTER-NAME>"

# Correct time matters for logs and certificates
/system ntp client
set enabled=yes servers=pool.ntp.org,time.cloudflare.com

######## Password Policy ########
# Set before the users are made. Categories: digits, lower case, upper case, symbols.
/user settings
set minimum-password-length=12 minimum-categories=3

######## User Groups ########
# Rights that are not listed are refused.
# Note: "write" includes the firewall and scripts, so give it to few people.
/user group
# Super Admin: everything
add name=super-admin policy=local,ssh,ftp,reboot,read,write,policy,test,\
    winbox,password,web,sniff,sensitive,api,romon,rest-api

# Network Admin: changes the configuration, but not users or passwords of others
add name=network-admin policy=local,ssh,reboot,read,write,test,winbox,password,\
    web,sniff

# Security Admin: also manages users and sees sensitive values
add name=security-admin policy=local,ssh,read,write,policy,test,winbox,\
    password,web,sensitive

# Monitoring: looks only
add name=monitoring policy=ssh,read,winbox,password,web

# Support: looks, and runs tests such as ping and traceroute
add name=support policy=local,ssh,read,test,winbox,password,web

######## Users ########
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

# Test the login of admin-super first, then turn off the default user:
#   /user disable admin

######## SSH ########
# Users with a key can no longer log in with a password over SSH
/ip ssh
set strong-crypto=yes password-authentication=yes-if-no-key

:foreach keyUser in={"admin-super"; "admin-network"; "admin-security"} do={
    :local keyFile ($keyUser . ".pub")
    :if ([:len [/file find where name=$keyFile]] > 0) do={
        /user ssh-keys import public-key-file=$keyFile user=$keyUser
    } else={
        :log warning ("SSH key file not found: " . $keyFile)
    }
}

######## RADIUS ########
# Local users are checked first. RADIUS users without a group become "monitoring".
/radius
add address=<PRIMARY-RADIUS-IP> secret="<RADIUS-SECRET>" service=login,ppp \
    timeout=3s comment="Primary RADIUS"
add address=<BACKUP-RADIUS-IP> secret="<RADIUS-SECRET>" service=login,ppp \
    timeout=3s comment="Backup RADIUS"

/user aaa
set use-radius=yes accounting=yes default-group=monitoring
/ppp aaa
set use-radius=yes accounting=yes

######## Management Networks ########
/ip firewall address-list
add list=management-networks address=<MGMT-NETWORK-1>/24 comment="NOC Network"
add list=management-networks address=<MGMT-NETWORK-2>/24 comment="IT Office"

######## Services ########
/ip service
set telnet disabled=yes
set ftp disabled=yes
set www disabled=yes
set api disabled=yes
set api-ssl disabled=yes
set ssh address=<MGMT-NETWORK-1>/24,<MGMT-NETWORK-2>/24
set winbox address=<MGMT-NETWORK-1>/24,<MGMT-NETWORK-2>/24
set www-ssl address=<MGMT-NETWORK-1>/24,<MGMT-NETWORK-2>/24

# WebFig over HTTPS needs a certificate:
#   /ip service set www-ssl certificate=<CERTIFICATE-NAME> disabled=no

######## Firewall ########
# SSH 22, web 80 and 443, WinBox 8291
/ip firewall filter
add chain=input-custom action=accept protocol=tcp dst-port=22,443,8291 \
    src-address-list=management-networks \
    comment="Allow management from management networks"
add chain=input-custom action=drop protocol=tcp dst-port=22,80,443,8291 \
    log=yes log-prefix="MGMT-DENIED" \
    comment="Drop management from everywhere else"

######## Session Limits ########
# Logs hotspot users out after 8 hours
/ip hotspot user profile
set [ find default=yes ] session-timeout=8h

######## Audit Logging ########
# "account" has every login, logout and failed login.
# "remote" is a built-in action, so it is changed and not added.
/system logging action
set [ find name=remote ] remote=<SYSLOG-SERVER> remote-port=514 \
    src-address=<ROUTER-IP>

/system logging
add action=disk topics=account
add action=disk topics=critical
add action=remote topics=account
add action=remote topics=critical
add action=remote topics=error
add action=remote topics=warning
add action=remote topics=system

######## Backup ########
# The export leaves out passwords and keys
/system backup save name=auth-config-backup password="<BACKUP-PASSWORD>"
/export file=auth-control-config
