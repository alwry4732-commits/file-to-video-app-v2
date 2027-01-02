#!/usr/bin/env bash
set -euo pipefail

for f in android/app/build.gradle android/app/build.gradle.kts; do
  if [ -f "$f" ]; then
    sed -i 's/compileSdkVersion [0-9]*/compileSdkVersion 35/g' "$f" || true
    sed -i 's/targetSdkVersion [0-9]*/targetSdkVersion 35/g' "$f" || true
    sed -i 's/minSdkVersion [0-9]*/minSdkVersion 24/g' "$f" || true
    sed -i 's/compileSdk = [0-9]*/compileSdk = 35/g' "$f" || true
    sed -i 's/targetSdk = [0-9]*/targetSdk = 35/g' "$f" || true
    sed -i 's/minSdk = [0-9]*/minSdk = 24/g' "$f" || true
  fi
done

if [ -f android/build.gradle ] && ! grep -q "FORCE_SDK_35_SUBPROJECTS" android/build.gradle; then
  cat << 'EOF' >> android/build.gradle

// FORCE_SDK_35_SUBPROJECTS
subprojects { sub ->
    afterEvaluate {
        if (sub.hasProperty("android")) {
            sub.android {
                compileSdkVersion 35
            }
        }
    }
}
EOF
fi
