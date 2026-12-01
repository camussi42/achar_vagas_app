/// Presenca de um usuario no mapa em tempo real (issue #50).
///
/// Armazena onde o usuario esta agora para que outros motoristas vejam
/// movimento na regiao (estilo Waze). A presenca expira por TTL para nao
/// deixar fantasma quando o app e fechado.
library;

import 'package:achar_vagas_app/geo/geohash.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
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
  }) =>
      Presenca(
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

  Map<String, dynamic> toMap() => <String, dynamic>{
        'uid': uid,
        'geo': <String, dynamic>{
          'geopoint': GeoPoint(ponto.latitude, ponto.longitude),
          'geohashConsulta': geohashConsulta,
        },
        // Resolvido no servidor: as regras exigem atualizadoEm == request.time.
        'atualizadoEm': FieldValue.serverTimestamp(),
      };

  static Presenca fromMap(String id, Map<String, dynamic> map) {
    final geo = map['geo'] as Map<String, dynamic>;
    final ponto = geo['geopoint'] as GeoPoint;
    final atualizadoEm = map['atualizadoEm'];

    return Presenca(
      id: id,
      uid: map['uid'] as String,
      ponto: LatLng(ponto.latitude, ponto.longitude),
      geohashConsulta: geo['geohashConsulta'] as String,
      atualizadoEm: atualizadoEm is Timestamp
          ? atualizadoEm.toDate()
          : DateTime.now().toUtc(),
    );
  }

  @override
  String toString() => 'Presenca($uid em $ponto as $atualizadoEm)';
}