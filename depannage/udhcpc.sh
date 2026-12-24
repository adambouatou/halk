#!/bin/sh
[ "$1" = bound ] || [ "$1" = renew ] || exit 0
ifconfig $interface $ip netmask $subnet; for r in $router; do route add default gw $r; break; done; mkdir -p /etc; : > /etc/resolv.conf; for d in $dns; do echo nameserver $d >> /etc/resolv.conf; done
