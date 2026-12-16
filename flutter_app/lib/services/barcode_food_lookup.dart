import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/app_models.dart';

enum BarcodeLookupFailure implements Exception {
  unknown,
  incomplete,
  unavailable
}

class BarcodeFoodLookup {
  static bool validCode(String code) => RegExp(r'^\d{8,14}$').hasMatch(code);

  /// GTIN check digit. A camera misread almost always fails it, so the
  /// scanner keeps looking instead of reporting an unknown product.
  static bool checksumOk(String code) {
    if (!validCode(code)) return false;
    bool gtin(String digits) {
      var sum = 0;
      for (var i = 0; i < digits.length - 1; i++) {
        final digit = digits.codeUnitAt(digits.length - 2 - i) - 48;
        sum += i.isEven ? digit * 3 : digit;
      }
      return (10 - sum % 10) % 10 == digits.codeUnitAt(digits.length - 1) - 48;
    }

    if (gtin(code)) return true;
    if (code.length == 8 && (code.startsWith('0') || code.startsWith('1'))) {
      final upcA = _expandUpcE(code);
      return upcA != null && gtin(upcA);
    }
    return false;
  }

  /// The same product is often stored under a different length of the same
  /// GTIN: UPC-A (12), EAN-13 with a leading 0, or GTIN-14. UPC-E (8 digits
  /// starting with 0 or 1) is expanded to its UPC-A form.
  static List<String> codeVariants(String code) {
    final variants = <String>{code};
    var core = code.replaceFirst(RegExp(r'^0+(?=\d{8})'), '');
    if (core.length == 8 && (core.startsWith('0') || core.startsWith('1'))) {
      final upcA = _expandUpcE(core);
      if (upcA != null) variants.add(upcA);
    }
    for (final length in [12, 13, 14]) {
      if (core.length <= length) variants.add(core.padLeft(length, '0'));
    }
    if (core.length >= 8) variants.add(core);
    return variants.toList();
  }

  static String? _expandUpcE(String upcE) {
    final d = upcE.substring(1, 7);
    final body = switch (d[5]) {
      '0' ||
      '1' ||
      '2' =>
        '${d.substring(0, 2)}${d[5]}0000${d.substring(2, 5)}',
      '3' => '${d.substring(0, 3)}00000${d.substring(3, 5)}',
      '4' => '${d.substring(0, 4)}00000${d[4]}',
      _ => '${d.substring(0, 5)}0000${d[5]}',
    };
    return '${upcE[0]}$body${upcE[7]}';
  }

  static const _fields =
      'product_name,product_name_en,generic_name,generic_name_en,brands,'
      'quantity,serving_size,serving_quantity,nutriments';

  static Future<FoodCatalogItem> find(String code,
      {http.Client? client}) async {
    if (!validCode(code)) throw BarcodeLookupFailure.unknown;
    final transport = client ?? http.Client();
    var sawIncomplete = false;
    try {
      for (final variant in codeVariants(code)) {
        try {
          return await _fetch(transport, variant);
        } on BarcodeLookupFailure catch (failure) {
          // No connection: stop instead of waiting on every variant.
          if (failure == BarcodeLookupFailure.unavailable) rethrow;
          if (failure == BarcodeLookupFailure.incomplete) sawIncomplete = true;
        }
      }
      throw sawIncomplete
          ? BarcodeLookupFailure.incomplete
          : BarcodeLookupFailure.unknown;
    } finally {
      if (client == null) transport.close();
    }
  }

  static Future<FoodCatalogItem> _fetch(
      http.Client transport, String code) async {
    try {
      final uri = Uri.https('world.openfoodfacts.org', '/api/v2/product/$code',
          {'fields': _fields});
      final response = await transport.get(uri, headers: {
        'User-Agent': 'GrindX Workout Tracker',
        'Accept': 'application/json',
      }).timeout(const Duration(seconds: 7));
      if (response.statusCode == 404) throw BarcodeLookupFailure.unknown;
      if (response.statusCode != 200) throw BarcodeLookupFailure.unavailable;
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) throw BarcodeLookupFailure.unavailable;
      if (decoded['status'] != 1) throw BarcodeLookupFailure.unknown;
      final product = decoded['product'];
      if (product is! Map) throw BarcodeLookupFailure.incomplete;
      return parseProduct(product);
    } on BarcodeLookupFailure {
      rethrow;
    } catch (_) {
      throw BarcodeLookupFailure.unavailable;
    }
  }

  /// Turns an Open Food Facts product into a 100 g catalog item. Falls back to
  /// per-serving values, derives missing calories from the macros, and names
  /// the product from its brand or generic name when the name is blank.
  static FoodCatalogItem parseProduct(Map product) {
    final nutrition = product['nutriments'];
    if (nutrition is! Map) throw BarcodeLookupFailure.incomplete;

    String text(String key) {
      final raw = product[key];
      return raw is String ? raw.trim() : '';
    }

    final title = [
      text('product_name'),
      text('product_name_en'),
      text('generic_name'),
      text('generic_name_en'),
    ].firstWhere((name) => name.isNotEmpty, orElse: () => '');
    final brand = text('brands').split(',').first.trim();
    final name = switch ((title, brand)) {
      ('', '') => 'Scanned product',
      ('', final b) => b,
      (final t, '') => t,
      (final t, final b) when t.toLowerCase().contains(b.toLowerCase()) => t,
      (final t, final b) => '$b $t',
    };

    double? number(Object? raw) {
      final parsed = raw is num ? raw.toDouble() : double.tryParse('$raw');
      return parsed != null && parsed.isFinite && parsed >= 0 ? parsed : null;
    }

    final servingGrams = number(product['serving_quantity']);
    double? value(String key) {
      final per100 = number(nutrition['${key}_100g']);
      if (per100 != null) return per100;
      final perServing = number(nutrition['${key}_serving']);
      if (perServing != null && servingGrams != null && servingGrams > 0) {
        return perServing * 100 / servingGrams;
      }
      return null;
    }

    final kilojoules = value('energy-kj') ?? value('energy');
    var protein = value('proteins');
    var carbs = value('carbohydrates');
    var fat = value('fat');
    var energy = value('energy-kcal') ??
        (kilojoules == null ? null : kilojoules / 4.184);
    final macrosKnown = [protein, carbs, fat].whereType<double>().length;
    if (energy == null && macrosKnown == 3) {
      energy = protein! * 4 + carbs! * 4 + fat! * 9;
    }
    // Labels often leave out a macro that is zero (water, oil, sweeteners).
    if (energy == null || macrosKnown == 0) {
      throw BarcodeLookupFailure.incomplete;
    }
    if (macrosKnown < 3) {
      final known = (protein ?? 0) * 4 + (carbs ?? 0) * 4 + (fat ?? 0) * 9;
      // Only assume zero when the known macros already explain the calories.
      if ((energy - known).abs() > energy * .25 + 15) {
        throw BarcodeLookupFailure.incomplete;
      }
      protein ??= 0;
      carbs ??= 0;
      fat ??= 0;
    }
    final sodiumGrams = value('sodium') ??
        (value('salt') == null ? null : value('salt')! / 2.5);
    return FoodCatalogItem(
        name: name,
        serving: '100 g',
        calories: energy,
        protein: protein!,
        carbs: carbs!,
        fat: fat!,
        fiber: value('fiber') ?? 0,
        sugar: value('sugars') ?? 0,
        sodium: sodiumGrams == null ? 0 : sodiumGrams * 1000,
        category: 'Packaged food');
  }
}
