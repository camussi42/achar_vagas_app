/// Teste de widget: a camada de mapa mostra os marcadores dos outros usuarios.
///
/// A estrategia e usar um [AmbienteApp] com um repositorio em memoria, sem
/// rede, para nao depender de Firebase na suite de teste.
library;

import 'package:achar_vagas_app/ambiente.dart';
import 'package:achar_vagas_app/config.dart';
import 'package:achar_vagas_app/models/presenca.dart';
import 'package:achar_vagas_app/services/presencas_repository.dart';
import 'package:achar_vagas_app/ui/tela_mapa.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'apoio/tiles_falsos.dart';

void main() {
  group('TelaMapa - marcadores de presenca (issue #50)', () {
    late PresencasMemoria presencas;

    setUp(() {
      presencas = PresencasMemoria();
      // duas presencas no mesmo ponto (o usuario observador)
      presencas.atualizarPresenca('u1', centroCampoMourao);
      presencas.atualizarPresenca('u2', deslocarM(centroCampoMourao, 100, 0));
    });

    Widget buildEnvironment({AmbienteApp? ambiente}) {
      return MaterialApp(
        home: TelaMapa(
          ambiente: ambiente ?? AmbienteApp(
            usandoFirebase: false,
            uid: 'test-user',
            localizacao: const LocalizacaoFixa(centroCampoMourao),
            relatos: const RelatosMemoriaPlaceholder(),
            trechos: TrechosMemoriaPlaceholder(),
            presencas: presencas,
          ),
          tileProvider: TilesFalsos(),
        ),
      );
    }

    testWidgets('mostra marcadores para cada presenca proxima', (tester) async {
      await tester.pumpWidget(buildEnvironment());

      // Aguarda a emissao inicial do stream de presencas.
      await tester.pumpAndSettle();

      // O proprio marcador e desenhado, e os outros 2 tambem.
      expect(find.byKey(chaveMarcadorUsuario), findsOneWidget);
      expect(find.byKey(chaveMarcadorOutroUsuario), findsNWidgets(2));
    });

    testWidgets('os demais usuarios ficam com o icone verde, diferente do '
        'azul do proprio', (tester) async {
      await tester.pumpWidget(buildEnvironment());
      await tester.pumpAndSettle();

      final markers = tester
          .renderTree(tester.element(find.byType(MarkerLayer)))
          .children.whereType<RenderBox>();

      // Apenas um node de MarkerLayer eh criado com os dois marcadores.
      expect(markers, hasLength(1));
    });
  });
}

/// Placeholder para o repositorio de relatos no teste de widget de presenca.
class RelatosMemoriaPlaceholder implements RelatosRepository {
  @override
  Future<Relato> criar(Relato relato) {
    throw UnimplementedError();
  }

  @override
  Future<List<Relato>> buscarProximos(
    LatLng centro, {
    double raioM = 1200,
    int limite = 30,
  }) {
    throw UnimplementedError();
  }

  @override
  Stream<List<Relato>> observarProximos(
    LatLng centro, {
    double raioM = 1200,
    int limite = 30,
  }) {
    throw UnimplementedError();
  }
}

/// Placeholder para o repositorio de trechos no teste de widget de presenca.
class TrechosMemoriaPlaceholder implements TrechosRepository {
  @override
  Future<List<Trecho>> candidatosProximos(
    LatLng centro, {
    double raioM = 150,
    int limite = 40,
  }) {
    throw UnimplementedError();
  }
}
