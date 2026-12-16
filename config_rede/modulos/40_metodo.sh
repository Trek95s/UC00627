#!/usr/bin/env bash
#
# Módulo 40 - Método de configuração
# Carrega os métodos da pasta metodos/ e escolhe o que vai ser usado:
#   - com "-m auto", o primeiro utilizável pela ordem de METODOS_PRIORIDADE;
#   - com "-m <nome>", o método pedido (se puder ser usado nesta interface).
#
# Cada método é um ficheiro metodos/<nome>.sh com as funções:
#   <nome>_disponivel  devolve 0 se o método pode configurar $INTERFACE
#   <nome>_descricao   texto curto para o resumo
#   <nome>_aplicar     aplica a configuração (devolve diferente de 0 se falhar)
#   <nome>_avisos      (opcional) avisos mostrados depois de o método ser escolhido
#
[[ ${BASH_SOURCE[0]} == "$0" ]] && { echo "Este ficheiro faz parte do config_rede.sh e não se executa sozinho. Use: sudo ./config_rede.sh" >&2; exit 1; }

MODULO_DESCRICAO="Método de configuração"
METODOS_CARREGADOS=()

carregar_metodos() {
    local ficheiro nome

    for ficheiro in "$DIR_METODOS"/*.sh; do
        [[ -e $ficheiro ]] || continue
        nome=$(basename "$ficheiro" .sh)
        if ! source "$ficheiro"; then
            msg_aviso "O método '$nome' não pôde ser carregado e foi ignorado."
            continue
        fi
        if declare -F "${nome}_disponivel" "${nome}_descricao" "${nome}_aplicar" >/dev/null; then
            METODOS_CARREGADOS+=("$nome")
        else
            msg_aviso "O método '$nome' não define as funções obrigatórias e foi ignorado."
        fi
    done
    (( ${#METODOS_CARREGADOS[@]} > 0 )) || abortar "Não foi encontrado nenhum método válido em $DIR_METODOS."
    msg_info "Métodos instalados: ${METODOS_CARREGADOS[*]}"
}

metodo_carregado() {
    local nome
    for nome in "${METODOS_CARREGADOS[@]}"; do
        [[ $nome == "$1" ]] && return 0
    done
    return 1
}

modulo_executar() {
    local candidato

    carregar_metodos

    # Se a ordem de preferência não estiver definida, usa a ordem dos ficheiros
    [[ -v METODOS_PRIORIDADE ]] || METODOS_PRIORIDADE=("${METODOS_CARREGADOS[@]}")

    if [[ $METODO == auto ]]; then
        for candidato in "${METODOS_PRIORIDADE[@]}"; do
            if metodo_carregado "$candidato" && "${candidato}_disponivel"; then
                METODO=$candidato
                break
            fi
        done
        [[ $METODO == auto ]] && abortar "Nenhum método (${METODOS_PRIORIDADE[*]}) consegue configurar $INTERFACE."
        msg_info "Seleção automática pela ordem: ${METODOS_PRIORIDADE[*]}"
    else
        metodo_carregado "$METODO" || abortar "O método '$METODO' não está disponível (instalados: ${METODOS_CARREGADOS[*]})."
        "${METODO}_disponivel" || abortar "O método '$METODO' não consegue configurar $INTERFACE neste sistema. Experimente -m auto."
    fi

    if declare -F "${METODO}_avisos" >/dev/null; then
        "${METODO}_avisos"
    fi
    msg_ok "Método escolhido: $METODO - $("${METODO}_descricao")"
    return 0
}
