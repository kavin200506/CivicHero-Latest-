import 'package:cloud_firestore/cloud_firestore.dart';

class Complaint {
  final String complainId;      // Unique complaint/report ID
  final String issueType;       // Category (Pothole, Garbage, etc.)
  final String department;
  final String urgency;
  final double latitude;
  final double longitude;
  final String address;         // Human-readable location (e.g., "Sri Krishna College MCA Block")
  final String description;     // User-provided issue details
  final String status;          // e.g., "Reported", "In Progress"
  final DateTime reportedDate;  // When issue was filed
  final String imageUrl;        // Firebase Storage download URL
  final String userId;          // ID of user who filed it
  final String reporterName;    // Name of person who reported the issue
  final String reporterPhone;   // Phone number of reporter

  // AI Severity Score fields
  final double? severityScore;
  final String? severityPercentage;
  final String? severityLevel;
  final String? severityDescription;

  // Repair Cost Estimate fields
  final double? estimatedRepairCost;
  final String? repairCostFormatted;
  final String? repairCostRange;
  final String? repairRoadType;

  // Contractor Accountability fields
  final String? verificationStatus;
  final int? verifiedCount;
  final int? notFixedCount;
  final List<String>? verifiedByUserIds;
  final DateTime? resolvedAt;
  final DateTime? verificationDeadline;

  Complaint({
    required this.complainId,
    required this.issueType,
    required this.department,
    required this.urgency,
    required this.latitude,
    required this.longitude,
    required this.address,
    required this.description,
    required this.status,
    required this.reportedDate,
    required this.imageUrl,
    required this.userId,
    this.reporterName = '',
    this.reporterPhone = '',
    this.severityScore,
    this.severityPercentage,
    this.severityLevel,
    this.severityDescription,
    this.estimatedRepairCost,
    this.repairCostFormatted,
    this.repairCostRange,
    this.repairRoadType,
    this.verificationStatus,
    this.verifiedCount,
    this.notFixedCount,
    this.verifiedByUserIds,
    this.resolvedAt,
    this.verificationDeadline,
  });

  // Convert model to a Firestore map
  Map<String, dynamic> toMap() {
    return {
      'complain_id': complainId,
      'issue_type': issueType,
      'department': department,
      'urgency': urgency,
      'latitude': latitude,
      'longitude': longitude,
      'address': address,
      'description': description,
      'status': status,
      'reported_date': reportedDate.toIso8601String(),
      'image_url': imageUrl,
      'user_id': userId,
      'reporter_name': reporterName,
      'reporter_phone': reporterPhone,
      'severity_score': severityScore,
      'severity_percentage': severityPercentage,
      'severity_level': severityLevel,
      'severity_description': severityDescription,
      'estimated_repair_cost': estimatedRepairCost,
      'repair_cost_formatted': repairCostFormatted,
      'repair_cost_range': repairCostRange,
      'repair_road_type': repairRoadType,
      'verification_status': verificationStatus,
      'verified_count': verifiedCount,
      'not_fixed_count': notFixedCount,
      'verified_by_user_ids': verifiedByUserIds,
      'resolved_at': resolvedAt != null ? Timestamp.fromDate(resolvedAt!) : null,
      'verification_deadline': verificationDeadline != null ? Timestamp.fromDate(verificationDeadline!) : null,
    };
  }

  // Create model from a Firestore map
  factory Complaint.fromMap(Map<String, dynamic> map) {
    return Complaint(
      complainId: map['complain_id'] ?? '',
      issueType: map['issue_type'] ?? '',
      department: map['department'] ?? '',
      urgency: map['urgency'] ?? '',
      latitude: (map['latitude'] ?? 0).toDouble(),
      longitude: (map['longitude'] ?? 0).toDouble(),
      address: map['address'] ?? '',
      description: map['description'] ?? '',
      status: map['status'] ?? '',
      reportedDate: DateTime.tryParse(map['reported_date'] ?? '') ?? DateTime.now(),
      imageUrl: map['image_url'] ?? '',
      userId: map['user_id'] ?? '',
      reporterName: map['reporter_name'] ?? '',
      reporterPhone: map['reporter_phone'] ?? '',
      severityScore: (map['severity_score'] as num?)?.toDouble(),
      severityPercentage: map['severity_percentage'] as String?,
      severityLevel: map['severity_level'] as String?,
      severityDescription: map['severity_description'] as String?,
      estimatedRepairCost: (map['estimated_repair_cost'] as num?)?.toDouble(),
      repairCostFormatted: map['repair_cost_formatted'] as String?,
      repairCostRange: map['repair_cost_range'] as String?,
      repairRoadType: map['repair_road_type'] as String?,
      verificationStatus: map['verification_status'] as String?,
      verifiedCount: (map['verified_count'] as num?)?.toInt(),
      notFixedCount: (map['not_fixed_count'] as num?)?.toInt(),
      verifiedByUserIds: (map['verified_by_user_ids'] as List?)?.map((e) => e.toString()).toList(),
      resolvedAt: map['resolved_at'] != null ? (map['resolved_at'] as Timestamp).toDate() : null,
      verificationDeadline: map['verification_deadline'] != null ? (map['verification_deadline'] as Timestamp).toDate() : null,
    );
  }
}
