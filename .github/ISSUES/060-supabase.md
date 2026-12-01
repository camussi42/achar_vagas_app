titulo: migrar o backend do Firebase para o Supabase

historia: o professor pediu para nao usar Firebase. O backend (relatos,
trechos, presencas, login anonimo e tempo real) passa para o Supabase
(PostgreSQL + Realtime); o app continua Flutter web no GitHub Pages.

decisao: o Firebase sai inteiro do projeto, sem modo alternativo por flag (o
criterio "rodar com Firebase ou Supabase" da issue contrariava o pedido do
professor).

o que muda:

- `supabase/migrations/`: tabelas `trechos`, `relatos`, `presencas`; RLS no
	lugar das `firestore.rules`; horario do relato e da presenca pelo servidor
	(trigger); Realtime ligado; limpeza com pg_cron no lugar do TTL
- `lib/services/*_repository.dart`: `RelatosSupabase`, `TrechosSupabase`,
	`PresencasSupabase` com as mesmas interfaces de antes
- `lib/bootstrap.dart` + `lib/supabase_config.dart`: inicializa o Supabase e
	faz login anonimo; URL e publishable key do projeto ficam no repositorio
- sai: pacotes `firebase_*`/`cloud_firestore`, `firebase_options.dart`,
	`firebase.json`, `.firebaserc`, `firestore.rules`, emulador no docker,
	`google-services` no Android, `test_emulador/`, `regras-firestore.yml`
- `test_supabase/` + `banco-supabase.yml`: os mesmos casos dos testes de
	regras, agora contra um Supabase local no CI
- `tools/pipeline/semear_supabase.py`: seeder novo (so biblioteca padrao)

como testar:

1. checks do PR verdes (inclusive `banco supabase`)
2. criar o projeto, aplicar a migracao, preencher `lib/supabase_config.dart`
	e semear as ruas (passo a passo no README)
3. no app publicado: sem faixa de modo demonstracao, relato de um celular
	aparece no outro em tempo real
