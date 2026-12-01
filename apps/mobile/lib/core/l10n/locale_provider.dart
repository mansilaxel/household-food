import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const supportedLanguageCodes = <String>['en', 'nl', 'fr'];

abstract class LocaleStore {
  Future<String?> read();
  Future<void> write(String? code);
}

class SecureLocaleStore implements LocaleStore {
  const SecureLocaleStore(this._storage);

  static const _key = 'flourish.locale_override';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() async {
    try {
      final value = await _storage.read(key: _key);
      if (value != null && supportedLanguageCodes.contains(value)) {
        return value;
      }
      return null;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> write(String? code) async {
    try {
      if (code == null) {
        await _storage.delete(key: _key);
      } else {
        await _storage.write(key: _key, value: code);
      }
    } on MissingPluginException {
      // Ignore in widget tests without platform channel.
    } on PlatformException {
      // Ignore storage write errors.
    }
  }
}

final localeStoreProvider = Provider<LocaleStore>(
  (ref) => const SecureLocaleStore(FlutterSecureStorage()),
);

final localeControllerProvider =
    AsyncNotifierProvider<LocaleController, Locale?>(LocaleController.new);

class LocaleController extends AsyncNotifier<Locale?> {
  @override
  Future<Locale?> build() async {
    final code = await ref.read(localeStoreProvider).read();
    return code == null ? null : Locale(code);
  }

  Future<void> setLocaleCode(String? code) async {
    await ref.read(localeStoreProvider).write(code);
    state = AsyncData(code == null ? null : Locale(code));
  }
}

final effectiveLanguageCodeProvider = Provider<String>((ref) {
  final override = ref.watch(localeControllerProvider).value;
  if (override != null &&
      supportedLanguageCodes.contains(override.languageCode)) {
    return override.languageCode;
  }
  final system = PlatformDispatcher.instance.locale.languageCode;
  if (supportedLanguageCodes.contains(system)) {
    return system;
  }
  return 'en';
});
