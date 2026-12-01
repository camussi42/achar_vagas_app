/// Teste de widget: o mapa mostra os marcadores dos outros usuarios (issue #50).
///
/// Usa um [AmbienteApp] com repositorios em memoria e posicao fixa, sem rede e
/// sem Firebase.
library;

import 'package:achar_vagas_app/ambiente.dart';
import 'package:achar_vagas_app/config.dart';
import 'package:achar_vagas_app/models/presenca.dart';
import 'package:achar_vagas_app/services/localizacao.dart';
import 'package:achar_vagas_app/services/presencas_repository.dart';
import 'package:achar_vagas_app/services/relatos_repository.dart';
import 'package:achar_vagas_app/services/trechos_repository.dart';
import 'package:achar_vagas_app/ui/tela_mapa.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'apoio/tiles_falsos.dart';

void main() {
  const uidProprio = 'teste';
  const ponto = centroCampoMourao;

  late PresencasMemoria presencas;

  setUp(() async {
    presencas = PresencasMemoria();
    await presencas.atualizar(Presenca.novo(
      uid: 'u1',
      ponto: LatLng(ponto.latitude + 0.0005, ponto.longitude),
    ));
    await presencas.atualizar(Presenca.novo(
      uid: 'u2',
      ponto: LatLng(ponto.latitude, ponto.longitude + 0.0005),
    ));
  });

  Future<void> abrir(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: TelaMapa(
          ambiente: AmbienteApp(
            usandoFirebase: false,
            uid: uidProprio,
            localizacao: const LocalizacaoFixa(ponto),
            relatos: RelatosMemoria(),
            trechos: TrechosMemoria(),
            presencas: presencas,
          ),
          tileProvider: TilesFalsos(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
  }

  testWidgets('mostra um marcador para cada outro usuario proximo',
      (tester) async {
    await abrir(tester);

    expect(find.byKey(chaveMarcadorUsuario), findsOneWidget);
    expect(find.byKey(chaveMarcadorOutroUsuario), findsNWidgets(2));
  });

  testWidgets('a propria presenca nao vira marcador de outro usuario',
      (tester) async {
    await presencas.atualizar(Presenca.novo(uid: uidProprio, ponto: ponto));
    await abrir(tester);

    expect(find.byKey(chaveMarcadorOutroUsuario), findsNWidgets(2));
  });

  testWidgets('presenca que sai some do mapa', (tester) async {
    await abrir(tester);
    await presencas.remover('u1');
    await tester.pump();

    expect(find.byKey(chaveMarcadorOutroUsuario), findsOneWidget);
  });
}
