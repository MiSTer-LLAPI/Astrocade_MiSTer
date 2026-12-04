# Ensaio físico pendente — Astrocade

Registar modelo do adaptador BlisSTer/GPA, versão exata do firmware, cabo de entrada,
comando e revisão/sha256 do RBF efetivamente ensaiado. Não basta um conector DB9
ter o mesmo formato para comprovar compatibilidade elétrica ou LLAPI.

1. Arrancar sem configuração guardada: confirmar **LLAPI 1.2 - Default On**, P1/P2
   em **Bally LLAPI**, ausência de comandos fantasma e funcionamento do teclado.
2. Ligar um Bally e verificar **Bally ID42** no Guide de cada porta. Consultar as
   instruções de deteção do firmware; certas combinações antigas requerem manter
   o gatilho premido ao ligar. Confirmar o cabo/extensão apropriados com a
   [tabela de compatibilidade do fabricante](https://docs.google.com/spreadsheets/d/1oMFpFBTok4IsV2DBt48HlUafx2qMWoTxGjpKMFjfSDM/edit).
3. Verificar quatro direções, diagonais e gatilho. Rodar o dial lentamente entre
   extremos, observar monotonia, sentido, centro e alcance num programa adequado.
   A integração conserva o byte nativo; os extremos físicos não estão calibrados.
4. Repetir nas duas portas em simultâneo; testar **Swap Joysticks** e confirmar
   que direções, gatilho e dial mudam juntos. Manter USB P3/P4 em uso.
5. Abrir/fechar OSD enquanto se mantém um controlo, desligar/ligar o cabo e fazer
   reset/carregamento de cartucho. Confirmar que não reaparece um estado antigo.
6. Escolher USB numa porta e depois nas duas. Confirmar independência, teclado
   numérico/operadores, todas as opções Paddle e libertação do USER port.
7. Ensaiar manualmente os perfis raw com um comando alternativo conhecido; o
   Guide pode mostrar **Other LLAPI**. Confirmar que a deteção nunca altera a
   opção guardada e que o eixo X do perfil Analog raw tem a direção pretendida.
8. Conservar recibos separados para funcionalidade física, compatibilidade de
   cabo/firmware, timing Quartus e análise física completa CDC. Um resultado de
   uma categoria não aprova automaticamente as restantes.

Até esse ensaio, o destino permanece **`_SNAC+LLAPI Enhanced/_Experimental`**.
