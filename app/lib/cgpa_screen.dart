import 'dart:math';

import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'degree_data.dart';
import 'support_note.dart';

const gradePoints = {
  'A+': 4.00,
  'A': 3.75,
  'A−': 3.50,
  'B+': 3.25,
  'B': 3.00,
  'B−': 2.75,
  'C+': 2.50,
  'C': 2.25,
  'D': 2.00,
  'F': 0.00,
};

class CgpaScreen extends StatefulWidget {
  const CgpaScreen({super.key, required this.courses});

  final List<Course> courses;

  @override
  State<CgpaScreen> createState() => _CgpaScreenState();
}

class _CgpaScreenState extends State<CgpaScreen> {
  final formKey = GlobalKey<FormState>();
  final grades = <String, String>{};
  double completedCredits = 0;
  double currentCgpa = 0;
  String? result;

  void calculate() {
    final form = formKey.currentState!;
    if (!form.validate()) return;
    form.save();

    double credits = completedCredits;
    double points = currentCgpa * completedCredits;

    for (final course in widget.courses) {
      final grade = grades[course.code];
      if (grade == null) continue;
      credits += course.credits;
      points += course.credits * gradePoints[grade]!;
    }

    setState(() {
      if (grades.isEmpty) {
        result = 'Select a grade for at least one current course.';
      } else if (!points.isFinite || !credits.isFinite || credits <= 0) {
        result = 'Check the number of credits.';
      } else {
        result = 'Estimated CGPA: ${(points / credits).toStringAsFixed(2)}';
      }
    });
  }

  Widget numberField(
    String label,
    ValueChanged<double> onSaved, {
    double? maximum,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        initialValue: '0',
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label),
        onChanged: (_) => setState(() => result = null),
        validator: (text) {
          final value = double.tryParse(text?.trim() ?? '');
          if (value == null || !value.isFinite || value < 0) {
            return 'Enter a number of 0 or more.';
          }
          if (maximum != null && value > maximum) {
            return 'Enter $maximum or less.';
          }
          return null;
        },
        onSaved: (text) => onSaved(double.parse(text!.trim())),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const SupportNote(),
      appBar: AppBar(title: const Text('Estimated CGPA')),
      body: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Leave both at 0 if you have no previous grades.'),
            const SizedBox(height: 12),
            numberField(
              'Completed credits used in your CGPA',
              (value) => completedCredits = value,
            ),
            numberField(
              'Current CGPA',
              (value) => currentCgpa = value,
              maximum: gradePoints.values.reduce(max),
            ),
            const Text('Select the grades you want to include.'),
            const SizedBox(height: 8),
            for (final course in widget.courses)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(course.name),
                subtitle: Text('${course.code} · ${course.credits} credits'),
                trailing: DropdownButton<String>(
                  value: grades[course.code] ?? '',
                  items: [
                    const DropdownMenuItem(value: '', child: Text('Skip')),
                    for (final grade in gradePoints.keys)
                      DropdownMenuItem(value: grade, child: Text(grade)),
                  ],
                  onChanged: (grade) {
                    setState(() {
                      if (grade == '') {
                        grades.remove(course.code);
                      } else {
                        grades[course.code] = grade!;
                      }
                      result = null;
                    });
                  },
                ),
              ),
            if (widget.courses.isEmpty)
              const Text('No courses for this semester.'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: widget.courses.isEmpty ? null : calculate,
              child: const Text('Calculate'),
            ),
            if (result != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Semantics(
                  liveRegion: true,
                  child: SummaryCard(
                    icon: Icons.calculate_outlined,
                    title: result!,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
