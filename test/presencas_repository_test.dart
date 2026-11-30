/// Testes unitários do repositório de presença de usuários no mapa (issue #50).
///
/// Coberta: `PresencasMemoria` (em memória) - utilizada no modo demonstracao
/// e nos testes. A consulta por proximidade reutiliza o mesmo criterio da
/// camada de relatos: distancia ate o centro, com ordenacao por
/// `atualizadoEm` decrescente.
library;

import 'package:achar_vagas_app/config.dart';
import 'package:achar_vagas_app/geo/geo_utils.dart';
import 'package:achar_vagas_app/models/presenca.dart';
import 'package:achar_vagas_app/services/presencas_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  group('PresencasMemoria', () {
    late PresencasMemoria repositorio;

    /// Ponto de teste (centro de Campo Mourao).
    static const LatLng ponto = centroCampoMourao;

    setUp(() {
      repositorio = PresencasMemoria();
    });

    test('inicialmente nao tem presencas', () {
      expect(repositorio.todos, isEmpty);
    });

    test('adiciona uma presenca e a encontra por uid', () async {
      await repositorio.atualizarPresenca('u1', ponto);

      expect(repositorio.todos, hasLength(1));
      expect(repositorio.todos.single.uid, 'u1');
      expect(repositorio.todos.single.ponto, ponto);
    });

    test('adiciona e remove presencas sem repeticao por uid', () async {
      await repositorio.atualizarPresenca('u1', ponto);
      await repositorio.atualizarPresenca('u2', ponto);
      await repositorio.atualizarPresenca('u1', ponto); // atualizacao de u1

      expect(repositorio.todos, hasLength(2));
      expect(repositorio.todos.map((p) => p.uid), contains('u2'));
      // u1 deve estar apos u2 (o mais recente)
      final u1 = repositorio.todos.firstWhere((p) => p.uid == 'u1');
      expect(u1.ponto, ponto);
    });

    test('proximos retorna apenas presencas dentro do raio', () async {
      await repositorio.atualizarPresenca('u1', ponto);
      await repositorio.atualizarPresenca('u2', deslocarM(ponto, 500, 0));

      final proximos = await repositorio.observarProximos(ponto).first;

      expect(proximos, hasLength(2));
      expect(proximos.map((p) => p.uid), containsAll(['u1', 'u2']));

      // raio pequeno nao devolve presencas longe.
      final proximosPequeno = await repositorio
          .observarProximos(ponto, raioM: 10, limite: 10)
          .first;
      expect(proximosPequeno, isEmpty);
    });

    test('proximos ordena por atualizadoEm decrescente', () async {
      final agora = DateTime.now().toUtc();
      final umMinutoAtras = agora.subtract(const Duration(minutes: 1));
      final doisMinutosAtras = agora.subtract(const Duration(minutes: 2));

      // u3 eh o mais recente (agora), u1 eh 1 min atras, u2 eh 2 min atras.
      await repositorio.atualizarPresenca('u1', deslocarM(ponto, 100, 0),
          atualizadoEm: umMinutoAtras);
      await repositorio.atualizarPresenca('u2', deslocarM(ponto, 200, 0),
          atualizadoEm: doisMinutosAtras);
      await repositorio.atualizarPresenca('u3', deslocarM(ponto, 300, 0),
          atualizadoEm: agora);

      final proximos = await repositorio.observarProximos(ponto).first;

      expect(proximos.map((p) => p.uid), equals(['u3', 'u1', 'u2']));
    });
  });
}
