import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:lens/core/config.dart';

class GooglePlacePrediction {
  const GooglePlacePrediction({
    required this.placeId,
    required this.description,
  });

  final String placeId;
  final String description;
}

class GooglePlaceResult {
  const GooglePlaceResult({
    required this.label,
    required this.latitude,
    required this.longitude,
  });

  final String label;
  final double latitude;
  final double longitude;
}

class GooglePlaces {
  const GooglePlaces._();

  static Future<List<GooglePlacePrediction>> autocomplete(
    String query, {
    String country = 'eg',
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty || !LensConfig.useNetwork) {
      return const [];
    }
    final uri = Uri.https('maps.googleapis.com', '/maps/api/place/autocomplete/json', {
      'input': trimmed,
      'key': LensConfig.googleMapsApiKey,
      'components': 'country:$country',
    });
    final response = await http.get(uri).timeout(const Duration(seconds: 8));
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final predictions = (payload['predictions'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item));
    return [
      for (final item in predictions)
        if ((item['place_id']?.toString() ?? '').isNotEmpty)
          GooglePlacePrediction(
            placeId: item['place_id'].toString(),
            description: item['description']?.toString() ?? trimmed,
          ),
    ];
  }

  static Future<GooglePlaceResult?> details(
    String placeId, {
    String fallbackLabel = '',
  }) async {
    if (placeId.trim().isEmpty || !LensConfig.useNetwork) {
      return null;
    }
    final uri = Uri.https('maps.googleapis.com', '/maps/api/place/details/json', {
      'place_id': placeId,
      'fields': 'geometry,formatted_address,name',
      'key': LensConfig.googleMapsApiKey,
    });
    final response = await http.get(uri).timeout(const Duration(seconds: 8));
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final result = payload['result'] as Map<String, dynamic>?;
    final location = result?['geometry'] is Map
        ? (result!['geometry'] as Map)['location']
        : null;
    if (location is! Map) {
      return null;
    }
    final lat = (location['lat'] as num?)?.toDouble();
    final lng = (location['lng'] as num?)?.toDouble();
    if (lat == null || lng == null) {
      return null;
    }
    return GooglePlaceResult(
      label: result?['formatted_address']?.toString() ??
          result?['name']?.toString() ??
          fallbackLabel,
      latitude: lat,
      longitude: lng,
    );
  }

  static Future<List<GooglePlaceResult>> search(
    String query, {
    String country = 'eg',
    int limit = 5,
  }) async {
    final predictions = await autocomplete(query, country: country);
    final places = <GooglePlaceResult>[];
    for (final item in predictions.take(limit)) {
      final place = await details(item.placeId, fallbackLabel: item.description);
      if (place != null) {
        places.add(place);
      }
    }
    return places;
  }

  static Future<String?> reverseGeocode(double latitude, double longitude) async {
    if (!LensConfig.useNetwork) {
      return null;
    }
    final uri = Uri.https('maps.googleapis.com', '/maps/api/geocode/json', {
      'latlng': '$latitude,$longitude',
      'key': LensConfig.googleMapsApiKey,
    });
    final response = await http.get(uri).timeout(const Duration(seconds: 8));
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final results = (payload['results'] as List<dynamic>? ?? const []).whereType<Map>();
    if (results.isEmpty) {
      return null;
    }
    final formatted = results.first['formatted_address']?.toString();
    if (formatted == null || formatted.isEmpty) {
      return null;
    }
    return formatted;
  }
}
