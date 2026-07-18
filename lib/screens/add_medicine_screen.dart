import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../theme/glass_theme.dart';

class AddMedicineScreen extends StatefulWidget {
  final String? medicineId;
  final String? existingName;
  final int? existingStock;

  const AddMedicineScreen({
    super.key,
    this.medicineId,
    this.existingName,
    this.existingStock,
  });

  bool get isEditMode => medicineId != null;

  @override
  State<AddMedicineScreen> createState() => _AddMedicineScreenState();
}

class _AddMedicineScreenState extends State<AddMedicineScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _stockController;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existingName ?? '');
    _stockController = TextEditingController(
      text: widget.existingStock != null ? widget.existingStock.toString() : '',
    );
  }

  Future<void> _saveMedicine() async {
    if (_nameController.text.isEmpty || _stockController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all fields')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      if (widget.isEditMode) {
        // Update existing medicine
        await FirebaseFirestore.instance
            .collection('medicines')
            .doc(widget.medicineId)
            .update({
          'name': _nameController.text.trim(),
          'stock': int.parse(_stockController.text.trim()),
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Medicine updated!')),
          );
          Navigator.pop(context);
        }
      } else {
        // Add new medicine
        await FirebaseFirestore.instance.collection('medicines').add({
          'name': _nameController.text.trim(),
          'stock': int.parse(_stockController.text.trim()),
          'createdAt': Timestamp.now(),
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Medicine added to Firebase!')),
          );
          Navigator.pop(context);
        }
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
        appBar: GlassAppBar(title: widget.isEditMode ? 'Edit Medicine' : 'Add Medicine'),
        body: Padding(
          padding: const EdgeInsets.all(20.0),
          child: GlassCard(
            margin: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GlassTextField(
                  controller: _nameController,
                  label: 'Medicine Name',
                  icon: Icons.medication,
                ),
                const SizedBox(height: 16),
                GlassTextField(
                  controller: _stockController,
                  label: 'Stock Quantity',
                  icon: Icons.inventory,
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 24),
                GlassButton(
                  label: widget.isEditMode ? 'Update' : 'Save',
                  icon: widget.isEditMode ? Icons.edit : Icons.cloud_upload,
                  isLoading: _isSubmitting,
                  onPressed: _saveMedicine,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}