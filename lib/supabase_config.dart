/// Endereco e chave publica do projeto Supabase (issue #60).
///
/// Os dois valores sao publicos de proposito: a `publishable key` so da o
/// acesso que as politicas de RLS do banco permitem (ver
/// `supabase/migrations`). Ficam no repositorio como ficava o
/// `firebase_options.dart`.
///
/// Para apontar para outro projeto (ex.: o Supabase local do `supabase start`)
/// sem mexer aqui:
///
///     flutter run -d chrome \
///       --dart-define=SUPABASE_URL=http://localhost:54321 \
///       --dart-define=SUPABASE_PUBLISHABLE_KEY=<Publishable key do `supabase status`>
library;

/// URL do projeto publicado. Vazia ate o projeto ser criado no painel.
const String urlSupabasePublicado = '';

/// `publishable key` do projeto publicado (painel: Project Settings > API
/// Keys). Vazia ate o projeto ser criado.
const String chavePublicaSupabasePublicado = '';

const String urlSupabase = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: urlSupabasePublicado,
);

const String chavePublicaSupabase = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
  defaultValue: chavePublicaSupabasePublicado,
);
