/// Presenca de um usuario no mapa: sinaliza que a pessoa ja esta com o app
/// aberto, para que outros motoristas percebam movimento na regiao.
///
/// Coletada no Firestore em `presenca/{uid}`:
/// - `geo.geopoint`: ponto GPS exato;
/// - `geo.geohash`: geohash de consulta (precisaoGeohashConsulta, ~1,2 km x 610 m);
///   reutiliza a mesma celula usada nas consultas de relato, para a query
///   `whereIn` ser compartilhada com o resto do app.
/// - `atualizadoEm`: serverTimestamp, alvo da politica de TTL. Enquanto o
///   documento sobe, a presenca fica valida; quando o app fecha sem atualizacao
///   nova, o TTL da colecao limpa o documento em ate ~10 min (mesma politica de
///   `expiraEm` dos relatos).
library;

import 'package:achar_vagas_app/geo/geohash.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

/// Raio (m) de consulta de presencas: usuarios dentro deste raio sao mostrados
/// no mapa, independentemente de dispor de vaga ou nao.
const double raioPresencasPadraoM = 1200;

/// Limite de presencas por consulta.
const int limitePresencasPadrao = 30;

/// Documento do Firestore: `presenca/{uid}`.
const String colecaoPresenca = 'presenca';

/// Ponto de GPS do usuario.
class Presenca {
  const Presenca({
    required this.uid,
    required this.ponto,
    required this.geohash,
    required this.atualizadoEm,
  });

  /// Constroi uma presenca a partir de uma posicao: o uid e o ponto sao
  /// obrigatorios; o `atualizadoEm` sobe sozinho na gravacao.
  factory Presenca.criar({
    required String uid,
    required LatLng ponto,
    DateTime? atualizadoEm,
  }) =>
      Presenca(
        uid: uid,
        ponto: ponto,
        geohash: geohashCodificar(
          ponto.latitude,
          ponto.longitude,
          precisao: precisaoGeohashConsulta,
        ),
        atualizadoEm: atualizadoEm ?? DateTime.now().toUtc(),
      );

  factory Presenca.fromMap(String uid, Map<String, dynamic> map) {
    final geo = map['geo'] as Map<String, dynamic>;
    final geopoint = geo['geopoint'] as GeoPoint;
    return Presenca(
      uid: uid,
      ponto: LatLng(geopoint.latitude, geopoint.longitude),
      geohash: geo['geohash'] as String,
      atualizadoEm: (map['atualizadoEm'] as Timestamp).toDate(),
    );
  }

  final String uid;
  final LatLng ponto;
  final String geohash;
  final DateTime atualizadoEm;

  @override
  String toString() =>
      'Presenca(uid: $uid, ponto: $ponto, atualizadoEm: $atualizadoEm)';
}
