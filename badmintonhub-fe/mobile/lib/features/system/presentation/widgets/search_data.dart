// Mock search index (docs/design/CANON.md) + Vietnamese-aware matching used by SearchScreen.
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import 'package:badminton_hub/l10n/l10n.dart';

enum SearchType { all, venue, session, player, club }

extension SearchTypeInfo on SearchType {
  String chip(AppLocalizations l) => switch (this) {
        SearchType.all => l.commonAll,
        SearchType.venue => l.searchTypeVenue,
        SearchType.session => l.searchTypeSession,
        SearchType.player => l.searchTypePlayer,
        SearchType.club => l.searchTypeClub,
      };
  IconData get icon => switch (this) {
        SearchType.all => Symbols.filter_list_rounded,
        SearchType.venue => Symbols.stadium_rounded,
        SearchType.session => Symbols.local_fire_department_rounded,
        SearchType.player => Symbols.person_rounded,
        SearchType.club => Symbols.groups_rounded,
      };
}

class SearchGroupInfo {
  const SearchGroupInfo(this.type, this.icon, this.route, {this.tab = false});
  final SearchType type;
  final String route;
  final IconData icon;

  String title(AppLocalizations l) => switch (type) {
        SearchType.venue => l.searchGroupVenue,
        SearchType.session => l.searchGroupSession,
        SearchType.player => l.searchTypePlayer,
        SearchType.club => l.searchGroupClub,
        SearchType.all => l.commonAll,
      };

  String linkLabel(AppLocalizations l) => switch (type) {
        SearchType.venue => l.navExplore,
        SearchType.session => l.navSchedule,
        SearchType.player => l.searchLinkLeaderboard,
        SearchType.club => l.searchLinkFindClub,
        SearchType.all => l.commonAll,
      };

  /// Route is a bottom-nav tab (use `go`).
  final bool tab;
}

const searchGroups = [
  SearchGroupInfo(SearchType.venue, Symbols.stadium_rounded, '/explore', tab: true),
  SearchGroupInfo(SearchType.session, Symbols.local_fire_department_rounded, '/sessions', tab: true),
  SearchGroupInfo(SearchType.player, Symbols.group_rounded, '/clubs/smashers-q7/leaderboard', tab: true),
  SearchGroupInfo(SearchType.club, Symbols.diversity_3_rounded, '/discover/clubs'),
];

class SearchHit {
  const SearchHit({
    required this.type,
    required this.name,
    required this.sub,
    this.route,
    this.ab = '',
    this.code = '',
    this.tier = '',
    this.km = '',
    this.courts = 0,
    this.price = 0,
    this.rating = '',
    this.reviews = 0,
    this.free = false,
    this.when = '',
    this.registered = 0,
    this.capacity = 8,
    this.fee = '',
    this.extra = '',
    this.elo = '',
    this.tint = 0,
    this.me = false,
    this.online = false,
    this.tag = '',
    this.mine = false,
  });
  final SearchType type;
  final String name, sub, ab, code, tier, km, rating, when, fee, extra, elo, tag;
  final String? route;
  final int courts, price, reviews, registered, capacity, tint;
  final bool free, me, online, mine;

  int get left => capacity - registered;
}

const searchIndex = <SearchHit>[
  SearchHit(type: SearchType.venue, name: 'Sân Cầu Lông Tân Phong', sub: '12 Nguyễn Thị Thập, Q7', km: '1,2 km', courts: 6, price: 90000, rating: '4,7', reviews: 312, free: true, route: '/venues/tan-phong'),
  SearchHit(type: SearchType.venue, name: 'Sân Thần Sơn', sub: '5 Trường Sơn, Tân Bình', km: '9,8 km', courts: 8, price: 100000, rating: '4,5', reviews: 540, route: '/venues/than-son'),
  SearchHit(type: SearchType.venue, name: 'Nhà thi đấu Rạch Miễu', sub: '1 Hoa Phượng, Phú Nhuận', km: '7,1 km', courts: 10, price: 110000, rating: '4,6', reviews: 288, route: '/venues/rach-mieu'),
  SearchHit(type: SearchType.venue, name: 'Sân Kỳ Hòa', sub: '824 Sư Vạn Hạnh, Q10', km: '6,4 km', courts: 5, price: 80000, rating: '4,3', reviews: 190, route: '/venues/ky-hoa'),
  SearchHit(type: SearchType.session, name: 'Giao lưu thường kỳ Thứ 5', sub: 'Sân Tân Phong · sân 3 & 4 · Q7', when: 'Tối nay · 19:30 – 21:30', registered: 7, fee: '65.000 ₫', extra: 'Elo 1.250 – 1.650', route: '/s/8QXK2M'),
  SearchHit(type: SearchType.session, name: 'Buổi sáng Thứ 7', sub: 'Sân Tân Phong · sân 1 & 2 · Q7', when: 'Thứ 7 22/11 · 07:00 – 09:00', registered: 3, fee: 'chia theo check-in', extra: 'Mã R4TW7N', code: 'R4TW7N', route: '/s/R4TW7N'),
  SearchHit(type: SearchType.player, name: 'Hải Nam', ab: 'HN', tint: 1, elo: '1.548', tier: 'Bạch Kim III', sub: 'Smashers Q7 · Tân Bình', online: true, route: '/players/HN'),
  SearchHit(type: SearchType.player, name: 'Minh Hoàng', ab: 'MH', tint: 0, elo: '1.612', tier: 'Bạch Kim II', sub: 'Chủ nhiệm · sân Tân Phong', route: '/players/MH'),
  SearchHit(type: SearchType.player, name: 'Bích Phương', ab: 'BP', tint: 2, elo: '1.486', tier: 'Vàng I', sub: 'Ban chuyên môn · Smashers Q7', route: '/players/BP'),
  SearchHit(type: SearchType.player, name: 'Tuấn Kiệt', ab: 'TK', elo: '1.420', tier: 'Vàng II', sub: 'Bạn · Ban chuyên môn', me: true, route: '/me'),
  SearchHit(type: SearchType.player, name: 'Lan Ngọc', ab: 'LN', tint: 3, elo: '1.395', tier: 'Vàng II', sub: 'Thủ quỹ · Smashers Q7', route: '/players/LN'),
  SearchHit(type: SearchType.player, name: 'Minh Quân', ab: 'MQ', tint: 4, elo: '1.372', tier: 'Vàng II', sub: 'Thành viên · Smashers Q7', route: '/players/MQ'),
  SearchHit(type: SearchType.player, name: 'Văn Đức', ab: 'VĐ', tint: 5, elo: '1.338', tier: 'Vàng III', sub: 'Thành viên · Smashers Q7', route: '/players/VD'),
  SearchHit(type: SearchType.player, name: 'Lê Quốc Anh', ab: 'QA', tint: 3, elo: '1.240', tier: 'Bạc I', sub: 'Thành viên · Smashers Q7', route: '/players/QA'),
  SearchHit(type: SearchType.club, name: 'CLB Smashers Q7', ab: 'SQ7', sub: '24 thành viên · T3 · T5 · T7 · CN · Sân Tân Phong', tag: 'CLB của bạn', mine: true, route: '/clubs/smashers-q7'),
  SearchHit(type: SearchType.club, name: 'Cầu Lông Sáng Phú Mỹ Hưng', ab: 'PMH', sub: '12 thành viên · T2 · T4 · T6 06:00 · Sân Kỳ Hòa', tag: 'Chủ nhiệm', code: 'PMH6AM', route: '/c/PMH6AM'),
  SearchHit(type: SearchType.club, name: 'Hội Cầu Lông IT SG', ab: 'IT', sub: '18 thành viên · Thứ 7 08:00 · Chủ nhiệm Đức Thịnh', tag: 'Đã tham gia', route: '/clubs'),
  SearchHit(type: SearchType.club, name: 'CLB Rạch Miễu Weekend', ab: 'RM', sub: '36 thành viên · chế độ Duyệt', tag: 'Chờ duyệt', code: 'RMWKND', route: '/c/RMWKND'),
  SearchHit(type: SearchType.club, name: 'Badminton Thủ Đức Club', ab: 'TĐ', sub: '42 thành viên · chế độ Mở', tag: 'Mở', code: 'TDCLUB', route: '/c/TDCLUB'),
  SearchHit(type: SearchType.club, name: 'Cầu Lông Nữ Q3', ab: 'NQ3', sub: '20 thành viên · chế độ Duyệt', tag: 'Duyệt', code: 'NUQ3HK', route: '/c/NUQ3HK'),
  SearchHit(type: SearchType.club, name: 'Kèo Trưa Văn Phòng Q1', ab: 'VP', sub: '28 thành viên · chế độ Mở', tag: 'Mở', code: 'VPTRUA', route: '/c/VPTRUA'),
];

const searchRecentDefault = ['Sân Kỳ Hòa', 'Hải Nam', 'Smashers Q7', 'Q7SMSH'];

// ── Matching: case/diacritic-insensitive unless the query itself has diacritics; index-preserving (1 char → 1 char).
const _groups = {
  'a': 'àáạảãâầấậẩẫăằắặẳẵ',
  'e': 'èéẹẻẽêềếệểễ',
  'i': 'ìíịỉĩ',
  'o': 'òóọỏõôồốộổỗơờớợởỡ',
  'u': 'ùúụủũưừứựửữ',
  'y': 'ỳýỵỷỹ',
  'd': 'đ',
};
final Map<String, String> _fold = {
  for (final e in _groups.entries)
    for (final c in e.value.split('')) c: e.key,
};

String foldVi(String s) => s.toLowerCase().split('').map((c) => _fold[c] ?? c).join();

/// Index of [q] in [text] (UTF-16 index; Vietnamese precomposed chars are single code units), or -1.
int searchFind(String text, String q) {
  if (q.isEmpty) return -1;
  final strict = foldVi(q) != q.toLowerCase();
  return strict ? text.toLowerCase().indexOf(q.toLowerCase()) : foldVi(text).indexOf(foldVi(q));
}

bool searchMatches(SearchHit h, String q) => [h.name, h.sub, h.ab, h.code, h.tier].any((f) => searchFind(f, q) >= 0);

/// Text with the first match of [q] marked (court-50 bg, court-600 bold).
/// `mark.hl` spans for embedding a highlighted fragment inside a larger Text.rich.
List<TextSpan> highlightSpans(String text, String query) {
  final i = searchFind(text, query);
  if (i < 0) return [TextSpan(text: text)];
  final end = (i + query.length).clamp(0, text.length);
  return [
    TextSpan(text: text.substring(0, i)),
    TextSpan(text: text.substring(i, end), style: const TextStyle(backgroundColor: AppColors.court100, color: AppColors.court600, fontWeight: FontWeight.w800)),
    TextSpan(text: text.substring(end)),
  ];
}

class HighlightText extends StatelessWidget {
  const HighlightText(this.text, this.query, {super.key, required this.style, this.maxLines = 1});
  final String text, query;
  final TextStyle style;
  final int maxLines;
  @override
  Widget build(BuildContext context) {
    final i = searchFind(text, query);
    if (i < 0) return Text(text, style: style, maxLines: maxLines, overflow: TextOverflow.ellipsis);
    final end = (i + query.length).clamp(0, text.length);
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: text.substring(0, i)),
        TextSpan(text: text.substring(i, end), style: TextStyle(backgroundColor: AppColors.court100, color: AppColors.court600, fontWeight: FontWeight.w800)),
        TextSpan(text: text.substring(end)),
      ]),
      style: style,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
    );
  }
}
