import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:math';

class SafeRoutesScreen extends StatefulWidget {
  const SafeRoutesScreen({super.key});

  @override
  State<SafeRoutesScreen> createState() => _SafeRoutesScreenState();
}

class _SafeRoutesScreenState extends State<SafeRoutesScreen> {
  Position? _currentPosition;
  GoogleMapController? _mapController;
  final TextEditingController _destinationController = TextEditingController();
  LatLng? _destinationLatLng;
  bool _loadingRoute = false;
  String _routeSafety = '';
  String _routeDistance = '';
  String _routeDuration = '';
  List<LatLng> _routePoints = [];

  // Example safe spots (replace with backend or dynamic data)
  final List<Map<String, dynamic>> _safeSpots = [
    {
      'name': 'Police Station',
      'lat': 28.6139,
      'lng': 77.2090,
      'type': 'Police'
    },
    {
      'name': 'Community Center',
      'lat': 28.6145,
      'lng': 77.2080,
      'type': 'Community'
    },
    {
      'name': '24/7 Hospital',
      'lat': 28.6150,
      'lng': 77.2100,
      'type': 'Hospital'
    },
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
    if (_destinationLatLng != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('destination'),
          position: _destinationLatLng!,
          infoWindow: const InfoWindow(title: 'Destination'),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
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
          onTap: () {
            setState(() {
              _destinationController.text = spot['name'];
            });
            _suggestSafeRoute();
          },
        ),
      );
    }
    return markers;
  }

  Polyline? _buildRoutePolyline() {
    if (_routePoints.isEmpty) return null;
    return Polyline(
      polylineId: const PolylineId('route'),
      color: Colors.purple,
      width: 6,
      points: _routePoints,
    );
  }

  // Haversine formula for distance in km
  double _calculateDistance(LatLng start, LatLng end) {
    const R = 6371; // Radius of Earth in km
    final dLat = _deg2rad(end.latitude - start.latitude);
    final dLon = _deg2rad(end.longitude - start.longitude);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_deg2rad(start.latitude)) *
            cos(_deg2rad(end.latitude)) *
            sin(dLon / 2) *
            sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return R * c;
  }

  double _deg2rad(double deg) => deg * (pi / 180);

  // Simulate AI/ML safety scoring and route suggestion
  Future<void> _suggestSafeRoute() async {
    setState(() {
      _loadingRoute = true;
      _routeSafety = '';
      _routePoints = [];
      _routeDistance = '';
      _routeDuration = '';
    });

    // For demo: Match destination to a safe spot by name
    final dest = _safeSpots.firstWhere(
      (spot) => spot['name']
          .toString()
          .toLowerCase()
          .contains(_destinationController.text.toLowerCase()),
      orElse: () => <String, dynamic>{},
    );
    if (dest.isEmpty || _currentPosition == null) {
      setState(() {
        _loadingRoute = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'Destination not found in safe spots or location unavailable.')),
      );
      return;
    }

    // --- AI Integration Simulation ---
    await Future.delayed(const Duration(seconds: 2)); // Simulate network delay

    // Simulate AI response
    final start = LatLng(_currentPosition!.latitude, _currentPosition!.longitude);
    final end = LatLng(dest['lat'], dest['lng']);
    final distance = _calculateDistance(start, end);
    final duration = (distance / 5 * 60).round(); // Assume 5km/h walk speed

    // Simulate AI scoring and advice
    String aiAdvice;
    double aiScore;
    if (dest['type'] == 'Police' || dest['type'] == 'Hospital') {
      aiScore = 0.95;
      aiAdvice = "This route is highly recommended. Patrolled and well-lit.";
    } else if (dest['type'] == 'Community') {
      aiScore = 0.82;
      aiAdvice = "Safe route. Community volunteers are active here.";
    } else {
      aiScore = 0.65;
      aiAdvice = "Moderate safety. Prefer daytime travel. Stay alert.";
    }

    // Simulate a "smart" route (add a midpoint for demo)
    List<LatLng> routePoints = [start];
    if (aiScore < 0.9) {
      // Add a "detour" via a police station for extra safety
      final police = _safeSpots.firstWhere(
          (s) => s['type'] == 'Police',
          orElse: () => <String, dynamic>{});
      if (police != null) {
        routePoints.add(LatLng(police['lat'], police['lng']));
      }
    }
    routePoints.add(end);

    setState(() {
      _destinationLatLng = end;
      _routePoints = routePoints;
      _routeDistance = '${distance.toStringAsFixed(2)} km';
      _routeDuration = '$duration min';
      _routeSafety =
          'AI Safety Score: ${(aiScore * 100).toStringAsFixed(0)}%\n$aiAdvice';
      _loadingRoute = false;
    });
    if (_mapController != null) {
      _mapController!.animateCamera(
        CameraUpdate.newLatLng(end),
      );
    }
  }

  void _clearRoute() {
    setState(() {
      _destinationController.clear();
      _destinationLatLng = null;
      _routePoints = [];
      _routeSafety = '';
      _routeDistance = '';
      _routeDuration = '';
    });
  }

  Future<void> _openMapsNavigation() async {
    if (_destinationLatLng == null) return;
    final url = Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=${_destinationLatLng!.latitude},${_destinationLatLng!.longitude}');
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Safe Route Suggestion'),
        backgroundColor: Colors.purple[700],
        elevation: 0,
        actions: [
          if (_routePoints.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear),
              tooltip: 'Clear Route',
              onPressed: _clearRoute,
            ),
        ],
      ),
      body: _currentPosition == null
          ? const Center(child: Text('Fetching location or permission denied.'))
          : Column(
              children: [
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF8e24aa), Color(0xFFce93d8)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _destinationController,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            hintText: 'Enter destination (e.g. Police Station)',
                            hintStyle: const TextStyle(color: Colors.white70),
                            filled: true,
                            fillColor: Colors.purple[400]?.withOpacity(0.3),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                                vertical: 0, horizontal: 12),
                          ),
                          onSubmitted: (_) => _suggestSafeRoute(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.search, color: Colors.white),
                        label: const Text('Find',
                            style: TextStyle(color: Colors.white)),
                        onPressed: _loadingRoute ? null : _suggestSafeRoute,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.purple[800],
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 320,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: LatLng(_currentPosition!.latitude,
                            _currentPosition!.longitude),
                        zoom: 15,
                      ),
                      myLocationEnabled: true,
                      myLocationButtonEnabled: true,
                      markers: _buildMarkers(),
                      polylines: _buildRoutePolyline() != null
                          ? {_buildRoutePolyline()!}
                          : {},
                      onMapCreated: (controller) => _mapController = controller,
                    ),
                  ),
                ),
                if (_loadingRoute)
                  const Padding(
                    padding: EdgeInsets.all(8.0),
                    child: CircularProgressIndicator(),
                  ),
                if (_routeSafety.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        vertical: 8.0, horizontal: 16),
                    child: Card(
                      color: Colors.purple[50],
                      elevation: 3,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      child: ListTile(
                        leading: const Icon(Icons.shield, color: Colors.purple),
                        title: const Text('Route Safety',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_routeSafety),
                            if (_routeDistance.isNotEmpty)
                              Text('Distance: $_routeDistance'),
                            if (_routeDuration.isNotEmpty)
                              Text('Est. Time: $_routeDuration'),
                          ],
                        ),
                        trailing: ElevatedButton(
                          onPressed: _openMapsNavigation,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.purple[700],
                          ),
                          child: const Text('Navigate',
                              style: TextStyle(color: Colors.white)),
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: Container(
                    decoration: const BoxDecoration(
                      color: Color(0xFFF8F6FC),
                      borderRadius:
                          BorderRadius.vertical(top: Radius.circular(24)),
                    ),
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        Text(
                          'Nearby Safe Spots',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    color: Colors.purple[800],
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        ..._safeSpots.map((spot) => Card(
                              elevation: 2,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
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
                                subtitle: Text(
                                    'Lat: ${spot['lat']}, Lng: ${spot['lng']}'),
                                onTap: () {
                                  setState(() {
                                    _destinationController.text = spot['name'];
                                  });
                                  _suggestSafeRoute();
                                },
                              ),
                            )),
                        const SizedBox(height: 10),
                        Card(
                          color: Colors.purple[50],
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          child: ListTile(
                            leading: const Icon(Icons.info_outline,
                                color: Colors.purple),
                            title: const Text('How are routes suggested?'),
                            subtitle: const Text(
                              'Routes are suggested based on:\n'
                              '• Crowdsourced safety ratings\n'
                              '• Lighting conditions\n'
                              '• Crime data\n'
                              '• Proximity to safe spots\n'
                              '• Community watch activity\n\n'
                              'AI/ML models prioritize the safest, not just the fastest, routes.',
                              style: TextStyle(fontSize: 13),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  @override
  void dispose() {
    _destinationController.dispose();
    super.dispose();
  }
}
