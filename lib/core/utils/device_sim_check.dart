import 'dart:io' show Platform;

import 'package:flutter_sim_data/sim_data.dart';

/// Whether an entered mobile number matches [DeviceSimCheck.matches]'s
/// best-effort read of this device's own SIM number(s).
enum SimMatchResult {
  /// The entered number matches one of the device's own SIM numbers.
  match,

  /// SIM data was readable and none of the numbers match what was entered.
  mismatch,

  /// SIM data could not be read at all (iOS, Web, or an Android device/
  /// carrier that doesn't expose its own number) - not a basis to block
  /// registration either way.
  inconclusive,
}

/// Best-effort, Android-only check that a mobile number entered at
/// registration is actually one of this device's own SIM numbers, rather
/// than any number the person happens to type in. Apple gives apps no way
/// to read an iPhone's own number at all, and many Android carriers (common
/// in India) don't populate it either - so this only ever blocks
/// registration on a confirmed mismatch, never on an inconclusive read,
/// which covers every iOS/Web case and a good share of Android ones too.
class DeviceSimCheck {
  static Future<SimMatchResult> matches(String enteredMobile) async {
    if (!Platform.isAndroid) return SimMatchResult.inconclusive;
    try {
      final simCards = await SimData().getSimData();
      final ownNumbers = simCards
          .map((card) => _lastTenDigits(card.phoneNumber))
          .where((number) => number.isNotEmpty)
          .toSet();
      if (ownNumbers.isEmpty) return SimMatchResult.inconclusive;
      return ownNumbers.contains(_lastTenDigits(enteredMobile))
          ? SimMatchResult.match
          : SimMatchResult.mismatch;
    } catch (_) {
      return SimMatchResult.inconclusive;
    }
  }

  // Keeps only the last 10 digits so a country-code prefix (+91, 0091, a
  // leading trunk 0) never causes a false mismatch against the SIM-reported
  // number, which is usually in a different one of these formats.
  static String _lastTenDigits(String raw) {
    final digitsOnly = raw.replaceAll(RegExp(r'[^0-9]'), '');
    return digitsOnly.length <= 10
        ? digitsOnly
        : digitsOnly.substring(digitsOnly.length - 10);
  }
}
