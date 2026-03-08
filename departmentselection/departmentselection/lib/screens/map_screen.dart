import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

import '../models/complaint.dart';
import '../services/weather_service.dart';
import '../utils/constants.dart';
import '../utils/map_utils.dart';
import '../utils/marker_builder.dart';
import '../utils/user_marker_builder.dart';
import '../utils/directions_service.dart';
import '../widgets/bottom_navigation.dart';
import '../widgets/weather_badge.dart';
import '../widgets/hotspot_detail_sheet.dart';
import '../utils/historical_data_seeder.dart';
import '../services/hotspot_prediction_service.dart';
import 'capture_screen.dart';
import 'status_tracker_screen.dart';
import 'priority_list_screen.dart';
import 'verification_screen.dart';

class OWMTileProvider extends TileProvider {
  OWMTileProvider(this.apiKey);
  final String apiKey;

  @override
  Future<Tile> getTile(int x, int y, int? zoom) async {
    if (zoom == null) return TileProvider.noTile;
    final url = Uri.parse(
      'https://tile.openweathermap.org/map/precipitation_new/$zoom/$x/$y.png?appid=$apiKey',
    );
    try {
      final response = await http.get(url);
      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        return Tile(256, 256, response.bodyBytes);
      }
    } catch (_) {}
    return TileProvider.noTile;
  }
}

class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    this.initialHotspotLat,
    this.initialHotspotLon,
    this.initialShowHotspots = false,
  });
  final double? initialHotspotLat;
  final double? initialHotspotLon;
  final bool initialShowHotspots;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen>
    with AutomaticKeepAliveClientMixin, TickerProviderStateMixin {
  @override
  bool get wantKeepAlive => true;

  final Completer<GoogleMapController> _mapController = Completer();

  StreamSubscription<Position>? _locationSubscription;
  Position? _currentPosition;
  static const LatLng _coimbatore = LatLng(11.0168, 76.9558);

  // Custom user location marker (replaces default blue dot)
  Marker? _userMarker;
  double _userBearing = 0.0;
  Position? _prevPosition;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  StreamSubscription? _complaintsSubscription;
  List<Complaint> _allComplaints = [];
  List<Complaint> _filteredComplaints = [];

  Set<Marker> _markers = {};

  Complaint? _selectedComplaint;
  bool _showLegend = false;
  bool _isLoadingLocation = true;
  String? _selectedIssueType;
  String? _selectedUrgency;
  double _radiusKm = 5.0;
  int _activeCount = 0;

  String? _mapStyle;

  // Polyline / route to destination
  Set<Polyline> _polylines = {};
  LatLng? _destinationLatLng;
  String? _routeDistance;
  String? _routeETA;
  bool _isLoadingRoute = false;

  // Proximity alerts (200m)
  final Set<String> _alertedComplaintIds = {};
  final List<Complaint> _alertQueue = [];
  bool _isShowingAlert = false;
  static const double _alertRadiusMetres = 200.0;

  // Weather (Feature 4)
  WeatherData? _weatherData;
  bool _showWeatherOverlay = true;
  bool _isLoadingWeather = false;
  Timer? _weatherRefreshTimer;
  Set<TileOverlay> _tileOverlays = {};
  bool _showPrecipitationLayer = false;

  // Hotspots (Feature 5)
  List<HotspotZone> _hotspotZones = [];
  Set<Polygon> _hotspotPolygons = {};
  bool _showHotspots = false;
  bool _isLoadingHotspots = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.15, end: 0.35).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _pulseController.addListener(() {
      if (_currentPosition != null) _rebuildUserMarker();
    });
    _loadMapStyle();
    _startLocationTracking();
    _listenToComplaints();
    _fetchWeather();
    _weatherRefreshTimer = Timer.periodic(
      const Duration(minutes: 10),
      (_) => _fetchWeather(),
    );
    if (widget.initialShowHotspots) {
      _showHotspots = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadHotspots());
    }
  }

  Future<void> _fetchWeather() async {
    if (_isLoadingWeather) return;
    setState(() => _isLoadingWeather = true);
    final weather = await WeatherService.fetchWeather(
      lat: _currentPosition?.latitude ?? 11.0168,
      lon: _currentPosition?.longitude ?? 76.9558,
    );
    if (mounted) {
      setState(() {
        _weatherData = weather;
        _isLoadingWeather = false;
      });
    }
  }

  Future<void> _loadHotspots() async {
    if (_isLoadingHotspots) return;
    setState(() => _isLoadingHotspots = true);
    await HistoricalDataSeeder.seedIfNeeded();
    final zones = await HotspotPredictionService.generatePredictions(weather: _weatherData);
    final polygons = <Polygon>{};
    for (final zone in zones) {
      final color = _hotspotColor(zone.riskLevel);
      polygons.add(Polygon(
        polygonId: PolygonId(zone.id),
        points: zone.polygon,
        fillColor: color.withOpacity(0.25),
        strokeColor: color.withOpacity(0.8),
        strokeWidth: 2,
        consumeTapEvents: true,
        onTap: () => _showHotspotDetail(zone),
      ));
    }
    if (mounted) {
      setState(() {
        _hotspotZones = zones;
        _hotspotPolygons = polygons;
        _isLoadingHotspots = false;
      });
    }
    if (widget.initialHotspotLat != null && widget.initialHotspotLon != null && mounted) {
      _animateTo(LatLng(widget.initialHotspotLat!, widget.initialHotspotLon!));
    }
  }

  Color _hotspotColor(RiskLevel level) {
    switch (level) {
      case RiskLevel.critical:
        return const Color(0xFF880E4F);
      case RiskLevel.high:
        return const Color(0xFFE53935);
      case RiskLevel.moderate:
        return const Color(0xFFFF9800);
      default:
        return const Color(0xFF4CAF50);
    }
  }

  void _showHotspotDetail(HotspotZone zone) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        maxChildSize: 0.92,
        minChildSize: 0.35,
        expand: false,
        builder: (ctx, scroll) => SingleChildScrollView(
          controller: scroll,
          child: HotspotDetailSheet(zone: zone),
        ),
      ),
    );
  }

  Future<void> _loadMapStyle() async {
    _mapStyle = await rootBundle.loadString('assets/map_style.json');
  }

  Future<void> _updateComplaintMarkers() async {
    final Set<Marker> newMarkers = {};
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    for (final c in _filteredComplaints) {
      final icon = await buildUrgencyMarkerIcon(
        urgency: c.urgency,
        isOwn: c.userId == currentUserId,
      );
      final complaint = c;
      newMarkers.add(
        Marker(
          markerId: MarkerId(complaint.complainId),
          position: LatLng(complaint.latitude, complaint.longitude),
          icon: icon,
          onTap: () {
            setState(() => _selectedComplaint = complaint);
          },
        ),
      );
    }
    if (mounted) setState(() => _markers = newMarkers);
  }

  Future<void> _startLocationTracking() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      setState(() => _isLoadingLocation = false);
      _showPermissionDialog();
      return;
    }

    final initial = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
    final initialLatLng = LatLng(initial.latitude, initial.longitude);
    final icon = await buildUserLocationIcon(bearing: _userBearing);
    setState(() {
      _currentPosition = initial;
      _isLoadingLocation = false;
      _userMarker = Marker(
        markerId: const MarkerId('user_location'),
        position: initialLatLng,
        icon: icon,
        zIndexInt: 999,
        anchor: const Offset(0.5, 0.5),
        flat: true,
        rotation: _userBearing,
        infoWindow: const InfoWindow(title: 'You are here'),
      );
    });
    _prevPosition = initial;
    _animateTo(initialLatLng);
    _applyFilters();

    _locationSubscription = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 15,
      ),
    ).listen((Position pos) async {
      if (_prevPosition != null) {
        _userBearing = Geolocator.bearingBetween(
          _prevPosition!.latitude,
          _prevPosition!.longitude,
          pos.latitude,
          pos.longitude,
        );
      }
      _prevPosition = pos;

      final userIcon = await buildUserLocationIcon(bearing: _userBearing);
      final newLatLng = LatLng(pos.latitude, pos.longitude);

      if (mounted) {
        setState(() {
          _currentPosition = pos;
          _userMarker = Marker(
            markerId: const MarkerId('user_location'),
            position: newLatLng,
            icon: userIcon,
            zIndexInt: 999,
            anchor: const Offset(0.5, 0.5),
            flat: true,
            rotation: _userBearing,
            infoWindow: const InfoWindow(title: 'You are here'),
          );
        });
      }
      _applyFilters();
      _checkProximityAlerts(pos);
    });
  }

  Future<void> _rebuildUserMarker() async {
    if (_userMarker == null) return;
    final icon = await buildUserLocationIcon(
      bearing: _userBearing,
      pulseOpacity: _pulseAnimation.value,
    );
    if (mounted) {
      setState(() {
        _userMarker = Marker(
          markerId: _userMarker!.markerId,
          position: _userMarker!.position,
          icon: icon,
          zIndexInt: 999,
          anchor: const Offset(0.5, 0.5),
          flat: true,
          rotation: _userBearing,
          infoWindow: _userMarker!.infoWindow,
        );
      });
    }
  }

  Future<void> _animateTo(LatLng target, {double zoom = 14.5}) async {
    final controller = await _mapController.future;
    controller.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: target, zoom: zoom),
      ),
    );
  }

  void _showPermissionDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Location Required'),
        content: const Text(
          'CivicHero needs location permission '
          'to show nearby issues on the map. '
          'Please enable it in Settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Geolocator.openAppSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  void _listenToComplaints() {
    _complaintsSubscription = FirebaseFirestore.instance
        .collection('issues')
        .orderBy('reported_date', descending: true)
        .limit(200)
        .snapshots()
        .listen((snapshot) {
          final data = snapshot.docs.map((doc) {
            final map = Map<String, dynamic>.from(doc.data());
            map['complain_id'] ??= doc.id;
            return Complaint.fromMap(map);
          }).where((c) => c.status != 'Resolved').toList();

          setState(() {
            _allComplaints = data;
            _activeCount = data.length;
          });
          _applyFilters();
        });
  }

  void _applyFilters() {
    List<Complaint> result = List.from(_allComplaints);

    if (_selectedIssueType != null) {
      result =
          result.where((c) => c.issueType == _selectedIssueType).toList();
    }

    if (_selectedUrgency != null) {
      result = result.where((c) => c.urgency == _selectedUrgency).toList();
    }

    if (_currentPosition != null) {
      result = result.where((c) {
        final dist = haversineDistanceKm(
          _currentPosition!.latitude,
          _currentPosition!.longitude,
          c.latitude,
          c.longitude,
        );
        return dist <= _radiusKm;
      }).toList();
    }

    // Remove resolved from alerted set so re-submitted issues can alert again
    for (final c in _allComplaints) {
      if (c.status == 'Resolved') _alertedComplaintIds.remove(c.complainId);
    }

    setState(() {
      _filteredComplaints = result;
      _activeCount = result.length;
    });

    _updateComplaintMarkers();
  }

  String get _directionsApiKey =>
      dotenv.maybeGet('GOOGLE_MAPS_API_KEY') ?? '';

  Future<void> _drawRouteTo(LatLng destination) async {
    if (_currentPosition == null) return;

    setState(() {
      _isLoadingRoute = true;
      _destinationLatLng = destination;
    });

    final apiKey = _directionsApiKey;
    if (apiKey.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Add GOOGLE_MAPS_API_KEY to .env for directions.'),
        ));
      }
      setState(() => _isLoadingRoute = false);
      return;
    }
    final result = await getDirections(
      origin: LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
      destination: destination,
      apiKey: apiKey,
    );

    if (result == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
            'Could not get directions. Check internet connection.',
          ),
        ));
      }
      setState(() => _isLoadingRoute = false);
      return;
    }

    if (!mounted) return;
    setState(() {
      _isLoadingRoute = false;
      _routeDistance = result.distance;
      _routeETA = result.duration;
      _polylines = {
        Polyline(
          polylineId: const PolylineId('route'),
          color: const Color(0xFF1565C0),
          width: 5,
          points: result.polylinePoints,
          patterns: const [],
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
          jointType: JointType.round,
        ),
      };
    });
    _fitRouteOnMap(result.polylinePoints);
  }

  void _clearRoute() {
    setState(() {
      _polylines = {};
      _destinationLatLng = null;
      _routeDistance = null;
      _routeETA = null;
    });
  }

  Future<void> _fitRouteOnMap(List<LatLng> points) async {
    if (points.isEmpty) return;
    final controller = await _mapController.future;
    final minLat = points.map((p) => p.latitude).reduce((a, b) => a < b ? a : b);
    final maxLat = points.map((p) => p.latitude).reduce((a, b) => a > b ? a : b);
    final minLon = points.map((p) => p.longitude).reduce((a, b) => a < b ? a : b);
    final maxLon = points.map((p) => p.longitude).reduce((a, b) => a > b ? a : b);
    controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(minLat, minLon),
          northeast: LatLng(maxLat, maxLon),
        ),
        80,
      ),
    );
  }

  Widget _buildRouteBanner() {
    return Positioned(
      bottom: 220,
      left: 16,
      right: 16,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF1565C0), Color(0xFF0097A7)],
          ),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1565C0).withOpacity(0.4),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            const Icon(Icons.directions_car, color: Colors.white, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$_routeDistance  •  $_routeETA',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const Text(
                    'Via road — tap ✕ to clear route',
                    style: TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: _clearRoute,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.close, color: Colors.white, size: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: const CameraPosition(
              target: _coimbatore,
              zoom: 13.0,
            ),
            mapType: MapType.normal,
            myLocationEnabled: false,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            compassEnabled: true,
            markers: {
              ..._markers,
              if (_userMarker != null) _userMarker!,
            },
            polylines: _polylines,
            polygons: _showHotspots ? _hotspotPolygons : {},
            tileOverlays: _tileOverlays,
            onMapCreated: (controller) {
              _mapController.complete(controller);
              controller.setMapStyle(_mapStyle);
              if (widget.initialHotspotLat != null && widget.initialHotspotLon != null) {
                _animateTo(LatLng(widget.initialHotspotLat!, widget.initialHotspotLon!));
              }
            },
            onTap: (_) {
              setState(() => _selectedComplaint = null);
            },
          ),
          _buildFloatingHeader(),
          if (_weatherData != null &&
              _weatherData!.isRaining &&
              _showWeatherOverlay)
            _buildWeatherAlertBanner(),
          _buildActiveCountBadge(),
          if (_showHotspots && _hotspotZones.isNotEmpty) _buildHotspotCountBadge(),
          _buildFABColumn(),
          _buildLegend(),
          if (_polylines.isNotEmpty &&
              _routeDistance != null &&
              _destinationLatLng != null)
            _buildRouteBanner(),
          if (_selectedComplaint != null) _buildComplaintBottomCard(),
          if (_isLoadingLocation)
            const Center(child: CircularProgressIndicator()),
        ],
      ),
      bottomNavigationBar: const CustomBottomNavigation(currentIndex: 3),
    );
  }

  Widget _buildFloatingHeader() {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 12,
      left: 16,
      right: 16,
      child: Material(
        elevation: 8,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Icon(Icons.map, color: Color(0xFF1565C0)),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Nearby Issues',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              GestureDetector(
                onTap: _showRadiusSheet,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE3F2FD),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.radar,
                          size: 14, color: Color(0xFF1565C0)),
                      const SizedBox(width: 4),
                      Text(
                        '${_radiusKm.toInt()} km',
                        style: const TextStyle(
                          color: Color(0xFF1565C0),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: Stack(
                  children: [
                    const Icon(Icons.tune, color: Color(0xFF1565C0)),
                    if (_selectedIssueType != null || _selectedUrgency != null)
                      Positioned(
                        top: 0,
                        right: 0,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
                onPressed: _showFilterBottomSheet,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              IconButton(
                icon: const Icon(Icons.format_list_numbered, color: Color(0xFF2196F3)),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const PriorityListScreen(),
                  ),
                ),
                tooltip: 'Priority Repair List',
              ),
              GestureDetector(
                onTap: _showWeatherPanel,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _weatherData?.isRaining == true
                        ? const Color(0xFF1565C0)
                        : Colors.grey.shade100,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    _weatherData == null
                        ? '⛅'
                        : _weatherData!.isFloodRisk
                            ? '🌊'
                            : _weatherData!.isHeavyRain
                                ? '🌧️'
                                : _weatherData!.isRaining
                                    ? '🌦️'
                                    : '☀️',
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWeatherAlertBanner() {
    final w = _weatherData!;
    final color = w.isFloodRisk
        ? const Color(0xFF880E4F)
        : w.isHeavyRain
            ? const Color(0xFFE53935)
            : const Color(0xFF1565C0);
    return Positioned(
      top: MediaQuery.of(context).padding.top + 80,
      left: 16,
      right: 16,
      child: AnimatedOpacity(
        opacity: 1.0,
        duration: const Duration(milliseconds: 500),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.4),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Text(
                w.isFloodRisk ? '🌊' : w.isHeavyRain ? '🌧️' : '🌦️',
                style: const TextStyle(fontSize: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      w.isFloodRisk
                          ? 'Flood Risk Active'
                          : w.isHeavyRain
                              ? 'Heavy Rain Alert'
                              : 'Rain Alert',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      '${w.description} • ${w.tempCelsius.toStringAsFixed(0)}°C'
                      '${w.rainLastHour != null ? " • ${w.rainLastHour!.toStringAsFixed(1)} mm/hr" : ""}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () => setState(() => _showWeatherOverlay = false),
                child: const Icon(Icons.close, color: Colors.white70, size: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showWeatherPanel() {
    if (_weatherData == null) return;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.55,
        maxChildSize: 0.85,
        minChildSize: 0.3,
        expand: false,
        builder: (ctx, scroll) => SingleChildScrollView(
          controller: scroll,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const Text(
                'Weather & Road Risk',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Last updated: ${_formatTime(_weatherData!.fetchedAt)}',
                style: TextStyle(
                  color: Colors.grey.shade500,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 16),
              WeatherInfoCard(weather: _weatherData!),
              const SizedBox(height: 20),
              _buildIssueRiskTable(),
              const SizedBox(height: 20),
              Center(
                child: Text(
                  'Weather data: OpenWeatherMap',
                  style: TextStyle(
                    color: Colors.grey.shade400,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIssueRiskTable() {
    if (_weatherData == null || !_weatherData!.isRaining) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.green.shade50,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green),
            SizedBox(width: 8),
            Text(
              'No active weather risk. Normal severity applies.',
              style: TextStyle(color: Colors.green),
            ),
          ],
        ),
      );
    }
    final issueTypes = [
      'Pothole',
      'Drainage Overflow',
      'Water Leak',
      'Road Crack',
      'Garbage Pile',
      'Streetlight Broken',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Weather Risk by Issue Type',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 10),
        ...issueTypes.map((type) {
          final multiplier =
              WeatherService.getRiskMultiplier(_weatherData!, type);
          final boost = multiplier - 1.0;
          final boostPct = (boost * 100).toStringAsFixed(0);
          final color = multiplier >= 1.6
              ? const Color(0xFFE53935)
              : multiplier >= 1.3
                  ? const Color(0xFFFF9800)
                  : const Color(0xFF4CAF50);
          return Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.06),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: color.withOpacity(0.2)),
            ),
            child: Row(
              children: [
                Text(_issueEmoji(type), style: const TextStyle(fontSize: 16)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(type, style: const TextStyle(fontSize: 13)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    multiplier > 1.0 ? '+$boostPct% risk' : 'Normal',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  String _issueEmoji(String type) {
    switch (type) {
      case 'Pothole':
        return '🕳️';
      case 'Drainage Overflow':
        return '💧';
      case 'Water Leak':
        return '🚿';
      case 'Road Crack':
        return '⚡';
      case 'Garbage Pile':
        return '🗑️';
      case 'Streetlight Broken':
        return '💡';
      default:
        return '⚠️';
    }
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  void _togglePrecipitationLayer() {
    final apiKey = dotenv.env['OPENWEATHER_API_KEY'] ?? '';
    if (apiKey.isEmpty) return;
    setState(() {
      _showPrecipitationLayer = !_showPrecipitationLayer;
      if (_showPrecipitationLayer) {
        _tileOverlays = {
          TileOverlay(
            tileOverlayId: const TileOverlayId('precipitation'),
            tileProvider: OWMTileProvider(apiKey),
            transparency: 0.35,
          ),
        };
      } else {
        _tileOverlays = {};
      }
    });
  }

  Widget _buildHotspotCountBadge() {
    final critical = _hotspotZones
        .where((z) => z.riskLevel == RiskLevel.critical || z.riskLevel == RiskLevel.high)
        .length;
    return Positioned(
      top: MediaQuery.of(context).padding.top + 120,
      left: 16,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF880E4F).withOpacity(0.4)),
          boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 6)],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🔮', style: TextStyle(fontSize: 12)),
            const SizedBox(width: 6),
            Text(
              '${_hotspotZones.length} predicted zones • $critical high risk',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF880E4F)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveCountBadge() {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 90,
      left: 16,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: Container(
          key: ValueKey(_activeCount),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Color(0xFFE53935),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '$_activeCount active issues nearby',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFABColumn() {
    return Positioned(
      right: 16,
      bottom: 140,
      child: Column(
        children: [
          FloatingActionButton.small(
            heroTag: 'hotspots',
            backgroundColor: _showHotspots ? const Color(0xFF880E4F) : Colors.white,
            onPressed: () {
              setState(() => _showHotspots = !_showHotspots);
              if (_showHotspots && _hotspotZones.isEmpty) _loadHotspots();
            },
            tooltip: 'Predicted Hotspots',
            child: const Text('🔮', style: TextStyle(fontSize: 16)),
          ),
          const SizedBox(height: 10),
          FloatingActionButton.small(
            heroTag: 'rain_layer',
            backgroundColor: _showPrecipitationLayer
                ? const Color(0xFF1565C0)
                : Colors.white,
            onPressed: _togglePrecipitationLayer,
            child: const Text('🌧️', style: TextStyle(fontSize: 16)),
          ),
          const SizedBox(height: 10),
          FloatingActionButton.small(
            heroTag: 'location',
            backgroundColor: const Color(0xFF1565C0),
            onPressed: () {
              if (_currentPosition != null) {
                _animateTo(LatLng(
                  _currentPosition!.latitude,
                  _currentPosition!.longitude,
                ));
              }
            },
            child: const Icon(Icons.my_location, color: Colors.white),
          ),
          const SizedBox(height: 10),
          FloatingActionButton.small(
            heroTag: 'refresh',
            backgroundColor: Colors.white,
            onPressed: () {
              _applyFilters();
            },
            child: const Icon(Icons.refresh, color: Color(0xFF1565C0)),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const CaptureScreen()),
              );
            },
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFF1565C0),
                    Color(0xFF0097A7),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF1565C0).withOpacity(0.4),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(
                Icons.add_location_alt,
                color: Colors.white,
                size: 28,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComplaintBottomCard() {
    final c = _selectedComplaint!;
    final bool isOwn =
        c.userId == FirebaseAuth.instance.currentUser?.uid;

    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 1.0, end: 0.0),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) => Transform.translate(
          offset: Offset(0, value * 200),
          child: child,
        ),
        child: Container(
          margin: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 20,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 10),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: c.imageUrl.isNotEmpty
                          ? Image.network(
                              c.imageUrl,
                              width: 80,
                              height: 80,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  _iconPlaceholder(c),
                            )
                          : _iconPlaceholder(c),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  c.issueType.toUpperCase(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              if (isOwn)
                                const Icon(
                                    Icons.star,
                                    color: Colors.amber,
                                    size: 18),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(
                                  Icons.location_on,
                                  size: 13,
                                  color: Colors.grey),
                              Expanded(
                                child: Text(
                                  c.address.isNotEmpty
                                      ? c.address
                                      : 'Coimbatore',
                                  style: const TextStyle(
                                    color: Colors.grey,
                                    fontSize: 12,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              _statusBadge(c.status),
                              const SizedBox(width: 6),
                              _urgencyChip(c.urgency),
                              if (c.severityPercentage != null) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: Colors.grey.shade300),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.analytics, size: 10, color: Colors.grey),
                                      const SizedBox(width: 3),
                                      Text(
                                        c.severityPercentage!,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: Colors.grey,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              if (c.repairCostFormatted != null) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE8F5E9),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.currency_rupee, size: 10, color: Color(0xFF2E7D32)),
                                      Text(
                                        c.repairCostFormatted!,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: Color(0xFF2E7D32),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              if (_weatherData != null && _weatherData!.isRaining) ...[
                                const SizedBox(width: 6),
                                WeatherRiskBadge(
                                  weather: _weatherData!,
                                  issueType: c.issueType,
                                ),
                              ],
                            ],
                          ),
                          if (c.verificationStatus == 'pending_verification')
                            GestureDetector(
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => VerificationScreen(
                                    complainId: c.complainId,
                                  ),
                                ),
                              ),
                              child: Container(
                                margin: const EdgeInsets.only(top: 8),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF3E0),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(0xFFFF9800),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.verified_user_outlined,
                                      size: 14,
                                      color: Color(0xFFFF9800),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '⏳ Verify Repair (${c.verifiedCount ?? 0}/3)',
                                      style: const TextStyle(
                                        color: Color(0xFFE65100),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          const SizedBox(height: 6),
                          Text(
                            _timeAgo(c.reportedDate),
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Row(
                  children: [
                    if (_currentPosition != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE3F2FD),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${haversineDistanceKm(
                            _currentPosition!.latitude,
                            _currentPosition!.longitude,
                            c.latitude,
                            c.longitude,
                          ).toStringAsFixed(1)} km away',
                          style: const TextStyle(
                            color: Color(0xFF1565C0),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    const Spacer(),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1565C0),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => StatusTrackerScreen(
                                complainId: c.complainId),
                          ),
                        );
                      },
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('View Details'),
                          SizedBox(width: 4),
                          Icon(Icons.arrow_forward, size: 16),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.directions, size: 16),
                        label: _isLoadingRoute
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Navigate'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF1565C0),
                          side: const BorderSide(color: Color(0xFF1565C0)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        onPressed: _isLoadingRoute
                            ? null
                            : () => _drawRouteTo(
                                  LatLng(c.latitude, c.longitude),
                                ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (_polylines.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.red),
                        onPressed: _clearRoute,
                        tooltip: 'Clear route',
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showFilterBottomSheet() {
    String? tempIssueType = _selectedIssueType;
    String? tempUrgency = _selectedUrgency;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text(
                    'Filter Issues',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () {
                      setModalState(() {
                        tempIssueType = null;
                        tempUrgency = null;
                      });
                    },
                    child: const Text('Clear All'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text('Issue Type',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  null,
                  ...DummyData.issueTypes,
                ]
                    .map((type) => FilterChip(
                          label: Text(type == null
                              ? 'All Types'
                              : type),
                          selected: tempIssueType == type,
                          onSelected: (_) =>
                              setModalState(() => tempIssueType = type),
                          selectedColor:
                              const Color(0xFF1565C0).withOpacity(0.2),
                          checkmarkColor: const Color(0xFF1565C0),
                        ))
                    .toList(),
              ),
              const SizedBox(height: 16),
              const Text('Urgency',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  null,
                  ...DummyData.urgencyLevels,
                ]
                    .map((u) => FilterChip(
                          label: Text(u == null ? 'All' : u),
                          selected: tempUrgency == u,
                          onSelected: (_) =>
                              setModalState(() => tempUrgency = u),
                          backgroundColor: u == null
                              ? null
                              : urgencyColor(u).withOpacity(0.1),
                          selectedColor: u == null
                              ? null
                              : urgencyColor(u).withOpacity(0.3),
                          labelStyle: TextStyle(
                            color: u == null ? null : urgencyColor(u),
                            fontWeight: FontWeight.w600,
                          ),
                        ))
                    .toList(),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1565C0),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    setState(() {
                      _selectedIssueType = tempIssueType;
                      _selectedUrgency = tempUrgency;
                    });
                    _applyFilters();
                    Navigator.pop(ctx);
                  },
                  child: const Text(
                    'Apply Filters',
                    style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  void _showRadiusSheet() {
    double tempRadius = _radiusKm;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Show issues within ${tempRadius.toInt()} km',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              Slider(
                value: tempRadius,
                min: 1,
                max: 50,
                divisions: 9,
                label: '${tempRadius.toInt()} km',
                activeColor: const Color(0xFF1565C0),
                onChanged: (v) => setModal(() => tempRadius = v),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [1, 5, 10, 20, 50]
                    .map((v) => GestureDetector(
                          onTap: () =>
                              setModal(() => tempRadius = v.toDouble()),
                          child: Chip(
                            label: Text('${v}km'),
                            backgroundColor: tempRadius == v
                                ? const Color(0xFF1565C0)
                                : Colors.grey.shade200,
                            labelStyle: TextStyle(
                              color: tempRadius == v
                                  ? Colors.white
                                  : Colors.black,
                            ),
                          ),
                        ))
                    .toList(),
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1565C0),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  setState(() => _radiusKm = tempRadius);
                  _applyFilters();
                  Navigator.pop(ctx);
                },
                child: const Text('Apply'),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLegend() {
    return Positioned(
      bottom: 130,
      left: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_showLegend)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 6,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Legend',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...[
                    ['Low', const Color(0xFF43A047)],
                    ['Medium', const Color(0xFFFB8C00)],
                    ['High', const Color(0xFFE53935)],
                    ['Critical', const Color(0xFF880E4F)],
                  ].map((e) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 6,
                              backgroundColor: e[1] as Color,
                            ),
                            const SizedBox(width: 8),
                            Text(e[0] as String,
                                style: const TextStyle(fontSize: 12)),
                          ],
                        ),
                      )),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 6,
                        backgroundColor: Colors.amber.shade600,
                      ),
                      const SizedBox(width: 8),
                      const Text('My Report',
                          style: TextStyle(fontSize: 12)),
                    ],
                  ),
                  if (_showHotspots) ...[
                    const Divider(height: 12),
                    const Text(
                      'Predicted Zones',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ...[
                      ['Critical', const Color(0xFF880E4F)],
                      ['High', const Color(0xFFE53935)],
                      ['Moderate', const Color(0xFFFF9800)],
                      ['Low', const Color(0xFF4CAF50)],
                    ].map((e) => Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Row(
                            children: [
                              Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  color: (e[1] as Color).withOpacity(0.3),
                                  border: Border.all(color: e[1] as Color, width: 1.5),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text('${e[0]} risk zone', style: const TextStyle(fontSize: 10)),
                            ],
                          ),
                        )),
                  ],
                ],
              ),
            ),
          FloatingActionButton.small(
            heroTag: 'legend',
            backgroundColor: Colors.white,
            onPressed: () =>
                setState(() => _showLegend = !_showLegend),
            child: Text(
              _showLegend ? '✕' : '?',
              style: const TextStyle(
                color: Color(0xFF1565C0),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconPlaceholder(Complaint c) {
    return Container(
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        color: urgencyColor(c.urgency).withOpacity(0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        _issueIcon(c.issueType),
        color: urgencyColor(c.urgency),
        size: 36,
      ),
    );
  }

  IconData _issueIcon(String type) {
    switch (type) {
      case 'Pothole':
        return Icons.warning;
      case 'Streetlight Broken':
        return Icons.lightbulb_outline;
      case 'Drainage Overflow':
        return Icons.water;
      case 'Garbage Pile':
        return Icons.delete_outline;
      case 'Water Leak':
        return Icons.water_drop_outlined;
      case 'Road Crack':
        return Icons.construction;
      default:
        return Icons.report_problem;
    }
  }

  Widget _statusBadge(String status) {
    final colors = {
      'Reported': [
        const Color(0xFFE3F2FD),
        const Color(0xFF1565C0),
      ],
      'Assigned': [
        const Color(0xFFFFF3E0),
        const Color(0xFFE65100),
      ],
      'In Progress': [
        const Color(0xFFF3E5F5),
        const Color(0xFF6A1B9A),
      ],
      'Resolved': [
        const Color(0xFFE8F5E9),
        const Color(0xFF2E7D32),
      ],
    };
    final c = colors[status] ??
        [Colors.grey.shade100, Colors.grey];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c[0],
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(
          color: c[1],
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _urgencyChip(String urgency) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: urgencyColor(urgency).withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        urgency.toUpperCase(),
        style: TextStyle(
          color: urgencyColor(urgency),
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  String _timeAgo(DateTime reportedDate) {
    final diff = DateTime.now().difference(reportedDate);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  void _checkProximityAlerts(Position pos) {
    for (final complaint in _allComplaints) {
      if (_alertedComplaintIds.contains(complaint.complainId)) continue;
      if (complaint.status == 'Resolved') continue;

      final distanceMetres = Geolocator.distanceBetween(
        pos.latitude,
        pos.longitude,
        complaint.latitude,
        complaint.longitude,
      );

      if (distanceMetres <= _alertRadiusMetres) {
        _alertedComplaintIds.add(complaint.complainId);
        _alertQueue.add(complaint);
        if (!_isShowingAlert) _processAlertQueue();
      }
    }
  }

  void _processAlertQueue() {
    if (_alertQueue.isEmpty) {
      _isShowingAlert = false;
      return;
    }
    _isShowingAlert = true;
    final complaint = _alertQueue.removeAt(0);
    _showProximityAlert(complaint);
  }

  void _showProximityAlert(Complaint complaint) {
    if (!mounted) return;
    HapticFeedback.vibrate();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      urgencyColor(complaint.urgency),
                      urgencyColor(complaint.urgency).withOpacity(0.7),
                    ],
                  ),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.25),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.warning_amber_rounded,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      '⚠️ Nearby Issue Alert',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'You are within 200m of a reported civic issue',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: urgencyColor(complaint.urgency)
                                .withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            _issueIcon(complaint.issueType),
                            color: urgencyColor(complaint.urgency),
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                complaint.issueType,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  _urgencyChip(complaint.urgency),
                                  const SizedBox(width: 6),
                                  _statusBadge(complaint.status),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on,
                          size: 14,
                          color: Colors.grey,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            complaint.address.isNotEmpty
                                ? complaint.address
                                : 'Nearby location',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.amber.shade200),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.lightbulb_outline,
                            color: Colors.amber,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _safetyTip(complaint.issueType),
                              style: TextStyle(
                                color: Colors.amber.shade900,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          Future.delayed(
                            const Duration(milliseconds: 500),
                            _processAlertQueue,
                          );
                        },
                        child: const Text('Dismiss'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1565C0),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          setState(() => _selectedComplaint = complaint);
                          _animateTo(LatLng(
                            complaint.latitude,
                            complaint.longitude,
                          ));
                          Future.delayed(
                            const Duration(milliseconds: 500),
                            _processAlertQueue,
                          );
                        },
                        child: const Text('View on Map'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _safetyTip(String issueType) {
    final key = issueType.toLowerCase().replaceAll(' ', '_');
    switch (key) {
      case 'pothole':
        return 'Slow down — pothole ahead. Avoid if driving.';
      case 'streetlight_broken':
        return 'Poor visibility in this area. Stay cautious at night.';
      case 'drainage_overflow':
      case 'drainage_blocked':
        return 'Risk of water logging. Avoid during rain.';
      case 'garbage_pile':
      case 'garbage_overflow':
        return 'Hygiene risk nearby. Avoid direct contact.';
      case 'water_leak':
        return 'Slippery surface possible. Walk carefully.';
      case 'road_crack':
      case 'road_damage':
        return 'Damaged road surface ahead. Reduce speed.';
      default:
        return 'Civic issue reported nearby. Proceed with caution.';
    }
  }

  @override
  void dispose() {
    _weatherRefreshTimer?.cancel();
    _pulseController.dispose();
    _locationSubscription?.cancel();
    _complaintsSubscription?.cancel();
    super.dispose();
  }
}
