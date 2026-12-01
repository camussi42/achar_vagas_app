/// Grafo de dependencias do app, montado uma unica vez no `main`.
///
/// A tela recebe tudo pronto (localizacao, repositorios e o resolvedor de
/// trecho). Isso permite trocar o Supabase por memoria (modo demonstracao, sem
/// `supabase_config`) e GPS por posicao fixa (testes) sem tocar na UI.
library;

import 'package:achar_vagas_app/data/trechos_demo_gerado.dart';
import 'package:achar_vagas_app/geo/resolver_geohash.dart';
import 'package:achar_vagas_app/geo/resolver_overture.dart';
import 'package:achar_vagas_app/geo/trecho_resolver.dart';
import 'package:achar_vagas_app/models/trecho.dart';
import 'package:achar_vagas_app/services/localizacao.dart';
import 'package:achar_vagas_app/services/presencas_repository.dart';
import 'package:achar_vagas_app/services/relatos_repository.dart';
import 'package:achar_vagas_app/services/rota.dart';
import 'package:achar_vagas_app/services/trechos_repository.dart';

/// Uid usado no modo demonstracao (sem Auth anonimo).
const String uidDemonstracao = 'dev-local';

/// Por que o app subiu sem backend (issue #29).
///
/// O `bootstrapBackend` nunca derruba a abertura: o modo demonstracao entra no
/// lugar do Supabase e o motivo fica registrado aqui para a tela deixar claro
/// se as cores do mapa vem do banco ou de relatos locais.
enum MotivoSemBackend {
  /// `supabase_config.dart` sem URL ou chave (projeto ainda nao criado).
  naoConfigurado,

  /// `Supabase.initialize` falhou ou o servidor nao respondeu.
  semConexao,

  /// Auth anonimo recusado (provedor desativado, cota, regras).
  autenticacaoFalhou,
}

extension MotivoSemBackendTexto on MotivoSemBackend {
  /// Detalhe curto mostrado na faixa da tela.
  String get rotulo => switch (this) {
        MotivoSemBackend.naoConfigurado => 'Supabase não configurado',
        MotivoSemBackend.semConexao => 'não foi possível conectar',
        MotivoSemBackend.autenticacaoFalhou => 'falha no login anônimo',
      };
}

class AmbienteApp {
  const AmbienteApp({
    required this.usandoBackend,
    required this.uid,
    required this.localizacao,
    required this.relatos,
    required this.trechos,
    required this.presencas,
    this.motivoSemBackend,
    this.rota = const RotaUrlLauncher(),
  });

  /// `false` quando o app esta sem backend (modo demonstracao).
  final bool usandoBackend;

  /// Por que o app esta sem backend (issue #29); nulo quando usa o Supabase.
  final MotivoSemBackend? motivoSemBackend;

  /// Uid do usuario (Auth anonimo) ou [uidDemonstracao] no modo demonstracao.
  final String uid;

  final LocalizacaoService localizacao;
  final RelatosRepository relatos;
  final TrechosRepository trechos;
  final PresencasRepository presencas;

  /// Encaminhamento da rota ate o trecho (issue #27): o padrao abre o app de
  /// mapas instalado; os testes trocam por um duble.
  final RotaService rota;

  /// Cascata da issue #12: trecho canonico (Overture/GERS) e, quando nao ha
  /// malha importada para o ponto, a area aproximada por geohash.
  TrechoResolver get resolvedor => TrechoResolverCascata(<TrechoResolver>[
        ResolverOverture(trechos),
        const ResolverGeohash(),
      ]);

  /// Modo demonstracao: repositorios em memoria, semeados com os trechos reais
  /// do centro de Campo Mourao, e GPS real (quando houver permissao).
  ///
  /// [motivo] e o que o `bootstrapBackend` registrou (issue #29) e vai para a
  /// faixa que a tela mostra no topo do mapa.
  factory AmbienteApp.demonstracao({
    MotivoSemBackend motivo = MotivoSemBackend.naoConfigurado,
  }) =>
      AmbienteApp(
        usandoBackend: false,
        motivoSemBackend: motivo,
        uid: uidDemonstracao,
        localizacao: const LocalizacaoGeolocator(),
        relatos: RelatosMemoria(),
        trechos: TrechosMemoria(trechosDemoGerado.map(Trecho.fromMap)),
        presencas: PresencasMemoria(),
      );

  /// Modo Supabase: relatos, trechos e presencas ao vivo no banco (issue #60).
  factory AmbienteApp.supabase({required String uid}) => AmbienteApp(
        usandoBackend: true,
        uid: uid,
        localizacao: const LocalizacaoGeolocator(),
        relatos: RelatosSupabase(),
        trechos: TrechosSupabase(),
        presencas: PresencasSupabase(),
      );
}
