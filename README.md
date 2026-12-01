# Aplicação para busca de vagas de estacionamento nos grandes centros urbanos.

**Otávio Camussi Tomaz**

**Samuel Sena Rosa**

**André Alevato Micheletti**

***

Trabalho referente à disciplina de Projeto Integrador

Prof.° Reginaldo Ré

**app publicado:** https://camussi42.github.io/achar_vagas_app/

[![ci](https://github.com/camussi42/achar_vagas_app/actions/workflows/ci.yml/badge.svg)](https://github.com/camussi42/achar_vagas_app/actions/workflows/ci.yml)
[![pages](https://github.com/camussi42/achar_vagas_app/actions/workflows/pages.yml/badge.svg)](https://github.com/camussi42/achar_vagas_app/actions/workflows/pages.yml)

## Proposta inicial

*"Gostaria de desenvolver um aplicativo de mobilidade urbana focado em estacionamento. O objetivo principal é ajudar motoristas a encontrarem e navegarem até vagas de carro disponíveis em tempo real, reduzindo o tempo de busca e o trânsito. Pensei em uma espécie de mapa, onde o usuário abre o app, vê sua localização atual e os pontos de estacionamento ao redor. Penso que teria que ter um Indicador de Disponibilidade: As áreas mudam de cor (ex: Verde = vagas, Vermelho = Lotado). E por último, penso que deveria apontar rotas: O usuário clica na vaga desejada e o app abre a rota usando o GPS (como Waze ou Google Maps)."*

## sobre o software

app em Flutter web + Supabase (PostgreSQL + Realtime): um mapa do centro de Campo Mourão onde o motorista vê, em tempo real, quais trechos de rua têm vaga de estacionamento.

- a localização é pedida já na abertura: o mapa centraliza no usuário (OpenStreetMap) e o botão de localização recentraliza quando quiser
- cada trecho de rua fica com a cor do estado: **verde** = tem vaga, **vermelho** = lotado, **laranja** = liberando vaga; trecho sem relato recente não é pintado
- a cor vem dos próprios usuários: os botões "tem vaga", "lotado" e "saindo" gravam um relato que vale **20 min** — o relato mais recente manda
- tocar num trecho abre o detalhe, **com ou sem relato** (issue #48): nome da via, estado atual, quantos relatos válidos ele tem e há quanto tempo foi o último; trecho sem relato continua sem cor no mapa e mostra "Nenhum relato válido agora". O botão **ir até aqui** aparece sempre e abre a rota até o ponto no app de mapas (no web, o Google Maps em outra aba)
- sem Supabase configurado o app sobe em **modo demonstração**: os 40 trechos reais do centro com relatos em memória, e uma faixa no topo avisa que está sem backend

## como testar

**pelo app publicado**

1. abrir https://camussi42.github.io/achar_vagas_app/ e permitir a localização
2. relatar "tem vaga" num trecho: ele fica verde por 20 min; relatar "lotado" depois troca a cor (o relato mais recente manda)
3. tocar no trecho abre a folha de detalhe com a via e a idade do relato; "ir até aqui" abre a rota até o ponto

**localmente**

```bash
flutter pub get
flutter run -d chrome
```

com um banco local (precisa do [Supabase CLI](https://supabase.com/docs/guides/local-development) e do Docker; painel em http://localhost:54323):

```bash
supabase start          # sobe o banco e aplica supabase/migrations
supabase status         # mostra a URL e a Publishable key
flutter run -d chrome --dart-define=SUPABASE_URL=http://localhost:54321 --dart-define=SUPABASE_PUBLISHABLE_KEY=<Publishable key>
```

ou o app em docker (http://localhost:5000), com as mesmas variáveis: `SUPABASE_URL=... SUPABASE_PUBLISHABLE_KEY=... docker-compose up --build`

**testes automatizados**

```bash
flutter test                                    # app: unidades e widgets
flutter test test_supabase                      # banco: politicas de acesso e repositorios (supabase start + variaveis SUPABASE_*, ver o arquivo)
python -m unittest discover -s tools/pipeline   # pipeline de trechos e seeder
```

**CI:** `flutter analyze`, `flutter test` e os testes da pipeline rodam em todo PR e em todo push na `main` (`.github/workflows/ci.yml`), e o `banco-supabase.yml` sobe um Supabase local e roda `test_supabase`; a branch protection da `main` exige os checks verdes para merge.

## banco (Supabase)

- esquema, regras de acesso (RLS), tempo real e limpeza automática ficam em `supabase/migrations/`: o mesmo arquivo cria o banco local e o publicado
- o app entra com **login anônimo**; cada usuário só cria relato em nome próprio e só mexe na própria presença, e o horário do relato é sempre o do servidor
- a URL e a `publishable key` do projeto publicado ficam em `lib/supabase_config.dart` (são públicas: o acesso é limitado pelas políticas do banco)
- `assets/data/quarteiroes.geojson` é um rascunho dos quarteirões do centro (setores por quarteirão, branch `feature/quarteiroes-geojson`): ainda **não é usado** pelo app nem declarado no `pubspec.yaml`

**colocar o projeto publicado no ar** (uma vez, por quem tem acesso ao painel do Supabase):

1. criar o projeto em https://supabase.com e ligar **Authentication > Sign In / Providers > Allow anonymous sign-ins**
2. aplicar o esquema: `supabase link --project-ref <ref>` e `supabase db push` (ou colar o SQL da migração no **SQL Editor**)
3. preencher `lib/supabase_config.dart` com a URL e a Publishable key (**Project Settings > API Keys**)
4. semear as ruas: o jeito simples é colar `supabase/seed.sql` (os 40 trechos reais do centro) no **SQL Editor** e rodar; para uma base maior, gerada pela pipeline, use o seeder com a **secret key** (nunca vai para o git):

```bash
python tools/pipeline/export_trechos.py --out trechos.ndjson
SUPABASE_SECRET_KEY=<secret key> python tools/pipeline/semear_supabase.py --url https://<ref>.supabase.co --arquivo trechos.ndjson
```

## publicar (GitHub Pages)

o app web é servido pelo GitHub Pages em https://camussi42.github.io/achar_vagas_app/ (saiu do Firebase Hosting; o backend é o Supabase).

- todo push na `main` dispara `.github/workflows/pages.yml`: `flutter build web --release --base-href /achar_vagas_app/` e publica o `build/web` no Pages; em PR o workflow só faz o build, para conferir que não quebra
- para publicar sem push: aba **Actions** > **pages** > **Run workflow**
- configuração feita uma vez só, por quem é admin do repositório: **Settings > Pages > Build and deployment > Source = GitHub Actions**

para conferir localmente o mesmo build que vai para o Pages:

```bash
flutter build web --release --base-href /achar_vagas_app/
```
