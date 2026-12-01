/// Testes unitarios do repositorio de presenca de usuarios no mapa (issue #50).
///
/// Coberta: `PresencasMemoria` (modo demonstracao e testes). A consulta por
/// proximidade usa a distancia ate o centro e ordena por `atualizadoEm`
/// decrescente.
library;

import 'package:achar_vagas_app/config.dart';
import 'package:achar_vagas_app/models/presenca.dart';
import 'package:achar_vagas_app/services/presencas_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

/// ~[metros] ao norte de [ponto] (1 grau de latitude ~ 111 km).
LatLng aoNorte(LatLng ponto, double metros) =>
    LatLng(ponto.latitude + metros / 111320, ponto.longitude);

void main() {
  const ponto = centroCampoMourao;

  group('PresencasMemoria', () {
    late PresencasMemoria repositorio;

    setUp(() => repositorio = PresencasMemoria());
    tearDown(() => repositorio.descartar());

    test('inicialmente nao tem presencas', () {
      expect(repositorio.todas, isEmpty);
    });

    test('atualizar grava a presenca por uid', () async {
      await repositorio.atualizar(Presenca.novo(uid: 'u1', ponto: ponto));

      expect(repositorio.todas, hasLength(1));
      expect(repositorio.todas.single.uid, 'u1');
      expect(repositorio.todas.single.ponto, ponto);
    });

    test('o mesmo uid substitui a presenca anterior', () async {
      await repositorio.atualizar(Presenca.novo(uid: 'u1', ponto: ponto));
      await repositorio.atualizar(Presenca.novo(uid: 'u2', ponto: ponto));
      final novoPonto = aoNorte(ponto, 50);
      await repositorio.atualizar(Presenca.novo(uid: 'u1', ponto: novoPonto));

      expect(repositorio.todas, hasLength(2));
      final u1 = repositorio.todas.firstWhere((p) => p.uid == 'u1');
      expect(u1.ponto, novoPonto);
    });

    test('remover tira a presenca do uid', () async {
      await repositorio.atualizar(Presenca.novo(uid: 'u1', ponto: ponto));
      await repositorio.remover('u1');

      expect(repositorio.todas, isEmpty);
    });

    test('buscarProximas devolve so quem esta dentro do raio', () async {
      await repositorio.atualizar(Presenca.novo(uid: 'u1', ponto: ponto));
      await repositorio
          .atualizar(Presenca.novo(uid: 'u2', ponto: aoNorte(ponto, 500)));

      final proximas = await repositorio.buscarProximas(ponto, raioM: 1000);
      expect(proximas.map((p) => p.uid), containsAll(<String>['u1', 'u2']));

      final raioPequeno = await repositorio.buscarProximas(ponto, raioM: 10);
      expect(raioPequeno.map((p) => p.uid), <String>['u1']);
    });

    test('buscarProximas ordena por atualizadoEm decrescente', () async {
      final agora = DateTime.now().toUtc();
      await repositorio.atualizar(Presenca.novo(
        uid: 'u1',
        ponto: aoNorte(ponto, 100),
        atualizadoEm: agora.subtract(const Duration(minutes: 1)),
      ));
      await repositorio.atualizar(Presenca.novo(
        uid: 'u2',
        ponto: aoNorte(ponto, 200),
        atualizadoEm: agora.subtract(const Duration(minutes: 2)),
      ));
      await repositorio.atualizar(Presenca.novo(
        uid: 'u3',
        ponto: aoNorte(ponto, 300),
        atualizadoEm: agora,
      ));

      final proximas = await repositorio.buscarProximas(ponto);

      expect(proximas.map((p) => p.uid), <String>['u3', 'u1', 'u2']);
    });

    test('observarProximas emite a lista atual e cada mudanca', () async {
      await repositorio.atualizar(Presenca.novo(uid: 'u1', ponto: ponto));

      final emissoes = repositorio.observarProximas(ponto).take(3).toList();
      // deixa o stream emitir a lista inicial antes das mudancas
      await Future<void>.delayed(Duration.zero);
      await repositorio.atualizar(Presenca.novo(uid: 'u2', ponto: ponto));
      await repositorio.remover('u1');

      final listas = await emissoes;
      expect(listas[0].map((p) => p.uid), <String>['u1']);
      expect(listas[1].map((p) => p.uid).toSet(), <String>{'u1', 'u2'});
      expect(listas[2].map((p) => p.uid), <String>['u2']);
    });
  });

  group('Presenca', () {
    test('validaEm respeita o TTL', () {
      final agora = DateTime.now().toUtc();
      final presenca = Presenca.novo(
        uid: 'u1',
        ponto: ponto,
        atualizadoEm: agora.subtract(const Duration(minutes: 5)),
      );

      expect(presenca.validaEm(agora, ttlPresencaPadrao), isTrue);
      expect(
        presenca.validaEm(
          agora.add(const Duration(minutes: 6)),
          ttlPresencaPadrao,
        ),
        isFalse,
      );
    });
  });
}
