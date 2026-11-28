# Environnement

- Flutter 3.32.7 / Dart 3.8.1
- Temurin JDK 17.0.20 : `C:\Program Files\Eclipse Adoptium\jdk-17.0.20.8-hotspot`
- Android SDK : `C:\Users\jodzo\AppData\Local\Android\sdk`
- Gradle 8.12, AGP 8.9.1, compileSdk 36, minSdk 23, NDK 27.0.12077973

Flutter est configuré par `flutter config --jdk-dir`. `JAVA_HOME`, `ANDROID_HOME`, `ANDROID_SDK_ROOT`, Git, Flutter, platform-tools et cmdline-tools sont inscrits dans l’environnement utilisateur. Toutes les licences Android sont acceptées.

Validation : `flutter clean`, `flutter pub get`, `flutter gen-l10n`, `flutter analyze`, `flutter test`, `flutter build apk --debug`.

Lancement téléphone local : `flutter run -d 126801551L004306 --dart-define=APP_ENV=local`. Le mode local résout `192.168.0.128`; le mode mock conserve l’émulateur `10.0.2.2`; development et production conservent des endpoints HTTPS séparés.
