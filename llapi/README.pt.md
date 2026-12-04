# Astrocade — LLAPI 1.2, ativo por defeito

Candidato de fonte baseado no último `master` oficial verificado, `5173e5078933769095813ce8edb7fd2f574755cf` (release de 3 de junho de 2026). O menu principal mostra **LLAPI 1.2 - Default On**. Esse texto indica a versão e a configuração inicial; o estado observado de cada porta aparece separadamente no **Controller Guide**.

## Escolher o comando

Em **Controller Inputs**, P1 e P2 têm escolhas independentes:

| Escolha | Valor guardado | Comportamento |
|---|---:|---|
| Bally LLAPI | 0, predefinição | ID 42; quatro direções, gatilho e dial analógico nativo. |
| Analog raw LLAPI | 1 | Perfil alternativo manual: HAT, botão bruto 0 e eixo principal X como dial. |
| Digital raw LLAPI | 2 | HAT e botão bruto 0; o dial continua a usar a seleção **Paddle** nativa/USB. |
| USB | 3 | Desativa o transporte LLAPI dessa porta e conserva todos os controlos USB nativos. |

O código **não muda o perfil quando deteta um comando**. Um ID incompatível com o perfil Bally não assume o controlo do jogo; o Guide continua a mostrá-lo como **Other LLAPI**. Sem relatório válido, a porta conserva a entrada USB. Um relatório LLAPI válido e neutro substitui as direções e o gatilho USB dessa porta, evitando mistura acidental.

O Guide mostra **USB selected**, **No LLAPI report**, **Bally ID42** ou **Other LLAPI**. Ao abrir o OSD, conserva a última observação anterior à pausa do transporte. O OSD, o reset, um relatório incompleto ou a perda de ligação invalidam a entrada LLAPI. Não é necessário um seletor global adicional no OSD.

## Dial e funções nativas

O perfil Bally conserva diretamente os oito bits do **Dial**, byte 11 de `GET_CONTROLLER_STATUS`: são 256 valores, sem conversão em esquerda/direita, limiar ou recorte. O sentido e o alcance físicos ainda precisam de ensaio com o comando e o firmware reais.

O perfil Analog raw usa o eixo principal X, byte 4. A transformação reproduz a direção da opção USB nativa **Left Stick X** após converter a representação sem sinal do LLAPI para a representação com sinal do HPS. Os perfis raw são escolhas explícitas para comandos alternativos; não garantem um mapeamento universal de todos os modelos ou modos do adaptador.

Os jogadores USB 3 e 4, os quatro modos de stick e o paddle nativo, o teclado PS/2, o teclado numérico e as operações do Astrocade permanecem no circuito original. Os bits USB 5–31 de P1/P2 continuam disponíveis mesmo quando o LLAPI recebe direções e gatilho. **Swap Joysticks** troca o conjunto direção/gatilho/dial dos primeiros dois jogadores. As quatro entradas de paddle continuam a usar a combinação nativa selecionada pela máquina.

O Bally não tem um botão Start próprio; não foi inventado um atalho que consuma uma combinação normal do comando nativo. O menu continua acessível por USB/teclado. Nos dois perfis raw, a combinação explícita Down + botão bruto 5 + botão bruto 0 pede o OSD e neutraliza as direções/gatilho enquanto é mantida.

## Origem do mapa e ligação física

O [contrato oficial de integração Bliss-Box](https://bliss-box.com/pages/integration) define o ID no byte 0, botões nos bytes 1–3, eixos nos bytes 4–11 e HAT no byte 12. A [documentação da API](https://docs.google.com/document/d/12XpxrmKYx_jgfEPyw-O2zex1kTQZZ-NSBdLO2RQPRzM/edit) identifica Bally como ID 42. O [layout Bally do fabricante](https://github.com/ulao/DeviceBuddy/blob/ebebde02951e61784d5d69d52e54f45d07fdb6ca/controllers/bally.layout) e o [seu seletor de identidade](https://github.com/ulao/DeviceBuddy/blob/ebebde02951e61784d5d69d52e54f45d07fdb6ca/bliss_box_api.js) confirmam gatilho, dial e HAT; o layout USB não inclui o cabeçalho ID, daí a diferença de um byte em relação ao LLAPI. Os factos e as referências estão em [CONTROLLER-MAP.json](CONTROLLER-MAP.json). Não foi copiado firmware do fabricante.

O [cabo DB9 Bliss-Box listado pela UltimateMiSTer](https://ultimatemister.com/product/hdmi-sega-atari-amiga-db9/) inclui Bally entre as aplicações indicadas. É um cabo de entrada para a família Bliss-Box/BlisSTer; não equivale a um adaptador SNAC direto. A posse e a validação física deste cabo Bally não são presumidas neste candidato. O perfil utiliza o transporte LLAPI do BlisSTer, ou um adaptador GPA com a ligação e adaptação de nível apropriadas.

O core original libertava `USER_OUT`; a integração acrescenta um único seletor para os dois transportes. Com P1 e P2 em USB todos os pinos voltam a ser libertados. O comportamento de multiplexagem física da plataforma, incluindo a seleção de áudio I2S por SW1, continua o do upstream.

## Estado e validação

Esta revisão é uma tentativa de compilação com a disposição física `SEED 2`, ainda sem RBF correspondente. A revisão anterior, com `SEED 1`, gerou um RBF no [run 47442271150](https://github.com/MiSTer-LLAPI/Astrocade_MiSTer/actions/runs/47442271150), mas o timing multicorner mediu uma violação de hold de **−0,020 ns**, com TNS **−0,020 ns**, no canto Fast 1100mV 100C. O caminho pertence à instrumentação JTAG `sld_hub:auto_hub`, entre `irf_reg[12][4]` e `shadow_irf_reg[12][4]`. A compilação, o STA nativo, a leitura das constraints e os testes funcionais passaram; o timing global continuou reprovado.

A nova tentativa altera apenas o seed do fitter, de 1 para 2, e atualiza a validação exata dessa escolha. A lógica RTL, os relógios, as constraints e os limites de aceitação permanecem iguais. Não é uma garantia de correção; será preciso verificar o novo relatório. Não há pesquisa automática de seeds. Os artefactos e o diagnóstico anteriores são preservados. Não houve ensaios físicos; a eventual distribuição continua destinada a **`_SNAC+LLAPI Enhanced/_Experimental`**, preservando os cores clássicos.

A suite funcional cobre os 256 IDs, as quatro escolhas por porta, os 256 valores de dial, o menu/Guide, quatro jogadores USB, 18 teclas, cinco opções de paddle, a troca de jogadores, relatórios seriais reais nos dois pares de pinos e a passagem atómica entre relógios. O teste extrai o circuito de entrada do próprio top; duas inicializações de arrays e uma declaração procedural têm apenas uma tradução equivalente na cópia de simulação para compatibilidade com Icarus. A fonte nativa fica intacta.

O protocolo e o adaptador LLAPI 1.2 são cópias exatas da referência revista. O mailbox transfere 30 bits consumidos e validade de cada porta. Há 66 limites físicos de rede, de 8 ns, e preservação restrita à entidade do mailbox contra duplicação/retiming. A leitura bem-sucedida dessas constraints **não constitui validação física completa de CDC**. Essa análise de caminhos completos em todos os cantos, a calibração do dial e o ensaio com cabos/comandos continuam pendentes.

O wrapper nativo do PLL não exporta `locked`. Os PLLs, relógios e reset da máquina são preservados; os resets locais do transporte/mailbox têm inicialização, asserção assíncrona e desativação sincronizada em cada domínio.

Ver [BUILD-RECIPE.md](BUILD-RECIPE.md), [HARDWARE-TEST.pt.md](HARDWARE-TEST.pt.md) e [UPSTREAM.json](UPSTREAM.json).
