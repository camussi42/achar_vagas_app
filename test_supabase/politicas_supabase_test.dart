/// Testes do banco de verdade (issue #60): esquema, politicas de RLS e os
/// repositorios Supabase do app, contra o Supabase local.
///
/// Substitui `test_emulador/regras_firestore_test.dart`: os mesmos casos que as
/// `firestore.rules` cobriam agora sao conferidos nas politicas do Postgres.
///
/// Precisa do `supabase start` (Docker) e das variaveis que o
/// `supabase status -o env` mostra:
///
///     SUPABASE_URL                 (API_URL)
///     SUPABASE_PUBLISHABLE_KEY     (PUBLISHABLE_KEY ou ANON_KEY)
///     SUPABASE_SECRET_KEY          (SECRET_KEY ou SERVICE_ROLE_KEY)
///
///     flutter test test_supabase
///
/// Usa `test` puro (sem `TestWidgetsFlutterBinding`): com o binding de widget
/// o `flutter test` bloqueia toda requisicao HTTP.
library;

import 'dart:async';
import 'dart:io';

import 'package:achar_vagas_app/geo/geohash.dart';
import 'package:achar_vagas_app/geo/trecho_id.dart';
import 'package:achar_vagas_app/models/presenca.dart';
import 'package:achar_vagas_app/models/relato.dart';
import 'package:achar_vagas_app/services/presencas_repository.dart';
import 'package:achar_vagas_app/services/relatos_repository.dart';
import 'package:achar_vagas_app/services/trechos_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final url = Platform.environment['SUPABASE_URL'] ?? '';
  final chavePublica = Platform.environment['SUPABASE_PUBLISHABLE_KEY'] ?? '';
  final chaveSecreta = Platform.environment['SUPABASE_SECRET_KEY'] ?? '';

  if (url.isEmpty || chavePublica.isEmpty || chaveSecreta.isEmpty) {
    test('precisa do supabase start e das variaveis SUPABASE_*', () {
      fail(
        'defina SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY e '
        'SUPABASE_SECRET_KEY (ver o cabecalho deste arquivo)',
      );
    });
    return;
  }

  // Ponto do centro de Campo Mourao; cada teste usa um ponto proprio para as
  // consultas por proximidade nao enxergarem relatos dos outros testes.
  const base = LatLng(-24.0430793, -52.3772141);
  var deslocamento = 0;
  LatLng pontoNovo() {
    deslocamento++;
    // ~2,2 km por passo: fora do raio de consulta do teste anterior
    return LatLng(base.latitude + deslocamento * 0.02, base.longitude);
  }

  const idTrecho = 'gers:c1d70afe-a7de-4b73-a41c-e92526ab72f9';

  /// cliente sem sessao (visitante que ainda nao fez login anonimo)
  SupabaseClient clienteSemLogin() => SupabaseClient(url, chavePublica);

  /// cliente com login anonimo, como o app faz no bootstrap
  Future<SupabaseClient> clienteAnonimo() async {
    final cliente = SupabaseClient(url, chavePublica);
    await cliente.auth.signInAnonymously();
    return cliente;
  }

  /// chave de servico: ignora o RLS, como a pipeline que semeia os trechos
  final admin = SupabaseClient(url, chaveSecreta);

  Map<String, dynamic> linhaDeRelato(
    String uid,
    LatLng ponto, {
    String tipo = 'vaga',
    String trechoId = idTrecho,
    Object? quantidade,
  }) => <String, dynamic>{
    'uid': uid,
    'trecho_id': trechoId,
    'tipo': tipo,
    'lat': ponto.latitude,
    'lng': ponto.longitude,
    'geohash': geohashCodificar(ponto.latitude, ponto.longitude, precisao: 9),
    'geohash_consulta': geohashCodificar(
      ponto.latitude,
      ponto.longitude,
      precisao: precisaoGeohashConsulta,
    ),
    'quantidade_vagas': quantidade,
  };

  /// [acao] precisa ser recusada pelo banco (RLS ou restricao da tabela).
  Future<void> esperaRecusado(Future<Object?> Function() acao) async {
    await expectLater(acao(), throwsA(isA<PostgrestException>()));
  }

  group('relatos: criacao', () {
    test('o app grava o relato e o banco define o horario', () async {
      final cliente = await clienteAnonimo();
      final uid = cliente.auth.currentUser!.id;
      final ponto = pontoNovo();
      final antes = DateTime.now().toUtc();

      final salvo = await RelatosSupabase(cliente: cliente).criar(
        Relato.novo(
          uid: uid,
          trechoId: TrechoId.parse(idTrecho),
          tipo: TipoRelato.vaga,
          ponto: ponto,
          quantidadeVagas: 4,
          // horario do aparelho errado de proposito: o banco ignora
          criadoEm: DateTime.utc(2000),
        ),
      );

      expect(salvo.id, isNotEmpty);
      expect(salvo.uid, uid);
      expect(salvo.quantidadeVagas, 4);
      expect(
        salvo.criadoEm.difference(antes).inSeconds.abs(),
        lessThan(60),
        reason: 'criado_em vem do relogio do servidor',
      );

      final linha = await admin
          .from('relatos')
          .select('criado_em, expira_em')
          .eq('id', salvo.id!)
          .single();
      final criado = DateTime.parse(linha['criado_em'] as String);
      final expira = DateTime.parse(linha['expira_em'] as String);
      expect(expira.difference(criado), const Duration(minutes: 20));
    });

    test('aceita trecho canonico, lado de quadra e fallback geohash', () async {
      final cliente = await clienteAnonimo();
      final uid = cliente.auth.currentUser!.id;
      for (final id in <String>[
        idTrecho,
        'gers:c1d70afe-a7de-4b73-a41c-e92526ab72f9@0.25:0.5',
        'gh:6gkzqbc',
      ]) {
        await cliente
            .from('relatos')
            .insert(linhaDeRelato(uid, pontoNovo(), trechoId: id));
      }
    });

    test('quantidade de vagas e opcional', () async {
      final cliente = await clienteAnonimo();
      await cliente
          .from('relatos')
          .insert(linhaDeRelato(cliente.auth.currentUser!.id, pontoNovo()));
    });

    test('recusa quantidade de vagas negativa', () async {
      final cliente = await clienteAnonimo();
      await esperaRecusado(
        () => cliente
            .from('relatos')
            .insert(
              linhaDeRelato(
                cliente.auth.currentUser!.id,
                pontoNovo(),
                quantidade: -1,
              ),
            ),
      );
    });

    test('recusa uid diferente do usuario logado', () async {
      final cliente = await clienteAnonimo();
      final outro = await clienteAnonimo();
      await esperaRecusado(
        () => cliente
            .from('relatos')
            .insert(linhaDeRelato(outro.auth.currentUser!.id, pontoNovo())),
      );
    });

    test('sem login nenhuma gravacao passa', () async {
      final cliente = await clienteAnonimo();
      final uid = cliente.auth.currentUser!.id;
      await esperaRecusado(
        () => clienteSemLogin()
            .from('relatos')
            .insert(linhaDeRelato(uid, pontoNovo())),
      );
    });

    test('recusa tipo fora de vaga/lotado/saindo', () async {
      final cliente = await clienteAnonimo();
      await esperaRecusado(
        () => cliente
            .from('relatos')
            .insert(
              linhaDeRelato(
                cliente.auth.currentUser!.id,
                pontoNovo(),
                tipo: 'talvez',
              ),
            ),
      );
    });

    test('recusa trechoId fora do padrao', () async {
      final cliente = await clienteAnonimo();
      await esperaRecusado(
        () => cliente
            .from('relatos')
            .insert(
              linhaDeRelato(
                cliente.auth.currentUser!.id,
                pontoNovo(),
                trechoId: 'rua-qualquer',
              ),
            ),
      );
    });
  });

  group('relatos: leitura, update e delete', () {
    test('sem login a leitura nao devolve nada', () async {
      final cliente = await clienteAnonimo();
      final ponto = pontoNovo();
      await cliente
          .from('relatos')
          .insert(linhaDeRelato(cliente.auth.currentUser!.id, ponto));

      final linhas = await clienteSemLogin().from('relatos').select();
      expect(linhas, isEmpty);
    });

    test('com login o relato de outro usuario e visivel no mapa', () async {
      final autor = await clienteAnonimo();
      final ponto = pontoNovo();
      await autor
          .from('relatos')
          .insert(linhaDeRelato(autor.auth.currentUser!.id, ponto));

      final leitor = await clienteAnonimo();
      final proximos = await RelatosSupabase(cliente: leitor)
          .buscarProximos(ponto);
      expect(proximos, hasLength(1));
      expect(proximos.single.uid, autor.auth.currentUser!.id);
    });

    test('relato nao aceita update nem delete do proprio autor', () async {
      final cliente = await clienteAnonimo();
      final linha = await cliente
          .from('relatos')
          .insert(linhaDeRelato(cliente.auth.currentUser!.id, pontoNovo()))
          .select('id')
          .single();
      final id = linha['id'] as String;

      // sem politica de update/delete o RLS simplesmente nao acha a linha
      await cliente.from('relatos').update({'tipo': 'lotado'}).eq('id', id);
      await cliente.from('relatos').delete().eq('id', id);

      final depois = await admin
          .from('relatos')
          .select('tipo')
          .eq('id', id)
          .single();
      expect(depois['tipo'], 'vaga');
    });

    test(
      'consulta do mapa: mais recente primeiro e so dentro da janela',
      () async {
        final cliente = await clienteAnonimo();
        final uid = cliente.auth.currentUser!.id;
        final ponto = pontoNovo();
        await cliente
            .from('relatos')
            .insert(linhaDeRelato(uid, ponto, tipo: 'vaga'));
        await cliente
            .from('relatos')
            .insert(linhaDeRelato(uid, ponto, tipo: 'lotado'));
        // relato velho, fora da janela de 20 min (so a chave de servico
        // consegue mexer no horario)
        final velho = await admin
            .from('relatos')
            .insert(linhaDeRelato(uid, ponto, tipo: 'saindo'))
            .select('id')
            .single();
        await admin
            .from('relatos')
            .update({
              'criado_em': DateTime.now()
                  .toUtc()
                  .subtract(const Duration(hours: 1))
                  .toIso8601String(),
            })
            .eq('id', velho['id'] as String);

        final proximos = await RelatosSupabase(cliente: cliente)
            .buscarProximos(ponto);
        expect(proximos.map((r) => r.tipo), <TipoRelato>[
          TipoRelato.lotado,
          TipoRelato.vaga,
        ]);
      },
    );

    test('tempo real: relato novo chega pelo stream', () async {
      final leitor = await clienteAnonimo();
      final autor = await clienteAnonimo();
      final ponto = pontoNovo();

      // O `stream()` do Supabase carrega a lista inicial antes de o canal do
      // Realtime terminar de assinar, e o pacote nao expoe esse momento: um
      // relato gravado nesse intervalo nao gera evento. Em vez de um atraso
      // fixo (que falhava no CI quando o Realtime demorava), o autor grava de
      // novo a cada poucos segundos ate o evento chegar.
      final assinado = Completer<void>();
      final chegou = Completer<List<Relato>>();
      final inscricao = RelatosSupabase(cliente: leitor)
          .observarProximos(ponto)
          .listen((relatos) {
            if (!assinado.isCompleted) assinado.complete();
            if (relatos.isNotEmpty && !chegou.isCompleted) {
              chegou.complete(relatos);
            }
          });
      await assinado.future.timeout(const Duration(seconds: 30));

      for (
        var tentativa = 0;
        tentativa < 8 && !chegou.isCompleted;
        tentativa++
      ) {
        await autor
            .from('relatos')
            .insert(linhaDeRelato(autor.auth.currentUser!.id, ponto));
        await Future.any(<Future<Object?>>[
          chegou.future,
          Future<void>.delayed(const Duration(seconds: 5)),
        ]);
      }

      expect(
        chegou.isCompleted,
        isTrue,
        reason: 'nenhum relato chegou pelo Realtime em ~40 s',
      );
      final relatos = await chegou.future;
      expect(relatos.map((r) => r.uid).toSet(), <String>{
        autor.auth.currentUser!.id,
      });
      await inscricao.cancel();
      await leitor.removeAllChannels();
    });
  });

  group('trechos (base viaria)', () {
    final ponto = pontoNovo();
    final idSemeado = 'gers:${'ab' * 16}';

    setUpAll(() async {
      // a pipeline grava com a chave de servico
      await admin.from('trechos').upsert(<String, dynamic>{
        'id': idSemeado,
        'via': 'Rua de Teste',
        'geometria': <List<double>>[
          <double>[ponto.latitude, ponto.longitude - 0.001],
          <double>[ponto.latitude, ponto.longitude + 0.001],
        ],
        'centroide_lat': ponto.latitude,
        'centroide_lng': ponto.longitude,
        'geohash_consulta': geohashCodificar(
          ponto.latitude,
          ponto.longitude,
          precisao: precisaoGeohashConsulta,
        ),
      });
    });

    test('o cliente le trechos mesmo sem login', () async {
      final trechos = await TrechosSupabase(cliente: clienteSemLogin())
          .candidatosProximos(ponto);
      expect(trechos.map((t) => t.id.valor), contains(idSemeado));
      expect(
        trechos.firstWhere((t) => t.id.valor == idSemeado).rotulo,
        'Rua de Teste',
      );
    });

    test(
      'o cliente nao grava em trechos (nem logado, nem sem login)',
      () async {
        final linha = <String, dynamic>{
          'id': 'gers:${'cd' * 16}',
          'centroide_lat': ponto.latitude,
          'centroide_lng': ponto.longitude,
          'geohash_consulta': 'xxxxxx',
        };
        await esperaRecusado(
          () => clienteSemLogin().from('trechos').insert(linha),
        );
        final logado = await clienteAnonimo();
        await esperaRecusado(() => logado.from('trechos').insert(linha));
      },
    );
  });

  group('presencas', () {
    test('usuario grava, atualiza e apaga a propria presenca', () async {
      final cliente = await clienteAnonimo();
      final uid = cliente.auth.currentUser!.id;
      final repositorio = PresencasSupabase(cliente: cliente);
      final ponto = pontoNovo();

      await repositorio.atualizar(Presenca.novo(uid: uid, ponto: ponto));
      final outro = await clienteAnonimo();
      final vistas = await PresencasSupabase(cliente: outro)
          .buscarProximas(ponto);
      expect(vistas.map((p) => p.uid), contains(uid));

      await repositorio.remover(uid);
      final depois = await PresencasSupabase(cliente: outro)
          .buscarProximas(ponto);
      expect(depois.map((p) => p.uid), isNot(contains(uid)));
    });

    test('ninguem grava nem apaga a presenca de outro usuario', () async {
      final dono = await clienteAnonimo();
      final intruso = await clienteAnonimo();
      final uidDono = dono.auth.currentUser!.id;
      final ponto = pontoNovo();
      await PresencasSupabase(cliente: dono)
          .atualizar(Presenca.novo(uid: uidDono, ponto: ponto));

      await esperaRecusado(
        () => intruso
            .from('presencas')
            .upsert(Presenca.novo(uid: uidDono, ponto: base).paraLinha()),
      );
      await intruso.from('presencas').delete().eq('uid', uidDono);

      final linha = await admin
          .from('presencas')
          .select('lat')
          .eq('uid', uidDono)
          .single();
      // continua a do dono (o intruso nao trocou), ja arredondada (issue #70)
      expect(linha['lat'], arredondarPosicao(ponto.latitude));
    });

    test('o banco guarda a presenca so com a posicao aproximada', () async {
      final cliente = await clienteAnonimo();
      final uid = cliente.auth.currentUser!.id;
      // ponto com 7 casas decimais, como vem do GPS
      final exato = LatLng(
        pontoNovo().latitude + 0.0001234,
        base.longitude + 0.0004321,
      );
      await PresencasSupabase(cliente: cliente)
          .atualizar(Presenca.novo(uid: uid, ponto: exato));

      final linha = await admin
          .from('presencas')
          .select('lat, lng')
          .eq('uid', uid)
          .single();
      expect(linha['lat'], arredondarPosicao(exato.latitude));
      expect(linha['lng'], arredondarPosicao(exato.longitude));
      expect(linha['lat'], isNot(exato.latitude));
    });
  });
}
