# WireGuardi osapooled. Lae pärast põhifaili: /import r1-wireguard.rsc
# Avaliku võtme näed teises ruuteris: /interface wireguard print

/interface wireguard peers
add interface=wg-s2s name=r2 public-key="<R2-AVALIK-VOTI>" endpoint-address=198.51.100.20 endpoint-port=13231 allowed-address=10.255.0.2/32,10.2.0.0/16 persistent-keepalive=25s
add interface=wg-kaugtoo name=janre-sulearvuti public-key="<KAUGTOO-AVALIK-VOTI>" allowed-address=10.255.1.10/32
