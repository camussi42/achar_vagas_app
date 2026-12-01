import 'package:achar_vagas_app/geo/geohash.dart';
import 'package:achar_vagas_app/geo/trecho_id.dart';
import 'package:achar_vagas_app/models/presenca.dart';
import 'package:achar_vagas_app/models/relato.dart';
import 'package:achar_vagas_app/services/relatos_repository.dart';
import 'package:achar_vagas_app/services/trechos_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

/// Conversao das linhas do Supabase (issue #60) e regras da consulta que
/// rodam no cliente. A ida e volta ao banco de verdade fica em
/// `test_supabase/` (precisa do `supabase start`).
void main() {
  const ponto = LatLng(-24.0430793, -52.3772141);
  const idTrecho = 'gers:c1d70afe-a7de-4b73-a41c-e92526ab72f9';
  final agora = DateTime.now().toUtc();

  test('inicioJanelaRelatos cobre a validade com a folga de relogio', () {
    expect(
      inicioJanelaRelatos(agora),
      agora.subtract(validadeRelatoPadrao + margemJanelaRelatos),
    );
  });

  group('relatoDaLinha', () {
    Map<String, dynamic> linha({
      Object? quantidade,
      Object? precisao,
    }) => <String, dynamic>{
      'id': '0b7f6c2e-1a1b-4c3d-9e8f-0123456789ab',
      'uid': '5f1e2d3c-4b5a-6978-8a9b-0c1d2e3f4a5b',
      'trecho_id': idTrecho,
      'tipo': 'lotado',
      'lat': ponto.latitude,
      'lng': ponto.longitude,
      'geohash': geohashCodificar(ponto.latitude, ponto.longitude, precisao: 9),
      'geohash_consulta': geohashCodificar(
        ponto.latitude,
        ponto.longitude,
        precisao: precisaoGeohashConsulta,
      ),
      'precisao_m': precisao,
      'quantidade_vagas': quantidade,
      // o PostgREST devolve timestamptz como texto ISO com fuso
      'criado_em': '2026-12-01T18:30:00.123456+00:00',
      'expira_em': '2026-12-01T18:50:00.123456+00:00',
    };

    test('le todos os campos da tabela relatos', () {
      final relato = relatoDaLinha(linha(quantidade: 3, precisao: 8));

      expect(relato.id, '0b7f6c2e-1a1b-4c3d-9e8f-0123456789ab');
      expect(relato.uid, '5f1e2d3c-4b5a-6978-8a9b-0c1d2e3f4a5b');
      expect(relato.trechoId, TrechoId.parse(idTrecho));
      expect(relato.tipo, TipoRelato.lotado);
      expect(relato.ponto, ponto);
      expect(relato.geohash, hasLength(9));
      expect(relato.geohashConsulta, hasLength(precisaoGeohashConsulta));
      expect(relato.precisaoM, 8.0);
      expect(relato.quantidadeVagas, 3);
      expect(relato.criadoEm, DateTime.utc(2026, 12, 1, 18, 30, 0, 123, 456));
      expect(relato.criadoEm.isUtc, isTrue);
    });

    test('quantidade e precisao sao opcionais', () {
      final relato = relatoDaLinha(linha());

      expect(relato.quantidadeVagas, isNull);
      expect(relato.precisaoM, isNull);
    });
  });

  test('trechoDaLinha le geometria em jsonb e o centroide', () {
    final trecho = trechoDaLinha(<String, dynamic>{
      'id': idTrecho,
      'via': 'Rua São Paulo',
      'classe': 'residential',
      'municipio': 'Campo Mourão',
      'uf': 'PR',
      'geometria': <List<double>>[
        <double>[-24.0430, -52.3780],
        <double>[-24.0431, -52.3765],
      ],
      'centroide_lat': -24.04305,
      'centroide_lng': -52.37725,
      'geohash_consulta': '6gkzqb',
      'release': '2026-08-19.0',
      'atualizado_em': '2026-11-01T00:00:00+00:00',
    });

    expect(trecho.id.canonico, isTrue);
    expect(trecho.rotulo, 'Rua São Paulo');
    expect(trecho.geometria, hasLength(2));
    expect(trecho.geometria.first, const LatLng(-24.0430, -52.3780));
    expect(trecho.centroide, const LatLng(-24.04305, -52.37725));
    expect(trecho.geohash, '6gkzqb');
    expect(trecho.atualizadoEm, DateTime.utc(2026, 11, 1));
  });

  test('presenca vai e volta pela linha da tabela presencas', () {
    final presenca = Presenca.novo(uid: 'u1', ponto: ponto);
    final linha = presenca.paraLinha();

    // o horario e do servidor: o cliente nao manda atualizado_em
    expect(linha.containsKey('atualizado_em'), isFalse);

    final lida = Presenca.daLinha(<String, dynamic>{
      ...linha,
      'atualizado_em': '2026-12-01T18:30:00+00:00',
    });
    expect(lida.uid, 'u1');
    expect(lida.ponto, ponto);
    expect(lida.geohashConsulta, presenca.geohashConsulta);
    expect(lida.atualizadoEm, DateTime.utc(2026, 12, 1, 18, 30));
  });
}
