# R1-Kontor: MikroTik RouterOS 7.25.3
# Asenda enne laadimist <PAROOL>. Võtmeid siin failis pole, WireGuardi osapooled lisab eraldi fail.
# Laadimine tühjale ruuterile:
#   /system reset-configuration no-defaults=yes skip-backup=yes run-after-reset=r1-kontor.rsc

:delay 10s

/system identity set name=R1-Kontor

# --- 1. Bridge ja VLAN-id (filtreerimine lülitatakse sisse kõige lõpus) ---
/interface bridge add name=bridge1 protocol-mode=rstp vlan-filtering=no
/interface vlan
add interface=bridge1 name=vlan10-adm vlan-id=10
add interface=bridge1 name=vlan20-ws vlan-id=20
add interface=bridge1 name=vlan30-gst vlan-id=30
/interface bridge port
add bridge=bridge1 interface=ether2 pvid=10 frame-types=admit-only-untagged-and-priority-tagged comment="ADM"
add bridge=bridge1 interface=ether3 pvid=20 frame-types=admit-only-untagged-and-priority-tagged comment="WS"
add bridge=bridge1 interface=ether4 pvid=30 frame-types=admit-only-untagged-and-priority-tagged comment="GST"
add bridge=bridge1 interface=ether5 frame-types=admit-only-vlan-tagged comment="Trunk kommutaatorisse"
/interface bridge vlan
add bridge=bridge1 vlan-ids=10 tagged=bridge1,ether5 untagged=ether2
add bridge=bridge1 vlan-ids=20 tagged=bridge1,ether5 untagged=ether3
add bridge=bridge1 vlan-ids=30 tagged=bridge1,ether5 untagged=ether4

# --- 2. WireGuard ---
/interface wireguard
add name=wg-s2s listen-port=13231 mtu=1420 comment="Kontoritevaheline tunnel"
add name=wg-kaugtoo listen-port=13232 mtu=1420 comment="Kaugtoo"

# --- 3. Liideste rühmad: tulemüür viitab rühmale, mitte pordile ---
/interface list
add name=WAN
add name=LAN
add name=ADM
/interface list member
add list=WAN interface=ether1
add list=LAN interface=vlan10-adm
add list=LAN interface=vlan20-ws
add list=LAN interface=vlan30-gst
add list=ADM interface=vlan10-adm

# --- 4. IP-aadressid ja marsruudid ---
/ip address
add address=203.0.113.10/24 interface=ether1 comment="WAN"
add address=10.1.10.1/24 interface=vlan10-adm
add address=10.1.20.1/24 interface=vlan20-ws
add address=10.1.30.1/24 interface=vlan30-gst
add address=10.255.0.1/30 interface=wg-s2s
add address=10.255.1.1/24 interface=wg-kaugtoo
/ip route
add dst-address=0.0.0.0/0 gateway=203.0.113.1 comment="Internet"
add dst-address=10.2.0.0/16 gateway=wg-s2s comment="Teine kontor"
add dst-address=10.0.0.0/8 blackhole comment="Sisevorgu aadressid ei lahku kunagi internetti"

# --- 5. DHCP ja DNS ---
/ip pool
add name=pool-adm ranges=10.1.10.100-10.1.10.199
add name=pool-ws ranges=10.1.20.100-10.1.20.199
add name=pool-gst ranges=10.1.30.100-10.1.30.199
/ip dhcp-server
add name=dhcp-adm interface=vlan10-adm address-pool=pool-adm lease-time=8h
add name=dhcp-ws interface=vlan20-ws address-pool=pool-ws lease-time=8h
add name=dhcp-gst interface=vlan30-gst address-pool=pool-gst lease-time=1h
/ip dhcp-server network
add address=10.1.10.0/24 gateway=10.1.10.1 dns-server=10.1.10.1
add address=10.1.20.0/24 gateway=10.1.20.1 dns-server=10.1.20.1
add address=10.1.30.0/24 gateway=10.1.30.1 dns-server=10.1.30.1
/ip dns set servers=1.1.1.1,9.9.9.9 allow-remote-requests=yes

# --- 6. Tulemüür: lubatud on ainult see, mis on kirjas ---
/ip firewall address-list
add list=haldus address=10.1.10.0/24
add list=server address=10.1.10.10
/ip firewall filter
add chain=input action=accept connection-state=established,related,untracked comment="IN: olemasolevad uhendused"
add chain=input action=drop connection-state=invalid comment="IN: vigased paketid"
add chain=input action=accept protocol=icmp comment="IN: ping"
add chain=input action=accept in-interface-list=WAN protocol=udp dst-port=13231,13232 comment="IN: WireGuard"
add chain=input action=accept in-interface-list=LAN protocol=udp dst-port=53 comment="IN: DNS"
add chain=input action=accept in-interface-list=LAN protocol=tcp dst-port=53 comment="IN: DNS"
add chain=input action=accept src-address-list=haldus in-interface-list=!WAN protocol=tcp dst-port=22,8291 comment="IN: haldus ainult ADM vorgust"
add chain=input action=drop comment="IN: koik muu keelatud"
add chain=forward action=accept connection-state=established,related,untracked comment="FW: olemasolevad uhendused"
add chain=forward action=drop connection-state=invalid comment="FW: vigased paketid"
add chain=forward action=accept in-interface-list=LAN out-interface-list=WAN comment="FW: internet koigile"
add chain=forward action=accept in-interface-list=ADM comment="FW: ADM paaseb koikjale"
add chain=forward action=accept in-interface=vlan20-ws dst-address-list=server protocol=tcp dst-port=443,445 comment="FW: WS serverisse"
add chain=forward action=accept in-interface=wg-s2s src-address=10.2.20.0/24 dst-address-list=server protocol=tcp dst-port=443,445 comment="FW: harukontori WS serverisse"
add chain=forward action=accept in-interface=wg-kaugtoo dst-address-list=server protocol=tcp dst-port=443,445 comment="FW: kaugtoo serverisse"
add chain=forward action=drop comment="FW: koik muu keelatud"
/ip firewall nat add chain=srcnat action=masquerade out-interface-list=WAN comment="NAT internetti"

# --- 7. Külalisvõrgu kiirusepiirang (FastTracki pole, sest see jätaks järjekorra vahele) ---
/queue simple add name=gst-piirang target=vlan30-gst max-limit=10M/10M

# --- 8. Ruuteri enda turvalisus ---
/ip service
set telnet disabled=yes
set ftp disabled=yes
set www disabled=yes
set api disabled=yes
set api-ssl disabled=yes
set ssh available-from=10.1.10.0/24
set winbox available-from=10.1.10.0/24
/ip ssh set strong-crypto=yes
/ip neighbor discovery-settings set discover-interface-list=ADM
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=ADM
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/user add name=janre group=full password="<PAROOL>"
/user disable admin

# --- 9. Aeg, varundus ja tunneli seire ---
/system clock set time-zone-name=Europe/Tallinn
/system ntp client set enabled=yes
/system ntp client servers add address=ee.pool.ntp.org
/system script add name=varukoopia policy=read,write,test source="/export file=varukoopia; :log info \"varukoopia tehtud\""
/system scheduler add name=varukoopia-iga-oo start-time=03:00:00 interval=1d policy=read,write,test on-event=varukoopia
/tool netwatch add host=10.255.0.2 interval=10s timeout=1s startup-delay=30s down-script=":log error \"S2S tunnel maas\"" up-script=":log info \"S2S tunnel uleval\""

# --- 10. Nüüd VLAN-filtreerimine sisse ---
/interface bridge set bridge1 vlan-filtering=yes frame-types=admit-only-vlan-tagged
:log info "konfiguratsioon laaditud"
