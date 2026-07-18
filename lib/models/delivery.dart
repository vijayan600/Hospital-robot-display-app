import 'package:cloud_firestore/cloud_firestore.dart';

class Delivery {
  final String id;
  final String medicineName;
  final int roomNumber;
  final DateTime scheduledTime;
  final String status; // "pending", "in_progress", "delivered"
  final DateTime createdAt;

  Delivery({
    required this.id,
    required this.medicineName,
    required this.roomNumber,
    required this.scheduledTime,
    required this.status,
    required this.createdAt,
  });

  factory Delivery.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Delivery(
      id: doc.id,
      medicineName: data['medicineName'] ?? '',
      roomNumber: data['roomNumber'] ?? 0,
      scheduledTime: (data['scheduledTime'] as Timestamp).toDate(),
      status: data['status'] ?? 'pending',
      createdAt: (data['createdAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'medicineName': medicineName,
      'roomNumber': roomNumber,
      'scheduledTime': Timestamp.fromDate(scheduledTime),
      'status': status,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}