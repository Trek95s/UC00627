# config_rede – Automação da configuração de rede IPv4 em Linux

Script Bash modular que lista as interfaces de rede, configura um IPv4 estático (IP, prefixo, gateway e dois DNS), testa a conectividade e apresenta um resumo. Cada execução fica registada em `config_rede.log`.

## Estrutura

```
config_rede/
├── config_rede.sh            Script principal (main): carrega tudo e corre os módulos
├── config_rede.conf          Definições (DNS sugeridos, IP externo dos testes, ...)
├── lib/                      Funções partilhadas por todos os módulos
│   ├── comum.sh              Cores, mensagens, log e execução de comandos
│   ├── calculo_ip.sh         Conversões IPv4 e cálculo de rede/broadcast
│   ├── entrada.sh            Leitura de dados do utilizador
│   └── validacoes.sh         Validação de interface, IP, prefixo, gateway e DNS
├── modulos/                  Etapas, executadas por ordem numérica
│   ├── 10_verificacoes.sh    Privilégios de root e ferramentas necessárias
│   ├── 20_interface.sh       Lista as interfaces e escolhe a interface
│   ├── 30_parametros.sh      IP, prefixo, gateway e DNS
│   ├── 40_metodo.sh          Escolhe o método de configuração
│   ├── 50_confirmacao.sh     Mostra o que vai ser aplicado e pede confirmação
│   ├── 60_aplicacao.sh       Aplica a configuração com o método escolhido
│   ├── 70_testes.sh          Testes de conectividade
│   └── 80_resumo.sh          Resumo final
└── metodos/                  Formas de aplicar a configuração
    ├── nmcli.sh              NetworkManager (persistente)
    └── ip.sh                 iproute2 (temporária)
```

## Utilização

```bash
chmod +x config_rede.sh
sudo ./config_rede.sh                 # modo interativo
sudo ./config_rede.sh -h              # ajuda
sudo ./config_rede.sh -i ens33 -a 192.168.10.50 -p 24 -g 192.168.10.1 -d 1.1.1.1 -s 8.8.8.8 -y
```

Opções: `-i` interface, `-a` IP, `-p` prefixo, `-g` gateway, `-d` DNS primário, `-s` DNS secundário, `-m` método (`auto`, `nmcli`, `ip`), `-y` sem confirmação. Os dados que não forem passados por parâmetro são pedidos.

Códigos de saída: `0` sucesso, `1` erro, `2` configuração aplicada com testes falhados.

## Como funciona

1. O `config_rede.sh` lê o `config_rede.conf` e carrega todos os ficheiros de `lib/`.
2. Lê as opções da linha de comandos.
3. Executa, por ordem, cada ficheiro `modulos/NN_nome.sh`. Todos os módulos partilham as mesmas variáveis (`INTERFACE`, `IP`, `PREFIXO`, `GATEWAY`, `DNS1`, `DNS2`, `METODO`, ...), por isso cada etapa usa o que a anterior recolheu.
4. O módulo 40 escolhe um método de `metodos/` e o módulo 60 usa-o para aplicar a configuração.

Os ficheiros de `lib/`, `modulos/` e `metodos/` são carregados pelo script principal e não se executam sozinhos.

## Acrescentar uma etapa (módulo)

Criar um ficheiro em `modulos/` com o nome `NN_nome.sh`. O número `NN` define a ordem. Os módulos estão numerados de 10 em 10 para se poder pôr etapas no meio, por exemplo `75_backup.sh` entre os testes e o resumo. O módulo tem de definir `MODULO_DESCRICAO` e a função `modulo_executar`:

```bash
#!/usr/bin/env bash
MODULO_DESCRICAO="Nome que aparece no ecrã"

modulo_executar() {
    msg_info "Interface escolhida: $INTERFACE"
    # ... trabalho do módulo ...
    return 0    # diferente de 0 = erro, o script principal termina
}
```

Para desativar um módulo sem o apagar, basta mudar a extensão (por exemplo `70_testes.sh.off`).

## Acrescentar um método

Criar `metodos/<nome>.sh` (por exemplo `netplan.sh`) com as funções:

| Função | Obrigatória | O que faz |
|---|---|---|
| `<nome>_disponivel` | sim | Devolve 0 se o método pode configurar `$INTERFACE` neste sistema |
| `<nome>_descricao` | sim | Texto curto para o resumo |
| `<nome>_aplicar` | sim | Aplica a configuração; devolve diferente de 0 se falhar |
| `<nome>_avisos` | não | Avisos mostrados depois de o método ser escolhido |

O método passa a poder ser usado com `-m <nome>` e, se for acrescentado a `METODOS_PRIORIDADE` no `config_rede.conf`, também na escolha automática.
