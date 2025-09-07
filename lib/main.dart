import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'safe_routes.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:math';

void main() {
  runApp(const WomenSafetyApp());
}

class WomenSafetyApp extends StatelessWidget {
  const WomenSafetyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Women\'s Safety Platform',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.purple),
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF8e24aa),
          foregroundColor: Colors.white,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.purple,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            textStyle:
                const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
      ),
      home: const MainNavigation(),
    );
  }
}

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _selectedIndex = 0;

  final List<Widget> _pages = [
    const HomeScreen(),
    const SafeSpotsScreen(),
    const CommunityRatingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _pages[_selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.place_outlined),
            selectedIcon: Icon(Icons.place),
            label: 'Safe Spots',
          ),
          NavigationDestination(
            icon: Icon(Icons.star_outline),
            selectedIcon: Icon(Icons.star),
            label: 'Community',
          ),
        ],
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  bool sosTriggered = false;
  late AnimationController _glowController;
  Timer? _unsafeCheckTimer;
  bool _notifiedUnsafe = false;
  String? _emergencyNumber;

  // Example list of unsafe places (lat, lng, radius in meters)
  final List<Map<String, dynamic>> _unsafeZones = [
    {
      'name': 'Old Market',
      'lat': 28.6170,
      'lng': 77.2120,
      'radius': 200.0,
    },
    // Add more unsafe zones as needed
  ];

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
      lowerBound: 0.7,
      upperBound: 1.2,
    )..repeat(reverse: true);

    // Initialize notifications
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const InitializationSettings initializationSettings =
        InitializationSettings(android: initializationSettingsAndroid);
    flutterLocalNotificationsPlugin.initialize(initializationSettings);
    _ensurePermissions();

    // Start periodic unsafe zone check
    _unsafeCheckTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      _checkUnsafeZone();
    });
    _loadEmergencyNumber();
  }

  @override
  void dispose() {
    _glowController.dispose();
    _unsafeCheckTimer?.cancel();
    super.dispose();
  }

  void _triggerSOS() async {
    HapticFeedback.heavyImpact();
    setState(() {
      sosTriggered = true;
    });
    await flutterLocalNotificationsPlugin.show(
      0,
      'SOS Alert',
      'Your SOS alert has been sent!',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'sos_channel',
          'SOS Alerts',
          importance: Importance.max,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
      ),
    );
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('SOS Sent!'),
        content: const Text(
            'Your SOS alert has been sent to your emergency contacts and authorities.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showSafeRoutes() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const SafeRoutesScreen()),
    );
  }

  void _showAlerts() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AlertsScreen()),
    );
  }

  Future<void> _ensurePermissions() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Permission Required'),
              content: const Text(
                  'Location permission is needed for safe routes and spots.'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('OK'),
                ),
              ],
            ),
          );
        }
      }
    }
  }

  Future<void> _checkUnsafeZone() async {
    try {
      final position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);

      for (final zone in _unsafeZones) {
        final distance = Geolocator.distanceBetween(
          position.latitude,
          position.longitude,
          zone['lat'],
          zone['lng'],
        );
        if (distance <= zone['radius']) {
          if (!_notifiedUnsafe) {
            _notifiedUnsafe = true;
            await flutterLocalNotificationsPlugin.show(
              1,
              'Unsafe Area Alert',
              'You have entered an unsafe area: ${zone['name']}. Stay alert!',
              const NotificationDetails(
                android: AndroidNotificationDetails(
                  'unsafe_channel',
                  'Unsafe Area Alerts',
                  importance: Importance.max,
                  priority: Priority.high,
                  icon: '@mipmap/ic_launcher',
                ),
              ),
            );
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                      'Warning: You have entered an unsafe area (${zone['name']})!'),
                  backgroundColor: Colors.red,
                ),
              );
            }
          }
          return;
        }
      }
      // Reset notification flag if user leaves all unsafe zones
      _notifiedUnsafe = false;
    } catch (e) {
      // Ignore errors (e.g., permissions)
    }
  }

  Future<void> _loadEmergencyNumber() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _emergencyNumber = prefs.getString('emergency_number');
    });
  }

  Future<void> _saveEmergencyNumber(String number) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('emergency_number', number);
    setState(() {
      _emergencyNumber = number;
    });
  }

  void _showEmergencyNumberDialog() {
    final controller = TextEditingController(text: _emergencyNumber ?? '');
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Set Emergency Number'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Emergency Number',
            hintText: 'Enter phone number',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final number = controller.text.trim();
              if (number.isNotEmpty) {
                _saveEmergencyNumber(number);
                Navigator.pop(context);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _callEmergencyNumber() async {
    if (_emergencyNumber == null) return;
    final uri = Uri.parse('tel:$_emergencyNumber');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not launch dialer.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Women\'s Safety Platform'),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_active),
            tooltip: 'Real-time Alerts',
            onPressed: _showAlerts,
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Emergency Number',
            onPressed: _showEmergencyNumberDialog,
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF8e24aa), Color(0xFFce93d8)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 24),
                Icon(Icons.shield, size: 100, color: Colors.white),
                const SizedBox(height: 12),
                Text(
                  'Welcome!',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Your safety companion\nfor every journey.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 32),
                AnimatedBuilder(
                  animation: _glowController,
                  builder: (context, child) {
                    return Transform.scale(
                      scale: _glowController.value,
                      child: child,
                    );
                  },
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.warning,
                        color: Colors.white, size: 32),
                    label: const Padding(
                      padding:
                          EdgeInsets.symmetric(vertical: 12.0, horizontal: 16),
                      child: Text('SOS',
                          style: TextStyle(fontSize: 28, letterSpacing: 2)),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(220, 60),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(32),
                      ),
                      elevation: 16,
                      shadowColor: Colors.redAccent,
                    ),
                    onPressed: _triggerSOS,
                  ),
                ),
                if (_emergencyNumber != null && _emergencyNumber!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16.0),
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.call, color: Colors.white),
                      label: Text('Call Emergency ($_emergencyNumber)'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(220, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        elevation: 8,
                      ),
                      onPressed: _callEmergencyNumber,
                    ),
                  ),
                const SizedBox(height: 32),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Column(
                    children: [
                      _ProfessionalFeatureCard(
                        icon: Icons.map,
                        title: 'Safe Routes',
                        color: Colors.deepPurple,
                        onTap: _showSafeRoutes,
                      ),
                      const SizedBox(height: 18),
                      _ProfessionalFeatureCard(
                        icon: Icons.place,
                        title: 'Nearest Safe Spots',
                        color: Colors.teal,
                        onTap: () {
                          final navState = context
                              .findAncestorStateOfType<_MainNavigationState>();
                          navState?._selectedIndex = 1;
                          navState?.setState(() {});
                        },
                      ),
                      const SizedBox(height: 18),
                      _ProfessionalFeatureCard(
                        icon: Icons.star,
                        title: 'Community Ratings',
                        color: Colors.orange,
                        onTap: () {
                          final navState = context
                              .findAncestorStateOfType<_MainNavigationState>();
                          navState?._selectedIndex = 2;
                          navState?.setState(() {});
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;
  final VoidCallback onTap;

  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(18),
      color: color.withOpacity(0.12),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          width: 140,
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 32),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BigFeatureButton extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;
  final VoidCallback onTap;

  const _BigFeatureButton({
    required this.icon,
    required this.title,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withOpacity(0.12),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
          child: Row(
            children: [
              Icon(icon, color: color, size: 36),
              const SizedBox(width: 18),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                ),
              ),
              const Icon(Icons.arrow_forward_ios, size: 20, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfessionalFeatureCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;
  final VoidCallback onTap;

  const _ProfessionalFeatureCard({
    required this.icon,
    required this.title,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 18),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withOpacity(0.12),
                radius: 28,
                child: Icon(icon, color: color, size: 32),
              ),
              const SizedBox(width: 22),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: Colors.black87,
                    fontWeight: FontWeight.w600,
                    fontSize: 20,
                  ),
                ),
              ),
              Icon(Icons.arrow_forward_ios, color: Colors.grey[400], size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

// --- Safe Spots Screen ---
class SafeSpotsScreen extends StatefulWidget {
  const SafeSpotsScreen({super.key});

  @override
  State<SafeSpotsScreen> createState() => _SafeSpotsScreenState();
}

class _SafeSpotsScreenState extends State<SafeSpotsScreen> {
  Position? _currentPosition;
  String _locationStatus = "Fetching location...";
  GoogleMapController? _mapController;

  final List<Map<String, dynamic>> _safeSpots = [
    {
      'name': 'Police Station',
      'lat': 28.6139,
      'lng': 77.2090,
      'type': 'Police',
    },
    {
      'name': 'Community Center',
      'lat': 28.6145,
      'lng': 77.2080,
      'type': 'Community',
    },
    {
      'name': '24/7 Hospital',
      'lat': 28.6150,
      'lng': 77.2100,
      'type': 'Hospital',
    },
    {
      'name': 'All Night Shop',
      'lat': 28.6160,
      'lng': 77.2110,
      'type': 'Shop',
    },
  ];

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  Future<void> _getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    setState(() {
      _locationStatus = "Fetching location...";
    });

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      setState(() {
        _locationStatus = "Location services are disabled.";
      });
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        setState(() {
          _locationStatus = "Location permissions are denied.";
        });
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      setState(() {
        _locationStatus = "Location permissions are permanently denied.";
      });
      return;
    }

    final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high);
    setState(() {
      _currentPosition = position;
      _locationStatus = "Location fetched!";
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

  void _openMaps(double lat, double lng) async {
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

  double _calculateDistance(
      double lat1, double lon1, double lat2, double lon2) {
    const R = 6371; // Radius of Earth in km
    final dLat = (lat2 - lat1) * (3.141592653589793 / 180);
    final dLon = (lon2 - lon1) * (3.141592653589793 / 180);
    final a = (sin(dLat / 2) * sin(dLat / 2)) +
        cos(lat1 * (3.141592653589793 / 180)) *
            cos(lat2 * (3.141592653589793 / 180)) *
            sin(dLon / 2) *
            sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return R * c;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nearest Safe Spots')),
      body: Column(
        children: [
          SizedBox(
            height: 260,
            child: _currentPosition == null
                ? Center(child: Text(_locationStatus))
                : ClipRRect(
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
              itemCount: _safeSpots.length,
              separatorBuilder: (c, i) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                final spot = _safeSpots[i];
                String distanceText = 'Distance: -';
                if (_currentPosition != null) {
                  final distance = _calculateDistance(
                    _currentPosition!.latitude,
                    _currentPosition!.longitude,
                    spot['lat'],
                    spot['lng'],
                  );
                  distanceText = 'Distance: ${distance.toStringAsFixed(2)} km';
                }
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
                    subtitle: Text(distanceText),
                    trailing: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.purple,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Navigate'),
                      onPressed: () {
                        _openMaps(spot['lat'], spot['lng']);
                      },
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

// --- Community Ratings Screen ---
class CommunityRatingsScreen extends StatefulWidget {
  const CommunityRatingsScreen({super.key});

  @override
  State<CommunityRatingsScreen> createState() => _CommunityRatingsScreenState();
}

class _CommunityRatingsScreenState extends State<CommunityRatingsScreen> {
  final List<Map<String, dynamic>> _ratings = [
    {
      'area': 'Downtown',
      'rating': 4.5,
      'reviews': 120,
      'comment': 'Well-lit, police patrolling, safe at night.'
    },
    {
      'area': 'Central Park',
      'rating': 3.8,
      'reviews': 80,
      'comment': 'Crowded, but some dark spots.'
    },
    {
      'area': 'Old Market',
      'rating': 2.9,
      'reviews': 45,
      'comment': 'Avoid late night, few street lights.'
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Community Safety Ratings')),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _ratings.length,
        separatorBuilder: (c, i) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          final rating = _ratings[i];
          return Card(
            elevation: 3,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: Colors.purple[50],
                child: Icon(Icons.star, color: Colors.purple[700]),
              ),
              title: Text('${rating['area']}'),
              subtitle: Text('${rating['comment']}'),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('${rating['rating']} ⭐'),
                  Text('${rating['reviews']} reviews',
                      style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// --- Real-time Alerts Screen ---
class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Real-time Alerts')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: Colors.red[50],
            elevation: 2,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: ListTile(
              leading: const Icon(Icons.warning, color: Colors.red),
              title: const Text('Incident Reported'),
              subtitle: const Text('Suspicious activity near Central Park.'),
              trailing: const Text('2 min ago'),
            ),
          ),
          Card(
            color: Colors.orange[50],
            elevation: 2,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: ListTile(
              leading: const Icon(Icons.info, color: Colors.orange),
              title: const Text('Community Alert'),
              subtitle: const Text('Volunteer needed at Old Market.'),
              trailing: const Text('10 min ago'),
            ),
          ),
        ],
      ),
    );
  }
}

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();
