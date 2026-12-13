Map<String, dynamic> convertKeysToStrings(Map<dynamic, dynamic> json) {
  return json.map((key, value) => MapEntry(key.toString(), value));
}
