import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Streams the provider's live GPS coordinates to Cloud Firestore while a booking is `on_the_way`.
/// Zero load on the PHP/MySQL server; stops automatically when the provider arrives or completes the job.
class LiveTrackingService {
  LiveTrackingService._();

  static final Map<int, StreamSubscription<Position>> _activeSubs = {};

  static bool isTracking(int bookingId) => _activeSubs.containsKey(bookingId);

  static Future<bool> _ensureLocationPermission() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return false;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _pushPosition(int bookingId, Position pos, {int? providerId}) async {
    try {
      await FirebaseFirestore.instance
          .collection('live_tracking')
          .doc('booking_$bookingId')
          .set({
        'booking_id': bookingId,
        if (providerId != null) 'provider_id': providerId,
        'lat': pos.latitude,
        'lng': pos.longitude,
        'heading': pos.heading,
        'speed': pos.speed,
        'status': 'on_the_way',
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('LiveTracking Firestore write error: $e');
    }
  }

  /// Starts streaming GPS updates to `live_tracking/booking_{bookingId}`.
  static Future<bool> startTracking(int bookingId, {int? providerId}) async {
    if (_activeSubs.containsKey(bookingId)) return true;

    final allowed = await _ensureLocationPermission();
    if (!allowed) return false;

    try {
      final initial = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      await _pushPosition(bookingId, initial, providerId: providerId);
    } catch (_) {
      // Continue to stream even if initial single-shot read fails
    }

    final sub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10, // update every ~10 meters moved
      ),
    ).listen(
      (pos) => _pushPosition(bookingId, pos, providerId: providerId),
      onError: (e) => debugPrint('LiveTracking stream error: $e'),
    );

    _activeSubs[bookingId] = sub;
    return true;
  }

  /// Stops GPS streaming for this booking and updates status in Firestore.
  static Future<void> stopTracking(int bookingId, String finalStatus) async {
    final sub = _activeSubs.remove(bookingId);
    await sub?.cancel();

    try {
      await FirebaseFirestore.instance
          .collection('live_tracking')
          .doc('booking_$bookingId')
          .set({
        'booking_id': bookingId,
        'status': finalStatus,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('LiveTracking stop write error: $e');
    }
  }

  static Future<void> stopAll() async {
    final ids = _activeSubs.keys.toList();
    for (final id in ids) {
      await _activeSubs.remove(id)?.cancel();
    }
  }
}
