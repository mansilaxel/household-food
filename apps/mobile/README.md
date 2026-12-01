# Household Food Mobile

Flutter Android shell for the Household Food application.

Phase 0 contains the Material 3 theme, Riverpod root, GoRouter navigation, a foundation
screen, and a widget test. It does not call the API or contain domain screens yet.

```bash
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
flutter analyze
flutter test
flutter build apk --debug
```

See the repository [README](../../README.md) for the full local stack.
