#!/usr/bin/env bash
#
# lib/validacoes.sh - Validação dos dados introduzidos
# Cada função devolve 0 se o valor for válido. Se não for, explica o motivo
# na variável MSG_VALIDACAO.
#
[[ ${BASH_SOURCE[0]} == "$0" ]] && { echo "Este ficheiro faz parte do config_rede.sh e não se executa sozinho. Use: sudo ./config_rede.sh" >&2; exit 1; }

MSG_VALIDACAO=""

validar_formato_ip() {
    local ip=$1 octeto
    if [[ ! $ip =~ ^([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})$ ]]; then
        MSG_VALIDACAO="'$ip' não tem o formato de um endereço IPv4 (ex.: 192.168.10.50)."
        return 1
    fi
    for octeto in "${BASH_REMATCH[@]:1}"; do
        if [[ $octeto =~ ^0[0-9] ]] || (( octeto > 255 )); then
            MSG_VALIDACAO="'$ip' é inválido: cada octeto tem de estar entre 0 e 255, sem zeros à esquerda."
            return 1
        fi
    done
    return 0
}

validar_interface() {
    local nome=$1 existente
    if [[ -z $nome ]]; then
        MSG_VALIDACAO="Indique o nome ou o número (#) da interface."
        return 1
    fi
    if [[ $nome == lo ]]; then
        MSG_VALIDACAO="A interface de loopback (lo) não pode ser configurada."
        return 1
    fi
    for existente in "${INTERFACES[@]}"; do
        if [[ $existente == "$nome" ]] && ip link show dev "$nome" &>/dev/null; then
            return 0
        fi
    done
    MSG_VALIDACAO="A interface '$nome' não existe neste sistema."
    return 1
}

validar_ip_host() {
    validar_formato_ip "$1" || return 1
    local primeiro=${1%%.*}
    if (( primeiro == 0 || primeiro == 127 || primeiro >= 224 )); then
        MSG_VALIDACAO="'$1' não pode ser atribuído a uma interface (0.x.x.x, loopback 127.x.x.x ou multicast/reservado)."
        return 1
    fi
    return 0
}

# Valida o prefixo e confirma que o IP não é o endereço de rede nem o de broadcast
validar_prefixo() {
    local p=$1 ip_n
    if [[ ! $p =~ ^[0-9]{1,2}$ ]] || (( 10#$p < 1 || 10#$p > 30 )); then
        MSG_VALIDACAO="Prefixo '$p' inválido: indique um número entre 1 e 30 (ex.: 24)."
        return 1
    fi
    p=$(( 10#$p ))
    calcular_rede "$IP" "$p"
    ip_n=$(ip_para_int "$IP")
    if (( ip_n == NET_REDE )); then
        MSG_VALIDACAO="$IP é o endereço de rede de $(int_para_ip "$NET_REDE")/$p e não pode ser atribuído a um host."
        return 1
    fi
    if (( ip_n == NET_BCAST )); then
        MSG_VALIDACAO="$IP é o endereço de broadcast de $(int_para_ip "$NET_REDE")/$p e não pode ser atribuído a um host."
        return 1
    fi
    return 0
}

validar_gateway() {
    local gw=$1 gw_n
    validar_formato_ip "$gw" || return 1
    gw_n=$(ip_para_int "$gw")
    if (( (gw_n & NET_MASC) != NET_REDE )); then
        MSG_VALIDACAO="O gateway $gw não pertence à rede $(int_para_ip "$NET_REDE")/$PREFIXO."
        return 1
    fi
    if [[ $gw == "$IP" ]]; then
        MSG_VALIDACAO="O gateway não pode ser o próprio endereço da máquina ($IP)."
        return 1
    fi
    if (( gw_n == NET_REDE || gw_n == NET_BCAST )); then
        MSG_VALIDACAO="O gateway não pode ser o endereço de rede nem o de broadcast."
        return 1
    fi
    return 0
}

validar_dns() {
    validar_formato_ip "$1" || return 1
    if [[ $1 == 0.0.0.0 || $1 == 255.255.255.255 ]]; then
        MSG_VALIDACAO="'$1' não é um endereço válido para um servidor DNS."
        return 1
    fi
    return 0
}

validar_dns_secundario() {
    validar_dns "$1" || return 1
    if [[ $1 == "$DNS1" ]]; then
        MSG_VALIDACAO="O DNS secundário tem de ser diferente do primário ($DNS1)."
        return 1
    fi
    return 0
}
