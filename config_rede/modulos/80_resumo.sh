#!/usr/bin/env bash
#
# Módulo 80 - Resumo final
# Mostra a configuração aplicada e o resultado de cada teste.
#
[[ ${BASH_SOURCE[0]} == "$0" ]] && { echo "Este ficheiro faz parte do config_rede.sh e não se executa sozinho. Use: sudo ./config_rede.sh" >&2; exit 1; }

MODULO_DESCRICAO="Resumo da configuração aplicada"

mostrar_resultados_testes() {
    local item marca
    printf '  %sTestes:%s %d com sucesso, %d com falha\n' "$NEGRITO" "$RESET" "$TESTES_OK" "$TESTES_FALHA"
    registar RESUMO "Testes: $TESTES_OK com sucesso, $TESTES_FALHA com falha"
    for item in "${RESULTADOS[@]}"; do
        if [[ ${item%%|*} == OK ]]; then
            marca="${VERDE}[ OK ]${RESET}"
        else
            marca="${VERMELHO}[FALHA]${RESET}"
        fi
        printf '    %s %s\n' "$marca" "${item#*|}"
    done
    echo
}

modulo_executar() {
    local estado
    estado=$(< "/sys/class/net/$INTERFACE/operstate")

    linha_resumo "Máquina" "$HOSTNAME"
    linha_resumo "Interface" "$INTERFACE ($(< "/sys/class/net/$INTERFACE/address"))"
    linha_resumo "Estado" "${estado^^}"
    linha_resumo "Endereço IPv4" "$IP/$PREFIXO"
    linha_resumo "Máscara de rede" "$(int_para_ip "$NET_MASC")"
    linha_resumo "Rede / Broadcast" "$(int_para_ip "$NET_REDE") / $(int_para_ip "$NET_BCAST")"
    linha_resumo "Gateway" "$GATEWAY"
    linha_resumo "DNS" "$DNS1, $DNS2"
    linha_resumo "Método" "$METODO - $("${METODO}_descricao")"
    linha_resumo "Registo (log)" "$LOG_FILE"
    echo

    mostrar_resultados_testes

    if (( TESTES_FALHA == 0 )); then
        msg_ok "Configuração concluída e todos os testes passaram."
    elif (( TESTES_FALHA == 1 )); then
        msg_aviso "Configuração aplicada, mas 1 teste falhou. Consulte $LOG_FILE."
    else
        msg_aviso "Configuração aplicada, mas $TESTES_FALHA testes falharam. Consulte $LOG_FILE."
    fi
    return 0
}
