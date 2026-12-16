#!/usr/bin/env bash
#
# lib/calculo_ip.sh - Cálculos com endereços IPv4
# Os endereços são convertidos num número inteiro de 32 bits para se poder
# calcular a máscara, o endereço de rede e o de broadcast.
#
[[ ${BASH_SOURCE[0]} == "$0" ]] && { echo "Este ficheiro faz parte do config_rede.sh e não se executa sozinho. Use: sudo ./config_rede.sh" >&2; exit 1; }

# 192.168.10.50 -> 3232238130
ip_para_int() {
    local a b c d
    IFS=. read -r a b c d <<< "$1"
    echo $(( (a << 24) | (b << 16) | (c << 8) | d ))
}

# 3232238130 -> 192.168.10.50
int_para_ip() {
    local n=$1
    echo "$(( (n >> 24) & 255 )).$(( (n >> 16) & 255 )).$(( (n >> 8) & 255 )).$(( n & 255 ))"
}

# Calcula NET_MASC, NET_REDE e NET_BCAST para um IP e um prefixo
# Uso: calcular_rede 192.168.10.50 24
calcular_rede() {
    local ip_n
    ip_n=$(ip_para_int "$1")
    NET_MASC=$(( (0xFFFFFFFF << (32 - $2)) & 0xFFFFFFFF ))
    NET_REDE=$(( ip_n & NET_MASC ))
    NET_BCAST=$(( NET_REDE | (~NET_MASC & 0xFFFFFFFF) ))
}
