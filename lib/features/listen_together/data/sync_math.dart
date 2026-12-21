/// One ping: when it left, the host's clock when it answered, when it came
/// back, all in milliseconds.
typedef PingSample = ({int sent, int host, int received});

/// What to add to this phone's clock to get the host's, from the ping with the
/// shortest round trip (its answer is the least delayed). Null with no pings.
double? bestOffset(List<PingSample> samples) {
  if (samples.isEmpty) return null;
  final best = samples.reduce(
    (a, b) => b.received - b.sent < a.received - a.sent ? b : a,
  );
  return best.host - (best.sent + best.received) / 2;
}

/// Where the host's song is at [hostNow], from a state sent at [at].
int expectedPosition({
  required int position,
  required int at,
  required bool playing,
  required int hostNow,
}) => playing ? position + (hostNow - at) : position;

enum DriftFix { none, slower, faster, seek }

/// What to do about [drift] in milliseconds (positive: this phone is ahead).
DriftFix fixFor(int drift) {
  if (drift.abs() > 300) return DriftFix.seek;
  if (drift.abs() > 40) return drift > 0 ? DriftFix.slower : DriftFix.faster;
  return DriftFix.none;
}

/// The byte range a `Range` header asks for. Null: no usable header, send it
/// all. A start of -1: the range lies outside the file (answer 416).
// shortcut: one range only; a multi-range request gets the whole file.
({int start, int end})? parseRange(String? header, int length) {
  final match = RegExp(r'^bytes=(\d*)-(\d*)$').firstMatch(header?.trim() ?? '');
  if (match == null) return null;
  final (from, to) = (match.group(1)!, match.group(2)!);
  if (from.isEmpty && to.isEmpty) return null;
  int start, end;
  if (from.isEmpty) {
    // The last N bytes.
    final n = int.parse(to);
    if (n == 0) return (start: -1, end: -1);
    start = length - n < 0 ? 0 : length - n;
    end = length - 1;
  } else {
    start = int.parse(from);
    end = to.isEmpty ? length - 1 : int.parse(to);
    if (end >= length) end = length - 1;
    if (start >= length || start > end) return (start: -1, end: -1);
  }
  return (start: start, end: end);
}
