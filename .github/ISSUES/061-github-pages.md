titulo: migrar o frontend (flutter web) para o GitHub Pages

historia: o professor reclamou da hospedagem no Firebase Hosting; o app web
passa a ser servido pelo GitHub Pages, sem depender do Firebase para servir o
site.

o que muda:

- `.github/workflows/pages.yml` (novo): `flutter build web --release` com
	`--base-href /<repositorio>/` e publicacao via `actions/deploy-pages`
	- em `pull_request` so o job `build` roda (confere o build)
	- em `push` na `main` e no disparo manual o job `deploy` publica
	- `404.html` = copia do `index.html`, porque o Pages nao tem rewrite de SPA
- `firebase.json`: sai a secao `hosting` (firestore, emuladores e flutterfire
	ficam como estavam)
- `README.md`: novo endereco, badge do workflow e secao "publicar"

notas:

- precisa de admin uma vez: Settings > Pages > Source = "GitHub Actions"
- Firestore e Auth seguem no Firebase ate a issue #60 (Supabase)
- se a API key web do Firebase tiver restricao de HTTP referrer no Google
	Cloud, incluir `camussi42.github.io`

como testar:

1. abrir um PR: o check `pages / build web` fica verde
2. depois do merge, o job `deploy` publica e o link aparece no ambiente
	`github-pages`
3. abrir https://camussi42.github.io/achar_vagas_app/, permitir localizacao e
	relatar um trecho: sem faixa de modo demonstracao, a cor aparece
