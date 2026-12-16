#!/usr/bin/env bash
#
# lib/entrada.sh - Leitura de dados do utilizador
#
[[ ${BASH_SOURCE[0]} == "$0" ]] && { echo "Este ficheiro faz parte do config_rede.sh e não se executa sozinho. Use: sudo ./config_rede.sh" >&2; exit 1; }

# Obtém um valor: se veio por parâmetro valida-o (e termina se for inválido);
# senão pergunta ao utilizador até receber um valor válido.
# Uso: obter_parametro VARIAVEL "Pergunta" "valor_por_omissão" funcao_validacao [funcao_conversao]
obter_parametro() {
    local -n _destino=$1
    local pergunta=$2 omissao=$3 validador=$4 conversor=${5:-} resposta

    if [[ -n $_destino ]]; then
        [[ -n $conversor ]] && _destino=$("$conversor" "$_destino")
        "$validador" "$_destino" || abortar "$pergunta: $MSG_VALIDACAO"
        msg_ok "$pergunta: $_destino (recebido por parâmetro)"
        return 0
    fi

    while true; do
        if [[ -n $omissao ]]; then
            read -rp "  $pergunta [$omissao]: " resposta || abortar "Entrada de dados interrompida."
            resposta=${resposta:-$omissao}
        else
            read -rp "  $pergunta: " resposta || abortar "Entrada de dados interrompida."
        fi
        resposta=${resposta//[[:space:]]/}
        [[ -n $conversor ]] && resposta=$("$conversor" "$resposta")
        if "$validador" "$resposta"; then
            _destino=$resposta
            registar INFO "$pergunta: $resposta"
            return 0
        fi
        msg_erro "$MSG_VALIDACAO"
    done
}

# Pergunta de sim/não. Devolve 0 se a resposta for "s" ou "sim".
pergunta_sim_nao() {
    local resposta
    read -rp "  $1 [s/N]: " resposta || abortar "Entrada de dados interrompida."
    registar INFO "$1 -> ${resposta:-N}"
    [[ $resposta =~ ^([sS]|[sS][iI][mM])$ ]]
}
