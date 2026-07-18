import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../theme/glass_theme.dart';

class AssignScreen extends StatefulWidget {
  final String medicineId;
  final String medicineName;

  const AssignScreen({
    super.key,
    required this.medicineId,
    required this.medicineName,
  });

  @override
  State<AssignScreen> createState() => _AssignScreenState();
}

class _AssignScreenState extends State<AssignScreen> {
  final _roomController = TextEditingController();
  TimeOfDay? _selectedTime;
  bool _isSubmitting = false;

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (time != null) {
      setState(() => _selectedTime = time);
    }
  }
  
  Future<void> _submitAssignment() async {
    if (_roomController.text.isEmpty || _selectedTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter room number and select time')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final now = DateTime.now();
    final scheduledDateTime = DateTime(
      now.year,
      now.month,
      now.day,
      _selectedTime!.hour,
      _selectedTime!.minute,
    );

    try {
      await FirebaseFirestore.instance.collection('deliveries').add({
        'medicineName': widget.medicineName,
        'roomNumber': int.parse(_roomController.text),
        'scheduledTime': Timestamp.fromDate(scheduledDateTime),
        'status': 'pending',
        'createdAt': Timestamp.fromDate(now),
      });

      // Mark the medicine as assigned so it locks in the list screen
await FirebaseFirestore.instance
    .collection('medicines')
    .doc(widget.medicineId)
    .update({
  'assigned': true,
  'assignedAt': Timestamp.now(),
});

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Delivery assigned successfully!')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RoyalBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: GlassAppBar(title: 'Assign: ${widget.medicineName}'),
        body: Padding(
          padding: const EdgeInsets.all(20.0),
          child: GlassCard(
            margin: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.medicineName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 20),
                GlassTextField(
                  controller: _roomController,
                  label: 'Room Number',
                  icon: Icons.meeting_room,
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 16),
                InkWell(
                  onTap: _pickTime,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withOpacity(0.25)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.access_time, color: Colors.white.withOpacity(0.8)),
                        const SizedBox(width: 12),
                        Text(
                          _selectedTime == null
                              ? 'Select delivery time'
                              : 'Time: ${_selectedTime!.format(context)}',
                          style: const TextStyle(color: Colors.white),
                        ),
                        const Spacer(),
                        Icon(Icons.arrow_drop_down, color: Colors.white.withOpacity(0.8)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                GlassButton(
                  label: 'Assign Delivery',
                  isLoading: _isSubmitting,
                  onPressed: _submitAssignment,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}