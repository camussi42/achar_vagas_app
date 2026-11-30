/// Acesso as presencas de usuarios no mapa (issue #50).
///
/// Cada usuario grava um documento `presenca/{uid}` com o geohash de consulta.
/// A consulta por proximidade usa `whereIn` nas celulas que cobrem o raio,
/// reaproveitando `geohashCobertura` de `geo/geohash.dart`. Assim o app nao
/// precisa de consulta espacial nativa do Firestore e a leitura de usuarios
/// proximos e feita pelo mesmo indice usado para relatos.
/// Acesso às presenças de usuários no mapa em tempo real (issue #50).
///
/// Consulta por proximidade reaproveitando a mesma estratégia de geohash
/// usada pelos relatos (`geohashCobertura`).
library;

import 'dart:async';

import 'package:achar_vagas_app/geo/geohash.dart';
import 'package:achar_vagas_app/geo/geo_utils.dart';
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
/// Raio (m) da consulta de presenças próximas.
const double raioPresencaPadraoM = 1500;

/// TTL de uma presença no servidor: após esse período sem atualização,
/// o usuário some do mapa.
const Duration ttlPresencaPadrao = Duration(minutes: 10);

/// Intervalo mínimo entre atualizações de posição (throttle).
const Duration throttttePresencaMinimo = Duration(seconds: 30);

/// Distância mínima (m) que o usuário precisa andar para valer uma nova gravação.
const double passoAtualizacaoPresencaM = 200;

abstract class PresencasRepository {
  /// Grava/atualiza a presença do próprio usuário.
  Future<void> atualizar(Presenca presenca);

  /// Remove a presença do próprio usuário (ao fechar/descartar a tela).
  Future<void> remover(String uid);

  /// Lê presenças próximas de [centro].
  Future<List<Presenca>> buscarProximas(
    LatLng centro, {
    double raioM,
    int limite,
  });

  /// Observa presenças próximas de [centro] em tempo real.
  Stream<List<Presenca>> observarProximas(
    LatLng centro, {
    double raioM,
    int limite,
  });
}

/// Implementação no Firestore.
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
  static const String colecao = 'presenca';

  final FirebaseFirestore _firestore;

  /// Última posição gravada (para throttle).
  LatLng? _ultimaPosicao;
  /// Último horário de gravação (para throttle).
  DateTime? _ultimaGravacao;

  @override
  Future<void> atualizar(Presenca presenca) async {
    // Throttle: só grava se andar passoAtualizacaoPresencaM ou passou
    // throttttePresencaMinimo desde a última gravação.
    final agora = DateTime.now().toUtc();
    if (_ultimaPosicao != null && _ultimaGravacao != null) {
      final moveu =
          distanciaM(presenca.ponto, _ultimaPosicao!) >=
          passoAtualizacaoPresencaM;
      final passouTempo =
          agora.difference(_ultimaGravacao!) >= throttttePresencaMinimo;
      if (!moveu && !passouTempo) return;
    }
    _ultimaPosicao = presenca.ponto;
    _ultimaGravacao = agora;

    await _firestore.collection(colecao).doc(presenca.uid).set(
      presenca.toMap(),
      SetOptions(merge: true),
    );
  }

  @override
  Future<void> remover(String uid) async {
    await _firestore.collection(colecao).doc(uid).delete();
    _ultimaPosicao = null;
    _ultimaGravacao = null;
  }

  @override
  Future<List<Presenca>> buscarProximas(
    LatLng centro, {
    double raioM = raioPresencaPadraoM,
    int limite = 100,
  }) async {
    final snapshot = await _consulta(centro, raioM, limite).get();
    return _filtrar(
      snapshot.docs.map((doc) => Presenca.fromMap(doc.id, doc.data())),
      centro,
      raioM,
    );
  }

  @override
  Stream<List<Presenca>> observarProximas(
    LatLng centro, {
    double raioM = raioPresencaPadraoM,
    int limite = 100,
  }) =>
      _consulta(centro, raioM, limite).snapshots().map(
            (snapshot) => _filtrar(
              snapshot.docs.map((doc) => Presenca.fromMap(doc.id, doc.data())),
              centro,
              raioM,
            ),
          );

  Query<Map<String, dynamic>> _consulta(
    LatLng centro,
    double raioM,
    int limite,
  ) {
    final celulas = geohashCobertura(
      centro,
      raioM,
      precisao: precisaoGeohashPresenca,
    );
    return _firestore
        .collection(colecao)
        .where('geo.geohashConsulta', whereIn: celulas)
        .limit(limite);
  }
}

/// Versão em memória: usada no modo demonstração e nos testes.
class PresencasMemoria implements PresencasRepository {
  final Map<String, Presenca> _presencas = <String, Presenca>{};
  final StreamController<void> _mudancas = StreamController<void>.broadcast();

  @override
  Future<void> atualizar(Presenca presenca) async {
    _presencas[presenca.uid] = presenca;
    _mudancas.add(null);
  }

  @override
  Future<void> remover(String uid) async {
    _presencas.remove(uid);
    _mudancas.add(null);
  }

  @override
  Future<List<Presenca>> buscarProximas(
    LatLng centro, {
    double raioM = raioPresencaPadraoM,
    int limite = 100,
  }) async =>
      _proximas(centro, raioM, limite);

  @override
  Stream<List<Presenca>> observarProximas(
    LatLng centro, {
    double raioM = raioPresencaPadraoM,
    int limite = 100,
  }) async* {
    yield _proximas(centro, raioM, limite);
    yield* _mudancas.stream.map((_) => _proximas(centro, raioM, limite));
  }

  List<Presenca> _proximas(LatLng centro, double raioM, int limite) {
    final encontrados = _presencas.values
        .where((p) => distanciaM(p.ponto, centro) <= raioM)
        .toList()
      ..sort((a, b) => b.atualizadoEm.compareTo(a.atualizadoEm));
    return encontrados.take(limite).toList(growable: false);
  }

  /// Todas as presenças cadastradas (introspecão para testes/dev).
  List<Presenca> get todas => List.unmodifiable(_presencas.values);

  /// Libera o controlador de eventos (uso em testes).
  Future<void> descartar() => _mudancas.close();
}

List<Presenca> _filtrar(
  Iterable<Presenca> presencas,
  LatLng centro,
  double raioM,
) {
  final encontrados = presencas
      .where((p) => distanciaM(p.ponto, centro) <= raioM)
      .toList()
    ..sort((a, b) => b.atualizadoEm.compareTo(a.atualizadoEm));
  return encontrados;
}
