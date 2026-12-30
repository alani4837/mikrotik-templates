# MikroTik VPN Configurations
# WireGuard, IPsec site-to-site, IKEv2 for phones and laptops, and OpenVPN
# For RouterOS 7.20 or later
#
# Before you import:
#   1. Delete the sections you do not need and replace the values in <BRACKETS>.
#      WireGuard is the simplest and fastest choice for most cases.
#   2. IKEv2 and OpenVPN both need the certificate section.
#   3. Every VPN needs its own address range that is not used anywhere else.
#
# Needs the add-on chains and the NAT rule from BasicConfigurations.
# If your router has its own NAT rule, it must have ipsec-policy=out,none.
# Without that, IPsec traffic is translated and never enters the tunnel.

:if ([:len [/ip firewall filter find where jump-target="input-custom"]] = 0) do={
    :error "The add-on chain input-custom is missing. See the README, section Add-on chains."
}

######## WireGuard ########
# The router makes its own key pair. Give the public key to the other side:
#   /interface wireguard print
/interface wireguard
add name=wireguard1 listen-port=13231 mtu=1420 comment="WireGuard VPN"

/ip address
add address=<WIREGUARD-IP>/24 interface=wireguard1

# Another office. allowed-address has its tunnel address and its local network.
/interface wireguard peers
add interface=wireguard1 name=office2 public-key="<PEER-PUBLIC-KEY>" \
    endpoint-address=<PEER-PUBLIC-IP> endpoint-port=13231 \
    allowed-address=<PEER-WIREGUARD-IP>/32,<PEER-SUBNET> \
    persistent-keepalive=25s comment="Site-to-site"

# A phone or laptop. It has no fixed address, so there is no endpoint.
add interface=wireguard1 name=phone1 public-key="<PHONE-PUBLIC-KEY>" \
    allowed-address=<PHONE-WIREGUARD-IP>/32 comment="Road warrior"

/ip route
add dst-address=<PEER-SUBNET> gateway=wireguard1 comment="Office 2 over WireGuard"

/ip firewall filter
add chain=input-custom action=accept protocol=udp dst-port=13231 \
    comment="Allow WireGuard"
add chain=forward-custom action=accept in-interface=wireguard1 \
    comment="Allow traffic from WireGuard"
add chain=forward-custom action=accept out-interface=wireguard1 \
    in-interface-list=LAN comment="Allow LAN to WireGuard"

######## IPsec Site-to-Site ########
# Both sides must use the same algorithms and the same pre-shared key.
# Use a long random key, for example from: :put [:rndstr length=40]
/ip ipsec profile
add name=site2site hash-algorithm=sha256 enc-algorithm=aes-256 \
    dh-group=ecp256,modp2048

# GCM checks the packets itself, so it needs no separate auth algorithm
/ip ipsec proposal
add name=site2site auth-algorithms=null enc-algorithms=aes-256-gcm \
    pfs-group=ecp256

/ip ipsec peer
add name=site2site-peer1 address=<REMOTE-PUBLIC-IP>/32 exchange-mode=ike2 \
    profile=site2site

/ip ipsec identity
add peer=site2site-peer1 auth-method=pre-shared-key \
    secret="<IPSEC-PRE-SHARED-KEY>"

/ip ipsec policy
add peer=site2site-peer1 tunnel=yes src-address=<LOCAL-SUBNET> \
    dst-address=<REMOTE-SUBNET> proposal=site2site

######## Certificates for IKEv2 and OpenVPN ########
# Clients compare <VPN-DNS-NAME> with the name they connect to
/certificate
add name=vpn-ca common-name="<CA-NAME>" days-valid=3650 \
    key-usage=key-cert-sign,crl-sign
sign vpn-ca
add name=vpn-server common-name="<VPN-DNS-NAME>" \
    subject-alt-name="DNS:<VPN-DNS-NAME>" days-valid=825 \
    key-usage=digital-signature,key-encipherment,tls-server
sign vpn-server ca=vpn-ca
add name=vpn-client1 common-name=vpn-client1 days-valid=825 \
    key-usage=digital-signature,tls-client
sign vpn-client1 ca=vpn-ca

# Make the files for the client device, download them, then delete them:
#   /certificate export-certificate vpn-ca file-name=vpn-ca
#   /certificate export-certificate vpn-client1 type=pkcs12 \
#       file-name=vpn-client1 export-passphrase="<P12-PASSWORD>"

######## IKEv2 for Phones and Laptops ########
# Uses the VPN client built into Windows, macOS, iOS and Android
/ip pool
add name=ikev2-pool ranges=<IKEV2-POOL-RANGE>

/ip ipsec profile
add name=ikev2 hash-algorithm=sha256 enc-algorithm=aes-256 \
    dh-group=ecp256,modp2048

/ip ipsec proposal
add name=ikev2 auth-algorithms=sha256 \
    enc-algorithms=aes-256-cbc,aes-256-gcm pfs-group=none

/ip ipsec mode-config
add name=ikev2-clients address-pool=ikev2-pool address-prefix-length=32 \
    split-include=<LOCAL-SUBNET>

/ip ipsec policy group
add name=ikev2-policies
/ip ipsec policy
add template=yes group=ikev2-policies proposal=ikev2 src-address=0.0.0.0/0 \
    dst-address=<IKEV2-SUBNET>

/ip ipsec peer
add name=ikev2-clients exchange-mode=ike2 passive=yes profile=ikev2

/ip ipsec identity
add peer=ikev2-clients auth-method=digital-signature certificate=vpn-server \
    generate-policy=port-strict mode-config=ikev2-clients \
    policy-template-group=ikev2-policies

######## Firewall for IPsec and IKEv2 ########
/ip firewall filter
add chain=input-custom action=accept protocol=udp dst-port=500,4500 \
    comment="Allow IKE"
add chain=input-custom action=accept protocol=ipsec-esp \
    comment="Allow ESP"
add chain=forward-custom action=accept ipsec-policy=in,ipsec \
    comment="Allow traffic from IPsec tunnels"
add chain=forward-custom action=accept ipsec-policy=out,ipsec \
    comment="Allow traffic to IPsec tunnels"

######## OpenVPN Server ########
/ip pool
add name=ovpn-pool ranges=<OVPN-POOL-RANGE>

/ppp profile
add name=ovpn-profile local-address=<OVPN-SERVER-IP> remote-address=ovpn-pool

/ppp secret
add name="<VPN-USER>" password="<VPN-PASSWORD>" profile=ovpn-profile \
    service=ovpn

# A client needs the user name and password and also a certificate.
# push-routes sends the client a route to your network, for example
# "192.168.1.0 255.255.255.0 10.8.0.1".
/interface ovpn-server server
add name=ovpn-server1 port=1194 protocol=udp mode=ip \
    certificate=vpn-server require-client-certificate=yes \
    default-profile=ovpn-profile auth=sha256 cipher=aes256-gcm \
    tls-version=only-1.2 push-routes="<OVPN-ROUTE>" disabled=no

/ip firewall filter
add chain=input-custom action=accept protocol=udp dst-port=1194 \
    comment="Allow OpenVPN"
add chain=forward-custom action=accept src-address=<OVPN-SUBNET> \
    comment="Allow traffic from OpenVPN clients"

######## VPN Status Script ########
# Run it with: /system script run vpn-status
# The report goes to the log.
/system script
add name="vpn-status" source={
    :log info "VPN status: WireGuard peers"
    :foreach peer in=[/interface wireguard peers find where disabled=no] do={
        :local peerName [/interface wireguard peers get $peer name]
        :local handshake [/interface wireguard peers get $peer last-handshake]
        :if ([:typeof $handshake] = "time") do={
            :log info ("  " . $peerName . ": last handshake " . $handshake . " ago")
        } else={
            :log info ("  " . $peerName . ": never connected")
        }
    }

    :log info "VPN status: IPsec peers"
    :foreach peer in=[/ip ipsec active-peers find] do={
        :local remoteIp [/ip ipsec active-peers get $peer remote-address]
        :local peerState [/ip ipsec active-peers get $peer state]
        :local peerUptime [/ip ipsec active-peers get $peer uptime]
        :log info ("  " . $remoteIp . ": " . $peerState . ", up " . $peerUptime)
    }

    :log info "VPN status: OpenVPN users"
    :foreach session in=[/ppp active find where service=ovpn] do={
        :local userName [/ppp active get $session name]
        :local userIp [/ppp active get $session address]
        :local userUptime [/ppp active get $session uptime]
        :log info ("  " . $userName . ": " . $userIp . ", up " . $userUptime)
    }
}
