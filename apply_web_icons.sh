#!/usr/bin/env bash
# Troca o ícone/nome padrão do Flutter pelo do BelaAgenda na pasta web/.
# Roda sozinho no build da Netlify (build_flutter.sh). Para testar no seu PC:
#   bash apply_web_icons.sh
set -e
cd "$(dirname "$0")"
[ -d web ] || { echo "Pasta web/ não existe. Rode: flutter create . --platforms=web"; exit 1; }
cp web_assets/favicon.png web/favicon.png
mkdir -p web/icons && cp web_assets/icons/*.png web/icons/
cp web_assets/manifest.json web/manifest.json
if [ -f web/index.html ]; then
  sed -i 's#<title>[^<]*</title>#<title>BelaAgenda</title>#' web/index.html
  sed -i 's#\(name="apple-mobile-web-app-title" content="\)[^"]*#\1BelaAgenda#' web/index.html
  sed -i 's#\(name="description" content="\)[^"]*#\1Agenda online para salões, barbearias e studios.#' web/index.html
fi
echo "Ícones do BelaAgenda aplicados em web/"
