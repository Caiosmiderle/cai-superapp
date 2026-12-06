#!/bin/bash
# Copia os recursos dos submódulos que o super app precisa no bundle principal (os apps rodam
# como módulos e procuram imagens e textos no Bundle.main). Ficam de fora o AppIcon e o
# AccentColor de cada app: o ícone é o do C.A.I. e a cor de destaque é aplicada por app no casco.
# Também lê a versão do supabase-swift que o Anilha usa, para o project.yml acompanhar.
set -euo pipefail
cd "$(dirname "$0")/.."
rm -rf Gerado && mkdir -p Gerado
cp -R apps/crunning/App/Recursos/Assets.xcassets Gerado/CrunningAssets.xcassets
rm -rf Gerado/CrunningAssets.xcassets/AppIcon.appiconset Gerado/CrunningAssets.xcassets/AccentColor.colorset
VERSAO=$(awk '/supabase-swift/{achou=1} achou && /exactVersion/{print $2; exit}' apps/anilha/ios/project.yml)
test -n "$VERSAO"
echo "SUPABASE_VERSAO=$VERSAO"
if [ -n "${GITHUB_ENV:-}" ]; then echo "SUPABASE_VERSAO=$VERSAO" >> "$GITHUB_ENV"; fi
