const departments = ['SWE', 'CSE', 'EEE', 'ME', 'CEE', 'CEP', 'IPE'];

const semesters = [
  'Year 1, semester 1',
  'Year 1, semester 2',
  'Year 2, semester 1',
  'Year 2, semester 2',
  'Year 3, semester 1',
  'Year 3, semester 2',
  'Year 4, semester 1',
  'Year 4, semester 2',
];

const weekdays = [
  'Sunday',
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
];

const updateKinds = {
  'class': 'Class',
  'weekly': 'Weekly class',
  'assignment': 'Assignment',
  'exam': 'Exam',
  'resource': 'Resource',
};

const resourceSections = {
  'teacher': "Teacher's resources",
  'notes': 'Student notes',
};

bool validSession(String? text) {
  if (text == null || text.length != 7) return false;
  final match = RegExp(r'^([0-9]{4})-([0-9]{2})$').firstMatch(text);
  if (match == null) return false;
  return (int.parse(match[1]!) + 1) % 100 == int.parse(match[2]!);
}

class Course {
  const Course(this.code, this.name, this.credits);

  final String code;
  final String name;
  final double credits;
}
