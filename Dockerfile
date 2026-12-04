# Production Flutter web image for Coolify (Dockerfile build pack).
# The runtime container listens on port 80.
#
# Build args use the same names as String.fromEnvironment in lib/ and the keys
# in env/dart_defines.example.json. They are compiled into the web bundle with
# --dart-define, so changing them requires a new image build.
#
# ghcr.io/cirruslabs/flutter:stable is the build base. The tag currently
# published on GHCR is Flutter 3.44.0 / Dart 3.12.0, which does not satisfy
# pubspec.yaml (`sdk: ^3.13.5`) or pubspec.lock (Flutter >=3.47.0). The stage
# replaces /sdks/flutter with Flutter stable 3.50.1 (Dart 3.14.0) before
# resolving packages. 3.50.1 is the current stable release and meets both
# constraints.

FROM ghcr.io/cirruslabs/flutter:stable AS build

# Flutter stable that satisfies the pubspec SDK constraint. The cirrus image
# still exports FLUTTER_VERSION=3.44.0; override it to match the SDK below.
ENV FLUTTER_VERSION=3.50.1

RUN curl -fsSL -o /tmp/flutter.tar.xz \
      https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_3.50.1-stable.tar.xz \
 && rm -rf /sdks/flutter \
 && tar -C /sdks -xf /tmp/flutter.tar.xz \
 && rm /tmp/flutter.tar.xz \
 && git config --global --add safe.directory /sdks/flutter \
 && flutter config --no-analytics --enable-web \
 && flutter precache --web \
 && flutter_ver=$(flutter --version --machine | python3 -c 'import json,sys; print(json.load(sys.stdin)["frameworkVersion"])') \
 && dart_ver=$(dart --version 2>&1 | sed -n 's/.* \([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\).*/\1/p' | head -n1) \
 && echo "Flutter ${flutter_ver} / Dart ${dart_ver}" \
 && [ "$(printf '%s\n%s\n' 3.47.0 "${flutter_ver}" | sort -V | head -n1)" = "3.47.0" ] \
 && [ "$(printf '%s\n%s\n' 3.13.5 "${dart_ver}" | sort -V | head -n1)" = "3.13.5" ]

WORKDIR /app

COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get

COPY . .

# Declared after dependency install so a config change does not re-download packages.
ARG SUPABASE_URL
ARG SUPABASE_ANON_KEY
ARG INVITE_BASE_URL
ARG APP_URL
ARG TASK_PROOFS_BUCKET=task-proofs
ARG GOOGLE_WEB_CLIENT_ID
ARG GOOGLE_IOS_CLIENT_ID
ARG FIREBASE_PROJECT_ID
ARG FIREBASE_API_KEY
ARG FIREBASE_MESSAGING_SENDER_ID
ARG FIREBASE_APP_ID
ARG FIREBASE_ANDROID_APP_ID
ARG FIREBASE_IOS_APP_ID
ARG FIREBASE_WEB_APP_ID
ARG FIREBASE_VAPID_KEY

# Empty TASK_PROOFS_BUCKET must not override the in-app default.
# FIREBASE_IOS_BUNDLE_ID is intentionally omitted: it has a Dart default and
# is not a web build arg. Passing an empty --dart-define would replace it.
RUN if [ -z "${SUPABASE_URL}" ] || [ -z "${SUPABASE_ANON_KEY}" ]; then \
      echo "SUPABASE_URL and SUPABASE_ANON_KEY are required and must be non-empty." >&2; \
      exit 1; \
    fi \
 && bucket="${TASK_PROOFS_BUCKET:-task-proofs}" \
 && flutter build web --release \
      --dart-define="SUPABASE_URL=${SUPABASE_URL}" \
      --dart-define="SUPABASE_ANON_KEY=${SUPABASE_ANON_KEY}" \
      --dart-define="INVITE_BASE_URL=${INVITE_BASE_URL}" \
      --dart-define="APP_URL=${APP_URL}" \
      --dart-define="TASK_PROOFS_BUCKET=${bucket}" \
      --dart-define="GOOGLE_WEB_CLIENT_ID=${GOOGLE_WEB_CLIENT_ID}" \
      --dart-define="GOOGLE_IOS_CLIENT_ID=${GOOGLE_IOS_CLIENT_ID}" \
      --dart-define="FIREBASE_PROJECT_ID=${FIREBASE_PROJECT_ID}" \
      --dart-define="FIREBASE_API_KEY=${FIREBASE_API_KEY}" \
      --dart-define="FIREBASE_MESSAGING_SENDER_ID=${FIREBASE_MESSAGING_SENDER_ID}" \
      --dart-define="FIREBASE_APP_ID=${FIREBASE_APP_ID}" \
      --dart-define="FIREBASE_ANDROID_APP_ID=${FIREBASE_ANDROID_APP_ID}" \
      --dart-define="FIREBASE_IOS_APP_ID=${FIREBASE_IOS_APP_ID}" \
      --dart-define="FIREBASE_WEB_APP_ID=${FIREBASE_WEB_APP_ID}" \
      --dart-define="FIREBASE_VAPID_KEY=${FIREBASE_VAPID_KEY}"

FROM nginx:stable-alpine

COPY docker/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/build/web /usr/share/nginx/html

EXPOSE 80
