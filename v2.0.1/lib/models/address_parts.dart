/// Preserve the printed suffix. Normalize only for comparison with BAG.
class AddressParts {
  const AddressParts(
    this.street,
    this.house,
    this.addition,
    this.floor,
    this.note,
  );
  final String street, house, addition, floor, note;

  static final _floor = RegExp(
    r'(?:,\s*|\s+)(\d{1,2}\s*(?:hoog|hg|e verdieping|de verdieping))(?=$|[,; ])',
    caseSensitive: false,
  );
  static final _house = RegExp(
    r'^([^,;]+)\s+(\d{1,5})([a-z]?(?:[-/]\s*[a-z0-9]+)?|hs)(?=$|[,; ])(.*)$',
    caseSensitive: false,
  );
  static final _extra = RegExp(
    r'^(hs|huis|bg|begane grond|[-/]\s*[a-z0-9]+|[a-z])(?=$|[,; ])',
    caseSensitive: false,
  );
  static String _trim(String value) =>
      value.replaceFirst(RegExp(r'^[,;\s]+'), '').trim();

  static AddressParts? parse(String value) {
    final level = _floor.firstMatch(value);
    final withoutLevel = level == null
        ? value
        : value.replaceRange(level.start, level.end, '');
    // The last house token wins, so "Wold 20 62" keeps 20 in the street.
    final split = _house.firstMatch(withoutLevel);
    if (split == null) return null;
    final tail = _trim(split[4]!);
    final extra = _extra.firstMatch(tail);
    final addition = '${split[3]}${extra?[1] ?? ''}';
    return AddressParts(
      split[1]!.trim(),
      split[2]!,
      addition,
      level?[1] ?? '',
      _trim(tail.substring(extra?.end ?? 0)),
    );
  }

  static String suffixKey(String value) {
    final key = value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (const {'hs', 'huis', 'bg', 'beganegrond'}.contains(key)) return 'h';
    return key.replaceFirst(
      RegExp(r'(?<=\d)(?:hg|hoog|e?verdieping|deverdieping)$'),
      '',
    );
  }

  static String legacySuffix(String note) {
    final text = note.trim();
    return RegExp(
          r'^(?:hs|huis|bg|begane grond|[a-z]|-?\d{1,2}\s*(?:hoog|hg|e|de|ste)?)$',
          caseSensitive: false,
        ).hasMatch(text)
        ? text
        : '';
  }
}
