import '../../l10n/app_localizations.dart';
import '../network/api_exception.dart';

String localizedErrorMessage(
  AppLocalizations l10n,
  Object error, {
  String? fallback,
}) {
  if (error is ApiException) {
    return switch (error.code) {
      'network_error' => l10n.errorNetwork,
      'network_timeout' => l10n.errorTimeout,
      'invalid_response' => l10n.errorInvalidResponse,
      _ =>
        error.message.isNotEmpty
            ? error.message
            : (fallback ?? l10n.errorGeneric),
    };
  }
  return fallback ?? l10n.errorGeneric;
}
