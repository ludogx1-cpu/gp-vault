const List<String> _months = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// A date the way it is written in the UK, such as "28 December 2026".
String friendlyDate(DateTime date) => '${date.day} ${_months[date.month - 1]} ${date.year}';
