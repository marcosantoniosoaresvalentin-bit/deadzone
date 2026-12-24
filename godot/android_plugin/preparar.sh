#!/bin/bash
# Monta a pasta de compilação Android do Godot (godot/android/build) a partir do android_source.zip
# dos modelos de exportação e coloca dentro dela o login com a conta Google (plugin DzGoogle).
# Uso: bash godot/android_plugin/preparar.sh <android_source.zip> <versão do Godot, ex.: 4.7.2.stable>
set -euo pipefail

AQUI="$(cd "$(dirname "$0")" && pwd)"
PROJ="$(dirname "$AQUI")"
ZIP="${1:?falta o caminho do android_source.zip}"
VERSAO="${2:?falta a versão do Godot (ex.: 4.7.2.stable)}"
test -f "$PROJ/project.godot" || { echo "pasta do projeto errada: $PROJ"; exit 1; }
test -f "$ZIP" || { echo "não achei $ZIP"; exit 1; }

B="$PROJ/android/build"
rm -rf "$PROJ/android"
mkdir -p "$B"
echo "$VERSAO" > "$PROJ/android/.build_version"
: > "$B/.gdignore"
unzip -q -o "$ZIP" -d "$B"
chmod +x "$B/gradlew"

# código do plugin
mkdir -p "$B/src/main/java/com/deadzone/google"
cp "$AQUI/DzGoogle.java" "$B/src/main/java/com/deadzone/google/DzGoogle.java"

# anti-trapaça do aparelho (plugin DzGuarda): examina o processo do jogo e o celular
mkdir -p "$B/src/main/java/com/deadzone/guarda"
cp "$AQUI/DzGuarda.java" "$B/src/main/java/com/deadzone/guarda/DzGuarda.java"

# voz (plugin DzVoz): microfone pelo caminho de chamada do Android (cancelamento de eco e de ruído do aparelho)
mkdir -p "$B/src/main/java/com/deadzone/voz"
cp "$AQUI/DzVoz.java" "$B/src/main/java/com/deadzone/voz/DzVoz.java"

# o Godot acha os plugins por estas linhas do manifesto
M="$B/src/main/AndroidManifest.xml"
sed -i 's#</application>#    <meta-data android:name="org.godotengine.plugin.v2.DzGoogle" android:value="com.deadzone.google.DzGoogle" />\n    </application>#' "$M"
grep -q 'org.godotengine.plugin.v2.DzGoogle' "$M" || { echo "não consegui registrar o plugin no manifesto"; exit 1; }
sed -i 's#</application>#    <meta-data android:name="org.godotengine.plugin.v2.DzGuarda" android:value="com.deadzone.guarda.DzGuarda" />\n    </application>#' "$M"
grep -q 'org.godotengine.plugin.v2.DzGuarda' "$M" || { echo "não consegui registrar o plugin DzGuarda no manifesto"; exit 1; }
sed -i 's#</application>#    <meta-data android:name="org.godotengine.plugin.v2.DzVoz" android:value="com.deadzone.voz.DzVoz" />\n    </application>#' "$M"
grep -q 'org.godotengine.plugin.v2.DzVoz' "$M" || { echo "não consegui registrar o plugin DzVoz no manifesto"; exit 1; }

# Android 11+: o jogo só enxerga os aplicativos listados aqui (os de trapaça, root e espaço virtual que o
# anti-trapaça procura; a lista é android_plugin/apps_vigiados.txt)
Q="$(mktemp)"
echo "    <queries>" > "$Q"
grep -v '^\s*#' "$AQUI/apps_vigiados.txt" | awk 'NF >= 2 { print "        <package android:name=\"" $1 "\" />" }' >> "$Q"
echo "    </queries>" >> "$Q"
N=$(grep -c '<package ' "$Q")
[ "$N" -ge 40 ] || { echo "lista de aplicativos vigiados curta demais ($N)"; exit 1; }
sed -i "/^    <application/e cat $Q" "$M"
rm -f "$Q"
grep -q 'catch_.me_.if_.you_.can_' "$M" || { echo "não consegui pôr a lista <queries> no manifesto"; exit 1; }
# a biblioteca de credenciais pede biometria (senhas e chaves de acesso); o login com Google não usa
sed -i 's#^    <application#    <uses-permission android:name="android.permission.USE_BIOMETRIC" tools:node="remove" />\n    <uses-permission android:name="android.permission.USE_FINGERPRINT" tools:node="remove" />\n\n    <application#' "$M"
grep -q 'USE_BIOMETRIC" tools:node="remove"' "$M" || { echo "não consegui tirar a biometria do manifesto"; exit 1; }

# as bibliotecas do Godot já vêm enxutas: não precisa do NDK para "strip"
printf '\n# DzGoogle: as .so do Godot já vêm sem símbolos (sem isso o Gradle procura o NDK)\ndoNotStrip=true\n' >> "$B/gradle.properties"

# bibliotecas da janela de contas do Google (Credential Manager)
cat >> "$B/build.gradle" <<'EOF'

// Login com a conta Google direto no jogo (plugin DzGoogle, godot/android_plugin)
dependencies {
    implementation "androidx.credentials:credentials:1.5.0"
    implementation "androidx.credentials:credentials-play-services-auth:1.5.0"
    implementation "com.google.android.libraries.identity.googleid:googleid:1.1.1"
}
EOF

echo "pasta Android pronta: $B"
