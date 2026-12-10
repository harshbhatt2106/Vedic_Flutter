/// The marital-status enum, exactly as Web's CompleteProfilePage.tsx defines
/// it (10 values) — values are what the API stores/filters on; labels are
/// what the Web UI displays (only "Single" differs from its own value).
const List<String> kMaritalStatusOptions = [
  'Never Married',
  'Divorced',
  'Widowed',
  'Awaiting Divorce',
  'Single',
  'Married',
  'Mithijibh',
  'Engagement',
  'Loka',
  'Savapachna',
];

const Map<String, String> kMaritalStatusLabels = {
  'Single': 'Single / Never Got Married',
};
