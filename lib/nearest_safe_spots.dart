import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:math';

class NearestSafeSpotsScreen extends StatefulWidget {
  const NearestSafeSpotsScreen({super.key});

  @override
  State<NearestSafeSpotsScreen> createState() => _NearestSafeSpotsScreenState();
}

class _NearestSafeSpotsScreenState extends State<NearestSafeSpotsScreen> {
  Position? _currentPosition;
  GoogleMapController? _mapController;

  final List<Map<String, dynamic>> _safeSpots = [
    {'name': 'Police Station', 'lat': 28.6139, 'lng': 77.2090, 'type': 'Police'},
    {'name': 'Community Center', 'lat': 28.6145, 'lng': 77.2080, 'type': 'Community'},
    {'name': '24/7 Hospital', 'lat': 28.6150, 'lng': 77.2100, 'type': 'Hospital'},
    {'name': 'All Night Shop', 'lat': 28.6160, 'lng': 77.2110, 'type': 'Shop'},
  ];

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  Future<void> _getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location services are disabled.')),
      );
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location permissions are denied.')),
        );
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Location permissions are permanently denied.')),
      );
      return;
    }

    final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high);
    setState(() {
      _currentPosition = position;
    });
    if (_mapController != null) {
      _mapController!.animateCamera(
        CameraUpdate.newLatLng(
          LatLng(position.latitude, position.longitude),
        ),
      );
    }
  }

  double _calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    const R = 6371; // Radius of Earth in km
    final dLat = _deg2rad(lat2 - lat1);
    final dLon = _deg2rad(lon2 - lon1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_deg2rad(lat1)) *
            cos(_deg2rad(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return R * c;
  }

  double _deg2rad(double deg) => deg * (pi / 180);

  List<Map<String, dynamic>> _sortedSafeSpots() {
    if (_currentPosition == null) return _safeSpots;
    return List<Map<String, dynamic>>.from(_safeSpots)
      ..sort((a, b) {
        final da = _calculateDistance(
            _currentPosition!.latitude, _currentPosition!.longitude, a['lat'], a['lng']);
        final db = _calculateDistance(
            _currentPosition!.latitude, _currentPosition!.longitude, b['lat'], b['lng']);
        return da.compareTo(db);
      });
  }

  Set<Marker> _buildMarkers() {
    final markers = <Marker>{};
    if (_currentPosition != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('current_location'),
          position:
              LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
          infoWindow: const InfoWindow(title: 'You are here'),
          icon:
              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
        ),
      );
    }
    for (final spot in _safeSpots) {
      markers.add(
        Marker(
          markerId: MarkerId(spot['name']),
          position: LatLng(spot['lat'], spot['lng']),
          infoWindow: InfoWindow(title: spot['name']),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            spot['type'] == 'Police'
                ? BitmapDescriptor.hueBlue
                : spot['type'] == 'Hospital'
                    ? BitmapDescriptor.hueRose
                    : spot['type'] == 'Shop'
                        ? BitmapDescriptor.hueOrange
                        : BitmapDescriptor.hueGreen,
          ),
        ),
      );
    }
    return markers;
  }

  Future<void> _openMapsNavigation(double lat, double lng) async {
    final url = Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open Google Maps.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sortedSpots = _sortedSafeSpots();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nearest Safe Spots'),
        backgroundColor: Colors.teal[700],
      ),
      body: _currentPosition == null
          ? const Center(child: Text('Fetching location or permission denied.'))
          : Column(
              children: [
                SizedBox(
                  height: 260,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: LatLng(_currentPosition!.latitude,
                            _currentPosition!.longitude),
                        zoom: 15,
                      ),
                      myLocationEnabled: true,
                      myLocationButtonEnabled: true,
                      markers: _buildMarkers(),
                      onMapCreated: (controller) => _mapController = controller,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: sortedSpots.length,
                    separatorBuilder: (c, i) => const SizedBox(height: 12),
                    itemBuilder: (context, i) {
                      final spot = sortedSpots[i];
                      final distance = _currentPosition == null
                          ? '-'
                          : '${_calculateDistance(_currentPosition!.latitude, _currentPosition!.longitude, spot['lat'], spot['lng']).toStringAsFixed(2)} km';
                      return Card(
                        elevation: 3,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        child: ListTile(
                          leading: Icon(
                            spot['type'] == 'Police'
                                ? Icons.local_police
                                : spot['type'] == 'Hospital'
                                    ? Icons.local_hospital
                                    : spot['type'] == 'Shop'
                                        ? Icons.store
                                        : Icons.people,
                            color: spot['type'] == 'Police'
                                ? Colors.blue
                                : spot['type'] == 'Hospital'
                                    ? Colors.red
                                    : spot['type'] == 'Shop'
                                        ? Colors.orange
                                        : Colors.green,
                          ),
                          title: Text(spot['name']),
                          subtitle: Text('Distance: $distance'),
                          trailing: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.teal,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('Directions'),
                            onPressed: () => _openMapsNavigation(spot['lat'], spot['lng']),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}