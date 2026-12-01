/// Acesso aos trechos de rua canonicos (base global importada para o Supabase
/// pela pipeline em `tools/pipeline`).
///
/// O app **nunca** escreve em `trechos`: a tabela e populada pela pipeline
/// (chave de servico) e o RLS bloqueia escrita de cliente. Assim a
/// geometria e o nome de rua nao podem ser forjados por um usuario.
library;

import 'package:achar_vagas_app/geo/geohash.dart';
import 'package:achar_vagas_app/geo/trecho_id.dart';
import 'package:achar_vagas_app/models/trecho.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:latlong2/latlong.dart';

abstract class TrechosRepository {
  /// Trechos cujo geohash de consulta esta na cobertura de [centro].
  Future<List<Trecho>> candidatosProximos(
    LatLng centro, {
    double raioM,
    int limite,
  });
}

/// Implementacao no Supabase (issue #60): tabela `trechos`, uma igualdade por
/// celula de geohash (`in`) em vez de consulta espacial.
class TrechosSupabase implements TrechosRepository {
  TrechosSupabase({SupabaseClient? cliente})
    : _cliente = cliente ?? Supabase.instance.client;

  static const String tabela = 'trechos';

  final SupabaseClient _cliente;

  @override
  Future<List<Trecho>> candidatosProximos(
    LatLng centro, {
    double raioM = 150,
    int limite = 40,
  }) async {
    final celulas = geohashCobertura(
      centro,
      raioM,
      precisao: precisaoGeohashConsulta,
    );
    final linhas = await _cliente
        .from(tabela)
        .select()
        .inFilter('geohash_consulta', celulas)
        .limit(limite);
    return linhas.map(trechoDaLinha).toList(growable: false);
  }
}

/// Versao em memoria: usada no modo demonstracao e nos testes.
class TrechosMemoria implements TrechosRepository {
  TrechosMemoria([Iterable<Trecho> semente = const <Trecho>[]]) {
    for (final trecho in semente) {
      salvar(trecho);
    }
  }

  final List<Trecho> _trechos = <Trecho>[];

  /// Todos os trechos cadastrados (introspecao para testes/dev).
  List<Trecho> get todos => List.unmodifiable(_trechos);

  void salvar(Trecho trecho) {
    _trechos.removeWhere((t) => t.id == trecho.id);
    _trechos.add(trecho);
  }

  @override
  Future<List<Trecho>> candidatosProximos(
    LatLng centro, {
    double raioM = 150,
    int limite = 40,
  }) async {
    final celulas = geohashCobertura(
      centro,
      raioM,
      precisao: precisaoGeohashConsulta,
    ).toSet();
    final encontrados =
        _trechos.where((trecho) => celulas.contains(trecho.geohash)).toList()
          ..sort(
            (a, b) => a.distanciaDe(centro).compareTo(b.distanciaDe(centro)),
          );
    return encontrados.take(limite).toList(growable: false);
  }
}

/// Converte uma linha da tabela `trechos` (issue #60).
Trecho trechoDaLinha(Map<String, dynamic> linha) {
  final geometria = <LatLng>[
    for (final vertice in (linha['geometria'] as List<dynamic>? ?? const []))
      LatLng(
        ((vertice as List<dynamic>)[0] as num).toDouble(),
        (vertice[1] as num).toDouble(),
      ),
  ];
  final atualizadoEm = linha['atualizado_em'];

  return Trecho(
    id: TrechoId.parse(linha['id'] as String),
    via: linha['via'] as String?,
    classe: linha['classe'] as String?,
    municipio: linha['municipio'] as String?,
    uf: linha['uf'] as String?,
    geometria: geometria,
    centroide: LatLng(
      (linha['centroide_lat'] as num).toDouble(),
      (linha['centroide_lng'] as num).toDouble(),
    ),
    geohash: linha['geohash_consulta'] as String,
    release: linha['release'] as String?,
    atualizadoEm: atualizadoEm is String
        ? DateTime.tryParse(atualizadoEm)
        : null,
  );
}
