import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

const curatedTimezones = <String>[
  'Europe/Brussels',
  'Europe/Amsterdam',
  'Europe/Paris',
  'Europe/London',
  'Europe/Berlin',
  'Europe/Madrid',
  'Europe/Rome',
  'Europe/Zurich',
  'Europe/Stockholm',
  'Europe/Warsaw',
  'Europe/Athens',
  'America/New_York',
  'America/Chicago',
  'America/Denver',
  'America/Los_Angeles',
  'America/Toronto',
  'America/Sao_Paulo',
  'Asia/Dubai',
  'Asia/Kolkata',
  'Asia/Singapore',
  'Asia/Tokyo',
  'Asia/Seoul',
  'Australia/Sydney',
  'Pacific/Auckland',
  'UTC',
];

List<String> timezoneOptionsIncluding(String current, [String? detected]) {
  final options = <String>[];
  void addIfValid(String? tz) {
    if (tz != null && tz.isNotEmpty && !options.contains(tz)) {
      options.add(tz);
    }
  }

  addIfValid(detected);
  addIfValid(current);
  for (final tz in curatedTimezones) {
    addIfValid(tz);
  }
  return options;
}

Future<String> detectDeviceTimezone() async {
  try {
    final info = await FlutterTimezone.getLocalTimezone();
    if (info.identifier.trim().isNotEmpty) {
      return info.identifier.trim();
    }
  } on MissingPluginException {
    // Fallback in tests or unsupported platforms.
  } on PlatformException {
    // Fallback if platform lookup fails.
  } catch (_) {
    // Fallback to UTC.
  }
  return 'UTC';
}

final deviceTimezoneProvider = FutureProvider<String>(
  (ref) => detectDeviceTimezone(),
);
