/// Acesso aos relatos (a parte "tempo real" do app).
///
/// Consulta por proximidade sem PostGIS: os documentos carregam o geohash de
/// precisao 6 e a query usa `whereIn` com as celulas que cobrem o raio
/// (`geohashCobertura`), cortando pela janela de validade e ordenando por
/// `criadoEm` desc, para o limite nao ser tomado por historico.
library;

import 'dart:async';

import 'package:achar_vagas_app/geo/geohash.dart';
import 'package:achar_vagas_app/geo/geo_utils.dart';
import 'package:achar_vagas_app/geo/trecho_id.dart';
import 'package:achar_vagas_app/models/relato.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:latlong2/latlong.dart';

/// Valores usados por padrao nas consultas de proximidade.
const double raioConsultaPadraoM = 1200;
const int limiteConsultaPadrao = 300;

/// folga contra o desvio entre o relogio do aparelho e o do servidor.
const Duration margemJanelaRelatos = Duration(minutes: 1);

/// inicio da janela de relatos que ainda podem valer em [agora].
DateTime inicioJanelaRelatos(
  DateTime agora, {
  Duration validade = validadeRelatoPadrao,
}) => agora.subtract(validade + margemJanelaRelatos);

abstract class RelatosRepository {
  /// Grava um novo relato e devolve o registro com `id`.
  Future<Relato> criar(Relato relato);

  Future<List<Relato>> buscarProximos(
    LatLng centro, {
    double raioM,
    int limite,
  });

  Stream<List<Relato>> observarProximos(
    LatLng centro, {
    double raioM,
    int limite,
  });
}

/// Implementacao no Supabase (issue #60): tabela `relatos`.
///
/// O `criado_em` e o `expira_em` sao gravados pelo trigger do banco com o
/// horario do servidor; o cliente manda so o conteudo do relato.
class RelatosSupabase implements RelatosRepository {
  RelatosSupabase({SupabaseClient? cliente})
    : _cliente = cliente ?? Supabase.instance.client;

  static const String tabela = 'relatos';

  final SupabaseClient _cliente;

  @override
  Future<Relato> criar(Relato relato) async {
    final linha = await _cliente
        .from(tabela)
        .insert(<String, dynamic>{
          'uid': relato.uid,
          'trecho_id': relato.trechoId.valor,
          'tipo': relato.tipo.valor,
          'lat': relato.ponto.latitude,
          'lng': relato.ponto.longitude,
          'geohash': relato.geohash,
          'geohash_consulta': relato.geohashConsulta,
          'precisao_m': relato.precisaoM,
          'quantidade_vagas': relato.quantidadeVagas,
        })
        .select()
        .single();
    return relatoDaLinha(linha);
  }

  @override
  Future<List<Relato>> buscarProximos(
    LatLng centro, {
    double raioM = raioConsultaPadraoM,
    int limite = limiteConsultaPadrao,
  }) async {
    // janela + ordem desc: o limite nao e tomado por historico.
    final inicio = inicioJanelaRelatos(DateTime.now().toUtc());
    final linhas = await _cliente
        .from(tabela)
        .select()
        .inFilter('geohash_consulta', _celulas(centro, raioM))
        .gte('criado_em', inicio.toIso8601String())
        .order('criado_em', ascending: false)
        .limit(limite);
    return _filtrar(linhas.map(relatoDaLinha), centro, raioM);
  }

  /// O Realtime aceita um filtro so (as celulas); a janela de validade e o
  /// raio exato sao aplicados no cliente.
  @override
  Stream<List<Relato>> observarProximos(
    LatLng centro, {
    double raioM = raioConsultaPadraoM,
    int limite = limiteConsultaPadrao,
  }) => _cliente
      .from(tabela)
      .stream(primaryKey: <String>['id'])
      .inFilter('geohash_consulta', _celulas(centro, raioM))
      .order('criado_em')
      .limit(limite)
      .map((linhas) {
        final inicio = inicioJanelaRelatos(DateTime.now().toUtc());
        return _filtrar(
          linhas.map(relatoDaLinha).where((r) => !r.criadoEm.isBefore(inicio)),
          centro,
          raioM,
        );
      });

  List<String> _celulas(LatLng centro, double raioM) =>
      geohashCobertura(centro, raioM, precisao: precisaoGeohashConsulta);
}

/// Versao em memoria: usada no modo demonstracao e nos testes.
class RelatosMemoria implements RelatosRepository {
  final List<Relato> _relatos = <Relato>[];
  final StreamController<void> _mudancas = StreamController<void>.broadcast();
  int _proximoId = 1;

  /// Relatos cadastrados (introspecao para testes/dev).
  List<Relato> get todos => List.unmodifiable(_relatos);

  void limpar() {
    _relatos.clear();
    _mudancas.add(null);
  }

  @override
  Future<Relato> criar(Relato relato) async {
    final salvo = Relato(
      id: relato.id ?? 'mem_${_proximoId++}',
      uid: relato.uid,
      trechoId: relato.trechoId,
      tipo: relato.tipo,
      ponto: relato.ponto,
      geohash: relato.geohash,
      geohashConsulta: relato.geohashConsulta,
      precisaoM: relato.precisaoM,
      quantidadeVagas: relato.quantidadeVagas,
      criadoEm: relato.criadoEm,
    );
    _relatos.add(salvo);
    _mudancas.add(null);
    return salvo;
  }

  @override
  Future<List<Relato>> buscarProximos(
    LatLng centro, {
    double raioM = raioConsultaPadraoM,
    int limite = limiteConsultaPadrao,
  }) async => _proximos(centro, raioM, limite);

  @override
  Stream<List<Relato>> observarProximos(
    LatLng centro, {
    double raioM = raioConsultaPadraoM,
    int limite = limiteConsultaPadrao,
  }) async* {
    yield _proximos(centro, raioM, limite);
    yield* _mudancas.stream.map((_) => _proximos(centro, raioM, limite));
  }

  List<Relato> _proximos(LatLng centro, double raioM, int limite) {
    final encontrados =
        _relatos
            .where((relato) => distanciaM(relato.ponto, centro) <= raioM)
            .toList()
          ..sort((a, b) => b.criadoEm.compareTo(a.criadoEm));
    return encontrados.take(limite).toList(growable: false);
  }

  /// Libera o controlador de eventos (uso em testes).
  Future<void> descartar() => _mudancas.close();
}

List<Relato> _filtrar(Iterable<Relato> relatos, LatLng centro, double raioM) {
  final encontrados =
      relatos
          .where((relato) => distanciaM(relato.ponto, centro) <= raioM)
          .toList()
        ..sort((a, b) => b.criadoEm.compareTo(a.criadoEm));
  return encontrados;
}

/// Converte uma linha da tabela `relatos` (issue #60).
Relato relatoDaLinha(Map<String, dynamic> linha) => Relato(
  id: linha['id'] as String,
  uid: linha['uid'] as String,
  trechoId: TrechoId.parse(linha['trecho_id'] as String),
  tipo:
      TipoRelatoTexto.tentarParse(linha['tipo'] as String?) ?? TipoRelato.vaga,
  ponto: LatLng(
    (linha['lat'] as num).toDouble(),
    (linha['lng'] as num).toDouble(),
  ),
  geohash: linha['geohash'] as String,
  geohashConsulta: linha['geohash_consulta'] as String,
  precisaoM: (linha['precisao_m'] as num?)?.toDouble(),
  quantidadeVagas: (linha['quantidade_vagas'] as num?)?.toInt(),
  criadoEm: DateTime.parse(linha['criado_em'] as String).toUtc(),
);
