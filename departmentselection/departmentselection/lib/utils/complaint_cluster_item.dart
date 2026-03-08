import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import '../models/complaint.dart';

/// Wraps [Complaint] for use with map clustering; provides [location].
/// Re-add ClusterItem mixin when using google_maps_cluster_manager.
class ComplaintClusterItem {
  final Complaint complaint;

  ComplaintClusterItem(this.complaint);

  LatLng get location => LatLng(complaint.latitude, complaint.longitude);
}
