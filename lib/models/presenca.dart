/// Presenca de um usuario no mapa em tempo real (issue #50).
///
/// Armazena onde o usuario esta agora para que outros motoristas vejam
/// movimento na regiao (estilo Waze). A presenca expira por TTL para nao
/// deixar fantasma quando o app e fechado.
library;

import 'package:achar_vagas_app/geo/geohash.dart';
import 'package:latlong2/latlong.dart';

/// Precisao do geohash de consulta para presenca (~1-2 km, suficiente para
/// agrupar usuarios na mesma regiao sem expor a posicao exata).
const int precisaoGeohashPresenca = 5;

/// Registro de presenca de um usuario.
class Presenca {
  const Presenca({
    required this.uid,
    required this.ponto,
    required this.geohashConsulta,
    required this.atualizadoEm,
    this.id,
  });

  /// Monta a presenca a partir da posicao atual.
  factory Presenca.novo({
    required String uid,
    required LatLng ponto,
    DateTime? atualizadoEm,
  }) => Presenca(
    uid: uid,
    ponto: ponto,
    geohashConsulta: geohashCodificar(
      ponto.latitude,
      ponto.longitude,
      precisao: precisaoGeohashPresenca,
    ),
    atualizadoEm: atualizadoEm ?? DateTime.now().toUtc(),
  );

  final String? id;
  final String uid;
  final LatLng ponto;
  final String geohashConsulta;
  final DateTime atualizadoEm;

  /// `true` enquanto a presenca ainda e recente (dentro do TTL).
  bool validaEm(DateTime agora, Duration ttl) =>
      agora.difference(atualizadoEm) <= ttl;

  /// Linha da tabela `presencas` no Supabase (issue #60). O `atualizado_em`
  /// nao vai: o trigger do banco grava o horario do servidor.
  Map<String, dynamic> paraLinha() => <String, dynamic>{
    'uid': uid,
    'lat': ponto.latitude,
    'lng': ponto.longitude,
    'geohash_consulta': geohashConsulta,
  };

  static Presenca daLinha(Map<String, dynamic> linha) {
    final atualizadoEm = linha['atualizado_em'];
    return Presenca(
      id: linha['uid'] as String,
      uid: linha['uid'] as String,
      ponto: LatLng(
        (linha['lat'] as num).toDouble(),
        (linha['lng'] as num).toDouble(),
      ),
      geohashConsulta: linha['geohash_consulta'] as String,
      atualizadoEm: atualizadoEm is String
          ? DateTime.parse(atualizadoEm).toUtc()
          : DateTime.now().toUtc(),
    );
  }

  @override
  String toString() => 'Presenca($uid em $ponto as $atualizadoEm)';
}
