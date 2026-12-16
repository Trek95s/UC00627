#!/usr/bin/env bash
#
# Módulo 30 - Parâmetros IPv4
# Pede (ou valida) o endereço IP, o prefixo, o gateway e os dois servidores DNS.
#
[[ ${BASH_SOURCE[0]} == "$0" ]] && { echo "Este ficheiro faz parte do config_rede.sh e não se executa sozinho. Use: sudo ./config_rede.sh" >&2; exit 1; }

MODULO_DESCRICAO="Parâmetros IPv4"

# Aceita "24" ou "/24" e remove zeros à esquerda
normalizar_prefixo() {
    local p=${1#/}
    [[ $p =~ ^[0-9]{1,2}$ ]] && p=$(( 10#$p ))
    echo "$p"
}

modulo_executar() {
    local gateway_sugerido

    obter_parametro IP "Endereço IPv4" "" validar_ip_host
    obter_parametro PREFIXO "Prefixo" "$PREFIXO_OMISSAO" validar_prefixo normalizar_prefixo
    calcular_rede "$IP" "$PREFIXO"

    # Sugere o primeiro endereço útil da rede como gateway (ex.: 192.168.10.1)
    gateway_sugerido=$(int_para_ip $(( NET_REDE + 1 )))
    obter_parametro GATEWAY "Gateway" "$gateway_sugerido" validar_gateway

    obter_parametro DNS1 "DNS primário" "$DNS1_OMISSAO" validar_dns
    obter_parametro DNS2 "DNS secundário" "$DNS2_OMISSAO" validar_dns_secundario
    return 0
}
