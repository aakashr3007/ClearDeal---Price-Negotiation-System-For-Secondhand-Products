class StringUtils {
  static String getFirstChar(String? text, {String defaultValue = '?'}) {
    if (text == null || text.isEmpty) {
      return defaultValue;
    }
    return text[0].toUpperCase();
  }

  static String safeString(dynamic value, {String defaultValue = ''}) {
    if (value == null) return defaultValue;
    return value.toString();
  }

  static bool isNullOrEmpty(String? text) {
    return text == null || text.isEmpty;
  }

  static String getInitials(String? name, {int limit = 2}) {
    if (isNullOrEmpty(name)) return '?';
    
    List<String> words = name!.split(' ');
    String initials = '';
    
    for (var i = 0; i < words.length && i < limit; i++) {
      if (words[i].isNotEmpty) {
        initials += words[i][0].toUpperCase();
      }
    }
    
    return initials.isEmpty ? '?' : initials;
  }
}