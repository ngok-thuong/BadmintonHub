// Area (district) codes → display names. The backend stores free-form `area_code` (clubs, player areas) and
// `district_code` (venues) strings; the codes in use follow `<city>_<district>` (seed_canon.py, onboarding picker):
// hcm_q7, hcm_tan_binh, hcm_phu_nhuan … Names are place names (reference data, same in every locale).
//
// Use [areaName] wherever a code is shown; never print the raw code.

/// Known codes, in picker order (HCMC first, then Hà Nội).
const Map<String, String> kAreaNames = {
  'hcm_q1': 'Quận 1',
  'hcm_q3': 'Quận 3',
  'hcm_q4': 'Quận 4',
  'hcm_q5': 'Quận 5',
  'hcm_q6': 'Quận 6',
  'hcm_q7': 'Quận 7',
  'hcm_q8': 'Quận 8',
  'hcm_q10': 'Quận 10',
  'hcm_q11': 'Quận 11',
  'hcm_q12': 'Quận 12',
  'hcm_binh_thanh': 'Bình Thạnh',
  'hcm_phu_nhuan': 'Phú Nhuận',
  'hcm_tan_binh': 'Tân Bình',
  'hcm_tan_phu': 'Tân Phú',
  'hcm_go_vap': 'Gò Vấp',
  'hcm_binh_tan': 'Bình Tân',
  'hcm_thu_duc': 'Thủ Đức',
  'hcm_binh_chanh': 'Bình Chánh',
  'hcm_nha_be': 'Nhà Bè',
  'hcm_hoc_mon': 'Hóc Môn',
  'hcm_cu_chi': 'Củ Chi',
  'hcm_can_gio': 'Cần Giờ',
  'hn_ba_dinh': 'Ba Đình',
  'hn_hoan_kiem': 'Hoàn Kiếm',
  'hn_dong_da': 'Đống Đa',
  'hn_hai_ba_trung': 'Hai Bà Trưng',
  'hn_cau_giay': 'Cầu Giấy',
  'hn_thanh_xuan': 'Thanh Xuân',
  'hn_tay_ho': 'Tây Hồ',
  'hn_long_bien': 'Long Biên',
  'hn_hoang_mai': 'Hoàng Mai',
  'hn_ha_dong': 'Hà Đông',
  'hn_nam_tu_liem': 'Nam Từ Liêm',
  'hn_bac_tu_liem': 'Bắc Từ Liêm',
};

final _numbered = RegExp(r'^[a-z]+_q(\d{1,2})$');

/// Display name for an area / district code (`hcm_q7` → "Quận 7"). Unknown numbered districts
/// (`<city>_q<n>`) still read "Quận n"; any other unknown or empty code → null (callers hide it, never show the code).
String? areaName(String? code) {
  if (code == null) return null;
  final c = code.trim().toLowerCase();
  if (c.isEmpty) return null;
  final known = kAreaNames[c];
  if (known != null) return known;
  final m = _numbered.firstMatch(c);
  return m == null ? null : 'Quận ${int.parse(m.group(1)!)}';
}

/// Reverse lookup for pickers that list names (`Quận 7` → `hcm_q7`); null when the name is not in [kAreaNames].
String? areaCodeOf(String name) {
  for (final e in kAreaNames.entries) {
    if (e.value == name) return e.key;
  }
  return null;
}
