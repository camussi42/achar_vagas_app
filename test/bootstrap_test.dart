import 'package:achar_vagas_app/ambiente.dart';
import 'package:achar_vagas_app/bootstrap.dart';
import 'package:flutter_test/flutter_test.dart';

/// Bootstrap do backend (issues #29 e #60): sem URL/chave do Supabase o app
/// cai no modo demonstracao, mas com o motivo registrado para a tela avisar.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sem url e chave o bootstrap explica o modo demonstracao', () async {
    final boot = await bootstrapBackend(
      config: const ConfiguracaoSupabase(url: '', chavePublica: ''),
    );

    expect(boot.usandoBackend, isFalse);
    expect(boot.motivoSemBackend, MotivoSemBackend.naoConfigurado);
    expect(boot.uid, isEmpty);
  });

  test('configuracao so conta como preenchida com os dois valores', () {
    expect(
      const ConfiguracaoSupabase(
        url: 'https://x.supabase.co',
        chavePublica: '',
      ).preenchida,
      isFalse,
    );
    expect(
      const ConfiguracaoSupabase(url: ' ', chavePublica: 'chave').preenchida,
      isFalse,
    );
    expect(
      const ConfiguracaoSupabase(
        url: 'https://x.supabase.co',
        chavePublica: 'chave',
      ).preenchida,
      isTrue,
    );
  });

  test('os construtores mantem modo e motivo coerentes', () {
    const conectado = BackendBootstrap.conectado('uid-123');
    expect(conectado.usandoBackend, isTrue);
    expect(conectado.motivoSemBackend, isNull);

    const demonstracao = BackendBootstrap.demonstracao(
      MotivoSemBackend.autenticacaoFalhou,
    );
    expect(demonstracao.usandoBackend, isFalse);
    expect(demonstracao.motivoSemBackend, MotivoSemBackend.autenticacaoFalhou);
  });

  test('cada motivo tem o rotulo que a faixa mostra', () {
    expect(MotivoSemBackend.naoConfigurado.rotulo, 'Supabase não configurado');
    expect(MotivoSemBackend.semConexao.rotulo, 'não foi possível conectar');
    expect(
      MotivoSemBackend.autenticacaoFalhou.rotulo,
      'falha no login anônimo',
    );
  });
}
