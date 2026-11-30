/// Acesso as presencas de usuarios no mapa (issue #50).
///
/// Cada usuario grava um documento `presenca/{uid}` com o geohash de consulta.
/// A consulta por proximidade usa `whereIn` nas celulas que cobrem o raio,
/// reaproveitando `geohashCobertura` de `geo/geohash.dart`. Assim o app nao
/// precisa de consulta espacial nativa do Firestore e a leitura de usuarios
/// proximos e feita pelo mesmo indice usado para relatos.
library;

import 'dart:async';

import 'package:achar_vagas_app/geo/geohash.dart';
import 'package:achar_vagas_app/models/presenca.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

/// Raio (m) de consulta de presencas.
const double raioPresencasPadraoM = 1200;

/// Limite de presencas por consulta.
const int limitePresencasPadrao = 30;

/// Geohash de [ponto] com a precisao usada nas consultas (precisaoGeohashConsulta).
String pontoGeohash(LatLng ponto) =>
    geohashCodificar(ponto.latitude, ponto.longitude, precisao: precisaoGeohashConsulta);

/// Raio (m) de consulta de presencas: usuarios nesta area sao mostrados no mapa.
const double raioPresencasPadraoM = 1200;

/// Limite de presencas por consulta.
const int limitePresencasPadrao = 30;

/// Interface dos repositorios de presenca.
abstract class PresencasRepository {
  /// Stream de presencas proximas ao [centro]. O stream emite a lista completa
  /// em cada atualizacao (novo usuario, saida ou atualizacao de posicao).
  Stream<List<Presenca>> observarProximos(
    LatLng centro, {
    double raioM = raioPresencasPadraoM,
    int limite = limitePresencasPadrao,
  });

  /// Atualiza a presenca deste usuario na camada remota.
  ///
  /// [uid] e o id do documento (`presenca/{uid}`); [ponto] e a nova posicao.
  /// O `atualizadoEm` sobe sozinho na gravacao.
  Future<void> atualizarPresenca(String uid, LatLng ponto);
}

/// Implementacao de presenca no Firestore.
///
/// Cada usuario escreve sozinho no documento `presenca/{uid}`; o geohash de
/// consulta e o indice que alimenta a consulta de proximidade. Os documentos
/// sao lidos pela camada de mapa para mostrar os demais usuarios.
class PresencasFirestore implements PresencasRepository {
  PresencasFirestore({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  @override
  Stream<List<Presenca>> observarProximos(
    LatLng centro, {
    double raioM = raioPresencasPadraoM,
    int limite = limitePresencasPadrao,
  }) {
    final celulas = geohashCobertura(
      centro,
      raioM,
      precisao: precisaoGeohashConsulta,
    );
    // O `whereIn` e sobre o campo da consulta; a distancia exata e filtrada no
    // cliente, da mesma forma que no repositorio de relatos.
    return _firestore
        .collection(colecaoPresenca)
        .where('geo.geohash', whereIn: celulas)
        .snapshots()
        .map((snapshot) => _listaDeSnapshot(snapshot, limite));
  }

  @override
  Future<void> atualizarPresenca(String uid, LatLng ponto) async {
    await _firestore
        .collection(colecaoPresenca)
        .doc(uid)
        .set(
          <String, dynamic>{
            'geo': <String, dynamic>{
              'geopoint': GeoPoint(ponto.latitude, ponto.longitude),
              'geohash': pontoGeohash(ponto),
            },
            'atualizadoEm': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
  }

  List<Presenca> _listaDeSnapshot(
    QuerySnapshot<Map<String, dynamic>> snapshot,
    int limite,
  ) =>
      snapshot.docs
          .map((doc) => Presenca.fromMap(doc.id, doc.data()))
          .toList(growable: false)
        ..sort((a, b) => b.atualizadoEm.compareTo(a.atualizadoEm))
        ..removeRange(limite, lista.length);

  List<Presenca> _listaDeSnapshot(
    QuerySnapshot<Map<String, dynamic>> snapshot,
    int limite,
  ) =>
      snapshot.docs
          .map((doc) => Presenca.fromMap(doc.id, doc.data()))
          .toList(growable: false)
        ..sort((a, b) => b.atualizadoEm.compareTo(a.atualizadoEm))
        ..removeRange(limite, lista.length);

  @override
  String toString() => 'PresencasFirestore()';
}

/// Implementacao em memoria: usada no modo demonstracao e nos testes.
///
/// Nao tem stream ativo (para nao manter o app vivo sem banco): o widget
/// recebe apenas a lista inicial de presencas proximas, o que e suficiente
/// para os testes de widget.
class PresencasMemoria implements PresencasRepository {
  final List<Presenca> _presencas = <Presenca>[];

  /// Presencas cadastradas (introspecao para testes/dev).
  List<Presenca> get todos => List.unmodifiable(_presencas);

  @override
  Stream<List<Presenca>> observarProximos(
    LatLng centro, {
    double raioM = raioPresencasPadraoM,
    int limite = limitePresencasPadrao,
  }) async* {
    yield _proximos(centro, raioM, limite);
  }

  @override
  Future<void> atualizarPresenca(String uid, LatLng ponto) async {
    _presencas.removeWhere((p) => p.uid == uid);
    _presencas.add(Presenca.criar(uid: uid, ponto: ponto));
  }

  List<Presenca> _proximos(LatLng centro, double raioM, int limite) {
    final encontradas = _presencas
        .where((presenca) => distanciaM(presenca.ponto, centro) <= raioM)
        .toList()
      ..sort((a, b) => b.atualizadoEm.compareTo(a.atualizadoEm));
    return encontradas.take(limite).toList(growable: false);
  }

  /// Libera todas as presencas (uso em testes).
  void limpar() {
    _presencas.clear();
  }
}
