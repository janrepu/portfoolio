# WireGuardi osapooled. Lae pärast põhifaili: /import r2-wireguard.rsc
# Avaliku võtme näed teises ruuteris: /interface wireguard print

/interface wireguard peers
add interface=wg-s2s name=r1 public-key="<R1-AVALIK-VOTI>" endpoint-address=203.0.113.10 endpoint-port=13231 allowed-address=10.255.0.1/32,10.1.0.0/16 persistent-keepalive=25s
