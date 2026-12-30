# MikroTik Application Filtering and Priorities
# Blocks, limits or prioritises services such as Facebook, Netflix and Zoom
# For RouterOS 7.20 or later
#
# Why this file no longer uses Layer 7 patterns: almost all traffic is encrypted
# now, so the router cannot read it. Layer 7 also needs a lot of CPU.
#
# How it works instead: the router answers the DNS queries of your devices. When
# a device looks up facebook.com, the router puts the answer on the address list
# "app-social". The rules below work with those lists.
#
# Limits you should know:
#   - It only works for devices that use the router for DNS. The DNS section
#     below sends normal DNS to the router and blocks DNS over TLS. Browsers with
#     DNS over HTTPS and devices with a VPN can still get around it.
#   - Large services share addresses, so a block can also hit something else.
#   - BitTorrent cannot be blocked by name. Allow only web ports instead, as the
#     guest section of firewall-template.rsc does.
#
# Before you import: replace every value in <BRACKETS>.
# Needs the add-on chains from BasicConfigurations or firewall-template.rsc.

:if ([:len [/ip firewall filter find where jump-target="forward-custom"]] = 0) do={
    :error "The add-on chain forward-custom is missing. See the README, section Add-on chains."
}

######## Services ########
# One list per kind of service. Add or remove names as you like. Every name also
# covers its subdomains, so facebook.com includes www.facebook.com.
{
    :local services [:toarray ""]
    :set ($services->"app-social") {"facebook.com"; "fbcdn.net"; "instagram.com"; "cdninstagram.com"; "twitter.com"; "x.com"; "twimg.com"; "tiktok.com"; "tiktokcdn.com"; "tiktokv.com"; "snapchat.com"; "linkedin.com"; "licdn.com"}
    :set ($services->"app-streaming") {"youtube.com"; "ytimg.com"; "googlevideo.com"; "netflix.com"; "nflxvideo.net"; "primevideo.com"; "aiv-cdn.net"; "disneyplus.com"; "dssott.com"; "hulu.com"; "hulustream.com"; "twitch.tv"; "ttvnw.net"}
    :set ($services->"app-messaging") {"whatsapp.com"; "whatsapp.net"; "telegram.org"; "t.me"; "signal.org"; "discord.com"; "discordapp.com"; "discord.gg"}
    :set ($services->"app-conference") {"zoom.us"; "zoom.com"; "meet.google.com"; "teams.microsoft.com"; "teams.live.com"; "webex.com"}
    :set ($services->"app-gaming") {"steampowered.com"; "steamcontent.com"; "steamserver.net"; "epicgames.com"; "unrealengine.com"; "battle.net"; "blizzard.com"; "ea.com"; "playstation.com"; "playstation.net"; "xbox.com"; "xboxlive.com"}
    :set ($services->"app-storage") {"dropbox.com"; "dropboxusercontent.com"; "drive.google.com"; "onedrive.com"; "1drv.com"; "onedrive.live.com"}
    :set ($services->"app-music") {"spotify.com"; "scdn.co"; "spotifycdn.com"; "music.apple.com"; "soundcloud.com"; "sndcdn.com"}
    :foreach listName,domains in=$services do={
        :foreach domain in=$domains do={
            /ip dns static add type=FWD name=$domain match-subdomain=yes \
                address-list=$listName comment="Application filter"
        }
    }
}

# Keeps an address on the list a while after the DNS answer has expired
/ip dns
set allow-remote-requests=yes address-list-extra-time=1h

######## Send DNS to the router ########
/ip firewall nat
add chain=dstnat action=redirect protocol=udp dst-port=53 \
    in-interface-list=!WAN to-ports=53 comment="DNS to router (UDP)"
add chain=dstnat action=redirect protocol=tcp dst-port=53 \
    in-interface-list=!WAN to-ports=53 comment="DNS to router (TCP)"

/ip firewall filter
add chain=forward-custom action=reject protocol=tcp dst-port=853 \
    in-interface-list=!WAN reject-with=tcp-reset comment="Block DNS over TLS"
add chain=forward-custom action=drop protocol=udp dst-port=853 \
    in-interface-list=!WAN comment="Block DNS over QUIC"

######## Access Levels ########
# The networks on these lists get the rules below. Other networks are not
# filtered, so your management network needs no entry.
/ip firewall address-list
add list=limited-access address=<STAFF-SUBNET> comment="Staff"
add list=restricted-access address=<GUEST-SUBNET> comment="Guests"

######## Blocking Rules ########
# A rule applies to new connections. What is already open stays open.
/ip firewall filter
add chain=forward-custom action=drop src-address-list=limited-access \
    dst-address-list=app-social time=8h-17h,mon,tue,wed,thu,fri \
    comment="Staff: no social media in business hours"
add chain=forward-custom action=drop src-address-list=restricted-access \
    dst-address-list=app-social comment="Guests: no social media"
add chain=forward-custom action=drop src-address-list=restricted-access \
    dst-address-list=app-streaming comment="Guests: no streaming"

######## Traffic Marks ########
# The first packet marks the connection. After that, all its packets in both
# directions get the packet mark that the queues below use.
/ip firewall mangle
add chain=forward action=mark-connection connection-state=new \
    dst-address-list=app-conference new-connection-mark=conference-conn \
    passthrough=yes comment="Video conference"
add chain=forward action=mark-connection connection-state=new \
    dst-address-list=app-gaming new-connection-mark=gaming-conn \
    passthrough=yes comment="Gaming"
add chain=forward action=mark-connection connection-state=new \
    dst-address-list=app-streaming new-connection-mark=streaming-conn \
    passthrough=yes comment="Streaming"
add chain=forward action=mark-connection connection-state=new \
    dst-address-list=app-storage new-connection-mark=storage-conn \
    passthrough=yes comment="File storage"

add chain=forward action=mark-packet connection-mark=conference-conn \
    new-packet-mark=conference passthrough=no comment="Video conference"
add chain=forward action=mark-packet connection-mark=gaming-conn \
    new-packet-mark=gaming passthrough=no comment="Gaming"
add chain=forward action=mark-packet connection-mark=streaming-conn \
    new-packet-mark=streaming passthrough=no comment="Streaming"
add chain=forward action=mark-packet connection-mark=storage-conn \
    new-packet-mark=storage passthrough=no comment="File storage"

######## Queues ########
# Priority 1 is the highest. Priorities only count when the parent is full, so
# set <TOTAL-LIMIT> a little below your line speed, for example 95M.
# Upload and download share these limits.
# Queues do not see FastTrack traffic, so remove or disable a FastTrack rule.
# Use one queue setup only: remove the simple queue of base-config.rsc or
# isp-cpe.rsc first, and skip this section on enterprise-branch.rsc.
/queue tree
add name="Applications" parent=global max-limit=<TOTAL-LIMIT>
add name="Video Conference" parent="Applications" packet-mark=conference \
    priority=1 limit-at=5M max-limit=<TOTAL-LIMIT>
add name="Gaming Priority" parent="Applications" packet-mark=gaming \
    priority=2 max-limit=<TOTAL-LIMIT>
add name="Normal Traffic" parent="Applications" packet-mark=no-mark \
    priority=5 max-limit=<TOTAL-LIMIT>
add name="Streaming Limited" parent="Applications" packet-mark=streaming \
    priority=7 max-limit=20M
add name="File Storage Limited" parent="Applications" packet-mark=storage \
    priority=8 max-limit=10M
