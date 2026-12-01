titulo: "Ir até aqui" em qualquer zona/setor, mesmo sem relato

historia: como motorista, quero tocar em qualquer zona/setor do mapa (mesmo em
ruas sem relato recente) e usar o botão "Ir até aqui" para abrir a rota até
aquele ponto no app de mapas.

o que muda:

- `lib/ui/camadas_mapa.dart`: `combinar` agora inclui todos os trechos
  resolvidos da consulta (com ou sem relato), não apenas os que têm relato
  válido. Trecho sem relato vira camada com estado `desconhecido`.
- `lib/ui/tela_mapa.dart`: a linha (ou círculo) de trecho sem relato é
  desenhada **transparente**: o mapa continua sem cor onde não há relato, mas
  o toque acerta a geometria e abre o detalhe. Trecho com relato não muda.
- o detalhe (`lib/ui/detalhe_trecho.dart`) não mudou: a tela sempre passa o
  `onIrAteAqui`, então o botão aparece em toda zona tocada; sem relato a folha
  já mostrava "Nenhum relato válido agora". A folha fecha antes de sair para o
  app de mapas e o aviso "Nenhum app de mapas" aparece sobre o mapa.
- `README.md`: tocar em qualquer trecho abre o detalhe, com ou sem relato.
- testes: `combinar` devolve camada neutra para trecho sem relato
  (`test/camadas_mapa_test.dart`); em `test/tela_mapa_test.dart`, rua sem
  relato fica transparente e o toque abre o detalhe com a rota até o
  centroide, área aproximada sem relato idem, e sem app de mapas o aviso
  aparece sem erro.

fora do escopo:

- a camada de polígonos dos setores (#47) ainda não existe; quando existir,
  segue o mesmo padrão (polígono transparente sem relato, com hit test).

como testar:

1. `flutter test` e `flutter analyze`
2. no app publicado, tocar numa rua do centro sem cor: a folha abre com
   "Nenhum relato válido agora" e o "Ir até aqui" abre a rota até o meio da rua
3. tocar numa rua pintada: comportamento igual ao de antes
