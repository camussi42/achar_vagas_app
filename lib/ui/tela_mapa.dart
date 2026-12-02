/// Tela inicial: mapa do OpenStreetMap, GPS do usuario e relatos por trecho.
///
/// Concentra as quatro issues desta entrega:
/// - #3  mapa OSM com zoom/pan, centralizado em Campo Mourao, permissao de
///       localizacao pedida na abertura e marcador da posicao atual;
/// - #12 botao de localizacao e botoes de relato, resolvendo o trecho pela
///       cascata Overture (GERS) -> geohash;
/// - #13 trechos pintados pelo relato mais recente (validade de 20 min), com
///       linha para trecho canonico e circulo para o fallback geohash;
/// - #30 localizacao indisponivel explicada por caso, com atalho para as
///       configuracoes do app (permissao negada) ou do sistema (GPS desligado);
/// - #29 faixa discreta sobre o mapa quando o app esta sem backend (modo
///       demonstracao, com o motivo que o bootstrap registrou) e quando a
///       leitura dos relatos ou dos trechos falha em tempo de execucao.
/// - #48 "Ir ate aqui" funciona ao tocar em qualquer zona/setor, mesmo sem
///       relato: o detalhe abre e o botao de rota fica visivel para todo trecho
///       tocado, nao apenas para os que ja tem relato valido.
///
/// A tela nao fala com o Supabase nem com `geolocator` diretamente: recebe um
/// [AmbienteApp], o que permite rodar em modo demonstracao e testar com
/// posicao fixa.
library;

import 'dart:async';

import 'package:achar_vagas_app/ambiente.dart';
import 'package:achar_vagas_app/config.dart';
import 'package:achar_vagas_app/geo/geo_utils.dart';
import 'package:achar_vagas_app/models/estado_trecho.dart';
import 'package:achar_vagas_app/models/presenca.dart';
import 'package:achar_vagas_app/models/relato.dart';
import 'package:achar_vagas_app/models/trecho.dart';
import 'package:achar_vagas_app/geo/trecho_id.dart';
import 'package:achar_vagas_app/services/localizacao.dart';
import 'package:achar_vagas_app/services/presencas_repository.dart';
import 'package:achar_vagas_app/ui/botoes_relato.dart';
import 'package:achar_vagas_app/ui/camadas_mapa.dart';
import 'package:achar_vagas_app/ui/detalhe_trecho.dart';
import 'package:achar_vagas_app/ui/faixa_aviso.dart';
import 'package:achar_vagas_app/ui/legenda_estado.dart';
import 'package:achar_vagas_app/ui/paleta_estado.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// Chave do marcador de outro usuario no mapa (issue #50).
const Key chaveMarcadorOutroUsuario = Key('marcador-outro-usuario');

/// Chave do marcador da posicao do usuario (usada nos testes de widget).
const Key chaveMarcadorUsuario = Key('marcador-usuario');

/// Chave da camada de marcadores de outros usuarios (issue #50).
const Key chaveCamadaPresencas = Key('camada-presencas');

/// Chave do botao que pede a permissao e centraliza no usuario.
const Key chaveBotaoLocalizacao = Key('botao-localizacao');

/// chave da acao que abre as configuracoes no aviso de localizacao.
const Key chaveAbrirConfiguracoes = Key('abrir-configuracoes');

/// `true` quando o relato deve perguntar quantas vagas a pessoa ve (#58): so
/// "Tem vaga". Em "Lotado" nao ha vaga, e "Estou saindo" libera a do proprio
/// usuario.
bool perguntaQuantidadeVagas(TipoRelato tipo) => tipo == TipoRelato.vaga;

/// Conta os relatos válidos da janela que o mapa já carregou para o [trecho]
/// informado. Só pede a quantidade de vagas nos 3 primeiros relatos de cada
/// trecho (issue #57): a partir do quarto, o relato é gravado sem diálogo.
bool deveperguntarVagas(Iterable<Relato> relatos, TrechoId trecho) =>
    relatos.where((r) => r.trechoId == trecho).length < 3;

class TelaMapa extends StatefulWidget {
  const TelaMapa({super.key, required this.ambiente, this.tileProvider});

  final AmbienteApp ambiente;

  /// Provider de tiles alternativo. Nos testes de widget isso evita a rede
  /// (o `flutter_test` responde 400 para qualquer requisicao HTTP).
  final TileProvider? tileProvider;

  @override
  State<TelaMapa> createState() => _TelaMapaState();
}

class _TelaMapaState extends State<TelaMapa> {
  final MapController _controlador = MapController();

  /// hit test separado por camada: cada uma sobrescreve o proprio valor.
  final LayerHitNotifier<String> _hitLinhas =
      ValueNotifier<LayerHitResult<String>?>(null);
  final LayerHitNotifier<String> _hitCirculos =
      ValueNotifier<LayerHitResult<String>?>(null);

  StreamSubscription<List<Relato>>? _inscricaoRelatos;
  StreamSubscription<List<Presenca>>? _inscricaoPresencas;
  StreamSubscription<LatLng>? _inscricaoPosicao;
  Timer? _relogio;
  Timer? _timerPresenca;

  /// Espera o mapa parar de se mexer antes de recarregar a regiao.
  Timer? _timerRecarga;

  bool _mapaPronto = false;
  LatLng? _centroPendente;
  double? _zoomPendente;

  LatLng? _posicaoUsuario;
  LatLng _centroConsulta = centroCampoMourao;
  List<Trecho> _trechos = const <Trecho>[];
  List<Relato> _relatos = const <Relato>[];
  List<Presenca> _presencas = const <Presenca>[];
  List<TrechoEstado> _camadas = const <TrechoEstado>[];
  bool _gravando = false;

  /// Leitura que falhou em tempo de execucao (issue #29): o stream de relatos e
  /// a consulta de trechos param de alimentar o mapa sem derrubar a tela.
  bool _falhaRelatos = false;
  bool _falhaTrechos = false;

  bool get _semDados => _falhaRelatos || _falhaTrechos;

  @override
  void initState() {
    super.initState();
    _observarRelatos(_centroConsulta);
    unawaited(_carregarTrechos(_centroConsulta));
    // #3: na abertura a falha e silenciosa (mapa ja abre em campo mourao) e o
    // aviso com correcao fica so para o botao de localizacao.
    unawaited(_irParaUsuario(inicial: true));
    // A posicao acompanhada so move o marcador; relatos, trechos e presencas
    // seguem a area que o mapa mostra (_aoMoverMapa).
    _inscricaoPosicao = widget.ambiente.localizacao.acompanhar().listen((ponto) {
      if (!mounted) return;
      setState(() => _posicaoUsuario = ponto);
    });
    // Sem evento novo, um relato vence sozinho depois de 20 min: o tique
    // recalcula as cores para o trecho voltar ao neutro.
    _relogio = Timer.periodic(const Duration(minutes: 1), (_) => _recalcular());
    // Issue #50: anuncia a presença do usuário e observa as dos outros.
    unawaited(_atualizarPresenca());
    _observarPresencas(_centroConsulta);
    // Reenvia a presença periodicamente (throttle interno do repositório evita
    // gravações excessivas).
    _timerPresenca = Timer.periodic(throttttePresencaMinimo, (_) {
      if (_posicaoUsuario != null) unawaited(_atualizarPresenca());
    });
  }

  @override
  void dispose() {
    _relogio?.cancel();
    _timerPresenca?.cancel();
    _timerRecarga?.cancel();
    _inscricaoRelatos?.cancel();
    _inscricaoPresencas?.cancel();
    _inscricaoPosicao?.cancel();
    // Remove a presença do usuário ao sair da tela (privacidade, issue #50).
    unawaited(widget.ambiente.presencas.remover(widget.ambiente.uid));
    _controlador.dispose();
    super.dispose();
  }

  /// Assina os relatos proximos do [centro].
  void _observarRelatos(LatLng centro) {
    _inscricaoRelatos?.cancel();
    _inscricaoRelatos = widget.ambiente.relatos
        .observarProximos(centro, raioM: raioRelatosMapaM)
        .listen(
          _receberRelatos,
          // Sem banco/rede o mapa continua util (a camada so nao pinta nada),
          // mas o usuario precisa saber que os dados podem estar velhos (#29).
          onError: (Object _) {
            if (!mounted) return;
            setState(() => _falhaRelatos = true);
          },
        );
  }

  void _receberRelatos(List<Relato> relatos) {
    if (!mounted) return;
    _relatos = relatos;
    // Chegou leitura nova: o aviso de dados velhos sai (issue #29).
    _falhaRelatos = false;
    _recalcular();
  }

  /// Assina as presenças próximas do [centro].
  void _observarPresencas(LatLng centro) {
    _inscricaoPresencas?.cancel();
    _inscricaoPresencas = widget.ambiente.presencas
        .observarProximas(centro, raioM: raioPresencaPadraoM)
        .listen(
          _receberPresencas,
          onError: (Object _) {
            if (!mounted) return;
          },
        );
  }

  void _receberPresencas(List<Presenca> presencas) {
    if (!mounted) return;
    // Remove a própria presença da lista dos outros usuários.
    // setState: sem ele os marcadores so apareciam no proximo rebuild por outro
    // motivo (relato novo, tique do relogio).
    setState(() {
      _presencas =
          presencas.where((p) => p.uid != widget.ambiente.uid).toList();
    });
  }

  /// Grava/atualiza a presença do próprio usuário (issue #50).
  Future<void> _atualizarPresenca() async {
    if (_posicaoUsuario == null) return;
    await widget.ambiente.presencas.atualizar(
      Presenca.novo(
        uid: widget.ambiente.uid,
        ponto: _posicaoUsuario!,
      ),
    );
  }

  /// Troca o centro de consulta quando a area mostrada muda o suficiente.
  ///
  /// Relatos, trechos e presencas sao buscados num raio em volta de
  /// [_centroConsulta]; sem trocar o centro, uma rua a mais de ~1 km de onde o
  /// mapa abriu nunca era pintada, mesmo com relato.
  void _recentralizar(LatLng centro) {
    if (distanciaM(_centroConsulta, centro) < passoRecargaMapaM) return;
    _observarRelatos(centro);
    _observarPresencas(centro);
    unawaited(_carregarTrechos(centro));
  }

  /// O mapa mudou de lugar (arrastado, zoom, botao de localizacao): quando ele
  /// para, recarrega a regiao do centro da tela.
  void _aoMoverMapa(MapCamera camera, bool _) {
    _timerRecarga?.cancel();
    _timerRecarga = Timer(const Duration(milliseconds: 400), () {
      if (mounted) _recentralizar(camera.center);
    });
  }

  /// Busca os trechos canonicos que fornecem geometria e nome de via.
  Future<void> _carregarTrechos(LatLng centro) async {
    _centroConsulta = centro;
    try {
      final trechos = await widget.ambiente.trechos.candidatosProximos(
        centro,
        raioM: raioTrechosMapaM,
        limite: limiteTrechosMapa,
      );
      if (!mounted) return;
      _trechos = trechos;
      _falhaTrechos = false;
      _recalcular();
    } catch (_) {
      // Base indisponivel: trecho canonico vira circulo e a faixa avisa que os
      // dados podem estar velhos, sem quebrar a tela (issue #29).
      if (!mounted) return;
      _falhaTrechos = true;
      _recalcular();
    }
  }

  /// Recalcula o estado por trecho com o relogio atual (regra da #13).
  void _recalcular() {
    if (!mounted) return;
    final agora = DateTime.now().toUtc();
    final camadas = combinar(
      trechos: _trechos,
      estados: agregarPorTrecho(
        _relatos,
        agora: agora,
        validade: validadeRelatoPadrao,
      ),
      pontos: pontosMaisRecentes(
        _relatos,
        agora: agora,
        validade: validadeRelatoPadrao,
      ),
    );
    setState(() => _camadas = camadas);
  }

  /// pede a localizacao e centraliza; na abertura a falha e silenciosa.
  Future<void> _irParaUsuario({bool inicial = false}) async {
    final resultado = await widget.ambiente.localizacao.posicaoAtual();
    if (!mounted) return;
    switch (resultado) {
      case LocalizacaoOk(:final ponto):
        setState(() => _posicaoUsuario = ponto);
        _mover(ponto, zoomUsuarioMapa);
        _recentralizar(ponto);
      case LocalizacaoIndisponivel(:final motivo):
        if (!inicial) _avisarSemLocalizacao(motivo);
    }
  }

  /// aviso do motivo, com botao de correcao quando houver.
  void _avisarSemLocalizacao(MotivoLocalizacao motivo) {
    final aviso = switch (motivo) {
      MotivoLocalizacao.permissaoNegada => _AvisoLocalizacao(
          texto: 'A permissão de localização está bloqueada. Autorize o '
              'acesso nas configurações do app.',
          rotuloAcao: 'Abrir configurações',
          abrirConfiguracoes: widget.ambiente.localizacao.abrirConfiguracoes,
        ),
      MotivoLocalizacao.permissaoNegadaParaSempre => _AvisoLocalizacao(
          texto: 'A permissão de localização está negada em definitivo. Abra '
              'as configurações do app e permita o acesso.',
          rotuloAcao: 'Abrir configurações',
          abrirConfiguracoes: widget.ambiente.localizacao.abrirConfiguracoes,
        ),
      MotivoLocalizacao.servicoDesligado => _AvisoLocalizacao(
          texto: 'O GPS do aparelho está desligado. Ative a localização do '
              'sistema para o app saber onde você está.',
          rotuloAcao: 'Ativar localização',
          abrirConfiguracoes:
              widget.ambiente.localizacao.abrirConfiguracoesDeLocalizacao,
        ),
      MotivoLocalizacao.falha => const _AvisoLocalizacao(
          texto: 'Não foi possível obter sua localização agora. '
              'Tente de novo em instantes.',
        ),
    };
    final abrirConfiguracoes = aviso.abrirConfiguracoes;
    _avisar(
      aviso.texto,
      acao: abrirConfiguracoes == null
          ? null
          : SnackBarAction(
              key: chaveAbrirConfiguracoes,
              label: aviso.rotuloAcao!,
              onPressed: () => unawaited(abrirConfiguracoes()),
            ),
    );
  }

  /// Move a camera; se o mapa ainda nao estiver pronto, guarda para depois.
  void _mover(LatLng ponto, double zoom) {
    if (!_mapaPronto) {
      _centroPendente = ponto;
      _zoomPendente = zoom;
      return;
    }
    _controlador.move(ponto, zoom);
  }

  void _aoFicarPronto() {
    _mapaPronto = true;
    final centro = _centroPendente;
    if (centro == null) return;
    // `onMapReady` acontece junto com o primeiro build: mover no proximo frame
    // evita mexer no mapa enquanto a arvore ainda esta sendo construida.
    final zoom = _zoomPendente ?? zoomUsuarioMapa;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controlador.move(centro, zoom);
    });
  }

  /// Pergunta quantas vagas o usuario viu no trecho (issue #58).
  /// Retorna null se o usuario pular/informar nada.
  Future<int?> _pedirQuantidadeVagas() async {
    final controlador = TextEditingController();
    return await showDialog<int>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Quantas vagas você vê?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Text('Informe o número aproximado de vagas neste trecho.'),
            const SizedBox(height: 12),
            TextField(
              controller: controlador,
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
              ],
              decoration: const InputDecoration(
                labelText: 'Quantidade de vagas',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text('Pular'),
          ),
          FilledButton(
            onPressed: () {
              final valor = int.tryParse(controlador.text.trim());
              if (valor == null || valor < 0) {
                _avisar('Informe um número válido de vagas.');
                return;
              }
              Navigator.of(context).pop(valor);
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
  }

  /// Posicao usada no relato.
  ///
  /// O mapa ja acompanha o GPS (`acompanhar`) e guarda o ponto em
  /// [_posicaoUsuario]: usar esse ponto deixa o relato instantaneo. Pedir uma
  /// leitura nova a cada toque fazia o relato esperar o GPS do aparelho, que no
  /// desktop/Brave chega a dezenas de segundos. A leitura nova so acontece
  /// quando o app ainda nao sabe onde o usuario esta; sem posicao, avisa e
  /// devolve `null`.
  Future<LatLng?> _posicaoParaRelato() async {
    final acompanhada = _posicaoUsuario;
    if (acompanhada != null) return acompanhada;

    final resultado = await widget.ambiente.localizacao.posicaoAtual();
    switch (resultado) {
      case LocalizacaoOk(:final ponto):
        return ponto;
      case LocalizacaoIndisponivel(:final motivo):
        // mesmo aviso do botao de localizacao.
        _avisarSemLocalizacao(motivo);
        return null;
    }
  }

  /// Fluxo do relato (#12): posicao -> trecho pela cascata -> repositorio.
  Future<void> _relatar(TipoRelato tipo) async {
    if (_gravando) return;
    setState(() => _gravando = true);
    try {
      final posicao = await _posicaoParaRelato();
      if (posicao == null) return;

      final trecho = await widget.ambiente.resolvedor.resolver(posicao);
      if (trecho == null) {
        _avisar('Não foi possível identificar o trecho desta posição.');
        return;
      }

      // #57: só pede a quantidade de vagas nos 3 primeiros relatos do trecho;
      // a partir do quarto, grava direto sem diálogo.
      // #58: pede a quantidade de vagas antes de gravar o relato, mas so em
      // "Tem vaga": em "Lotado" e "Estou saindo" a pergunta nao faz sentido.
      final quantidadeVagas = perguntaQuantidadeVagas(tipo) &&
              deveperguntarVagas(_relatos, trecho.id)
          ? await _pedirQuantidadeVagas()
          : null;
      if (!mounted) return;

      await widget.ambiente.relatos.criar(
        Relato.novo(
          uid: widget.ambiente.uid,
          trechoId: trecho.id,
          tipo: tipo,
          ponto: posicao,
          quantidadeVagas: quantidadeVagas,
        ),
      );

      if (!mounted) return;
      setState(() => _posicaoUsuario = posicao);
      _mostrarPontoDoRelato(posicao);
      _avisar('${tipo.rotulo} registrado em ${_rotuloTrecho(trecho)}');
    } catch (_) {
      // Politicas do banco, rede ou base fora do ar: o usuario precisa saber.
      _avisar('Não foi possível registrar o relato.');
    } finally {
      if (mounted) setState(() => _gravando = false);
    }
  }

  /// Depois do relato, o mapa precisa mostrar onde ele caiu: se o ponto esta
  /// fora da tela, leva o mapa ate ele (e a regiao recarrega pelo _aoMoverMapa);
  /// se a tela ja mostra o ponto, so garante que a regiao dele esta carregada.
  void _mostrarPontoDoRelato(LatLng posicao) {
    if (_mapaPronto &&
        !_controlador.camera.visibleBounds.contains(posicao)) {
      _mover(posicao, zoomUsuarioMapa);
      return;
    }
    _recentralizar(posicao);
  }

  String _rotuloTrecho(Trecho trecho) => trecho.canonico
      ? trecho.rotulo
      : 'área aproximada (${trecho.id.chave}) — via ainda não mapeada';

  /// mostra um aviso rapido; [acao] e o botao opcional.
  void _avisar(String mensagem, {SnackBarAction? acao}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensagem), action: acao));
  }

  /// Trechos canonicos com geometria viram linha; o hitValue e o id do trecho.
  /// Trecho sem relato valido continua sem cor (transparente), mas a linha
  /// existe para o toque abrir o detalhe e o "Ir ate aqui" (issue #48).
  List<Polyline<String>> _polylines() => <Polyline<String>>[
        for (final camada in _camadas)
          if (camada.temLinha)
            camada.resumo.temRelato
                ? Polyline<String>(
                    points: camada.linha,
                    color: corDeEstado(camada.estado),
                    strokeWidth: 6,
                    borderColor: Colors.black.withValues(alpha: 0.35),
                    borderStrokeWidth: 1,
                    hitValue: camada.id.valor,
                  )
                : Polyline<String>(
                    points: camada.linha,
                    color: Colors.transparent,
                    strokeWidth: 6,
                    hitValue: camada.id.valor,
                  ),
      ];

  /// Trechos sem linha (fallback geohash ou canonico sem geometria) viram
  /// circulo (regras 2 e 3); sem relato o circulo fica sem cor, mas tocavel.
  List<CircleMarker<String>> _circles() => <CircleMarker<String>>[
        for (final camada in _camadas)
          if (!camada.temLinha)
            camada.resumo.temRelato
                ? CircleMarker<String>(
                    point: camada.centro,
                    radius: camada.raioM,
                    useRadiusInMeter: true,
                    color: corDeEstado(camada.estado).withValues(alpha: 0.45),
                    borderColor: corDeEstado(camada.estado),
                    borderStrokeWidth: 2,
                    hitValue: camada.id.valor,
                  )
                : CircleMarker<String>(
                    point: camada.centro,
                    radius: camada.raioM,
                    useRadiusInMeter: true,
                    color: Colors.transparent,
                    hitValue: camada.id.valor,
                  ),
      ];

  /// abre o detalhe do trecho tocado, a partir do hit test da camada.
  void _abrirDetalheDe(LayerHitNotifier<String> hit) {
    final camada =
        trechoTocado(_camadas, hit.value?.hitValues ?? const <String>[]);
    if (camada == null) return;
    unawaited(
      mostrarDetalheTrecho(
        context,
        camada: camada,
        agora: DateTime.now().toUtc(),
        onIrAteAqui: () => unawaited(_irAteOTrecho(camada)),
      ),
    );
  }

  /// Abre a rota ate o trecho (issue #27); destino e o ponto que a camada ja
  /// tem (centroide da linha ou centro do circulo do fallback).
  Future<void> _irAteOTrecho(TrechoEstado camada) async {
    final abriu = await widget.ambiente.rota.abrir(
      camada.centro,
      rotulo: camada.via ?? camada.rotulo,
    );
    if (!abriu) {
      _avisar('Nenhum app de mapas disponível para abrir a rota.');
    }
  }

  Marker _marcadorUsuario(LatLng ponto) => Marker(
        point: ponto,
        width: 26,
        height: 26,
        child: Container(
          key: chaveMarcadorUsuario,
          decoration: BoxDecoration(
            color: const Color(0xFF1565C0),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const <BoxShadow>[
              BoxShadow(color: Colors.black26, blurRadius: 4),
            ],
          ),
        ),
      );

  /// Marcador de outro usuário no mapa (issue #50): ícone diferente do próprio.
  Marker _marcadorPresenca(Presenca presenca) => Marker(
        point: presenca.ponto,
        width: 22,
        height: 22,
        child: Container(
          key: chaveMarcadorOutroUsuario,
          decoration: BoxDecoration(
            color: const Color(0xFF7B1FA2),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: const <BoxShadow>[
              BoxShadow(color: Colors.black26, blurRadius: 3),
            ],
          ),
          child: const Icon(Icons.person, size: 14, color: Colors.white),
        ),
      );

  /// Faixas de aviso sobre o mapa (issue #29): modo demonstracao e/ou leitura
  /// que falhou em tempo de execucao. Nenhuma delas e tela de erro: o mapa
  /// continua util, so nao da mais para dizer que as cores vem do banco.
  Widget? _faixas() {
    final demonstracao = !widget.ambiente.usandoBackend;
    if (!demonstracao && !_semDados) return null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (demonstracao)
          FaixaAviso.demonstracao(
            motivo: widget.ambiente.motivoSemBackend ??
                MotivoSemBackend.naoConfigurado,
          ),
        if (demonstracao && _semDados) const SizedBox(height: 4),
        if (_semDados) FaixaAviso.semDados(),
      ],
    );
  }

  Widget _painel(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const LegendaEstado(),
          const SizedBox(height: 8),
          Text(
            'Relatar o que você vê nesta via',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          BotoesRelato(onRelatar: _relatar, ocupado: _gravando),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final faixas = _faixas();
    return Scaffold(
      appBar: AppBar(title: const Text('Achar vagas')),
      body: Column(
        children: <Widget>[
          Expanded(
            child: Stack(
              children: <Widget>[
                FlutterMap(
                  mapController: _controlador,
                  options: MapOptions(
                    initialCenter: centroCampoMourao,
                    initialZoom: zoomInicialMapa,
                    minZoom: zoomMinimoMapa,
                    maxZoom: zoomMaximoMapa,
                    onMapReady: _aoFicarPronto,
                    onPositionChanged: _aoMoverMapa,
                    // Rotacao desligada: o app e de estacionamento, girar o mapa
                    // so atrapalha a leitura das vias.
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                    ),
                  ),
                  children: <Widget>[
                    TileLayer(
                      urlTemplate: urlTilesOsm,
                      userAgentPackageName: userAgentOsm,
                      maxNativeZoom: 19,
                      tileProvider: widget.tileProvider,
                      // Tile que falha nao derruba a tela: a camada segue com o
                      // que carregou (o modo demonstracao roda muito sem rede).
                      errorTileCallback: (tile, erro, pilha) {},
                    ),
                    // hitNotifier so acerta trecho tocado: toque vazio nao abre.
                    GestureDetector(
                      onTap: () => _abrirDetalheDe(_hitLinhas),
                      child: PolylineLayer<String>(
                        polylines: _polylines(),
                        hitNotifier: _hitLinhas,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => _abrirDetalheDe(_hitCirculos),
                      child: CircleLayer<String>(
                        circles: _circles(),
                        hitNotifier: _hitCirculos,
                        optimizeRadiusInMeters: true,
                      ),
                    ),
                    if (_posicaoUsuario != null)
                      MarkerLayer(
                        markers: <Marker>[_marcadorUsuario(_posicaoUsuario!)],
                      ),
                    if (_presencas.isNotEmpty)
                      MarkerLayer(
                        key: chaveCamadaPresencas,
                        markers: _presencas.map(_marcadorPresenca).toList(),
                      ),
                    RichAttributionWidget(
                      attributions: <SourceAttribution>[
                        TextSourceAttribution(atribuicaoOsm),
                      ],
                    ),
                  ],
                ),
                if (faixas != null)
                  Positioned(
                    top: 8,
                    left: 8,
                    right: 8,
                    child: faixas,
                  ),
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: FloatingActionButton(
                    key: chaveBotaoLocalizacao,
                    tooltip: 'Centralizar na minha localização',
                    onPressed: () => _irParaUsuario(),
                    child: const Icon(Icons.my_location),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: _painel(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// aviso de localizacao indisponivel: texto e, quando houver, botao de ajuste.
class _AvisoLocalizacao {
  const _AvisoLocalizacao({
    required this.texto,
    this.rotuloAcao,
    this.abrirConfiguracoes,
  });

  final String texto;

  /// rotulo do botao; obrigatorio quando [abrirConfiguracoes] existe.
  final String? rotuloAcao;

  /// o que o botao faz: config do app ou do sistema.
  final Future<void> Function()? abrirConfiguracoes;
}
