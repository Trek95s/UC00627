#!/usr/bin/env bash
#
# Módulo 60 - Aplicação da configuração
# Chama a função <método>_aplicar do método escolhido no módulo 40.
#
[[ ${BASH_SOURCE[0]} == "$0" ]] && { echo "Este ficheiro faz parte do config_rede.sh e não se executa sozinho. Use: sudo ./config_rede.sh" >&2; exit 1; }

MODULO_DESCRICAO="Aplicação da configuração"

modulo_executar() {
    "${METODO}_aplicar" || abortar "A configuração não foi concluída. A configuração anterior está registada em $LOG_FILE."

    # Pequena pausa para a interface e as rotas estabilizarem antes dos testes
    sleep "${PAUSA_APOS_APLICAR:-2}"
    return 0
}
