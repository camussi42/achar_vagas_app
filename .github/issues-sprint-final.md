# Issues — Sprint Final

Formato simples para copiar e colar no GitHub. As próximas numeridades são #46 a #51.

---

## Issue #46 — Perguntar quantidade de vagas nos 3 primeiros relatos de um trecho

**Label:** `sprint final`, `feature`

### Descrição
Quando um usuário registrar o 1º, 2º ou 3º relato em um determinado trecho de rua, o app deve exibir a pergunta: "Quantas vagas você vê neste trecho?". A resposta deve ser numérica.

### Critérios de aceitação
- [ ] Ao registrar um relato em um trecho que ainda tenha menos de 3 relatos totais, o app exibe o campo de pergunta sobre a quantidade de vagas.
- [ ] O campo de resposta aceita apenas valores numéricos (inteiros).
- [ ] A quantidade informada é armazenada vinculada ao relato do usuário.
- [ ] A partir do 4º relato do trecho, a pergunta não é mais exibida.

---

## Issue #47 — Mostrar média aproximada de vagas ao tocar no círculo do trecho

**Label:** `sprint final`, `feature`

### Descrição
Ao tocar no círculo (trecho) formado no mapa, além da opção "ir até aqui" e das outras informações já mostradas (nome da via, estado atual, quantidade de relatos válidos e tempo do último relato), o app deve exibir a quantidade aproximada de vagas daquela área. Esse valor deve ser a média dos valores reportados anteriormente pelos usuários, apresentada como um valor inteiro.

### Critérios de aceitação
- [ ] Ao abrir o detalhamento do trecho (toque no círculo), é exibido o valor médio aproximado de vagas da área.
- [ ] A média é calculada a partir das respostas numéricas de quantidade de vagas dos relatos anteriores de usuários naquele trecho.
- [ ] O valor exibido é sempre um número inteiro (arredondado da média).
- [ ] Se não houver relatos com quantidade de vagas informada, exibe um estado adequado (ex.: "não informado" ou oculta o campo).

---

## Issue #48 — Corrigir consulta de trechos no Firestore (apenas círculos aparecem no mapa)

**Label:** `sprint final`, `bug`

### Descrição
No mapa só aparecem círculos, nunca linhas (polylines) dos trechos, mesmo no centro de Campo Mourão. Isso acontece porque `TrechosFirestore.candidatosProximos()` consulta o campo `geohash` no Firestore, mas os documentos da coleção `trechos` armazenam o índice no campo `geohashConsulta`. Como a consulta nunca encontra nada, o resolvedor cai no fallback de geohash e tudo vira círculo.

### Critérios de aceitação
- [ ] `lib/services/trechos_repository.dart`: trocar o `whereIn('geohash', ...)` por `whereIn('geohashConsulta', ...)` na consulta de `candidatosProximos`.
- [ ] Trechos canônicos com geometria passam a ser pintados como linha (polyline) no mapa.
- [ ] Círculo só aparece como fallback quando não há malha viária importada para aquele ponto.

---

## Issue #49 — Aumentar raio e tolerância do resolvedor Overture

**Label:** `sprint final`, `bug`

### Descrição
O `ResolverOverture` usa `raioBuscaM = 150` m e `toleranciaM = 60` m, valores muito curtos para a imprecisão do GPS urbano. Isso faz com que relatos próximos à rua não sejam atribuídos ao trecho correto, caindo no fallback de geohash (círculo).

### Critérios de aceitação
- [ ] `lib/geo/resolver_overture.dart`: aumentar `raioBuscaM` para pelo menos 300 m e `toleranciaM` para pelo menos 100 m.
- [ ] Relatos realizados próximo ao eixo da via são atribuídos ao trecho canônico correto.
- [ ] Testes de unidade do resolvedor continuam passando.

---

## Issue #50 — Migrar frontend (Flutter web) para GitHub Pages

**Label:** `sprint final`, `infra`

### Descrição
O professor reclamou da hospedagem no Firebase Hosting. Migrar o frontend para GitHub Pages, removendo a dependência de Firebase para servir o app web.

### Critérios de aceitação
- [ ] Criar workflow do GitHub Actions (`.github/workflows/pages.yml`) que faz `flutter build web` e publica na branch `gh-pages` / GitHub Pages.
- [ ] O app publicado em GitHub Pages funciona sem depender do Firebase Hosting.
- [ ] README atualizado com o novo endereço publicado e instruções de deploy.

---

## Issue #51 — Migrar backend (relatos/trechos/presenças) do Firebase para Supabase

**Label:** `sprint final`, `infra`

### Descrição
Migrar o backend dos relatos de estacionamento do Firebase/Firestore para Supabase (PostgreSQL + Realtime), mantendo o Flutter web como frontend.

### Critérios de aceitação
- [ ] Projeto Supabase criado com tabelas: `trechos`, `relatos`, `presencas`.
- [ ] Implementar repositórios Supabase (`RelatosSupabase`, `TrechosSupabase`, `PresencasSupabase`) com a mesma interface dos atuais (`RelatosRepository`, `TrechosRepository`, `PresencasRepository`).
- [ ] Modo de alternativa: app consegue rodar com Firebase ou Supabase via variável de ambiente/flag.
- [ ] Testes de integração com Supabase (ou emulador local) passando.
