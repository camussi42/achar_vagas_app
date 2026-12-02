/// Testes do resolvedor canonico Overture (issue #56).
///
/// Sem rede, sem Supabase e sem widgets: usa [TrechosMemoria] com trechos de
/// geometria em linha reta, seguindo o padrao de `trechoDeTeste` de
/// test/tela_mapa_test.dart.
///
/// 1 grau de latitude = 111320 m.
library;

import 'package:achar_vagas_app/geo/geohash.dart';
import 'package:achar_vagas_app/geo/resolver_overture.dart';
import 'package:achar_vagas_app/geo/trecho_id.dart';
import 'package:achar_vagas_app/models/trecho.dart';
import 'package:achar_vagas_app/services/trechos_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

const double metrosPorGrauLatitude = 111320;
double grausLat(double metros) => metros / metrosPorGrauLatitude;

/// Ponto de referencia dos testes (Campo Mourao - PR).
const LatLng base = LatLng(-24.045500, -52.379000);

/// Rua em linha reta (este-oeste) centrada em [centro], com [via] e [id].
Trecho ruaEm(LatLng centro, String via, String id) {
  return Trecho(
    id: TrechoId.overture(id),
    via: via,
    centroide: centro,
    geohash: geohashCodificar(
      centro.latitude,
      centro.longitude,
      precisao: precisaoGeohashConsulta,
    ),
    geometria: <LatLng>[
      LatLng(centro.latitude, centro.longitude - 0.001),
      LatLng(centro.latitude, centro.longitude + 0.001),
    ],
  );
}

String idDe(int i) => '00000000-0000-0000-0000-${i.toString().padLeft(12, '0')}';

void main() {
  group('ResolverOverture (issue #56)', () {
    ResolverOverture resolver(TrechosRepository trechos) =>
        ResolverOverture(trechos); // padroes: raioBuscaM = 300, toleranciaM = 100

    test('caso 1: ponto a ~80 m do eixo resolve o trecho (antes, com 60 m, voltava null)', () async {
      final rua = ruaEm(base, 'Rua São Paulo', idDe(1));
      final ponto = LatLng(base.latitude + grausLat(80), base.longitude);

      final trecho = await resolver(TrechosMemoria(<Trecho>[rua])).resolver(ponto);

      expect(trecho, isNotNull);
      expect(trecho!.via, 'Rua São Paulo');
    });

    test('caso 2: ponto a ~150 m de qualquer rua devolve null (fallback geohash)', () async {
      final rua = ruaEm(base, 'Rua São Paulo', idDe(1));
      final ponto = LatLng(base.latitude + grausLat(150), base.longitude);

      final trecho = await resolver(TrechosMemoria(<Trecho>[rua])).resolver(ponto);

      expect(trecho, isNull);
    });

    test('caso 3: duas ruas paralelas, ponto mais perto da segunda escolhe a segunda', () async {
      final ruaA = ruaEm(base, 'Rua A', idDe(1));
      final ruaB = ruaEm(
        LatLng(base.latitude + grausLat(120), base.longitude),
        'Rua B',
        idDe(2),
      );
      final ponto = LatLng(base.latitude + grausLat(80), base.longitude);

      final trecho = await resolver(TrechosMemoria(<Trecho>[ruaA, ruaB])).resolver(ponto);

      expect(trecho, isNotNull);
      expect(trecho!.via, 'Rua B');
    });

    test('caso 4: 60 trechos dentro do raio, o mais proximo cadastrado por ultimo ainda e escolhido', () async {
      final ponto = base;
      final trechos = <Trecho>[];
      for (var i = 0; i < 59; i++) {
        // 120 m .. 294 m do ponto: dentro do raio de busca, mas acima da tolerancia.
        final desvioM = 120.0 + i * 3;
        trechos.add(
          ruaEm(
            LatLng(base.latitude + grausLat(desvioM), base.longitude),
            'Rua Longe $i',
            idDe(i + 1),
          ),
        );
      }
      // o mais proximo (5 m) e cadastrado por ultimo: com o limite padrao (40)
      // do Supabase poderia ficar de fora; com limite 200 vem na consulta.
      trechos.add(ruaEm(LatLng(base.latitude + grausLat(5), base.longitude), 'Rua Mais Proxima', idDe(60)));

      final trecho = await resolver(TrechosMemoria(trechos)).resolver(ponto);

      expect(trecho, isNotNull);
      expect(trecho!.via, 'Rua Mais Proxima');
    });
  });
}
