import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../data/visit_database.dart';
import '../models/visit.dart';

class LogVisitScreen extends StatefulWidget {
  const LogVisitScreen({super.key, required this.database});

  final VisitDatabase database;

  @override
  State<LogVisitScreen> createState() => _LogVisitScreenState();
}

class _LogVisitScreenState extends State<LogVisitScreen> {
  final _formKey = GlobalKey<FormState>();
  final _shopNameController = TextEditingController();
  final _noteController = TextEditingController();
  VisitOutcome _outcome = VisitOutcome.sale;
  bool _saving = false;

  @override
  void dispose() {
    _shopNameController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final visit = Visit(
        id: const Uuid().v4(),
        shopName: _shopNameController.text.trim(),
        outcome: _outcome,
        note: _noteController.text.trim(),
        createdAt: DateTime.now(),
      );
      await widget.database.insert(visit);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Visit could not be saved: $error')),
      );
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Log a visit')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Shop details',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Your visit is saved on this phone before it syncs.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _shopNameController,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Shop name',
                  hintText: 'e.g. Green Corner Store',
                  prefixIcon: Icon(Icons.storefront_outlined),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a shop name'
                    : null,
              ),
              const SizedBox(height: 18),
              DropdownButtonFormField<VisitOutcome>(
                initialValue: _outcome,
                decoration: const InputDecoration(
                  labelText: 'Outcome',
                  prefixIcon: Icon(Icons.fact_check_outlined),
                ),
                items: VisitOutcome.values
                    .map(
                      (outcome) => DropdownMenuItem(
                        value: outcome,
                        child: Text(_outcomeLabel(outcome)),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _outcome = value);
                },
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _noteController,
                minLines: 3,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Note',
                  hintText: 'Add a useful detail for your next visit',
                  alignLabelWithHint: true,
                  prefixIcon: Icon(Icons.notes_outlined),
                ),
              ),
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(_saving ? 'Saving…' : 'Save visit'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _outcomeLabel(VisitOutcome outcome) => switch (outcome) {
  VisitOutcome.sale => 'Sale made',
  VisitOutcome.followUp => 'Follow-up needed',
  VisitOutcome.noSale => 'No sale',
};
