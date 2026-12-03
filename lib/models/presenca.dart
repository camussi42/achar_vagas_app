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

/// Casas decimais da posicao gravada na presenca: 3 casas sao ~100 m.
///
/// Os outros usuarios veem que ha alguem no quarteirao, mas nao o ponto exato
/// da pessoa (privacidade/LGPD, issue #70). A propria bolinha do usuario
/// continua exata: ela vem do GPS, nao da tabela `presencas`.
const int casasDecimaisPresenca = 3;

/// Arredonda uma latitude ou longitude para [casasDecimaisPresenca] casas.
///
/// Multiplica por 1000, arredonda para o inteiro mais proximo e divide de
/// volta: -24.0438380 -> -24043.838 -> -24044 -> -24.044.
double arredondarPosicao(double valor) {
  const fator = 1000; // 10 elevado a casasDecimaisPresenca
  return (valor * fator).round() / fator;
}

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
  ///
  /// A posicao vai arredondada (~100 m, issue #70): e o unico ponto em que ela
  /// sai do aparelho para o banco, entao o ponto exato nunca chega aos outros.
  Map<String, dynamic> paraLinha() => <String, dynamic>{
    'uid': uid,
    'lat': arredondarPosicao(ponto.latitude),
    'lng': arredondarPosicao(ponto.longitude),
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
