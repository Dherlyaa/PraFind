import 'report_model.dart';

class ReportMatch {
  final ReportModel report;
  final int score;
  final List<String> reasons;

  const ReportMatch({
    required this.report,
    required this.score,
    required this.reasons,
  });
}

class ReportMatcher {
  static const _ignoredWords = {
    'dan',
    'yang',
    'dengan',
    'untuk',
    'dari',
    'pada',
    'atau',
    'barang',
    'saya',
    'warna',
    'hilang',
    'ditemukan',
    'gedung',
    'lantai',
    'ruang',
    'area',
  };

  static List<ReportMatch> findMatches({
    required ReportModel target,
    required Iterable<ReportModel> candidates,
    int limit = 3,
  }) {
    final targetType = target.type.trim().toUpperCase();
    if (!target.isActive || (targetType != 'LOST' && targetType != 'FOUND')) {
      return const [];
    }

    final oppositeType = targetType == 'LOST' ? 'FOUND' : 'LOST';
    final targetTitleTokens = _tokens(target.title);
    final targetDescriptionTokens = _tokens(target.description);
    final targetLocationTokens = _tokens(target.location);
    final targetCategory = _normalize(target.category);
    final targetLocation = _normalize(target.location);
    final matches = <ReportMatch>[];

    for (final candidate in candidates) {
      if (candidate.id == target.id ||
          !candidate.isActive ||
          candidate.type.trim().toUpperCase() != oppositeType) {
        continue;
      }

      var score = 0;
      final reasons = <String>[];
      if (_normalize(candidate.category) == targetCategory &&
          targetCategory.isNotEmpty) {
        score += 3;
        reasons.add('Kategori sama');
      }

      final titleOverlap =
          targetTitleTokens.intersection(_tokens(candidate.title));
      if (titleOverlap.isNotEmpty) {
        score += titleOverlap.length.clamp(1, 2).toInt() * 3;
        reasons.add('Nama barang mirip');
      }

      final descriptionOverlap =
          targetDescriptionTokens.intersection(_tokens(candidate.description));
      if (descriptionOverlap.isNotEmpty) {
        score += descriptionOverlap.length.clamp(1, 2).toInt() * 2;
        reasons.add('Ciri-ciri mirip');
      }

      final candidateLocation = _normalize(candidate.location);
      final locationOverlap =
          targetLocationTokens.intersection(_tokens(candidate.location));
      if (targetLocation.isNotEmpty && candidateLocation == targetLocation) {
        score += 2;
        reasons.add('Lokasi sama');
      } else if (locationOverlap.isNotEmpty) {
        score += 1;
        reasons.add('Lokasi serupa');
      }

      // Category and location alone are too broad to call two items a match.
      // Require at least one shared item-detail token and a minimum score.
      final hasItemSimilarity =
          titleOverlap.isNotEmpty || descriptionOverlap.length >= 2;
      if (hasItemSimilarity && score >= 3) {
        matches.add(ReportMatch(
          report: candidate,
          score: score,
          reasons: reasons,
        ));
      }
    }

    matches.sort((a, b) {
      final scoreComparison = b.score.compareTo(a.score);
      if (scoreComparison != 0) return scoreComparison;
      return b.report.createdAt.compareTo(a.report.createdAt);
    });
    return matches.take(limit).toList();
  }

  static Set<String> _tokens(String value) => _normalize(value)
      .split(' ')
      .where((token) => token.length > 1 && !_ignoredWords.contains(token))
      .toSet();

  static String _normalize(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}
