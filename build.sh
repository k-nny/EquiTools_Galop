#!/usr/bin/env bash
# Build Vercel d'EquiTools Galop (Flutter web).
# Vercel n'a pas Flutter : le script installe la version figée dans
# .flutter-version, puis compile dans build/web.
set -euo pipefail

FLUTTER_VERSION="${FLUTTER_VERSION:-$(tr -d '[:space:]' < .flutter-version)}"
FLUTTER_DIR="${HOME}/flutter-${FLUTTER_VERSION}"

echo "→ Flutter ${FLUTTER_VERSION}"
if ! command -v unzip >/dev/null 2>&1; then
  dnf install -y unzip >/dev/null
fi
if [ ! -x "${FLUTTER_DIR}/bin/flutter" ]; then
  git clone --depth 1 --branch "${FLUTTER_VERSION}" https://github.com/flutter/flutter.git "${FLUTTER_DIR}"
fi
export PATH="${FLUTTER_DIR}/bin:${PATH}"
flutter config --no-analytics >/dev/null
flutter --version

# Sécurité : recrée seulement les fichiers web manquants (index.html…).
# Si le dossier web/ est complet dans le dépôt, rien n'est modifié.
if [ ! -f web/index.html ]; then
  flutter create --platforms=web --project-name equitools_galop --org fr.equitools .
fi

flutter pub get

# Questions en brouillon : visibles sur les aperçus (preview), cachées en
# production tant qu'elles ne sont pas relues. Forçable par la variable
# d'environnement Vercel INCLURE_BROUILLONS=true|false.
if [ -z "${INCLURE_BROUILLONS:-}" ]; then
  if [ "${VERCEL_ENV:-}" = "production" ]; then INCLURE_BROUILLONS=false; else INCLURE_BROUILLONS=true; fi
fi
echo "→ INCLURE_BROUILLONS=${INCLURE_BROUILLONS} (VERCEL_ENV=${VERCEL_ENV:-local})"

# Comptes : URL et clé publique (anon) Supabase. Sans elles, l'app marche
# sans compte (offre Gratuit). L'API Stripe est servie par le même domaine.
flutter build web --release \
  --dart-define=INCLURE_BROUILLONS="${INCLURE_BROUILLONS}" \
  --dart-define=SUPABASE_URL="${SUPABASE_URL:-}" \
  --dart-define=SUPABASE_ANON_KEY="${SUPABASE_ANON_KEY:-}"
