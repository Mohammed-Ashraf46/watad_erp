import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Parsed result from the Print Studio rapid-entry omnibox.
@immutable
class ParsedPrintRapidEntry {
  const ParsedPrintRapidEntry({
    required this.copies,
    required this.lookupQuery,
    required this.hasExplicitMultiplier,
  });

  final int copies;
  final String lookupQuery;
  final bool hasExplicitMultiplier;
}

/// Pure rapid-entry parser supporting `5*barcode`, `12*104`, `3×10001`,
/// with safe fallback for non-positive or malformed multiplier prefixes.
abstract final class PrintRapidEntryParser {
  static final RegExp _multiplierPattern = RegExp(r'^([^*\u00d7]+)[*\u00d7](.+)$');

  static ParsedPrintRapidEntry parse(
    String rawInput, {
    int defaultCopies = 1,
  }) {
    final safeDefault = math.max(1, defaultCopies);
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      return ParsedPrintRapidEntry(
        copies: safeDefault,
        lookupQuery: '',
        hasExplicitMultiplier: false,
      );
    }

    final match = _multiplierPattern.firstMatch(trimmed);
    if (match != null) {
      final rawPrefix = match.group(1)!.trim();
      final rest = match.group(2)!.trim();
      final parsedInt = int.tryParse(rawPrefix);
      if (parsedInt != null && parsedInt >= 1 && rest.isNotEmpty) {
        return ParsedPrintRapidEntry(
          copies: parsedInt.clamp(1, 9999),
          lookupQuery: rest,
          hasExplicitMultiplier: true,
        );
      }
    }

    return ParsedPrintRapidEntry(
      copies: safeDefault,
      lookupQuery: trimmed,
      hasExplicitMultiplier: false,
    );
  }
}
