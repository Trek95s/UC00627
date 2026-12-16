#!/usr/bin/env bash
#
# Módulo 70 - Testes de conectividade
# Verifica a interface, o IP, a rota por omissão, o ping ao gateway e a um
# endereço externo, e a resolução de nomes (pelo sistema e em cada servidor DNS).
# Os resultados ficam em TESTES_OK, TESTES_FALHA e RESULTADOS para o resumo.
#
[[ ${BASH_SOURCE[0]} == "$0" ]] && { echo "Este ficheiro faz parte do config_rede.sh e não se executa sozinho. Use: sudo ./config_rede.sh" >&2; exit 1; }

MODULO_DESCRICAO="Testes de conectividade"

# Uso: resultado_teste 0|1 "descrição"
resultado_teste() {
    if (( $1 == 0 )); then
        TESTES_OK=$(( TESTES_OK + 1 ))
        RESULTADOS+=("OK|$2")
        msg_ok "$2"
    else
        TESTES_FALHA=$(( TESTES_FALHA + 1 ))
        RESULTADOS+=("FALHA|$2")
        msg_erro "$2"
    fi
}

testar_interface_ativa() {
    local estado
    estado=$(< "/sys/class/net/$INTERFACE/operstate")
    if [[ $estado == up ]]; then
        resultado_teste 0 "Interface $INTERFACE ativa (estado UP)"
    elif grep -q '[<,]UP[,>]' <<< "$(ip -o link show dev "$INTERFACE")"; then
        resultado_teste 1 "Interface $INTERFACE ligada mas sem ligação física (estado ${estado^^}) - verifique o cabo/adaptador de rede"
    else
        resultado_teste 1 "Interface $INTERFACE inativa (estado ${estado^^})"
    fi
}

testar_ip_atribuido() {
    local atribuidos
    atribuidos=$(ip -4 -o addr show dev "$INTERFACE" | awk '{print $4}' | paste -sd ' ' -)
    registar SAIDA "    IPv4 em $INTERFACE: ${atribuidos:--}"
    if grep -qF "inet $IP/$PREFIXO " <<< "$(ip -4 -o addr show dev "$INTERFACE")"; then
        resultado_teste 0 "Endereço $IP/$PREFIXO atribuído a $INTERFACE"
    else
        resultado_teste 1 "Endereço $IP/$PREFIXO não encontrado em $INTERFACE (atual: ${atribuidos:-nenhum})"
    fi
}

testar_rota_omissao() {
    local rotas
    rotas=$(ip -4 route show default)
    registar_saida "$rotas"
    if grep -qF "via $GATEWAY " <<< "$rotas"; then
        resultado_teste 0 "Rota por omissão via $GATEWAY presente na tabela de encaminhamento"
    else
        resultado_teste 1 "Rota por omissão via $GATEWAY não encontrada"
    fi
}

# Uso: testar_ping destino "descrição"
testar_ping() {
    local destino=$1 descricao=$2 saida rc recebidos media
    registar CMD "ping -c $PING_PACOTES -W $PING_ESPERA $destino"
    saida=$(ping -c "$PING_PACOTES" -W "$PING_ESPERA" "$destino" 2>&1)
    rc=$?
    registar_saida "$saida"
    recebidos=$(grep -oE '[0-9]+ (packets )?received' <<< "$saida" | grep -oE '^[0-9]+')
    media=$(awk -F'/' '/^rtt|^round-trip/ {print $5}' <<< "$saida")
    if (( rc == 0 )); then
        resultado_teste 0 "$descricao ($destino): ${recebidos:-?}/$PING_PACOTES respostas, tempo médio ${media:-?} ms"
    else
        resultado_teste 1 "$descricao ($destino): sem resposta (${recebidos:-0}/$PING_PACOTES)"
    fi
}

# Resolução de nomes: primeiro pelo sistema, depois diretamente em cada servidor DNS
testar_dns() {
    local saida endereco servidor

    registar CMD "getent ahostsv4 $DOMINIO_TESTE"
    saida=$(timeout 15 getent ahostsv4 "$DOMINIO_TESTE" 2>&1)
    registar_saida "$saida"
    endereco=$(awk 'NR == 1 {print $1}' <<< "$saida")
    if [[ -n $endereco ]]; then
        resultado_teste 0 "Resolução DNS pelo sistema: $DOMINIO_TESTE -> $endereco"
    else
        resultado_teste 1 "Resolução DNS pelo sistema: não foi possível resolver $DOMINIO_TESTE"
    fi

    for servidor in "$DNS1" "$DNS2"; do
        if command -v dig &>/dev/null; then
            registar CMD "dig +short +time=2 +tries=1 A $DOMINIO_TESTE @$servidor"
            saida=$(dig +short +time=2 +tries=1 A "$DOMINIO_TESTE" @"$servidor" 2>&1)
        elif command -v nslookup &>/dev/null; then
            registar CMD "nslookup $DOMINIO_TESTE $servidor"
            saida=$(timeout 6 nslookup "$DOMINIO_TESTE" "$servidor" 2>&1 | awk '/^Address: / {print $2}')
        else
            msg_aviso "dig/nslookup não instalados: teste individual ao servidor $servidor ignorado."
            continue
        fi
        registar_saida "$saida"
        endereco=$(grep -m1 -E '^([0-9]{1,3}\.){3}[0-9]{1,3}$' <<< "$saida")
        if [[ -n $endereco ]]; then
            resultado_teste 0 "Servidor DNS $servidor responde: $DOMINIO_TESTE -> $endereco"
        else
            resultado_teste 1 "Servidor DNS $servidor não respondeu a $DOMINIO_TESTE"
        fi
    done
}

modulo_executar() {
    testar_interface_ativa
    testar_ip_atribuido
    testar_rota_omissao
    testar_ping "$GATEWAY" "Ping ao gateway"
    testar_ping "$IP_EXTERNO" "Ping a endereço externo"
    testar_dns
    return 0
}
