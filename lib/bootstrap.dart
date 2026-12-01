/// Sobe o backend (Supabase, issue #60) sem derrubar o app quando algo falta.
///
/// Cada falha vira um [MotivoSemBackend] que a tela mostra na faixa do modo
/// demonstracao (issue #29): quem usa o app sabe se as cores do mapa vem do
/// banco ou de relatos locais.
library;

import 'package:achar_vagas_app/ambiente.dart';
import 'package:achar_vagas_app/supabase_config.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Endereco e chave publica do projeto Supabase.
class ConfiguracaoSupabase {
  const ConfiguracaoSupabase({required this.url, required this.chavePublica});

  /// Valores do `supabase_config.dart` ou das dart-defines do build.
  const ConfiguracaoSupabase.doBuild()
    : url = urlSupabase,
      chavePublica = chavePublicaSupabase;

  final String url;
  final String chavePublica;

  bool get preenchida =>
      url.trim().isNotEmpty && chavePublica.trim().isNotEmpty;
}

/// Resultado do bootstrap: backend pronto ou o motivo de seguir sem ele.
class BackendBootstrap {
  const BackendBootstrap({
    required this.usandoBackend,
    required this.uid,
    this.motivoSemBackend,
  });

  /// Supabase pronto e usuario anonimo autenticado.
  const BackendBootstrap.conectado(String uid)
    : this(usandoBackend: true, uid: uid);

  /// Sem backend: [motivo] explica o que falhou (issue #29).
  const BackendBootstrap.demonstracao(MotivoSemBackend motivo)
    : this(usandoBackend: false, uid: '', motivoSemBackend: motivo);

  final bool usandoBackend;
  final String uid;

  /// Por que o app caiu no modo demonstracao; nulo quando [usandoBackend].
  final MotivoSemBackend? motivoSemBackend;
}

/// Inicializa o Supabase e entra com login anonimo.
///
/// A sessao anonima fica salva no navegador/aparelho: quem volta ao app
/// continua com o mesmo `uid` (e a mesma presenca no mapa).
Future<BackendBootstrap> bootstrapBackend({
  ConfiguracaoSupabase config = const ConfiguracaoSupabase.doBuild(),
}) async {
  if (!config.preenchida) {
    return const BackendBootstrap.demonstracao(MotivoSemBackend.naoConfigurado);
  }

  try {
    await Supabase.initialize(
      url: config.url,
      publishableKey: config.chavePublica,
    );
  } catch (_) {
    // Configuracao invalida: o app segue com os trechos em memoria e avisa.
    return const BackendBootstrap.demonstracao(MotivoSemBackend.semConexao);
  }

  try {
    final auth = Supabase.instance.client.auth;
    final uid =
        auth.currentUser?.id ?? (await auth.signInAnonymously()).user?.id;
    if (uid == null || uid.isEmpty) {
      return const BackendBootstrap.demonstracao(
        MotivoSemBackend.autenticacaoFalhou,
      );
    }
    return BackendBootstrap.conectado(uid);
  } on AuthRetryableFetchException {
    // Sem rede ate o servidor de autenticacao.
    return const BackendBootstrap.demonstracao(MotivoSemBackend.semConexao);
  } catch (_) {
    // Sem uid as politicas recusariam os relatos: melhor admitir o modo
    // demonstracao do que gravar relato sem identidade.
    return const BackendBootstrap.demonstracao(
      MotivoSemBackend.autenticacaoFalhou,
    );
  }
}
