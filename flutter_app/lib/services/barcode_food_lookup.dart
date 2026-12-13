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

  static Future<FoodCatalogItem> find(String code,
      {http.Client? client}) async {
    if (!validCode(code)) throw BarcodeLookupFailure.unknown;
    final transport = client ?? http.Client();
    try {
      final uri = Uri.https('world.openfoodfacts.org', '/api/v2/product/$code',
          {'fields': 'product_name,nutriments'});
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
      final nutrition = product['nutriments'];
      final name = product['product_name'];
      if (nutrition is! Map || name is! String || name.trim().isEmpty) {
        throw BarcodeLookupFailure.incomplete;
      }
      double? value(String key) {
        final raw = nutrition[key];
        final parsed = raw is num ? raw.toDouble() : double.tryParse('$raw');
        return parsed != null && parsed.isFinite && parsed >= 0 ? parsed : null;
      }

      final kilojoules = value('energy-kj_100g') ?? value('energy_100g');
      final energy = value('energy-kcal_100g') ??
          (kilojoules == null ? null : kilojoules / 4.184);
      final protein = value('proteins_100g');
      final carbs = value('carbohydrates_100g');
      final fat = value('fat_100g');
      if (energy == null || protein == null || carbs == null || fat == null) {
        throw BarcodeLookupFailure.incomplete;
      }
      return FoodCatalogItem(
          name: name.trim(),
          serving: '100 g',
          calories: energy,
          protein: protein,
          carbs: carbs,
          fat: fat,
          category: 'Packaged food');
    } on BarcodeLookupFailure {
      rethrow;
    } catch (_) {
      throw BarcodeLookupFailure.unavailable;
    } finally {
      if (client == null) transport.close();
    }
  }
}
