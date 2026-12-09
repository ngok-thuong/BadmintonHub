// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppLocalizationsVi extends AppLocalizations {
  AppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get commonCancel => 'Huỷ';

  @override
  String get commonClose => 'Đóng';

  @override
  String get commonSave => 'Lưu';

  @override
  String get commonContinue => 'Tiếp tục';

  @override
  String get commonConfirm => 'Xác nhận';

  @override
  String get commonBack => 'Quay lại';

  @override
  String get commonRetry => 'Thử lại';

  @override
  String get commonDone => 'Xong';

  @override
  String get commonSkip => 'Bỏ qua';

  @override
  String get commonDelete => 'Xoá';

  @override
  String get commonAdd => 'Thêm';

  @override
  String get commonMore => 'Thêm';

  @override
  String get commonShare => 'Chia sẻ';

  @override
  String get commonAll => 'Tất cả';

  @override
  String get commonApprove => 'Duyệt';

  @override
  String get commonReject => 'Từ chối';

  @override
  String get commonApply => 'Áp dụng';

  @override
  String get commonSearch => 'Tìm kiếm';

  @override
  String get commonCopy => 'Sao chép';

  @override
  String get commonToday => 'Hôm nay';

  @override
  String get commonOptions => 'Tuỳ chọn';

  @override
  String get commonOther => 'Khác';

  @override
  String get commonOpen => 'Mở';

  @override
  String get commonNotifications => 'Thông báo';

  @override
  String get commonMembers => 'Thành viên';

  @override
  String get commonPendingApproval => 'Chờ duyệt';

  @override
  String get commonFeature => 'Tính năng';

  @override
  String commonComingSoon(String feature) {
    return '$feature sẽ có ở bản sau';
  }

  @override
  String get navHome => 'Trang chủ';

  @override
  String get navSchedule => 'Lịch đấu';

  @override
  String get navExplore => 'Khám phá';

  @override
  String get navClub => 'CLB';

  @override
  String get navProfile => 'Cá nhân';

  @override
  String get clubTabOverview => 'Tổng quan';

  @override
  String get clubTabFeed => 'Bảng tin';

  @override
  String get clubTabFund => 'Quỹ';

  @override
  String get clubTabRanking => 'Xếp hạng';

  @override
  String get clubTabMembers => 'Thành viên';

  @override
  String get authOr => 'hoặc';

  @override
  String get authLoginSuccess => 'Đăng nhập thành công';

  @override
  String get loginWelcomeBack => 'Chào mừng trở lại';

  @override
  String get loginSubtitle => 'Đăng nhập để vào sân cùng CLB của bạn';

  @override
  String get loginPhoneLabel => 'SỐ ĐIỆN THOẠI DI ĐỘNG';

  @override
  String get loginPhoneSemantics => 'Số điện thoại';

  @override
  String get loginPhoneHelper => 'Nhập 9 số sau +84, bỏ số 0 ở đầu';

  @override
  String get loginGetOtp => 'Nhận mã OTP';

  @override
  String get loginTermsPrefix => 'Bằng việc tiếp tục, bạn đồng ý với ';

  @override
  String get loginTerms => 'Điều khoản sử dụng';

  @override
  String get loginTermsAnd => ' và ';

  @override
  String get loginPrivacy => 'Chính sách quyền riêng tư';

  @override
  String get loginTermsSuffix => ' của SmashClub.';

  @override
  String get loginHeroTagline => 'Lên kèo, ghép cặp, ghi điểm, quản lý quỹ CLB';

  @override
  String get otpClipboardNoCode => 'Bộ nhớ tạm không có mã 6 số';

  @override
  String get otpClipboardError => 'Không đọc được bộ nhớ tạm, hãy dán vào ô mã';

  @override
  String get otpCodeChip => 'Mã gồm 6 số';

  @override
  String get otpHeading => 'Nhập mã xác thực';

  @override
  String get otpSentTo => 'Đã gửi tới ';

  @override
  String get otpChangeNumber => 'Đổi số';

  @override
  String otpBoxesSemantics(int count) {
    return 'Mã OTP, đã nhập $count trên 6 số';
  }

  @override
  String get otpCanResendPrefix => 'Bạn có thể ';

  @override
  String get otpCanResendLink => 'gửi lại mã';

  @override
  String get otpCanResendSuffix => ' ngay';

  @override
  String get otpResendIn => 'Gửi lại mã sau ';

  @override
  String get otpResend => 'Gửi lại';

  @override
  String get otpResentSms => 'Đã gửi lại mã qua SMS';

  @override
  String get otpSentZalo => 'Đã gửi mã qua Zalo OTP';

  @override
  String get otpDemoTooltip => 'Bấm để điền nhanh';

  @override
  String get otpDemoPrefix => 'Demo: mã ';

  @override
  String get otpSecurityTitle => 'Bảo mật tài khoản SmashClub';

  @override
  String get otpSecurityBody => 'Mã có hiệu lực trong 5 phút. Không chia sẻ mã cho bất kỳ ai, kể cả Ban quản trị CLB.';

  @override
  String get otpKicker => 'Bước 1/3 · Xác thực';

  @override
  String get otpTitle => 'Nhập mã OTP';

  @override
  String get otpResendZalo => 'Gửi lại qua Zalo';

  @override
  String get otpPasteCode => 'Dán mã';

  @override
  String get otpPasteKeyHint => 'DÁN';

  @override
  String get otpVerified => 'Đã xác thực';

  @override
  String get otpVerifiedNext => 'Tiếp tục bước 2/3 · Hồ sơ chơi cầu';

  @override
  String onboardingStepOf(int step, int total) {
    return 'Bước $step trên $total';
  }

  @override
  String onboardingContinueWith(String provider) {
    return 'Tiếp tục với $provider';
  }

  @override
  String get joinClubOnboardingInvalidCode => 'Mã chỉ gồm chữ in hoa và số, không có O, I, 0, 1';

  @override
  String get joinClubOnboardingLastStep => 'Bước cuối cùng';

  @override
  String get joinClubOnboardingHeading => 'Tham gia một CLB';

  @override
  String get joinClubOnboardingIntro => 'Chơi cùng nhóm cố định để được ghép cặp, chia tiền sân minh bạch và leo bảng Elo.';

  @override
  String get joinClubOnboardingScanTitle => 'Quét QR / nhập mã mời';

  @override
  String get joinClubOnboardingScanBody => 'Nhận mã 6 ký tự từ Chủ nhiệm hoặc quét mã dán tại sân';

  @override
  String get joinClubOnboardingExamplePrefix => 'Ví dụ: ';

  @override
  String get joinClubOnboardingExampleSuffix => ' · tự mở trang CLB khi đủ 6 ký tự';

  @override
  String get joinClubOnboardingOpenCamera => 'Mở camera quét QR';

  @override
  String get joinClubOnboardingSuggested => 'Gợi ý CLB cho bạn';

  @override
  String get joinClubOnboardingSuggestedSub => 'TP.HCM · CLB đang mở cửa đón thành viên';

  @override
  String get joinClubOnboardingCreateTitle => 'Tạo CLB mới';

  @override
  String get joinClubOnboardingCreateBody => 'Làm Chủ nhiệm, tự xếp lịch sân và mời bạn bè';

  @override
  String get joinClubOnboardingKicker => 'Bước 3/3 · Gia nhập CLB';

  @override
  String get joinClubOnboardingTitle => 'Vào sân cùng CLB';

  @override
  String get joinClubOnboardingFinish => 'Hoàn tất & vào Trang chủ';

  @override
  String get joinClubOnboardingFinishToast => 'Hoàn tất! Chào mừng bạn đến SmashClub';

  @override
  String get joinClubOnboardingLaterToast => 'Bạn có thể tham gia CLB sau ở tab CLB';

  @override
  String get joinClubOnboardingLater => 'Để sau, xem Trang chủ trước';

  @override
  String get joinClubOnboardingOpenBadge => 'MỞ';

  @override
  String get profileSetupHeading => 'Bạn chơi cầu thế nào?';

  @override
  String get profileSetupIntro => 'Giúp SmashClub ghép cặp cân sức và gợi ý kèo, sân hợp với bạn.';

  @override
  String get profileSetupLevelTitle => 'Trình độ tự đánh giá ';

  @override
  String get profileSetupPickOne => 'CHỌN 1 MỨC';

  @override
  String get profileSetupStartElo => 'Elo khởi điểm';

  @override
  String get profileSetupEloAdjustPrefix => 'Tự điều chỉnh sau ';

  @override
  String get profileSetupEloAdjustMatches => '5 trận xếp hạng';

  @override
  String get profileSetupEloAdjustSuffix => ' đầu tiên';

  @override
  String get profileSetupFormats => 'Nội dung thi đấu';

  @override
  String get profileSetupMultiSelect => 'Chọn nhiều';

  @override
  String get profileSetupHand => 'Tay thuận';

  @override
  String get profileSetupHandHint => 'Giúp xếp cặp đôi';

  @override
  String get profileSetupHandRight => 'Tay phải';

  @override
  String get profileSetupHandLeft => 'Tay trái';

  @override
  String get profileSetupAreas => 'Khu vực hay chơi';

  @override
  String get profileSetupOtherArea => 'Khu vực khác';

  @override
  String get profileSetupDistrictList => 'Danh sách quận/huyện';

  @override
  String get profileSetupSlots => 'Khung giờ rảnh';

  @override
  String get profileSetupSlotsHint => 'Gợi ý kèo đúng giờ';

  @override
  String get profileSetupKicker => 'Bước 2/3 · Hồ sơ';

  @override
  String get profileSetupTitle => 'Hồ sơ chơi cầu';

  @override
  String get splashYourElo => 'Elo của bạn';

  @override
  String splashCheckedIn(int registered, int capacity) {
    return '$registered/$capacity đã vào sân';
  }

  @override
  String splashTonightAt(String time) {
    return 'Tối nay · $time';
  }

  @override
  String get splashDragHint => 'Kéo để xoay · chạm đúp để smash';

  @override
  String get splashTagline => 'Lên kèo, ghép cặp, ghi điểm và quản lý quỹ CLB, gói gọn trong một app.';

  @override
  String get splashStart => 'Bắt đầu';

  @override
  String get billingUnitYear => 'năm';

  @override
  String get billingUnitMonth => 'tháng';

  @override
  String paywallLegalPro(String price, String unit) {
    return 'Sau đó $price/$unit, thanh toán qua Google Play. Huỷ bất cứ lúc nào.';
  }

  @override
  String paywallLegalFree(int limit) {
    return 'Gói Miễn phí giới hạn $limit thành viên.';
  }

  @override
  String paywallStayFreeToast(int limit) {
    return 'CLB vẫn ở gói Miễn phí (tối đa $limit thành viên)';
  }

  @override
  String paywallActivatedToast(int days) {
    return 'Đã kích hoạt CLB Pro · dùng thử $days ngày';
  }

  @override
  String get paywallCycleMonth => 'Theo tháng';

  @override
  String get paywallCycleYear => 'Theo năm';

  @override
  String get paywallYearDiscount => '-2 tháng';

  @override
  String get paywallTitle => 'Nâng cấp CLB';

  @override
  String paywallCtaTrial(int days) {
    return 'Dùng thử miễn phí $days ngày';
  }

  @override
  String get paywallCtaFree => 'Tiếp tục với gói Miễn phí';

  @override
  String get paywallRestoreNone => 'Không tìm thấy giao dịch trước đây trên tài khoản Google Play này';

  @override
  String get paywallRestore => 'Khôi phục giao dịch';

  @override
  String get paywallHeroTitle => 'Quản lý CLB chuyên nghiệp hơn với ';

  @override
  String paywallHeroMembersOnly(int members) {
    return '$members thành viên · chỉ ';
  }

  @override
  String get paywallPerHeadMonth => '/người/tháng';

  @override
  String get paywallFreeCurrent => 'Gói Miễn phí đang dùng';

  @override
  String paywallMemberLimitSuffix(int limit) {
    return '/$limit thành viên';
  }

  @override
  String paywallOverLimit(int over) {
    return 'Đã vượt mức $over người: thành viên mới không thể vào CLB cho tới khi nâng cấp.';
  }

  @override
  String get paywallRecommended => 'Khuyên dùng';

  @override
  String get paywallProPlan => 'Gói CLB Pro';

  @override
  String paywallProTrial(int days) {
    return 'Dùng thử $days ngày miễn phí';
  }

  @override
  String paywallPriceYearSub(String perMonth) {
    return '/năm · ~$perMonth/tháng';
  }

  @override
  String get paywallPriceMonthSub => '/tháng · trả theo tháng';

  @override
  String get paywallProFeatureMembers => 'Không giới hạn thành viên';

  @override
  String get paywallProFeatureFund => 'Quỹ & VietQR tự đối soát, duyệt chi nhiều cấp';

  @override
  String get paywallProFeatureTournament => 'Giải nội bộ, nhật ký kiểm toán, xuất Excel/PDF';

  @override
  String get paywallFreePlan => 'Miễn phí';

  @override
  String get paywallInUse => 'Đang dùng';

  @override
  String paywallFreeDesc(int limit) {
    return 'Tối đa $limit thành viên · lịch, điểm danh, ghi điểm, BXH cơ bản';
  }

  @override
  String get paywallForever => 'mãi mãi';

  @override
  String get paywallCompareTitle => 'So sánh chi tiết';

  @override
  String get paywallCompareFeature => 'TÍNH NĂNG';

  @override
  String get paywallCompareFree => 'MIỄN PHÍ';

  @override
  String get paywallSimulated => 'Mô phỏng';

  @override
  String paywallSheetProduct(String cycle) {
    return 'SmashClub Pro · $cycle';
  }

  @override
  String get paywallSheetYear => 'Năm';

  @override
  String get paywallSheetMonth => 'Tháng';

  @override
  String get paywallSheetTrial => 'Dùng thử miễn phí';

  @override
  String paywallSheetTrialValue(int days) {
    return '$days ngày · từ hôm nay';
  }

  @override
  String get paywallSheetThen => 'Sau đó';

  @override
  String paywallSheetThenValue(String price, String unit, String date) {
    return '$price/$unit từ $date';
  }

  @override
  String get paywallSheetPayment => 'Thanh toán';

  @override
  String get paywallSheetPlayBalance => 'Số dư Google Play';

  @override
  String paywallSheetDisclaimer(String date) {
    return 'Bạn sẽ không bị tính phí nếu huỷ trước $date. Quản lý trong Google Play › Thanh toán và gói thuê bao. Đây là màn mô phỏng trong prototype.';
  }

  @override
  String get paywallSheetProcessing => 'Đang xử lý…';

  @override
  String get paywallSheetSubscribe => 'Đăng ký';

  @override
  String get loginPhoneInvalid => 'Số điện thoại không hợp lệ. Vui lòng nhập số di động Việt Nam.';

  @override
  String authLinkVerifyToast(String phone) {
    return 'Xác thực $phone để liên kết tài khoản';
  }

  @override
  String get otpLinkHint => 'Email này đã thuộc tài khoản dùng số điện thoại trên. Nhập mã để liên kết và đăng nhập.';

  @override
  String get otpRequestNewCode => 'Yêu cầu mã mới';

  @override
  String otpAttemptsLeft(String message, int count) {
    return '$message (còn $count lần)';
  }

  @override
  String get profileSetupNameError => 'Vui lòng nhập họ và tên (2–50 ký tự)';

  @override
  String get profileSetupFullName => 'Họ và tên ';

  @override
  String get profileSetupNameHint => 'Ví dụ: Trần Tuấn Kiệt';

  @override
  String get profileSetupPickLevel => 'Chọn mức';

  @override
  String get clubCreateStepInfo => 'Thông tin';

  @override
  String get clubCreateStepVenue => 'Sân & lịch';

  @override
  String get clubCreateStepJoin => 'Gia nhập';

  @override
  String get clubCreateNameTooShort => 'Tên CLB cần ít nhất 3 ký tự';

  @override
  String get clubCreateDaysRequired => 'Chọn ít nhất 1 ngày chơi cố định';

  @override
  String clubCreateCreatedToast(String name) {
    return 'Đã tạo $name · bạn là Chủ nhiệm';
  }

  @override
  String clubCreateKicker(int step, String label) {
    return 'Bước $step/3 · $label';
  }

  @override
  String get clubCreateTitle => 'Tạo CLB mới';

  @override
  String get clubCreatePrevStep => 'Bước trước';

  @override
  String get clubCreateCreating => 'Đang tạo…';

  @override
  String get clubCreateSubmit => 'Tạo CLB';

  @override
  String get clubCreatePreview => 'XEM TRƯỚC';

  @override
  String get clubCreateNamePlaceholder => 'Tên CLB của bạn';

  @override
  String get clubCreateDescPlaceholder => 'Mô tả ngắn sẽ hiện ở đây';

  @override
  String get clubCreateYouOwner => 'Bạn: Chủ nhiệm';

  @override
  String get clubCreateOneMember => '1 thành viên';

  @override
  String get clubCreateNameLabel => 'Tên CLB';

  @override
  String get clubCreateNameHint => 'VD: Cầu Lông Sáng Phú Mỹ Hưng';

  @override
  String get clubCreateMonoLabel => 'Monogram & màu';

  @override
  String get clubCreateMonoHint => 'tối đa 3 ký tự';

  @override
  String get clubCreateDescLabel => 'Mô tả';

  @override
  String get clubCreateDescHint => 'Nhóm chơi sáng sớm, ưu tiên đánh đôi, vui là chính…';

  @override
  String get clubCreateAreaLabel => 'Khu vực';

  @override
  String get clubCreateHomeVenueLabel => 'Sân nhà';

  @override
  String get clubCreateHomeVenueHint => 'giữ sân cố định được giảm 10%';

  @override
  String clubCreateVenueMeta(String address, int courts, String rating) {
    return '$address · $courts sân · ★ $rating';
  }

  @override
  String get clubCreateScheduleLabel => 'Lịch cố định';

  @override
  String get clubCreateScheduleHintEmpty => 'Chọn ít nhất 1 ngày';

  @override
  String clubCreateScheduleHint(int count, String time) {
    return '$count buổi/tuần · $time';
  }

  @override
  String get clubCreateEloOpen => 'Khoảng Elo mở cho người ngoài';

  @override
  String get clubCreateEloUnlimited => 'Không giới hạn';

  @override
  String clubCreateYourElo(String elo) {
    return 'Elo của bạn $elo';
  }

  @override
  String get clubCreateModeOpenDesc => 'Ai có link, QR hoặc tìm thấy CLB đều vào ngay, không cần duyệt.';

  @override
  String get clubCreateModeApproveDesc =>
      'Người chơi gửi yêu cầu kèm lời nhắn. Chủ nhiệm hoặc người có quyền duyệt sẽ chấp nhận. Yêu cầu tự hết hạn sau 14 ngày.';

  @override
  String get clubCreateModeInvite => 'Chỉ mời';

  @override
  String get clubCreateModeInviteDesc => 'Không hiện trong tìm kiếm. Chỉ vào được bằng QR hoặc mã mời bạn chia sẻ.';

  @override
  String get clubCreateDefaultName => 'CLB mới';

  @override
  String get clubCreateJoinModeLabel => 'Chế độ gia nhập';

  @override
  String get clubCreateRecommended => 'Khuyên dùng';

  @override
  String get clubCreateVisibleInSearch => 'Hiện trong tìm kiếm';

  @override
  String get clubCreateHiddenFromSearch => 'Ẩn khỏi tìm kiếm';

  @override
  String get clubCreateQuestionsTitle => 'Câu hỏi khi xin vào';

  @override
  String get clubCreateQuestionsOptional => 'Tuỳ chọn · tối đa 2 câu';

  @override
  String get clubCreateQuestionsApproveOnly => 'Chỉ dùng cho chế độ Duyệt';

  @override
  String get clubCreateQuestion2Hint => 'Câu hỏi 2 (không bắt buộc)';

  @override
  String get clubCreateFeeLabel => 'Quỹ tháng mỗi người';

  @override
  String get clubCreateFeeHint => 'có thể đổi sau';

  @override
  String get clubCreateFeeNone => 'Không thu';

  @override
  String get clubCreateFeeNote => 'Tiền nằm ở tài khoản ngân hàng của CLB. App chỉ ghi sổ và đối soát, không giữ tiền hộ.';

  @override
  String get clubCreateSummary => 'TÓM TẮT';

  @override
  String clubCreateSummaryLine(String venue, String days, String time, String mode, String fee) {
    return '$venue · $days $time · $mode · quỹ $fee/tháng';
  }

  @override
  String get clubDiscoverFilterNear => 'Gần tôi';

  @override
  String get clubDiscoverFilterLevel => 'Cùng trình độ';

  @override
  String get clubDiscoverFilterMorning => 'Sáng';

  @override
  String get clubDiscoverFilterEvening => 'Tối';

  @override
  String get clubDiscoverFilterWeekend => 'Cuối tuần';

  @override
  String get clubDiscoverFilterOpen => 'Mở tự do';

  @override
  String get clubDiscoverCodeInvalidChars => 'Mã mời không dùng 0, O, 1, I';

  @override
  String clubDiscoverOpeningCode(String code) {
    return 'Đang mở mã $code…';
  }

  @override
  String get clubDiscoverSearchHint => 'Tên CLB, quận, sân…';

  @override
  String get clubDiscoverSuggested => 'Gợi ý cho bạn';

  @override
  String clubDiscoverResultCount(int count) {
    return '$count CLB';
  }

  @override
  String get clubDiscoverMatchBasis => 'Độ khớp tính theo Elo của bạn ';

  @override
  String get clubDiscoverEmptyTitle => 'Không có CLB phù hợp';

  @override
  String get clubDiscoverEmptyBody => 'Thử bỏ bớt bộ lọc, hoặc tự tạo CLB cho nhóm của bạn.';

  @override
  String get clubDiscoverClearFilters => 'Bỏ lọc';

  @override
  String get clubDiscoverInviteOnlyNote => 'CLB ở chế độ “Chỉ mời” không hiện trong tìm kiếm. Hãy xin mã hoặc QR từ chủ nhiệm.';

  @override
  String get clubDiscoverTitle => 'Tìm CLB';

  @override
  String get clubDiscoverScanQr => 'Quét QR';

  @override
  String get clubDiscoverHaveCode => 'Có mã mời?';

  @override
  String get clubDiscoverCodeLength => '6 ký tự';

  @override
  String get clubDiscoverOpenJoinNow => 'Mở · vào ngay';

  @override
  String get clubDiscoverRequestSent => 'Đã gửi yêu cầu';

  @override
  String get clubDiscoverAlreadyMember => 'Đã là thành viên';

  @override
  String clubDiscoverMembersShort(int count) {
    return '$count TV';
  }

  @override
  String get clubDiscoverSchedule => 'Lịch';

  @override
  String get clubDiscoverAvgElo => 'Elo trung bình';

  @override
  String get clubInviteModeOpenTitle => 'Chế độ Mở · vào ngay';

  @override
  String get clubInviteModeOpenDesc => 'Ai quét mã hoặc mở link đều vào CLB ngay, không cần duyệt.';

  @override
  String get clubInviteModeApproveTitle => 'Chế độ Duyệt · cần được duyệt';

  @override
  String get clubInviteModeApproveDesc => 'Người quét gửi yêu cầu kèm lời nhắn. Chủ nhiệm hoặc người có quyền duyệt sẽ chấp nhận.';

  @override
  String get clubInviteModeInviteTitle => 'Chỉ mời · ẩn khỏi tìm kiếm';

  @override
  String get clubInviteModeInviteDesc => 'CLB không hiện trong tìm kiếm. Chỉ người có QR hoặc mã này mới vào được (vẫn cần duyệt).';

  @override
  String get clubInviteNoOneYet => 'Chưa có ai';

  @override
  String get clubInviteRegenTitle => 'Tạo mã mới?';

  @override
  String get clubInviteRegenOldCode => 'Mã cũ ';

  @override
  String get clubInviteRegenWill => ' sẽ ';

  @override
  String get clubInviteRegenStopNow => 'ngừng hoạt động ngay';

  @override
  String get clubInviteRegenTail => '. Ảnh QR và link đã chia sẻ trước đó sẽ không dùng được nữa.';

  @override
  String get clubInviteRegenNote => 'Yêu cầu đang chờ duyệt vẫn giữ nguyên. Thao tác này được ghi vào nhật ký kiểm toán.';

  @override
  String get clubInviteRegenConfirm => 'Tạo mã mới';

  @override
  String clubInviteRegenToast(String code, String old) {
    return 'Mã mới $code đã sẵn sàng · $old đã bị huỷ';
  }

  @override
  String clubInviteModeChanged(String mode) {
    return 'Đã đổi sang chế độ $mode';
  }

  @override
  String get clubInvitePrivacyNote =>
      'QR chỉ chứa link, không chứa dữ liệu cá nhân. Mọi thao tác tạo mã, huỷ mã, duyệt và từ chối đều được ghi vào nhật ký kiểm toán.';

  @override
  String get clubInviteTitle => 'Mời vào CLB';

  @override
  String get clubInviteShareLinkCopied => 'Đã sao chép link chia sẻ';

  @override
  String get clubInviteSaveImage => 'Lưu ảnh';

  @override
  String get clubInviteImageSaved => 'Đã lưu ảnh QR vào thư viện';

  @override
  String get clubInvitePrintPoster => 'In poster';

  @override
  String get clubInvitePrintingPoster => 'Đang tạo poster A5 để in và dán ở sân…';

  @override
  String get clubInviteCreatedTitle => 'CLB đã được tạo 🎉';

  @override
  String get clubInviteCreatedBody => 'Chia sẻ mã bên dưới để mời thành viên đầu tiên. Bạn là Chủ nhiệm.';

  @override
  String get clubInviteNewCode => 'Mã mới';

  @override
  String get clubInviteScanHint => 'Quét bằng camera điện thoại hoặc trong app SmashClub';

  @override
  String get clubInviteCopyCodeLabel => 'Sao chép mã mời';

  @override
  String clubInviteCodeCopied(String code) {
    return 'Đã sao chép mã $code';
  }

  @override
  String get clubInviteTapToCopy => 'Chạm để sao chép mã';

  @override
  String get clubInviteLinkCopied => 'Đã sao chép link mời';

  @override
  String get clubInviteCopied => 'Đã chép';

  @override
  String clubInviteOpeningApp(String app) {
    return 'Đang mở $app để gửi link mời…';
  }

  @override
  String clubInvitePendingToast(int count, String club) {
    return '$count yêu cầu vào $club — duyệt ở trang Thành viên của CLB';
  }

  @override
  String get clubInviteNoRequests => 'Chưa có yêu cầu nào';

  @override
  String get clubInviteStatUsed => 'Đã dùng';

  @override
  String get clubInviteStatTimesSuffix => ' lần';

  @override
  String get clubInviteUnlimitedLower => 'không giới hạn';

  @override
  String clubInviteMaxUses(int count) {
    return 'tối đa $count lượt';
  }

  @override
  String get clubInviteStatExpires => 'Hết hạn';

  @override
  String get clubInviteExpiryNone => 'Không';

  @override
  String get clubInviteNoExpiryLower => 'không hết hạn';

  @override
  String get clubInvite24hLeft => 'còn 24 giờ';

  @override
  String clubInviteDaysLeft(int count) {
    return 'còn $count ngày';
  }

  @override
  String get clubInviteStatRequestsSuffix => ' yêu cầu';

  @override
  String get clubInviteSettingsTitle => 'Cài đặt mã mời';

  @override
  String get clubInviteExpiryLabel => 'Hạn dùng';

  @override
  String get clubInvite24h => '24 giờ';

  @override
  String clubInviteDays(int count) {
    return '$count ngày';
  }

  @override
  String get clubInviteNoExpiry => 'Không hết hạn';

  @override
  String get clubInviteMaxUsesLabel => 'Số lượt tối đa';

  @override
  String get clubInviteMaxUsesHint => 'đếm cả lượt gửi yêu cầu';

  @override
  String get clubInviteListedOffInviteOnly => 'Tắt vì CLB ở chế độ Chỉ mời';

  @override
  String get clubInviteListedDesc => 'Người chơi gần đây có thể tìm thấy CLB';

  @override
  String get clubInviteListedOnToast => 'CLB sẽ hiện trong tìm kiếm';

  @override
  String get clubInviteListedOffToast => 'Đã ẩn CLB khỏi tìm kiếm';

  @override
  String get clubInviteQrSemantics => 'Mã QR mời vào CLB';

  @override
  String get clubJoinMessageRequired => 'Viết vài dòng giới thiệu để chủ nhiệm duyệt nhanh hơn';

  @override
  String clubJoinSentToast(String club) {
    return 'Đã gửi yêu cầu tới $club';
  }

  @override
  String clubJoinWithdrawnToast(String club) {
    return 'Đã rút yêu cầu vào $club';
  }

  @override
  String clubJoinWelcomeToast(String club) {
    return 'Chào mừng bạn đến $club!';
  }

  @override
  String get clubJoinTitle => 'Lời mời vào CLB';

  @override
  String get clubJoinJoined => 'Đã vào CLB';

  @override
  String get clubJoinJoining => 'Đang vào…';

  @override
  String get clubJoinJoinNow => 'Tham gia ngay';

  @override
  String get clubJoinSending => 'Đang gửi…';

  @override
  String get clubJoinSendRequest => 'Gửi yêu cầu tham gia';

  @override
  String get clubJoinWithdraw => 'Rút yêu cầu';

  @override
  String get clubJoinMyClubs => 'CLB của tôi';

  @override
  String get clubJoinEnterClub => 'Vào CLB';

  @override
  String get clubJoinMessageOwner => 'Nhắn chủ nhiệm';

  @override
  String get clubJoinOwnerChatOpened => 'Đã mở tin nhắn với chủ nhiệm';

  @override
  String get clubJoinFindOtherClub => 'Tìm CLB khác';

  @override
  String get clubJoinNeedsApproval => 'Cần duyệt';

  @override
  String clubJoinFounded(String since) {
    return 'Lập $since';
  }

  @override
  String get clubJoinSchedule => 'Lịch chơi';

  @override
  String get clubJoinPerWeek => 'buổi/tuần';

  @override
  String get clubJoinMonthlyFee => 'Quỹ tháng';

  @override
  String get clubJoinOwner => 'Chủ nhiệm';

  @override
  String get clubJoinMessage => 'Nhắn';

  @override
  String clubJoinMessageOwnerHint(String owner) {
    return 'Vào CLB để nhắn $owner, hoặc gửi lời nhắn kèm yêu cầu';
  }

  @override
  String get clubJoinFeaturedPosts => 'Bài nổi bật';

  @override
  String clubJoinPublicPosts(int count) {
    return '$count bài công khai';
  }

  @override
  String get clubJoinPublicNotePrefix => 'Bạn đang xem ';

  @override
  String get clubJoinPublicNoteBold => 'thông tin công khai';

  @override
  String get clubJoinPublicNoteTail => '. Danh sách thành viên, số điện thoại và sổ quỹ chỉ hiện sau khi bạn vào CLB.';

  @override
  String get clubJoinClubWillSee => 'CLB sẽ thấy: ';

  @override
  String get clubJoinPostPinned => 'Thông báo · ghim';

  @override
  String get clubJoinPostMoment => 'Khoảnh khắc';

  @override
  String get clubJoinPostFindGame => 'Tìm kèo';

  @override
  String get clubJoinPostQa => 'Hỏi đáp';

  @override
  String get clubJoinPostLocked => 'Vào CLB để xem đầy đủ bài viết và bình luận';

  @override
  String clubJoinApproveModeExpiry(String expiry) {
    return 'CLB ở chế độ Duyệt · $expiry';
  }

  @override
  String get clubJoinMessageLabel => 'Lời nhắn';

  @override
  String get clubJoinMessageHint => 'Giới thiệu ngắn: bạn chơi bao lâu, hay đánh đôi hay đơn…';

  @override
  String get clubJoinQuestionDays => 'Bạn thường chơi được những buổi nào?';

  @override
  String get clubJoinQuestionReferrer => 'Bạn biết CLB qua ai?';

  @override
  String get clubJoinOptionalLower => 'không bắt buộc';

  @override
  String get clubJoinReferrerHint => 'VD: Bích Phương';

  @override
  String get clubJoinToPrefix => 'tới ';

  @override
  String get clubJoinAwaitingApproval => 'Đang chờ duyệt';

  @override
  String get clubJoinStepSend => 'Gửi yêu cầu';

  @override
  String clubJoinViaSearch(String since) {
    return '$since · qua tìm kiếm';
  }

  @override
  String get clubJoinUnlistedTitle => 'CLB không còn hiện trong tìm kiếm';

  @override
  String get clubJoinUnlistedBody => 'CLB đã tắt hiển thị hoặc chuyển sang chế độ Chỉ mời. Hãy xin mã hoặc QR từ Chủ nhiệm.';

  @override
  String clubJoinViaCode(String date, String code) {
    return 'Hôm nay $date · qua mã $code';
  }

  @override
  String clubJoinStepWaitDesc(String owner) {
    return '$owner (Chủ nhiệm) hoặc người có quyền duyệt sẽ xem lời nhắn của bạn';
  }

  @override
  String get clubJoinStepEnterDesc => 'Nhận vai trò Thành viên, lịch buổi và xem quỹ ở chế độ chỉ đọc';

  @override
  String clubJoinExpiryNote(String date) {
    return 'Yêu cầu tự hết hạn sau 14 ngày ($date). Mỗi CLB bạn chỉ có 1 yêu cầu đang chờ.';
  }

  @override
  String get clubJoinAlreadyMember => 'Bạn đã là thành viên';

  @override
  String get clubJoinOfPrefix => 'của ';

  @override
  String get clubJoinRole => 'Vai trò';

  @override
  String get clubJoinNextSession => 'Buổi tới';

  @override
  String get clubJoinCodeNotFound => 'Không tìm thấy mã';

  @override
  String get clubJoinCodeExpired => 'Mã mời đã hết hạn';

  @override
  String get clubJoinCodePrefix => 'Mã ';

  @override
  String get clubJoinCodeInvalidTail => ' không đúng hoặc đã bị huỷ. Kiểm tra lại 6 ký tự, hoặc nhờ người mời gửi lại link.';

  @override
  String get clubJoinCodeExpiredTail => ' đã hết hạn hoặc vừa được chủ nhiệm thay bằng mã mới. Đừng lo, nhắn chủ nhiệm để xin mã mới nhé.';

  @override
  String get clubJoinScanOther => 'Quét mã khác';

  @override
  String get clubJoinScanOtherSub => 'Hoặc nhập mã 6 ký tự';

  @override
  String get clubJoinFindOtherSub => 'Gần bạn, cùng trình độ';

  @override
  String clubOverviewKicker(String since) {
    return 'CLB · Lập $since';
  }

  @override
  String get clubOverviewMainClub => 'CLB chính';

  @override
  String clubOverviewYouRole(String role) {
    return 'Bạn: $role';
  }

  @override
  String get clubOverviewClubFund => 'Quỹ CLB';

  @override
  String clubOverviewMemberCap(int count, int max) {
    return '$count/$max thành viên';
  }

  @override
  String get clubOverviewProPitch => 'Không giới hạn thành viên · dùng thử 30 ngày';

  @override
  String get clubOverviewUpgrade => 'Nâng cấp';

  @override
  String get clubOverviewTonightSession => 'Buổi tối nay';

  @override
  String get clubOverviewTonightChip => 'TỐI NAY';

  @override
  String get clubOverviewPerPersonSettle => 'mỗi người · tất toán sau buổi';

  @override
  String clubOverviewSlotsLeft(int count) {
    return 'Còn $count slot';
  }

  @override
  String get clubOverviewPinnedPost => 'Bài ghim';

  @override
  String clubOverviewComments(int count) {
    return '$count bình luận';
  }

  @override
  String get clubOverviewRegister => 'Đăng ký';

  @override
  String clubOverviewRegisteredToast(String event) {
    return 'Đã đăng ký $event';
  }

  @override
  String get clubOverviewYourRankPrefix => 'Bạn đang hạng ';

  @override
  String get clubOverviewAdmin => 'Quản trị';

  @override
  String get clubOverviewExpenseApprovals => 'Phê duyệt chi';

  @override
  String clubOverviewExpensesPending(String codes) {
    return '$codes đang chờ';
  }

  @override
  String clubOverviewPendingCount(int count) {
    return '$count chờ';
  }

  @override
  String get clubOverviewJoinRequests => 'Yêu cầu tham gia';

  @override
  String get clubOverviewInviteMembers => 'Mời thành viên';

  @override
  String clubOverviewInviteSub(int count) {
    return 'QR · link · đã dùng $count lần';
  }

  @override
  String get clubOverviewSecurityLog => 'Nhật ký bảo mật';

  @override
  String clubsSetMainToast(String name) {
    return 'Đã đặt $name làm CLB chính';
  }

  @override
  String clubsWithdrawnToast(String name) {
    return 'Đã rút yêu cầu vào $name';
  }

  @override
  String clubsWelcomeToast(String name) {
    return 'Chào mừng bạn đến $name!';
  }

  @override
  String clubsDeclinedToast(String name) {
    return 'Đã từ chối lời mời của $name';
  }

  @override
  String get clubsTabManaged => 'Đang quản lý';

  @override
  String get clubsTabJoined => 'Đã tham gia';

  @override
  String get clubsTabInvites => 'Lời mời';

  @override
  String get clubsLongPressHint => 'Nhấn giữ thẻ CLB để đặt làm CLB chính';

  @override
  String get clubsLongPressCardHint => 'Nhấn giữ thẻ để đặt làm CLB chính';

  @override
  String get clubsTitle => 'CLB của tôi';

  @override
  String get clubsScanQr => 'Quét QR';

  @override
  String get clubsFixedSchedule => 'Lịch cố định';

  @override
  String get clubsFund => 'Quỹ CLB';

  @override
  String get clubsMainChip => 'CLB chính';

  @override
  String get clubsRoleCommittee => 'Ban chuyên môn';

  @override
  String get clubsRoleChairman => 'Chủ nhiệm';

  @override
  String clubsMemberCount(int count) {
    return '$count thành viên';
  }

  @override
  String get clubsTodoExpenses => 'phiếu chi';

  @override
  String get clubsTodoRequests => 'yêu cầu';

  @override
  String get clubsInvite => 'Mời';

  @override
  String clubsPageComingSoon(String name) {
    return '$name — trang CLB này có ở bản sau';
  }

  @override
  String clubsRequestsToast(int count, String name) {
    return '$count yêu cầu vào $name — duyệt ở trang Thành viên của CLB';
  }

  @override
  String get clubsApprovalMode => 'Chế độ Duyệt';

  @override
  String get clubsFundReadOnly => 'Quỹ: chỉ xem';

  @override
  String clubsChairmanShort(String name) {
    return 'CN: $name';
  }

  @override
  String clubsReferralCopied(String name) {
    return 'Đã sao chép link giới thiệu $name';
  }

  @override
  String get clubsNewcomer => 'Mới vào';

  @override
  String clubsInvitedBy(String name) {
    return 'Mời bởi $name';
  }

  @override
  String get clubsNewcomerNote => 'Bạn sẽ nhận lịch buổi và xem quỹ ở chế độ chỉ đọc.';

  @override
  String clubsPendingToast(String name) {
    return '$name — đang chờ chủ nhiệm duyệt';
  }

  @override
  String get clubsRequestSent => 'Đã gửi yêu cầu';

  @override
  String get clubsAwaitingChairman => 'Chờ chủ nhiệm hoặc người được uỷ quyền duyệt';

  @override
  String clubsAutoExpire(String date) {
    return 'Tự hết hạn nếu chưa duyệt · $date';
  }

  @override
  String get clubsWithdrawRequest => 'Rút yêu cầu';

  @override
  String clubsInvitedYouOn(String date) {
    return ' mời bạn · $date';
  }

  @override
  String get clubsJoining => 'Đang vào…';

  @override
  String get clubsAccept => 'Chấp nhận';

  @override
  String get clubsSummaryManaged => 'Đang\nquản lý';

  @override
  String get clubsSummaryJoined => 'Đã\ntham gia';

  @override
  String get clubsSummaryPending => 'Chờ\nduyệt';

  @override
  String get clubsSummaryInvites => 'Lời\nmời';

  @override
  String get clubsNoMainClub => 'Chưa chọn CLB chính';

  @override
  String clubsMainClubName(String name) {
    return 'CLB chính: $name';
  }

  @override
  String clubsYouAreIn(int count) {
    return 'Bạn đang ở $count CLB';
  }

  @override
  String get clubsNoneYet => 'Chưa có CLB nào';

  @override
  String get clubsCreate => 'Tạo CLB';

  @override
  String get clubsFind => 'Tìm CLB';

  @override
  String get clubsScanOrCodeTile => 'Quét QR /\nNhập mã';

  @override
  String get clubsScanOrCode => 'Quét QR / Nhập mã';

  @override
  String get clubsEmptyManagedTitle => 'Bạn chưa quản lý CLB nào';

  @override
  String get clubsEmptyManagedDesc => 'Tạo CLB riêng, chọn sân nhà, lịch cố định và chia sẻ mã QR để mời bạn bè.';

  @override
  String get clubsEmptyJoinedTitle => 'Chưa tham gia CLB nào';

  @override
  String get clubsEmptyJoinedDesc => 'Tìm CLB gần bạn, cùng trình độ hoặc hợp lịch chơi.';

  @override
  String get clubsEmptyPendingTitle => 'Không có yêu cầu nào đang chờ';

  @override
  String get clubsEmptyPendingDesc => 'Yêu cầu bạn gửi tới CLB ở chế độ Duyệt sẽ hiện ở đây. Bạn có thể rút lại bất cứ lúc nào.';

  @override
  String get clubsEmptyInvitesTitle => 'Chưa có lời mời mới';

  @override
  String get clubsEmptyInvitesDesc => 'Khi CLB mời bạn, lời mời sẽ hiện ở đây. Có mã từ bạn bè? Quét QR hoặc nhập mã.';

  @override
  String get feedEmptyFilter => 'Chưa có bài ở mục này';

  @override
  String get feedWriteFirst => 'Viết bài đầu tiên ›';

  @override
  String get feedAllCaughtUp => 'Bạn đã xem hết bài trong tuần';

  @override
  String get feedWritePost => 'Viết bài';

  @override
  String get feedSoon => 'Sắp có';

  @override
  String get feedNextRelease => 'Bản sau';

  @override
  String get feedStoryComingSoon => 'Story 24 giờ sẽ có ở bản sau';

  @override
  String get feedYourStory => 'Tin của bạn';

  @override
  String get feedComposerHint => 'Chia sẻ khoảnh khắc, tìm kèo…';

  @override
  String get feedAttachMatch => 'Gắn trận';

  @override
  String get feedFindGame => 'Tìm kèo';

  @override
  String get feedMoreActionsPinned => 'Lưu · Bỏ ghim · Báo cáo';

  @override
  String get feedMoreActionsMine => 'Sửa · Xoá bài';

  @override
  String get feedMoreActionsOther => 'Lưu · Ẩn · Báo cáo';

  @override
  String feedPinnedLabel(String type) {
    return 'Bài ghim · $type';
  }

  @override
  String get feedVideoEnded => 'Hết video · chạm để xem lại';

  @override
  String get feedLinkCopied => 'Đã sao chép liên kết bài viết';

  @override
  String get feedDeadline => 'HẠN';

  @override
  String feedEventProgress(int days, int count, int total) {
    return 'Còn $days ngày · $count/$total đã đăng ký';
  }

  @override
  String get feedRegistered => 'Đã đăng ký';

  @override
  String get feedRegister => 'Đăng ký';

  @override
  String feedRegisteredToast(String event) {
    return 'Đã đăng ký $event';
  }

  @override
  String get feedTonight => 'TỐI NAY';

  @override
  String feedVotedToast(String option) {
    return 'Đã bình chọn $option';
  }

  @override
  String feedPollVotes(String percent, int votes) {
    return '$percent · $votes phiếu';
  }

  @override
  String get postJustNow => 'Vừa xong';

  @override
  String postDetailMeta(String time, String type) {
    return '$time · $type · Thành viên CLB';
  }

  @override
  String get postLikesSuffix => ' lượt thích';

  @override
  String get postCommentsSuffix => ' bình luận';

  @override
  String get postComments => 'Bình luận';

  @override
  String postDetailKicker(String club) {
    return 'Bảng tin · $club';
  }

  @override
  String get postDetailTitle => 'Bài viết';

  @override
  String get postSortTop => 'Nổi bật';

  @override
  String get postSortLatest => 'Mới nhất';

  @override
  String get postReplyingTo => 'Đang trả lời ';

  @override
  String get postCommentHint => 'Viết bình luận…';

  @override
  String get leaderboardPeriodMonth => 'Tháng';

  @override
  String get leaderboardPeriodSeason => 'Mùa';

  @override
  String leaderboardDaysLeft(int days) {
    return 'Còn $days ngày';
  }

  @override
  String leaderboardEndsOn(String date) {
    return 'Kết thúc $date';
  }

  @override
  String get leaderboardAllTime => 'Toàn thời gian';

  @override
  String get leaderboardHeadMonth => 'Elo · thay đổi tháng';

  @override
  String get leaderboardHeadSeason => 'Elo · thay đổi mùa';

  @override
  String get leaderboardHeadAll => 'Elo · tổng trận';

  @override
  String leaderboardMatches(int count) {
    return '$count trận';
  }

  @override
  String leaderboardYouName(String name) {
    return 'Bạn · $name';
  }

  @override
  String leaderboardRecord(int played, int wins, int losses, int rate) {
    return '$played trận · ${wins}T – ${losses}B · $rate%';
  }

  @override
  String get leaderboardLeading => ' · Dẫn đầu';

  @override
  String leaderboardProfileComingSoon(String name) {
    return 'Hồ sơ $name sẽ có ở bản sau';
  }

  @override
  String get leaderboardByCurrentElo => 'theo Elo hiện tại';

  @override
  String get leaderboardTitle => 'Bảng xếp hạng Elo';

  @override
  String get leaderboardDetailTable => 'Bảng chi tiết';

  @override
  String get leaderboardShowMore => 'Xem thêm thành viên';

  @override
  String get leaderboardCollapse => 'Thu gọn';

  @override
  String leaderboardShowingToast(int shown, int total) {
    return 'Hiện $shown/$total thành viên đã có trận xếp hạng';
  }

  @override
  String get leaderboardRulesTitle => 'Quy tắc Elo CLB';

  @override
  String leaderboardRulesSubtitle(String club) {
    return 'Áp dụng cho mọi trận xếp hạng trong CLB $club';
  }

  @override
  String get leaderboardRulesWinChance => 'Khả năng thắng';

  @override
  String get leaderboardRulesWinChanceFormula => 'E = 1 / (1 + 10^((Elo TB đối thủ − Elo TB đội) / 400))';

  @override
  String get leaderboardRulesDelta => 'Điểm thay đổi';

  @override
  String get leaderboardRulesDeltaFormula => 'Δ = 32 × (kết quả − E) · thắng = 1, thua = 0';

  @override
  String get leaderboardRulesDeltaExample => 'Ví dụ 18/11: đội Tuấn Kiệt (TB 1.396) thắng đội TB 1.443 → E ≈ 0,43 → +18.';

  @override
  String get leaderboardRulesRecord => 'Ghi nhận';

  @override
  String get leaderboardRulesRecordBody => 'Kết quả chỉ tính khi đội trưởng hai bên xác nhận hoặc quét mã QR. Trận giao hữu không tính Elo.';

  @override
  String get leaderboardGotIt => 'Đã hiểu';

  @override
  String leaderboardHeroTitle(String club) {
    return '$club · Xếp hạng Elo';
  }

  @override
  String leaderboardHeroMeta(int count, int minutes) {
    return '$count thành viên · cập nhật $minutes phút trước';
  }

  @override
  String get leaderboardKFactorPrefix => 'Hệ số ';

  @override
  String get leaderboardKFactorSuffix => ' mọi trận xếp hạng';

  @override
  String leaderboardRecordLong(int played, int wins, int losses, int rate) {
    return '$played trận · ${wins}T – ${losses}B · thắng $rate%';
  }

  @override
  String leaderboardDeltaYesterday(String delta) {
    return '$delta hôm qua';
  }

  @override
  String leaderboardStreak(int count) {
    return 'Chuỗi $count';
  }

  @override
  String get leaderboardTierBronze => 'Đồng';

  @override
  String get leaderboardTierSilver => 'Bạc';

  @override
  String get leaderboardTierGold => 'Vàng';

  @override
  String get leaderboardTierPlatinum => 'Bạch Kim';

  @override
  String get leaderboardTierDiamond => 'Kim Cương';

  @override
  String get leaderboardLadderTitle => 'Thang hạng Elo';

  @override
  String get leaderboardLadderContinuous => 'liên tục · III → I';

  @override
  String get leaderboardRemainingPrefix => 'còn ';

  @override
  String get leaderboardLadderNote => 'Mỗi hạng chia 3 bậc đều nhau, III thấp → I cao (ví dụ Vàng III 1.300–1.366 · II 1.367–1.433 · I 1.434–1.499).';

  @override
  String get leaderboardRulesShort => 'Quy tắc Elo';

  @override
  String get leaderboardHistory => 'Lịch sử điểm';

  @override
  String membersApprovedToast(String name) {
    return 'Đã duyệt $name vào CLB · ghi nhật ký';
  }

  @override
  String membersRejectedToast(String name) {
    return 'Đã từ chối yêu cầu của $name';
  }

  @override
  String get membersSearchHint => 'Tìm theo tên, vai trò, Elo…';

  @override
  String get membersFilterAdmin => 'Quản trị';

  @override
  String get membersFilterDebt => 'Đang nợ';

  @override
  String get membersNoPendingRequests => 'Không còn yêu cầu nào chờ duyệt';

  @override
  String get membersNotePrefix => 'CLB chỉ có ';

  @override
  String get membersNoteOneChairman => '1 Chủ nhiệm';

  @override
  String get membersNoteBody => '. Người đang nợ quỹ không được giao vai trò quản trị. Mọi thay đổi quyền đều cần xác thực lại và được ghi vào ';

  @override
  String get membersSecurityLog => 'Nhật ký bảo mật';

  @override
  String get membersNoteBodyNoLog =>
      '. Người đang nợ quỹ không được giao vai trò quản trị. Mọi thay đổi quyền đều cần xác thực lại và được ghi vào nhật ký bảo mật';

  @override
  String get membersInviteTooltip => 'Mời thành viên';

  @override
  String membersInviteLinkCopied(String name) {
    return 'Đã sao chép link mời vào $name';
  }

  @override
  String get membersMoreOptions => 'Tuỳ chọn thêm';

  @override
  String get membersTotal => 'TỔNG SỐ';

  @override
  String get membersUnit => 'thành viên';

  @override
  String membersPendingCount(int count) {
    return '$count chờ duyệt';
  }

  @override
  String get membersNoneWaiting => 'Không còn chờ';

  @override
  String get membersRoleTreasurer => 'Thủ quỹ';

  @override
  String get membersFreePlanPrefix => 'Gói Miễn phí · ';

  @override
  String get membersUnitSuffix => ' thành viên';

  @override
  String membersOverLimit(int limit) {
    return 'Đã vượt mức $limit người';
  }

  @override
  String get membersUpgradePro => 'Nâng cấp Pro';

  @override
  String get membersPhoneVerified => 'SĐT đã xác minh';

  @override
  String get membersNoElo => 'Chưa có Elo';

  @override
  String get membersApproveIntoClub => 'Duyệt vào CLB';

  @override
  String get membersApprovedStamp => 'ĐÃ DUYỆT';

  @override
  String get membersJoinRequests => 'Yêu cầu tham gia';

  @override
  String get membersList => 'Danh sách';

  @override
  String membersResults(int count) {
    return '$count kết quả';
  }

  @override
  String get membersNoMatch => 'Không có thành viên khớp bộ lọc';

  @override
  String membersLoadMoreToast(String names) {
    return '$names — tải thêm ở bản sau';
  }

  @override
  String membersShowMore(int count) {
    return 'Xem thêm $count thành viên';
  }

  @override
  String get membersRolePro => 'Chuyên môn';

  @override
  String get membersNew => 'Mới';

  @override
  String get membersYouSuffix => ' (bạn)';

  @override
  String get membersUnrankedNew => 'Chưa có hạng · vừa tham gia';

  @override
  String get membersTreasurerLimit => ' · duyệt ≤ 2tr';

  @override
  String get membersRestricted => ' · bị hạn chế';

  @override
  String membersViewDebt(String name) {
    return 'Xem công nợ $name';
  }

  @override
  String membersDebt(String amount) {
    return 'Nợ $amount';
  }

  @override
  String get membersInviteByQr => 'Mời bằng QR';

  @override
  String get postCreateEmptyToast => 'Viết vài dòng trước khi đăng nhé';

  @override
  String postCreatePostedToast(String club) {
    return 'Đã đăng lên Bảng tin $club';
  }

  @override
  String get postCreateAudienceTitle => 'Ai xem được bài này?';

  @override
  String get postCreateAudienceSubtitle => 'Bài luôn thuộc về một CLB. Bạn chọn phạm vi hiển thị.';

  @override
  String get postCreateAudienceMembers => 'Thành viên CLB';

  @override
  String postCreateAudienceMembersSub(int count, String club) {
    return '$count người trong $club';
  }

  @override
  String get postCreateAudiencePublic => 'Công khai';

  @override
  String get postCreateAudiencePublicSub => 'Hiện cả ở Khám phá cho người ngoài CLB';

  @override
  String get postCreateMatchSheetTitle => 'Gắn trận đấu';

  @override
  String get postCreateMatchSheetSubtitle => 'Trận xếp hạng đã xác nhận của bạn';

  @override
  String get postCreateTagVenue => 'Gắn sân';

  @override
  String get postCreateNearest => 'Gần bạn nhất';

  @override
  String get postCreateTagFriends => 'Gắn bạn bè';

  @override
  String get postCreateFriendSearchHint => 'Tìm thành viên CLB';

  @override
  String get postCreateNoMemberFound => 'Không tìm thấy thành viên';

  @override
  String postCreateTagCount(int count) {
    return 'Gắn $count người';
  }

  @override
  String get postCreateTitle => 'Tạo bài viết';

  @override
  String get postCreateSaving => 'Đang lưu…';

  @override
  String get postCreateDraftSaved => 'Đã lưu nháp';

  @override
  String get postCreatePublish => 'Đăng';

  @override
  String get postCreatePublicInExplore => 'Công khai trong Khám phá';

  @override
  String postCreateMembersOf(String club) {
    return 'Thành viên $club';
  }

  @override
  String get postCreateTypeLabel => 'LOẠI BÀI';

  @override
  String get postCreateMedia => 'Ảnh & video';

  @override
  String postCreateVideoLimit(int seconds) {
    return 'Video tối đa $seconds giây';
  }

  @override
  String get postCreateSmashSpeedSoon => 'Đo tốc độ smash · Sắp có';

  @override
  String get postCreateOutOfScope => 'Ngoài phạm vi bản đầu';

  @override
  String get postCreateUntag => 'Bỏ gắn';

  @override
  String get postCreateAttachments => 'Gắn kèm';

  @override
  String get postCreateNotifyMembers => 'Báo cho thành viên';

  @override
  String postCreateNotifyMembersSub(int count) {
    return 'Gửi thông báo tới $count thành viên';
  }

  @override
  String get postCreateAllowComments => 'Cho phép bình luận';

  @override
  String get postCreateAllowCommentsSub => 'Tắt nếu chỉ là thông báo';

  @override
  String clubWidgetsMatchPercent(int percent) {
    return 'Độ khớp $percent%';
  }

  @override
  String get clubWidgetsMatch => 'khớp';

  @override
  String get clubWidgetsYou => 'Bạn';

  @override
  String get clubWidgetsDoublesRanked => 'Đôi nam · Xếp hạng';

  @override
  String get clubWidgetsVenuePrefix => 'Sân ';

  @override
  String get clubWidgetsWin => 'THẮNG';

  @override
  String clubWidgetsExpectedWin(String percent) {
    return 'Kỳ vọng thắng $percent% · K = 32';
  }

  @override
  String get clubWidgetsViewLeaderboard => 'Xem bảng xếp hạng ›';

  @override
  String get clubWidgetsAuthor => 'Tác giả';

  @override
  String get clubWidgetsReply => 'Trả lời';

  @override
  String get clubWidgetsLiked => 'Đã thích';

  @override
  String get clubWidgetsLike => 'Thích';

  @override
  String clubWidgetsVideoUploaded(String duration) {
    return 'Tải video xong · $duration';
  }

  @override
  String get clubWidgetsUploadCancelled => 'Đã huỷ tải lên';

  @override
  String get clubWidgetsAddRally => 'Thêm pha cầu của bạn';

  @override
  String get clubWidgetsMediaLimits => 'MP4, MOV · tối đa 200 MB · hoặc tối đa 10 ảnh';

  @override
  String get clubWidgetsPickVideo => 'Chọn video';

  @override
  String get clubWidgetsPhoto => 'Ảnh';

  @override
  String get clubWidgetsPhotoLibraryNote => 'Thư viện ảnh sẽ mở trên thiết bị thật';

  @override
  String get clubWidgetsUploading => 'đang tải lên';

  @override
  String get clubWidgetsProcessing => 'đang xử lý';

  @override
  String get clubWidgetsReady => 'Sẵn sàng';

  @override
  String get clubWidgetsDeleteVideo => 'Xoá video';

  @override
  String get clubWidgetsPickCover => 'Chọn ảnh bìa';

  @override
  String clubWidgetsCoverPicked(String time) {
    return 'Đã chọn khung hình $time làm ảnh bìa';
  }

  @override
  String get clubWidgetsTrim => 'Cắt đoạn';

  @override
  String get clubWidgetsTrimComingSoon => 'Cắt đoạn video sẽ có ở bản sau';

  @override
  String get clubWidgetsPlayVideo => 'Phát video';

  @override
  String get calendarDowMon => 'Thứ Hai';

  @override
  String get calendarDowTue => 'Thứ Ba';

  @override
  String get calendarDowWed => 'Thứ Tư';

  @override
  String get calendarDowThu => 'Thứ Năm';

  @override
  String get calendarDowFri => 'Thứ Sáu';

  @override
  String get calendarDowSat => 'Thứ Bảy';

  @override
  String get calendarDowSun => 'Chủ nhật';

  @override
  String get calendarDowShortMon => 'T2';

  @override
  String get calendarDowShortTue => 'T3';

  @override
  String get calendarDowShortWed => 'T4';

  @override
  String get calendarDowShortThu => 'T5';

  @override
  String get calendarDowShortFri => 'T6';

  @override
  String get calendarDowShortSat => 'T7';

  @override
  String get calendarDowShortSun => 'CN';

  @override
  String calendarKicker(String week, String monthYear) {
    return 'Tuần $week · Tháng $monthYear';
  }

  @override
  String get calendarTitle => 'Lịch đấu';

  @override
  String get calendarViewWeek => 'Theo tuần';

  @override
  String get calendarViewMonth => 'Theo tháng';

  @override
  String get calendarViewList => 'Danh sách';

  @override
  String get calendarFilterReserved => 'Đã giữ chỗ';

  @override
  String get calendarFilterSlots => 'Còn slot';

  @override
  String get calendarTomorrow => 'Ngày mai';

  @override
  String get calendarYesterday => 'Hôm qua';

  @override
  String get calendarPrevWeek => 'Tuần trước';

  @override
  String get calendarNextWeek => 'Tuần sau';

  @override
  String get calendarLegendReserved => 'Bạn đã giữ chỗ';

  @override
  String get calendarLegendMyClub => 'CLB của bạn';

  @override
  String get calendarLegendOpen => 'Kèo mở · CLB khác';

  @override
  String get calendarLegendPast => 'Đã qua';

  @override
  String calendarSessionCountParen(int count) {
    return '($count buổi)';
  }

  @override
  String calendarSessionCount(int count) {
    return '$count buổi';
  }

  @override
  String calendarMonthTitle(String monthYear) {
    return 'Tháng $monthYear';
  }

  @override
  String get calendarMonthHint => 'Chạm vào một ngày để xem các buổi trong tuần đó.';

  @override
  String get calendarThisMorning => 'Sáng nay';

  @override
  String get calendarThisAfternoon => 'Chiều nay';

  @override
  String get calendarTonight => 'Tối nay';

  @override
  String get calendarMenuDetail => 'Xem chi tiết buổi';

  @override
  String get calendarMenuAddToCalendar => 'Thêm vào lịch điện thoại';

  @override
  String get calendarMenuAddedToCalendar => 'Đã thêm vào Lịch Google · nhắc trước 1 giờ';

  @override
  String get calendarMenuShareInvite => 'Chia sẻ link mời';

  @override
  String get calendarInviteLinkCopied => 'Đã sao chép link mời vào buổi';

  @override
  String get calendarMenuCancelTicket => 'Hủy vé';

  @override
  String get calendarMenuCancelTicketHint => 'Hủy trước 15:30 hôm nay để không mất phí — mở chi tiết buổi để hủy vé';

  @override
  String calendarDaySemantics(String weekday, String date, int count) {
    return '$weekday $date · $count buổi';
  }

  @override
  String calendarReservedSlot(String slot) {
    return 'Đã giữ chỗ · slot #$slot';
  }

  @override
  String get calendarInviteQr => 'Mời bằng QR';

  @override
  String get calendarRegistered => 'Đã đăng ký ';

  @override
  String calendarSpotsLeft(int count) {
    return 'Còn $count chỗ!';
  }

  @override
  String get calendarEstimatePerPerson => 'Dự kiến / người';

  @override
  String get calendarDetailCheckIn => 'Chi tiết & điểm danh';

  @override
  String get calendarDirections => 'Chỉ đường';

  @override
  String calendarOpenMaps(String venue) {
    return 'Mở Google Maps: $venue · khoảng 4 phút đi xe máy';
  }

  @override
  String get calendarEnded => 'Đã kết thúc';

  @override
  String calendarPastMeta(String club, String venue, int filled, int cap) {
    return '$club · $venue · $filled/$cap người';
  }

  @override
  String get calendarResultsElo => 'Kết quả & Elo';

  @override
  String calendarFull(int filled, int cap) {
    return 'Hết chỗ $filled/$cap';
  }

  @override
  String calendarSlotsLeft(int left, int cap) {
    return 'Còn $left/$cap slot';
  }

  @override
  String calendarWaitlist(int count) {
    return 'Hàng chờ: $count người';
  }

  @override
  String get calendarWaitlistAutoPromote => 'Người đầu hàng chờ tự động lên khi có người hủy';

  @override
  String get calendarSettleAfter => 'Tất toán sau buổi theo người check-in';

  @override
  String get calendarFixedFee => 'Phí cố định';

  @override
  String get calendarJoinWaitlist => 'Vào hàng chờ';

  @override
  String calendarJoinedWaitlist(int position) {
    return 'Đã vào hàng chờ · bạn đứng thứ #$position. Tự động lên khi có người hủy.';
  }

  @override
  String calendarRegisterFee(String fee) {
    return 'Đăng ký · $fee';
  }

  @override
  String calendarReservedToast(String title, String when) {
    return 'Đã giữ chỗ · $title $when';
  }

  @override
  String get calendarDetail => 'Chi tiết';

  @override
  String get calendarViewVenue => 'Xem sân';

  @override
  String calendarEmptyDay(String weekday, String date) {
    return '$weekday $date chưa có buổi nào';
  }

  @override
  String get calendarEmptyFiltered => 'Không có buổi phù hợp bộ lọc. Thử chọn \"Tất cả\".';

  @override
  String get calendarEmptyHint => 'Rủ anh em CLB một kèo nhé — tạo buổi chỉ mất 1 phút.';

  @override
  String get calendarCreateOnDay => 'Tạo buổi ngày này';

  @override
  String get calendarFabSemantics => 'Tạo buổi giao lưu';

  @override
  String get calendarFab => 'Tạo buổi';

  @override
  String get sessionCreateLevelAny => 'Mọi hạng';

  @override
  String get sessionCreateLevelUnlimited => 'Không giới hạn';

  @override
  String get sessionCreateLevelSilverGold => 'Bạc – Vàng';

  @override
  String get sessionCreateLevelGoldPlatinum => 'Vàng – Bạch Kim';

  @override
  String get sessionCreateLevelPlatinumUp => 'Bạch Kim trở lên';

  @override
  String get sessionCreateTagShuttleMachine => 'Có máy bắn cầu';

  @override
  String get sessionCreateTagDinner => 'Ăn tối sau buổi';

  @override
  String get sessionCreateTagOwnRacket => 'Tự túc vợt';

  @override
  String get sessionCreateTagWarmUp => 'Khởi động kỹ';

  @override
  String get sessionCreateMinOneCourt => 'Cần chọn ít nhất 1 sân';

  @override
  String sessionCreateMinPlayers(int min, int courts) {
    return 'Tối thiểu $min người cho $courts sân';
  }

  @override
  String get sessionCreatePickHostTitle => 'Chọn đơn vị tổ chức';

  @override
  String get sessionCreatePickHostSubtitle => 'Bạn có quyền tạo buổi ở các CLB sau';

  @override
  String sessionCreateHostFund(String role, String amount) {
    return '$role · quỹ $amount';
  }

  @override
  String get sessionCreateHostFundAvailableSuffix => ' khả dụng';

  @override
  String sessionCreateHostPicked(String name) {
    return 'Tổ chức bởi $name';
  }

  @override
  String get sessionCreatePickDateTitle => 'Chọn ngày';

  @override
  String get sessionCreatePickDateSubtitle => 'Ngày CLB thường chơi được đánh dấu';

  @override
  String get sessionCreateTimeSlot => 'Khung giờ';

  @override
  String get sessionCreatePickTimeSubtitle => 'Giờ cao điểm 17:00 – 22:00 · 120.000 ₫/h, giờ thường 90.000 ₫/h';

  @override
  String get sessionCreatePeak => 'Cao điểm';

  @override
  String get sessionCreateOffPeak => 'Giờ thường';

  @override
  String get sessionCreateNameRequired => 'Đặt tên cho buổi giao lưu trước khi tạo';

  @override
  String get sessionCreateCreated => 'Đã tạo buổi · đã gửi thông báo tới 24 thành viên';

  @override
  String get sessionCreateNotifyPrefix => 'Thông báo sẽ gửi tới ';

  @override
  String sessionCreateNotifyMembers(String members) {
    return '$members thành viên';
  }

  @override
  String get sessionCreateNotifySuffix => ' CLB';

  @override
  String get sessionCreateTitle => 'Tạo buổi giao lưu';

  @override
  String get sessionCreateSaveDraft => 'Lưu nháp';

  @override
  String get sessionCreateDraftSaved => 'Đã lưu nháp · tiếp tục bất cứ lúc nào từ Lịch đấu';

  @override
  String get sessionCreatePreview => 'Xem trước';

  @override
  String get sessionCreatePreviewToast => 'Xem trước: thẻ buổi hiển thị như trong Lịch đấu';

  @override
  String get sessionCreateStepHost => 'Đơn vị tổ chức';

  @override
  String get sessionCreateRequired => 'Bắt buộc';

  @override
  String get sessionCreateChange => 'Đổi';

  @override
  String get sessionCreateAvailableFund => 'Quỹ khả dụng';

  @override
  String get sessionCreateOpenToGuests => 'Mở cho người ngoài CLB';

  @override
  String get sessionCreateOpenToGuestsHint => 'Hiện ở Khám phá · giới hạn Elo ';

  @override
  String get sessionCreateStepInfo => 'Thông tin buổi';

  @override
  String get sessionCreateNameLabel => 'Tên buổi giao lưu';

  @override
  String get sessionCreateRecommendedLevel => 'Hạng khuyến nghị';

  @override
  String get sessionCreateByClubElo => 'theo Elo CLB';

  @override
  String get sessionCreateRated => 'Tính Elo cho các trận';

  @override
  String get sessionCreateRatedHint => 'Trận xếp hạng · hệ số K = 32 · ghép cặp cân bằng';

  @override
  String get sessionCreateStepTimePlace => 'Thời gian & địa điểm';

  @override
  String get sessionCreateDate => 'Ngày';

  @override
  String get sessionCreateRepeatWeekly => 'Lặp lại hằng tuần vào ';

  @override
  String get sessionCreateFavoriteVenue => 'Sân quen';

  @override
  String get sessionCreateChangeVenue => 'Đổi sân';

  @override
  String get sessionCreateRatePeakSuffix => ' giờ cao điểm';

  @override
  String get sessionCreateRateOffPeakSuffix => ' giờ thường';

  @override
  String get sessionCreatePickCourts => 'Chọn sân ';

  @override
  String sessionCreateCourtCount(int count) {
    return '($count sân)';
  }

  @override
  String sessionCreateCourtBusy(int n) {
    return 'Sân $n đã có người đặt';
  }

  @override
  String sessionCreateCourtLabel(int n) {
    return 'Sân $n';
  }

  @override
  String get sessionCreateCourtBusySuffix => ' đã có người đặt';

  @override
  String get sessionCreateStepPlayers => 'Người chơi & đăng ký';

  @override
  String get sessionCreateSlots => 'Số slot';

  @override
  String sessionCreatePerCourtHint(String ratio) {
    return '$ratio người/sân · nên 5–6 để luân phiên';
  }

  @override
  String get sessionCreateDecrease => 'Giảm';

  @override
  String get sessionCreateIncrease => 'Tăng';

  @override
  String get sessionCreateWaitlist => 'Mở hàng chờ';

  @override
  String get sessionCreateWaitlistHint => 'Tối đa 4 người · tự động lên theo thứ tự khi có người hủy';

  @override
  String get sessionCreateFreeCancel => 'Hủy miễn phí trước giờ chơi';

  @override
  String sessionCreateHours(int hours) {
    return '$hours tiếng';
  }

  @override
  String get sessionCreateStepCost => 'Dự toán chi phí';

  @override
  String get sessionCreateAutoCalc => 'Tự tính';

  @override
  String get sessionCreateCourtFee => 'Tiền sân · ';

  @override
  String sessionCreateCourtFormula(int courts, int hours, String rate) {
    return '$courts sân × $hours giờ × $rate';
  }

  @override
  String get sessionCreateWater => 'Nước uống';

  @override
  String get sessionCreateTotalCost => 'Tổng chi phí';

  @override
  String get sessionCreateClubSubsidy => 'Quỹ CLB bù';

  @override
  String sessionCreateFundHold(String amount) {
    return 'Quỹ khả dụng $amount · tạm giữ khi buổi được tạo';
  }

  @override
  String get sessionCreatePerPerson => 'Mỗi người trả';

  @override
  String get sessionCreateNoSubsidy => 'Không bù: ';

  @override
  String get sessionCreateSettleAfter => 'Tất toán sau buổi';

  @override
  String get sessionCreateSettleAfterDetail =>
      ' theo số người đã check-in: trừ vào số dư cá nhân trong quỹ hoặc trả qua VietQR. App chỉ ghi sổ, tiền nằm ở tài khoản VietinBank của CLB.';

  @override
  String get sessionCreateStepRules => 'Quy định & lưu ý';

  @override
  String get sessionCreateNotRequired => 'Không bắt buộc';

  @override
  String sessionDetailCountdown(String time) {
    return 'Còn $time';
  }

  @override
  String get sessionDetailLive => 'Đang diễn ra';

  @override
  String get sessionDetailEnded => 'Đã kết thúc';

  @override
  String get sessionDetailAlreadyCheckedIn => 'Bạn đã check-in lúc này rồi';

  @override
  String get sessionDetailCheckInSuccess => 'Check-in thành công · cách sân 18 m';

  @override
  String sessionDetailCancelTitle(String slot) {
    return 'Hủy giữ slot #$slot?';
  }

  @override
  String get sessionDetailCancelBodyPrefix => 'Bạn đang hủy trước 15:30 nên ';

  @override
  String get sessionDetailCancelBodyFree => 'không mất phí';

  @override
  String get sessionDetailCancelBodySuffix => '. Slot sẽ mở lại cho người khác đăng ký (hàng chờ hiện trống).';

  @override
  String get sessionDetailKeepSpot => 'Giữ chỗ';

  @override
  String get sessionDetailConfirmCancel => 'Xác nhận hủy';

  @override
  String sessionDetailCancelled(String slot) {
    return 'Đã hủy vé · slot #$slot đã mở lại';
  }

  @override
  String get sessionDetailPairing => 'Ghép cặp & tạo trận';

  @override
  String get sessionDetailPairingHint => 'Ban chuyên môn · chọn 4 người đã check-in, cân Elo';

  @override
  String get sessionDetailRules => 'Lưu ý & quy định';

  @override
  String get sessionDetailRuleWarmUpPrefix => 'Khởi động lúc ';

  @override
  String get sessionDetailRuleWarmUpSuffix => ', bốc thăm cặp đấu đầu tiên.';

  @override
  String get sessionDetailRuleShuttlePrefix => 'Dùng quả cầu ';

  @override
  String get sessionDetailRuleShuttleSuffix => ', CLB mua sẵn (đã tính trong chi phí).';

  @override
  String get sessionDetailRuleShoesPrefix => 'Bắt buộc giày đế kếp ';

  @override
  String get sessionDetailRuleShoesSuffix => ' để bảo vệ thảm.';

  @override
  String get sessionDetailTitle => 'Chi tiết buổi giao lưu';

  @override
  String get sessionDetailEditSession => 'Sửa buổi';

  @override
  String get sessionDetailOpenRegistration => 'ĐANG MỞ ĐĂNG KÝ';

  @override
  String get sessionDetailCreatedBy => 'Tạo bởi ';

  @override
  String get sessionDetailChairmanSuffix => ' · Chủ nhiệm';

  @override
  String get sessionDetailTime => 'Thời gian';

  @override
  String get sessionDetailCourt => 'Sân';

  @override
  String sessionDetailCourts(String courtList) {
    return 'Sân $courtList';
  }

  @override
  String sessionDetailShuttle(String shuttle) {
    return 'Cầu $shuttle';
  }

  @override
  String get sessionDetailMatch => 'Trận';

  @override
  String get sessionDetailRanked => 'Xếp hạng';

  @override
  String get sessionDetailGuests => 'Người ngoài CLB';

  @override
  String get sessionDetailRegistrationOpen => 'Mở đăng ký';

  @override
  String get sessionDetailSlots => 'Slot';

  @override
  String sessionDetailSlotsChip(int filled, int cap, int count) {
    return '$filled/$cap · $count đã check-in';
  }

  @override
  String get sessionDetailYou => 'Bạn';

  @override
  String get sessionDetailCheckedInSuffix => ' · đã check-in';

  @override
  String get sessionDetailInviteFriend => 'Mời bạn';

  @override
  String sessionDetailSlotInviteCopied(String slot) {
    return 'Đã sao chép link mời vào slot #$slot';
  }

  @override
  String get sessionDetailCheckedIn => 'Đã check-in';

  @override
  String get sessionDetailChairman => 'Chủ nhiệm';

  @override
  String get sessionDetailEmptySlot => 'Slot trống';

  @override
  String get sessionDetailInviteQr => 'Mời bằng QR';

  @override
  String get sessionDetailOneSlotLeft => 'Còn 1 slot';

  @override
  String get sessionDetailCodePrefix => 'Mã ';

  @override
  String get sessionDetailCodeSuffix => ' · người chơi quét và tự giữ slot';

  @override
  String get sessionDetailRegistered => 'Đã đăng ký';

  @override
  String get sessionDetailWaitlist => 'Hàng chờ';

  @override
  String get sessionDetailWaitlistEmpty => 'Chưa ai trong hàng chờ';

  @override
  String get sessionDetailWaitlistEmptyHint => 'Khi đủ 8 slot, người đăng ký sau sẽ vào hàng chờ (tối đa 4) và tự động lên theo thứ tự khi có người hủy.';

  @override
  String get sessionDetailNotifyMe => 'Báo cho tôi';

  @override
  String get sessionDetailNotifyMeToast => 'Đã bật thông báo khi có người vào hàng chờ';

  @override
  String get sessionDetailDirections => 'Chỉ đường';

  @override
  String sessionDetailOpenMaps(String venue) {
    return 'Mở Google Maps chỉ đường tới $venue';
  }

  @override
  String get sessionDetailCourtFee => 'Tiền sân';

  @override
  String sessionDetailCourtFormula(int courts, int hours, String rate) {
    return '$courts sân × $hours giờ × $rate';
  }

  @override
  String get sessionDetailWater => 'Nước uống';

  @override
  String get sessionDetailCostTransparency => 'Minh bạch chi phí';

  @override
  String get sessionDetailSettleAfter => 'Tất toán sau buổi';

  @override
  String get sessionDetailTotalCost => 'Tổng chi phí';

  @override
  String get sessionDetailClubSubsidy => 'Quỹ CLB bù';

  @override
  String get sessionDetailPerPerson => 'Mỗi người';

  @override
  String sessionDetailPerSlot(String amount, int count) {
    return '$amount / $count slot';
  }

  @override
  String get sessionDetailSplitPrefix => 'Chia theo số người đã check-in, trừ vào số dư của bạn trong quỹ hoặc trả qua VietQR. Hủy trước ';

  @override
  String get sessionDetailSplitDeadline => '15:30 hôm nay';

  @override
  String get sessionDetailSplitSuffix => ' (4 tiếng) không mất phí.';

  @override
  String get sessionDetailTopUp => 'Nạp quỹ / Thanh toán VietQR';

  @override
  String get sessionDetailYourStatus => 'Trạng thái của bạn';

  @override
  String sessionDetailPresent(String slot) {
    return 'Có mặt tại sân · slot #$slot';
  }

  @override
  String sessionDetailHeld(String slot) {
    return 'Đã giữ slot #$slot';
  }

  @override
  String get sessionDetailCancelTicket => 'Hủy vé';

  @override
  String get sessionDetailLocating => 'Đang định vị…';

  @override
  String get sessionDetailCheckIn => 'Check-in';

  @override
  String get sessionsWidgetsSlotFree => 'còn trống';

  @override
  String get sessionsWidgetsTravelTime => 'Khoảng 4 phút';

  @override
  String sessionsWidgetsQrSemantics(String data) {
    return 'Mã QR $data';
  }

  @override
  String sessionInviteCloseFixed(String when) {
    return 'Đóng đăng ký $when';
  }

  @override
  String sessionInviteClose1h(String time) {
    return 'Đóng đăng ký 1 giờ trước giờ đấu ($time)';
  }

  @override
  String sessionInviteCloseAtStart(String time) {
    return 'Đóng đăng ký khi buổi bắt đầu ($time)';
  }

  @override
  String get sessionInviteClosed => 'Đã đóng đăng ký';

  @override
  String sessionInviteCountdownDays(int days, String hm) {
    return 'Còn $days ngày $hm';
  }

  @override
  String sessionInviteCountdown(String hms) {
    return 'Còn $hms';
  }

  @override
  String sessionInviteSlotsLeft(int left, int cap) {
    return 'Còn $left/$cap slot';
  }

  @override
  String sessionInviteFullWaitlist(int wait) {
    return 'Hết slot · hàng chờ $wait/4';
  }

  @override
  String get sessionInviteFullOpenWaitlist => 'Hết slot · mở hàng chờ';

  @override
  String sessionInviteSwitchedDate(String date) {
    return 'Đã chuyển sang QR buổi $date';
  }

  @override
  String sessionInviteCodeCopied(String code) {
    return 'Đã sao chép mã $code';
  }

  @override
  String sessionInviteShareText(String title, String time, String court, String slots, String code, String link) {
    return '$title · $time · $court. $slots, quét hoặc mở link để giữ slot (mã $code)\n$link';
  }

  @override
  String get sessionInviteShareCopied => 'Đã sao chép lời mời kèm link';

  @override
  String get sessionInviteWaitlistFull => 'Hàng chờ đã đầy (4/4) · mã không nhận thêm';

  @override
  String get sessionInviteFullWaitlistOff => 'Đã hết slot và hàng chờ đang tắt';

  @override
  String sessionInviteActHeld(int n, String elo) {
    return 'Giữ slot #$n qua mã · Elo $elo';
  }

  @override
  String sessionInviteActWaitlisted(int n, String elo) {
    return 'Vào hàng chờ #$n · Elo $elo';
  }

  @override
  String sessionInviteToastHeld(String name, int n) {
    return '$name vừa giữ slot #$n';
  }

  @override
  String sessionInviteToastFull(int cap) {
    return 'Đã đủ $cap/$cap slot · người quét tiếp sẽ vào hàng chờ';
  }

  @override
  String sessionInviteToastWaitlisted(String name, int n) {
    return '$name vào hàng chờ vị trí #$n';
  }

  @override
  String get sessionInviteRegenTitle => 'Tạo mã mới?';

  @override
  String get sessionInviteRegenCodePrefix => 'Mã ';

  @override
  String get sessionInviteRegenBody1 => ' và mọi ảnh QR đã chia sẻ sẽ ';

  @override
  String get sessionInviteRegenBodyStrong => 'ngừng hoạt động ngay';

  @override
  String get sessionInviteRegenBody2 => '. Người đã đăng ký qua mã cũ vẫn giữ slot.';

  @override
  String get sessionInviteRegenAudit => 'Hành động được ghi vào nhật ký kiểm toán';

  @override
  String get sessionInviteRegenKeepSettings => 'Giữ nguyên cài đặt đối tượng, Elo và hạn đăng ký';

  @override
  String get sessionInviteKeepOld => 'Giữ mã cũ';

  @override
  String get sessionInviteRevokeAndNew => 'Huỷ mã cũ & tạo mới';

  @override
  String sessionInviteActRevoked(String code) {
    return 'Đã huỷ mã $code';
  }

  @override
  String get sessionInviteActRevokedSub => 'Bạn · ghi vào nhật ký kiểm toán';

  @override
  String sessionInviteActNewCode(String code) {
    return 'Mã mới $code';
  }

  @override
  String get sessionInviteActNewCodeSub => 'Bạn tạo · sẵn sàng chia sẻ';

  @override
  String sessionInviteRegenToast(String old, String code) {
    return 'Đã huỷ $old · mã mới $code';
  }

  @override
  String get sessionInvitePickDate => 'Chọn ngày';

  @override
  String get sessionInviteRepeatWeekly => 'Lặp lại hằng tuần';

  @override
  String sessionInviteDateSub(String time, int left, int cap) {
    return '$time · còn $left/$cap slot';
  }

  @override
  String sessionInviteDateSubFull(String time) {
    return '$time · hết slot';
  }

  @override
  String get sessionInvitePerDateHint => 'Mỗi ngày có QR và mã riêng, người quét đăng ký đúng buổi đó.';

  @override
  String get sessionInviteLeakedTitle => 'Lỡ chia sẻ ra ngoài?';

  @override
  String get sessionInviteLeakedBody => 'Tạo mã mới để huỷ ngay mã và QR cũ';

  @override
  String get sessionInviteNewCode => 'Tạo mã mới';

  @override
  String get sessionInviteTitle => 'Mời vào buổi bằng QR';

  @override
  String get sessionInviteFullscreen => 'Toàn màn hình';

  @override
  String get sessionInviteShareInvite => 'Chia sẻ lời mời';

  @override
  String get sessionInviteOpenBadge => 'ĐANG MỞ ĐĂNG KÝ';

  @override
  String sessionInviteScans(int count) {
    return '$count lượt quét';
  }

  @override
  String get sessionInviteShowFullscreen => 'Hiển thị toàn màn hình';

  @override
  String get sessionInviteSaveImage => 'Lưu ảnh';

  @override
  String get sessionInviteImageSaved => 'Đã lưu ảnh QR vào thư viện';

  @override
  String get sessionInviteCodeHeader => 'Mã đăng ký';

  @override
  String get sessionInviteTapToCopy => 'Chạm để sao chép';

  @override
  String get sessionInviteCopyCode => 'Sao chép mã';

  @override
  String get sessionInviteHowToPrefix => 'Người chơi mở ';

  @override
  String get sessionInviteHowToPath => 'SmashClub → Quét QR → Nhập mã';

  @override
  String get sessionInviteCopyLink => 'Sao chép link';

  @override
  String get sessionInviteLinkCopied => 'Đã sao chép link mời';

  @override
  String sessionInviteZaloToast(String club) {
    return 'Đã mở Zalo · chọn nhóm $club để gửi';
  }

  @override
  String get sessionInvitePoster => 'Poster';

  @override
  String get sessionInvitePosterToast => 'Đang tạo poster A5 có QR · bản sau sẽ có';

  @override
  String get sessionInviteNewCodeShort => 'Mã mới';

  @override
  String get sessionInviteActivityTitle => 'Hoạt động của mã';

  @override
  String get sessionInviteSimulate => '+1 đăng ký';

  @override
  String get sessionInviteStatScans => 'Lượt quét';

  @override
  String get sessionInviteStatRegs => 'Đăng ký';

  @override
  String get sessionInviteStatWaitlist => 'Hàng chờ';

  @override
  String get sessionInviteStatSlotsLeft => 'Slot còn';

  @override
  String sessionInviteNoScans(String code) {
    return 'Chưa có lượt quét nào cho mã $code';
  }

  @override
  String get sessionInviteTagScanned => 'Quét';

  @override
  String get sessionInviteTagHeld => 'Đã giữ slot';

  @override
  String get sessionInviteSettingsTitle => 'Cài đặt mã mời';

  @override
  String get sessionInviteSaving => 'Đang lưu';

  @override
  String get sessionInviteSaved => 'Đã lưu';

  @override
  String get sessionInviteAudience => 'Đối tượng';

  @override
  String get sessionInviteAudienceMembers => 'Thành viên CLB';

  @override
  String get sessionInviteAudienceGuests => 'Thành viên + khách';

  @override
  String get sessionInviteAudienceGuestsToast => 'Mở cho thành viên và khách trong khoảng Elo';

  @override
  String get sessionInviteAudienceMembersToast => 'Chỉ thành viên CLB quét được mã này';

  @override
  String get sessionInviteGuestEloRange => 'Khoảng Elo cho khách';

  @override
  String get sessionInviteMin => 'Tối thiểu';

  @override
  String get sessionInviteMax => 'Tối đa';

  @override
  String sessionInviteGuestEloToast(String min, String max) {
    return 'Khách cần Elo $min – $max';
  }

  @override
  String get sessionInviteMembersNoElo => 'Thành viên CLB không bị giới hạn Elo. Quản trị vẫn có thể thêm tay.';

  @override
  String get sessionInviteDeadline => 'Hạn đăng ký';

  @override
  String get sessionInviteDeadline1h => '1 giờ trước';

  @override
  String get sessionInviteDeadlineStart => 'Khi bắt đầu';

  @override
  String get sessionInviteWaitlistTitle => 'Cho vào hàng chờ khi hết slot';

  @override
  String get sessionInviteWaitlistSub => 'Tối đa 4 người, tự đôn lên khi có người huỷ';

  @override
  String get sessionInviteWaitlistOnToast => 'Bật hàng chờ khi hết slot (tối đa 4)';

  @override
  String get sessionInviteWaitlistOffToast => 'Tắt hàng chờ · hết slot thì mã báo đầy';

  @override
  String get sessionInviteApproveGuests => 'Duyệt khách vãng lai';

  @override
  String get sessionInviteApproveGuestsSub => 'Khách ngoài CLB cần bạn duyệt trước khi giữ slot';

  @override
  String get sessionInviteApproveGuestsOn => 'Khách vãng lai cần bạn duyệt';

  @override
  String get sessionInviteApproveGuestsOff => 'Khách đủ điều kiện được giữ slot ngay';

  @override
  String get sessionInviteCreatedTitle => 'Buổi đã được tạo';

  @override
  String sessionInviteCreatedBody(int count) {
    return 'Chia sẻ QR để mọi người đăng ký. Đã gửi thông báo tới $count thành viên.';
  }

  @override
  String get sessionInviteYou => 'Bạn';

  @override
  String get sessionInviteBrightness => 'Độ sáng tối đa · giữ màn hình sáng';

  @override
  String sessionInviteScanToHold(String club) {
    return 'QUÉT ĐỂ GIỮ SLOT · $club';
  }

  @override
  String get sessionInviteScanHint => 'Mở camera điện thoại hoặc app SmashClub để quét';

  @override
  String get sessionJoinAlreadyHeld => 'Bạn đã giữ slot · mở chi tiết buổi để đổi ngày';

  @override
  String sessionJoinViewingDate(String date) {
    return 'Đang xem buổi $date';
  }

  @override
  String sessionJoinHeldToast(int no, String title) {
    return 'Đã giữ slot #$no · $title';
  }

  @override
  String get sessionJoinWaitlistedToast => 'Đã vào hàng chờ vị trí #1 · sẽ báo khi có slot';

  @override
  String sessionJoinCancelTitle(int no) {
    return 'Huỷ slot #$no?';
  }

  @override
  String get sessionJoinCancelBody1 => 'Còn hơn 4 giờ trước giờ đấu nên ';

  @override
  String get sessionJoinCancelBodyStrong => 'huỷ miễn phí';

  @override
  String sessionJoinCancelBody2(int no) {
    return '. Slot #$no sẽ mở lại; nếu có người trong hàng chờ, họ được tự đôn lên.';
  }

  @override
  String get sessionJoinKeepSlot => 'Giữ slot';

  @override
  String get sessionJoinConfirmCancel => 'Xác nhận huỷ';

  @override
  String sessionJoinCancelledToast(int no) {
    return 'Đã huỷ slot #$no · không mất phí';
  }

  @override
  String get sessionJoinGuestTitle => 'Đăng ký vãng lai';

  @override
  String get sessionJoinGuestSubtitle => 'Chủ nhiệm duyệt khách trước khi giữ slot. Bạn sẽ nhận thông báo khi được duyệt.';

  @override
  String get sessionJoinYouGuest => 'Bạn · khách';

  @override
  String sessionJoinInRange(String range) {
    return ' · trong khoảng $range';
  }

  @override
  String get sessionJoinMessageLabel => 'Lời nhắn cho chủ nhiệm';

  @override
  String get sessionJoinOptionalLower => 'tuỳ chọn';

  @override
  String get sessionJoinMessageHint => 'Ví dụ: Mình chơi đôi nam, hay đánh ở sân Tân Phong…';

  @override
  String get sessionJoinLater => 'Để sau';

  @override
  String get sessionJoinSendRequest => 'Gửi yêu cầu';

  @override
  String sessionJoinGuestSentToast(String name) {
    return 'Đã gửi yêu cầu vãng lai · chờ $name duyệt';
  }

  @override
  String get sessionJoinKicker => 'Lời mời qua QR';

  @override
  String get sessionJoinTitleExpired => 'Mã mời không còn hiệu lực';

  @override
  String get sessionJoinTitle => 'Đăng ký buổi giao lưu';

  @override
  String sessionJoinInvitedBy(String role) {
    return ' · $role mời bạn đăng ký';
  }

  @override
  String get sessionJoinExpiredCodePrefix => 'Mã ';

  @override
  String get sessionJoinExpiredCodeSuffix => ' đã hết hạn';

  @override
  String get sessionJoinExpiredBodyPrefix => 'Buổi ';

  @override
  String sessionJoinExpiredBodySuffix(String time) {
    return ' đã đóng đăng ký lúc $time, hoặc chủ nhiệm đã tạo mã mới nên mã cũ không còn dùng được.';
  }

  @override
  String get sessionJoinExpiredTipPrefix => 'Nhắn chủ nhiệm ';

  @override
  String get sessionJoinExpiredTipSuffix => ' để xin mã mới, hoặc nhờ Ban chuyên môn thêm bạn vào buổi.';

  @override
  String sessionJoinHasSlot(String no) {
    return 'Bạn đã có slot #$no';
  }

  @override
  String get sessionJoinFullOpenWaitlist => 'Hết slot · mở hàng chờ';

  @override
  String sessionJoinSlotsLeftBadge(int left) {
    return 'CÒN $left/8 SLOT';
  }

  @override
  String get sessionJoinTime => 'Thời gian';

  @override
  String get sessionJoinCourt => 'Sân';

  @override
  String get sessionJoinPickDate => 'Chọn ngày đăng ký';

  @override
  String get sessionJoinWeekly => 'Hằng tuần';

  @override
  String get sessionJoinTonight => 'Tối nay';

  @override
  String get sessionJoinNextSession => 'Buổi sau';

  @override
  String get sessionJoinDateFull => 'đủ 8/8';

  @override
  String sessionJoinDateLeft(int left) {
    return 'còn $left/8';
  }

  @override
  String sessionJoinFreeCancelBefore(String time) {
    return 'Huỷ miễn phí trước $time';
  }

  @override
  String get sessionJoinFullTitle => 'Buổi đã đủ 8/8 slot';

  @override
  String get sessionJoinFullBody1 => 'Hàng chờ đang trống, bạn sẽ đứng ';

  @override
  String get sessionJoinFullBodyStrong => 'vị trí #1';

  @override
  String get sessionJoinFullStep1 => 'Có người huỷ slot → bạn tự được đôn lên, không cần thao tác.';

  @override
  String get sessionJoinFullStep2 => 'App gửi thông báo ngay khi bạn có slot.';

  @override
  String get sessionJoinFullStep3 => 'Không được vào thì không mất phí. Rời hàng chờ bất cứ lúc nào.';

  @override
  String get sessionJoinMembersOnlyTitle => 'Buổi dành cho thành viên CLB';

  @override
  String sessionJoinMembersOnlyBody1(String club) {
    return 'Tham gia $club để đăng ký mọi buổi T3 · T5 · T7 · CN. Buổi này cũng nhận ';
  }

  @override
  String get sessionJoinMembersOnlyBodyStrong => 'khách vãng lai';

  @override
  String sessionJoinMembersOnlyBody2(String range) {
    return ' có Elo $range, cần chủ nhiệm duyệt.';
  }

  @override
  String sessionJoinClubMeta(int count) {
    return '$count thành viên · chế độ Duyệt · mã ';
  }

  @override
  String get sessionJoinEloTitle => 'Ngoài khoảng Elo của buổi';

  @override
  String get sessionJoinEloBody1 => 'Buổi mở cho khách có Elo ';

  @override
  String get sessionJoinEloBody2 => ' để các trận cân sức. Elo của bạn là ';

  @override
  String get sessionJoinEloBody3 => ', thấp hơn mức tối thiểu ';

  @override
  String get sessionJoinEloBody4 => ' điểm.';

  @override
  String get sessionJoinEloHint => 'Quản trị vẫn có thể thêm tay nếu thấy phù hợp. Bạn có thể thử các buổi Bạc – Vàng gần đây.';

  @override
  String get sessionJoinDebtTitle => 'Bạn đang nợ quỹ quá hạn';

  @override
  String get sessionJoinDebtBody => 'Quyền đăng ký buổi tạm khoá cho đến khi thanh toán xong.';

  @override
  String get sessionJoinTotalDue => 'Tổng cần trả';

  @override
  String sessionJoinDebtPayHint(String bank) {
    return 'Thanh toán qua VietQR vào tài khoản CLB ($bank). Slot #8 vẫn còn trống tới khi có người khác giữ.';
  }

  @override
  String sessionJoinRegisteredAt(String time, String date) {
    return 'Đăng ký lúc $time ngày $date';
  }

  @override
  String sessionJoinRegisteredSub(String registered, String time) {
    return '$registered · huỷ miễn phí trước $time';
  }

  @override
  String get sessionJoinSlotHeader => 'Slot';

  @override
  String sessionJoinWaitlistSuffix(int n) {
    return ' · hàng chờ $n';
  }

  @override
  String get sessionJoinSlotYours => 'Slot của bạn';

  @override
  String get sessionJoinSlotEmpty => 'Trống';

  @override
  String get sessionJoinWaitlistedFooter => 'Hàng chờ 1/4 · Bạn ở vị trí #1';

  @override
  String get sessionJoinWaitlistFooter => 'Hàng chờ 0/4 · bạn sẽ ở vị trí #1';

  @override
  String sessionJoinCondMember(String club) {
    return 'Thành viên $club';
  }

  @override
  String get sessionJoinCondMemberSub => 'Được đăng ký trực tiếp';

  @override
  String sessionJoinCondNotMember(String club) {
    return 'Bạn chưa thuộc $club';
  }

  @override
  String get sessionJoinCondNotMemberSub => 'Buổi ưu tiên thành viên · khách cần chủ nhiệm duyệt';

  @override
  String sessionJoinCondElo(String elo, String tier) {
    return 'Elo của bạn $elo · $tier';
  }

  @override
  String sessionJoinCondEloLow(String min, int diff) {
    return 'Thấp hơn mức tối thiểu $min là $diff điểm';
  }

  @override
  String get sessionJoinCondEloMember => 'Thành viên không giới hạn Elo';

  @override
  String sessionJoinCondEloGuest(String range) {
    return 'Trong khoảng mở cho khách $range';
  }

  @override
  String sessionJoinCondDebt(String amount) {
    return 'Đang nợ quỹ $amount quá hạn';
  }

  @override
  String get sessionJoinCondDebtSub => 'Thanh toán để mở lại quyền đăng ký';

  @override
  String get sessionJoinCondNoDebt => 'Không nợ quỹ';

  @override
  String get sessionJoinCondNoDebtSub => 'Đã thanh toán đủ đến hôm nay';

  @override
  String sessionJoinCondJustRegistered(String code) {
    return 'Vừa đăng ký qua mã $code';
  }

  @override
  String get sessionJoinCondFull => 'Hết slot (8/8)';

  @override
  String get sessionJoinCondFullSub => 'Có thể vào hàng chờ, tối đa 4 người';

  @override
  String sessionJoinCondSlotsLeft(int left) {
    return 'Còn $left/8 slot';
  }

  @override
  String get sessionJoinCondSlotsLeftSub => 'Đăng ký xong là giữ slot ngay';

  @override
  String get sessionJoinConditionsTitle => 'Điều kiện đăng ký';

  @override
  String get sessionJoinNotEligible => 'Chưa đủ điều kiện';

  @override
  String get sessionJoinNeedsAttention => 'Cần lưu ý';

  @override
  String get sessionJoinEligible => 'Đủ điều kiện';

  @override
  String get sessionJoinCostTitle => 'Chi phí dự kiến';

  @override
  String get sessionJoinSettleAfter => 'Tất toán sau buổi';

  @override
  String sessionJoinPerPerson(String note) {
    return 'mỗi người · $note';
  }

  @override
  String get sessionJoinCostCourtPrefix => 'Sân ';

  @override
  String sessionJoinCostCourtCalc(int courts, int hours, String price) {
    return '$courts sân × $hours giờ × $price';
  }

  @override
  String sessionJoinCostShuttle(String shuttle) {
    return 'Cầu $shuttle · nước';
  }

  @override
  String get sessionJoinCostSubsidy => 'Quỹ CLB bù';

  @override
  String sessionJoinCostSplit(int n) {
    return 'Chia $n slot';
  }

  @override
  String get sessionJoinNoChargeYet => 'Chưa trừ tiền khi giữ slot.';

  @override
  String get sessionJoinSplitAfter => ' Sau buổi, chi phí chia theo người đã check-in.';

  @override
  String get sessionJoinPayFromFund => 'Trừ vào số dư của bạn trong quỹ, hoặc trả qua VietQR.';

  @override
  String get sessionJoinCancelBeforePrefix => 'Huỷ trước ';

  @override
  String get sessionJoinCancelBeforeHours => '4 tiếng';

  @override
  String sessionJoinCancelBeforeSuffix(String time) {
    return ' (trước $time) thì không mất phí.';
  }

  @override
  String get sessionJoinDemoToggle => 'Xem trạng thái khác';

  @override
  String sessionJoinDemoSimulating(String label) {
    return 'Đang giả lập: $label';
  }

  @override
  String get sessionJoinViewDetail => 'Xem chi tiết buổi';

  @override
  String get sessionJoinLeaveWaitlist => 'Rời hàng chờ';

  @override
  String get sessionJoinLeftWaitlistToast => 'Đã rời hàng chờ';

  @override
  String get sessionJoinWaitingPos => 'Đang chờ · vị trí #1';

  @override
  String get sessionJoinScanOther => 'Quét mã khác';

  @override
  String get sessionJoinMessageOwner => 'Nhắn chủ nhiệm';

  @override
  String sessionJoinChatNewCodeToast(String name) {
    return 'Đã mở chat với $name · gợi ý: “Anh gửi em mã mới buổi tối nay nhé”';
  }

  @override
  String get sessionJoinRequestGrace => 'Xin gia hạn';

  @override
  String sessionJoinPay(String amount) {
    return 'Thanh toán $amount';
  }

  @override
  String get sessionJoinMessage => 'Nhắn';

  @override
  String sessionJoinChatAddToast(String name) {
    return 'Đã mở chat với $name để xin thêm tay vào buổi';
  }

  @override
  String get sessionJoinFindSession => 'Tìm buổi phù hợp';

  @override
  String get sessionJoinJoinClub => 'Tham gia CLB để đăng ký';

  @override
  String get sessionJoinSentPending => 'Đã gửi · chờ duyệt';

  @override
  String get sessionJoinPendingToast => 'Yêu cầu đang chờ duyệt · bạn sẽ nhận thông báo';

  @override
  String get sessionJoinGuestPending => 'Đăng ký vãng lai · chờ duyệt';

  @override
  String get sessionJoinQueueing => 'Đang xếp hàng…';

  @override
  String get sessionJoinJoinWaitlist => 'Vào hàng chờ (vị trí #1)';

  @override
  String get sessionJoinClaiming => 'Đang giữ slot…';

  @override
  String sessionJoinClaim(int no, String fee) {
    return 'Giữ slot #$no · $fee dự kiến';
  }

  @override
  String get sessionJoinTicketKicker => 'Đã giữ chỗ';

  @override
  String get sessionJoinTicketSlot => 'SLOT';

  @override
  String get sessionJoinTicketDate => 'Ngày';

  @override
  String get sessionJoinTicketTime => 'Giờ';

  @override
  String get sessionJoinTicketEstimate => 'Dự kiến';

  @override
  String get sessionJoinAddToCalendar => 'Thêm vào lịch';

  @override
  String sessionJoinAddedToCalendar(String title) {
    return 'Đã thêm ‘$title’ vào Lịch Google · nhắc trước 1 giờ';
  }

  @override
  String get sessionJoinDirections => 'Chỉ đường';

  @override
  String sessionJoinDirectionsToast(String venue) {
    return 'Mở Google Maps: $venue · khoảng 4 phút';
  }

  @override
  String sessionJoinYouElo(String elo) {
    return 'Bạn $elo';
  }

  @override
  String get profileKicker => 'Cá nhân';

  @override
  String get profileSettingsTooltip => 'Cài đặt';

  @override
  String get profileShareTooltip => 'Chia sẻ hồ sơ';

  @override
  String get profileLinkCopied => 'Đã sao chép link hồ sơ';

  @override
  String get profileShuttleSemantics => 'Quả cầu 3D, chạm để smash';

  @override
  String get profileToNextTierPrefix => 'Còn ';

  @override
  String profileToNextTierSuffix(String tier) {
    return ' lên $tier';
  }

  @override
  String profileJoined(String date) {
    return 'Tham gia $date';
  }

  @override
  String get profileEdit => 'Sửa hồ sơ';

  @override
  String get profileStatMatches => 'Trận T11';

  @override
  String get profileStatWinRate => 'Tỷ lệ thắng';

  @override
  String get profileStatStreak => 'Chuỗi thắng';

  @override
  String get profileElo30d => 'Elo 30 ngày';

  @override
  String get profileClubLeaderboard => 'BXH CLB';

  @override
  String profileEloFrom(String elo) {
    return 'từ $elo';
  }

  @override
  String profileEloChartSemantics(String from, String to) {
    return 'Biểu đồ Elo 30 ngày: từ $from lên $to';
  }

  @override
  String get profileMonthStats => 'Thống kê tháng 11';

  @override
  String get profileWinLoss => 'Thắng / Thua';

  @override
  String get profileEloPerMatch => 'Elo đổi / trận';

  @override
  String get profileBestPartner => 'Đồng đội ăn ý';

  @override
  String get profileFavCourt => 'Sân hay chơi';

  @override
  String get profileBadges => 'Huy hiệu';

  @override
  String profileBadgesHint(int unlocked, int total) {
    return 'Chạm để lật · $unlocked/$total';
  }

  @override
  String get profileMyClubs => 'CLB của tôi';

  @override
  String profileClubSubtitle(int members, String schedule) {
    return '$members thành viên · $schedule';
  }

  @override
  String get profileMainClub => 'CLB chính';

  @override
  String profileSwitchClubLater(String club) {
    return '$club — chuyển CLB ở bản sau';
  }

  @override
  String get profileClubAdmin => 'Quản trị CLB';

  @override
  String get profileMembersRoles => 'Thành viên & phân quyền';

  @override
  String get profileJoinRequestsPending => '1 yêu cầu tham gia đang chờ';

  @override
  String get profileSecurityLog => 'Nhật ký bảo mật';

  @override
  String get profileSecurityLogSubtitle => 'Phần chuyên môn & giải đấu';

  @override
  String get profileSettings => 'Cài đặt';

  @override
  String get profileAllSettings => 'Tất cả cài đặt';

  @override
  String get profileNotiOnSubtitle => 'Buổi mới, nhắc phí, kết quả trận';

  @override
  String get profileNotiOffSubtitle => 'Đã tắt · vẫn nhận thông báo bảo mật';

  @override
  String get profileLanguage => 'Ngôn ngữ';

  @override
  String get profilePrivacy => 'Quyền riêng tư';

  @override
  String get profilePrivacySubtitle => 'Hồ sơ: chỉ thành viên CLB';

  @override
  String get profileLogout => 'Đăng xuất';

  @override
  String get profileVersion => 'SmashClub · bản prototype 0.1';

  @override
  String get profileNotiOn => 'Đã bật thông báo';

  @override
  String get profileNotiOff => 'Đã tắt thông báo';

  @override
  String get accountLogoutSubtitle => 'Lịch đăng ký buổi tối nay của bạn vẫn được giữ.';

  @override
  String get accountLogoutTitle => 'Đăng xuất khỏi SmashClub?';

  @override
  String get accountStay => 'Ở lại';

  @override
  String get accountLoggedOut => 'Đã đăng xuất';

  @override
  String get accountLanguageSubtitle => 'Áp dụng cho toàn bộ app';

  @override
  String get accountEnglishLater => 'Bản tiếng Anh sẽ có ở bản sau';

  @override
  String get accountVietnameseChosen => 'Đã chọn Tiếng Việt';

  @override
  String profileRankProgressSemantics(String percent) {
    return 'Tiến độ lên hạng tiếp theo: $percent';
  }

  @override
  String profileBadgeSemantics(String title) {
    return 'Huy hiệu $title';
  }

  @override
  String profileBadgeSemanticsLocked(String title) {
    return 'Huy hiệu $title (chưa mở)';
  }

  @override
  String get settingsRemind30m => '30 phút';

  @override
  String get settingsRemind1h => '1 giờ';

  @override
  String get settingsRemind2h => '2 giờ';

  @override
  String get settingsRemind4h => '4 giờ';

  @override
  String get settingsRemind4hNote => 'trùng hạn huỷ miễn phí';

  @override
  String get settingsEloVisEveryone => 'Mọi người';

  @override
  String get settingsEloVisMembers => 'Thành viên CLB';

  @override
  String get settingsEloVisOnlyMe => 'Chỉ mình tôi';

  @override
  String settingsSaved(String value) {
    return 'Đã lưu: $value';
  }

  @override
  String get settingsNotiSessions => 'Buổi & trận đấu';

  @override
  String get settingsNotiSessionsSub => 'Slot trống, ghép cặp, kết quả & Elo';

  @override
  String get settingsNotiFund => 'Quỹ & thanh toán';

  @override
  String get settingsNotiFundSub => 'Nhắc đóng quỹ, phiếu chi được duyệt';

  @override
  String get settingsNotiFeed => 'Bảng tin CLB';

  @override
  String get settingsNotiFeedSub => 'Bài mới, nhắc tên, bình luận';

  @override
  String settingsNotiEnabledCount(int count) {
    return 'Đã bật $count/3';
  }

  @override
  String get settingsRemindTitle => 'Nhắc trước giờ đấu';

  @override
  String get settingsRemindSub => 'Áp dụng cho mọi buổi bạn đã đăng ký';

  @override
  String get settingsPrivacy => 'Quyền riêng tư';

  @override
  String get settingsEloVisTitle => 'Ai xem được Elo của tôi';

  @override
  String get settingsEloVisSub => 'BXH trong CLB luôn hiện Elo của thành viên';

  @override
  String get settingsDiscoverTitle => 'Hiện tôi trong tìm kiếm';

  @override
  String get settingsDiscoverSub => 'Cho người khác tìm & mời vào kèo';

  @override
  String get settingsAllowInvite => 'Cho phép mời vào CLB';

  @override
  String get settingsAllowInviteToast => 'Hiện mọi người đều có thể mời bạn vào CLB';

  @override
  String get settingsBlockList => 'Danh sách chặn';

  @override
  String get settingsBlockedCount => '0 người';

  @override
  String get settingsNoBlocked => 'Bạn chưa chặn ai';

  @override
  String get settingsApp => 'Ứng dụng';

  @override
  String get settingsLanguageValue => 'Tiếng Việt';

  @override
  String get settingsTheme => 'Giao diện';

  @override
  String get settingsThemeSub => 'Nền sáng như sân trong nhà';

  @override
  String get settingsThemeLight => 'Sáng';

  @override
  String get settingsThemeSystem => 'Theo hệ thống';

  @override
  String get settingsThemeDark => 'Tối';

  @override
  String get settingsThemeSystemToast => 'Theo hệ thống: nền sáng, tự đổi khi có giao diện tối';

  @override
  String get settingsThemeLightToast => 'Đã chọn giao diện Sáng';

  @override
  String get settingsCurrency => 'Đơn vị tiền tệ';

  @override
  String get settingsCurrencyToast => 'App chỉ dùng VND (₫)';

  @override
  String get settingsSupport => 'Hỗ trợ';

  @override
  String get settingsHelpCenter => 'Trung tâm trợ giúp';

  @override
  String get settingsHelpCenterToast => 'Trung tâm trợ giúp sẽ có ở bản sau';

  @override
  String get settingsFeedback => 'Báo lỗi hoặc góp ý';

  @override
  String get settingsFeedbackToast => 'Cảm ơn bạn! Form góp ý sẽ có ở bản sau';

  @override
  String get settingsTerms => 'Điều khoản sử dụng';

  @override
  String get settingsTermsToast => 'Điều khoản sử dụng sẽ có ở bản sau';

  @override
  String get settingsPrivacyPolicy => 'Chính sách quyền riêng tư';

  @override
  String get settingsPrivacyPolicyToast => 'Chính sách quyền riêng tư sẽ có ở bản sau';

  @override
  String get settingsAppVersion => 'Phiên bản ứng dụng';

  @override
  String get settingsAppVersionValue => 'bản prototype 0.1';

  @override
  String get settingsAccount => 'Tài khoản';

  @override
  String get settingsLogoutSubtitle => 'Slot của bạn ở buổi tối nay vẫn được giữ.';

  @override
  String get settingsDeleteAccount => 'Xoá tài khoản';

  @override
  String get settingsDeleteAccountSub => 'Xoá vĩnh viễn hồ sơ, lịch sử trận và Elo';

  @override
  String get settingsHelpTooltip => 'Trợ giúp';

  @override
  String get settingsSoon => 'Sắp có';

  @override
  String get settingsDiscoverOn => 'Người khác có thể tìm thấy bạn';

  @override
  String get settingsDiscoverOff => 'Bạn đã ẩn khỏi tìm kiếm';

  @override
  String settingsDeleteTitle(String name) {
    return 'Xoá tài khoản $name';
  }

  @override
  String get settingsDeleteIrreversible => 'Không thể hoàn tác';

  @override
  String get settingsDeleteAdminPrefix => 'Bạn đang giữ vai trò quản trị ở ';

  @override
  String settingsDeleteAdminClubs(int count) {
    return '$count CLB';
  }

  @override
  String get settingsDeleteAdminSuffix => '. Hãy chuyển giao trước khi xoá:';

  @override
  String settingsClubRoleMembers(String role, int members) {
    return '$role · $members thành viên';
  }

  @override
  String get settingsTransfer => 'Chuyển giao';

  @override
  String get settingsDeleteEffect1 => 'Xoá hồ sơ, Elo 1.420 và lịch sử 16 trận tháng 11';

  @override
  String get settingsDeleteEffect2 => 'Rời mọi CLB, huỷ slot buổi tối nay';

  @override
  String get settingsDeleteEffect3 => 'Sổ quỹ CLB vẫn giữ các giao dịch của bạn để đối soát';

  @override
  String get settingsDeleteTypePrefix => 'Gõ ';

  @override
  String get settingsDeleteConfirmWord => 'XOÁ';

  @override
  String get settingsDeleteTypeSuffix => ' để xác nhận';

  @override
  String get settingsRequired => 'bắt buộc';

  @override
  String get settingsDeleteForever => 'Xoá vĩnh viễn';

  @override
  String get settingsDeletedToast => 'Đã xoá tài khoản. Hẹn gặp lại!';

  @override
  String get profileEditNameTooShort => 'Họ và tên cần ít nhất 2 ký tự';

  @override
  String get profileEditSaved => 'Đã lưu hồ sơ';

  @override
  String get profileEditPickPhoto => 'Chọn ảnh từ thư viện hoặc chụp mới';

  @override
  String get profileEditChangeAvatar => 'Đổi ảnh đại diện';

  @override
  String get profileEditPersonalInfo => 'Thông tin cá nhân';

  @override
  String get profileEditRequiredChip => 'Bắt buộc *';

  @override
  String get profileEditFullName => 'Họ và tên *';

  @override
  String get profileEditNickname => 'Tên hiển thị';

  @override
  String get profileEditBio => 'Giới thiệu ngắn';

  @override
  String get profileEditBirthday => 'Ngày sinh';

  @override
  String get profileEditGender => 'Giới tính';

  @override
  String get profileEditGenderMale => 'Nam';

  @override
  String get profileEditGenderFemale => 'Nữ';

  @override
  String get profileEditPlayerProfile => 'Hồ sơ chơi cầu';

  @override
  String get profileEditEloReadOnlySemantics => 'Elo chỉ đọc';

  @override
  String get profileEditEloReadOnlyKicker => 'ELO XẾP HẠNG · CHỈ ĐỌC';

  @override
  String profileEditEloYesterday(String delta) {
    return '$delta hôm qua';
  }

  @override
  String get profileEditEloNote => 'Elo chỉ tự cập nhật sau trận xếp hạng, không sửa tay được.';

  @override
  String get profileEditHand => 'Tay thuận';

  @override
  String get profileEditHandRight => 'Tay phải';

  @override
  String get profileEditHandLeft => 'Tay trái';

  @override
  String get profileEditEvents => 'Nội dung thi đấu';

  @override
  String get profileEditMultiHint => 'chọn nhiều';

  @override
  String get profileEditAreas => 'Khu vực chơi thường xuyên';

  @override
  String get profileEditRacket => 'Vợt chính đang dùng';

  @override
  String get profileEditContactPrivacy => 'Liên hệ & quyền riêng tư';

  @override
  String get profileEditPhone => 'Số điện thoại';

  @override
  String get profileEditVerified => 'Đã xác thực';

  @override
  String get profileEditEmail => 'Email liên lạc';

  @override
  String profileEditVerifyEmailSent(String email) {
    return 'Đã gửi email xác minh tới $email';
  }

  @override
  String get profileEditVerify => 'Xác minh';

  @override
  String get profileEditShowPhone => 'Hiện SĐT cho thành viên CLB';

  @override
  String get profileEditShowPhoneOn => 'Đang bật: thành viên CLB Smashers Q7 thấy số của bạn.';

  @override
  String get profileEditShowPhoneOff => 'Đang tắt: chỉ ban quản trị CLB Smashers Q7 thấy số của bạn.';

  @override
  String get profileEditSaveChanges => 'Lưu thay đổi';

  @override
  String get playerKicker => 'Hồ sơ';

  @override
  String get playerTitle => 'Người chơi';

  @override
  String get playerIsMeTitle => 'Đây là hồ sơ của bạn';

  @override
  String playerPendingTitle(String name) {
    return '$name đang chờ duyệt';
  }

  @override
  String get playerIsMeMessage => 'Xem Elo, thống kê và huy hiệu của bạn ở tab Cá nhân.';

  @override
  String get playerPendingMessage => 'Hồ sơ thi đấu sẽ hiện sau khi được duyệt vào CLB và chơi trận xếp hạng đầu tiên.';

  @override
  String get playerOpenProfileTab => 'Mở tab Cá nhân';

  @override
  String get playerBackToMembers => 'Về danh sách thành viên';

  @override
  String get playerReportOrBlock => 'Báo cáo hoặc chặn người chơi này';

  @override
  String get playerMoreOptions => 'Tuỳ chọn khác';

  @override
  String get playerLinkCopied => 'Đã sao chép liên kết hồ sơ';

  @override
  String get playerTopTier => 'Hạng cao nhất';

  @override
  String playerTierProgress(String percent, String tier, String elo) {
    return '$percent đường lên $tier ($elo)';
  }

  @override
  String get playerInvite => 'Mời vào kèo';

  @override
  String get playerMessage => 'Nhắn tin';

  @override
  String playerMessageLater(String name) {
    return 'Tin nhắn với $name sẽ có ở bản sau';
  }

  @override
  String get playerStatMatches => 'Trận 2026';

  @override
  String playerWinsLosses(int wins, int losses) {
    return '$wins thắng · $losses thua';
  }

  @override
  String get playerStatWinRate => 'Tỉ lệ thắng';

  @override
  String get playerStatPeakElo => 'Elo cao nhất';

  @override
  String get playerH2hTitle => 'Đối đầu với bạn';

  @override
  String playerH2hCount(int count) {
    return '$count lần chạm trán';
  }

  @override
  String playerEloYou(String elo) {
    return '$elo · bạn';
  }

  @override
  String playerYouPercent(int percent) {
    return 'Bạn $percent%';
  }

  @override
  String get playerWinProbability => 'Xác suất thắng trận đơn theo Elo: ';

  @override
  String get playerEloTrend90d => 'Biến động Elo · 90 ngày';

  @override
  String playerEloTrendUp(String from, String to, String peak) {
    return 'Từ $from lên $to · đỉnh $peak';
  }

  @override
  String playerEloTrendDown(String from, String to, String peak) {
    return 'Từ $from xuống $to · đỉnh $peak';
  }

  @override
  String get playerEloChart90dSemantics => 'Biểu đồ Elo 90 ngày';

  @override
  String get playerAxisOctober => 'Tháng 10';

  @override
  String get playerRecentMatches => 'Trận gần đây';

  @override
  String get playerLeaderboardLink => 'BXH';

  @override
  String get playerWinShort => 'T';

  @override
  String get playerLossShort => 'B';

  @override
  String playerMatchWin(String score) {
    return 'Thắng $score · Đôi nam';
  }

  @override
  String playerMatchLoss(String score) {
    return 'Thua $score · Đôi nam';
  }

  @override
  String playerBadgeCount(int count) {
    return '$count huy hiệu';
  }

  @override
  String get playerOptionsSubtitle => 'Tuỳ chọn với người chơi này';

  @override
  String get playerCopyLink => 'Sao chép liên kết hồ sơ';

  @override
  String get playerBlock => 'Chặn';

  @override
  String get playerBlockSub => 'Không thấy nhau trong tìm kiếm & kèo';

  @override
  String get playerReport => 'Báo cáo';

  @override
  String get playerReportSub => 'Gửi ban quản trị CLB và SmashClub';

  @override
  String playerBlockTitle(String name) {
    return 'Chặn $name?';
  }

  @override
  String get playerBlockMessage => 'Hai bạn vẫn ở chung CLB, nhưng sẽ không được ghép cặp chung và không thấy tin nhắn của nhau.';

  @override
  String playerBlocked(String name) {
    return 'Đã chặn $name';
  }

  @override
  String playerReportTitle(String name) {
    return 'Báo cáo $name';
  }

  @override
  String get playerReportSubtitle => 'Chọn lý do. Báo cáo được giữ kín danh tính.';

  @override
  String get playerReportSent => 'Đã gửi báo cáo. Cảm ơn bạn!';

  @override
  String get playerReportHint => 'Mô tả thêm (không bắt buộc)';

  @override
  String get playerSendReport => 'Gửi báo cáo';

  @override
  String get settingsLogoutAll => 'Đăng xuất mọi thiết bị';

  @override
  String get settingsLogoutAllSub => 'Thu hồi mọi phiên đăng nhập, kể cả máy này';

  @override
  String settingsDeleteOtpPrompt(String phone) {
    return 'Nhập mã OTP đã gửi tới $phone';
  }

  @override
  String settingsDeleteDemoCode(String code) {
    return 'Mã demo: $code';
  }

  @override
  String get accountLogoutAllTitle => 'Đăng xuất khỏi tất cả thiết bị?';

  @override
  String accountLogoutAllDevices(int count) {
    return 'Đang đăng nhập trên $count thiết bị. Các thiết bị sẽ phải đăng nhập lại.';
  }

  @override
  String get accountLogoutAllGeneric => 'Mọi thiết bị sẽ phải đăng nhập lại.';

  @override
  String get accountLogoutAllButton => 'Đăng xuất tất cả';

  @override
  String get accountLoggedOutAll => 'Đã đăng xuất khỏi mọi thiết bị';

  @override
  String get debtGraceRemainingFull => 'còn 7 ngày';

  @override
  String debtGraceRemaining(int days, String time) {
    return 'còn $days ngày $time';
  }

  @override
  String debtGraceExtendedToast(String name, String deadline) {
    return 'Đã gia hạn cho $name đến $deadline';
  }

  @override
  String get debtGraceReasonLabel => 'Lý do gia hạn';

  @override
  String get debtGraceReasonHint => 'chỉ Ban chủ nhiệm thấy';

  @override
  String debtGraceAuditNote(String name) {
    return 'Thao tác được ghi vào nhật ký kiểm toán của CLB và gửi thông báo cho $name.';
  }

  @override
  String get debtGraceKicker => 'Công nợ thành viên';

  @override
  String get debtGraceTitle => 'Gia hạn nợ 7 ngày';

  @override
  String get debtGraceConfirm => 'Xác nhận gia hạn';

  @override
  String get debtGraceActingDemo => 'Đang thao tác (bản demo)';

  @override
  String get debtGraceGuarantor => 'Người bảo lãnh';

  @override
  String debtGraceMemberSince(String date) {
    return 'Thành viên từ $date';
  }

  @override
  String get debtGraceRestricted => 'Hạn chế quyền';

  @override
  String get debtGraceTotalDebt => 'TỔNG NỢ HIỆN TẠI';

  @override
  String get debtGraceRemind => 'Nhắc trả';

  @override
  String debtGraceRemindToast(String name) {
    return 'Đã nhắc $name trả nợ qua thông báo trong app';
  }

  @override
  String get debtGraceOverdue => 'Quá hạn';

  @override
  String get debtGraceUnpaid => 'Chưa trả';

  @override
  String get debtGraceGraceChip => 'ÂN HẠN 7 NGÀY';

  @override
  String get debtGraceStart => 'Bắt đầu';

  @override
  String debtGraceStartDate(String date) {
    return 'Hôm nay · $date';
  }

  @override
  String debtGraceStartNote(String weekday) {
    return '$weekday, khi bạn xác nhận';
  }

  @override
  String get debtGraceDeadline => 'Hạn chót';

  @override
  String debtGraceDeadlineNote(String weekday) {
    return '$weekday tuần sau';
  }

  @override
  String get debtGraceLocked => 'Khoá';

  @override
  String get debtGracePrivilegesTitle => 'Quyền trong thời gian ân hạn';

  @override
  String get debtGracePrivSessions => 'Đăng ký buổi giao lưu';

  @override
  String get debtGracePrivSessionsDesc => 'Tối đa 2 buổi/tuần. Phí buổi mới tính riêng, không nằm trong bảo lãnh.';

  @override
  String get debtGracePrivFeed => 'Bảng tin CLB';

  @override
  String get debtGracePrivFeedDesc => 'Đăng bài, bình luận, tìm kèo.';

  @override
  String debtGracePrivTournament(int month) {
    return 'Đăng ký giải nội bộ tháng $month';
  }

  @override
  String debtGracePrivTournamentDesc(String amount) {
    return 'Mở lại khi đã trả đủ $amount.';
  }

  @override
  String debtGraceCommitTitle(String name, String role, String amount) {
    return 'Tôi, $name ($role), bảo lãnh khoản nợ $amount';
  }

  @override
  String get debtGraceCommitIf => 'Nếu đến ';

  @override
  String debtGraceCommitDeadline(String date) {
    return '23:59 ngày $date';
  }

  @override
  String debtGraceCommitBody(String name, String amount, String bank) {
    return ' $name chưa trả đủ, tôi sẽ tự chuyển $amount vào tài khoản CLB ($bank ';
  }

  @override
  String debtGraceCommitTail(String name) {
    return '). Khoản này sau đó ghi là $name nợ tôi. App không tự trừ tiền của ai.';
  }

  @override
  String get fundTotalSpent => 'tổng chi';

  @override
  String get approvalsVerified => 'Đã xác thực';

  @override
  String get approvalsScanningFace => 'Đang quét khuôn mặt…';

  @override
  String approvalsFaceIdDevice(String owner) {
    return 'Face ID · iPhone 15 của $owner';
  }

  @override
  String get approvalsUsePin => 'Dùng mã PIN';

  @override
  String get approvalsPinToast => 'Nhập mã PIN 6 số (giả lập)';

  @override
  String get approvalsReason => 'Lý do';

  @override
  String get approvalsNoteForCreator => 'Ghi chú cho người tạo';

  @override
  String get approvalsNoteHint => 'Ví dụ: bổ sung ảnh hoá đơn rồi gửi lại';

  @override
  String get approvalsConfirmReject => 'Xác nhận từ chối';

  @override
  String get fundTxRef => 'Mã tham chiếu';

  @override
  String get fundTxClubAccount => 'Tài khoản CLB';

  @override
  String get fundTxRecordedBy => 'Ghi sổ bởi';

  @override
  String get fundTxReconSystem => 'Hệ thống đối soát';

  @override
  String get fundTxReceipt => 'Biên lai';

  @override
  String get fundTxReceiptToast => 'Đã tải biên lai về máy';

  @override
  String get fundTxReport => 'Báo sai lệch';

  @override
  String fundTxReportToast(String name) {
    return 'Đã báo sai lệch cho Thủ quỹ $name';
  }

  @override
  String get expenseCreateNeedsTwo => 'Cần 2 người duyệt';

  @override
  String expenseCreateOneApprover(String name) {
    return '1 người duyệt · $name';
  }

  @override
  String expenseCreateAvailable(String amount) {
    return 'Khả dụng $amount';
  }

  @override
  String get topupQrSemantics => 'Mã VietQR nạp quỹ';

  @override
  String get approvalsDenySelf => 'Bạn là người tạo yêu cầu này, không thể tự duyệt.';

  @override
  String get approvalsDenyRole => 'Chỉ Thủ quỹ và Chủ nhiệm được duyệt chi.';

  @override
  String get approvalsViewAsTreasurer => 'Đang xem với vai trò Thủ quỹ';

  @override
  String approvalsViewAsCreator(String code) {
    return 'Đang xem với vai trò người tạo #$code';
  }

  @override
  String get approvalsReauthTitle => 'Xác thực lại để duyệt';

  @override
  String get approvalsRejectTitle => 'Từ chối yêu cầu';

  @override
  String approvalsStepFull(int done, int total) {
    return 'Đủ $done/$total người duyệt';
  }

  @override
  String approvalsApprovedToast(String code, String step) {
    return 'Đã duyệt #$code · $step';
  }

  @override
  String approvalsRejectedToast(String code) {
    return 'Đã từ chối #$code · đã báo người tạo';
  }

  @override
  String get approvalsTabApproved => 'Đã duyệt';

  @override
  String approvalsKicker(String club) {
    return 'Quỹ $club';
  }

  @override
  String get approvalsTitle => 'Trung tâm phê duyệt';

  @override
  String get approvalsViewingAsDemo => 'Đang xem với vai trò (bản demo)';

  @override
  String get approvalsPolicyTitle => 'QUY CHẾ DUYỆT CHI';

  @override
  String approvalsPolicyBelow(String amount) {
    return 'Dưới $amount';
  }

  @override
  String approvalsPolicyFrom(String amount) {
    return 'Từ $amount';
  }

  @override
  String approvalsApproverCount(int count) {
    return '$count người duyệt';
  }

  @override
  String get approvalsRoleTreasurer => 'Thủ quỹ';

  @override
  String get approvalsRoleTreasurerChair => 'Thủ quỹ + Chủ nhiệm';

  @override
  String get approvalsNoSelfApprove => 'Người tạo yêu cầu không được tự duyệt.';

  @override
  String get approvalsEmptyTitle => 'Đã xử lý hết yêu cầu';

  @override
  String get approvalsEmptyBody => 'Không còn khoản chi nào chờ bạn duyệt.';

  @override
  String get approvalsBackToFund => 'Về Quỹ CLB';

  @override
  String get approvalsSwipeHint => 'Vuốt phải để duyệt · vuốt trái để từ chối';

  @override
  String get approvalsNextStepPrefix => 'Bước tiếp theo: Thủ quỹ chuyển khoản ';

  @override
  String approvalsNextStepFrom(String bank) {
    return ' từ $bank tới ';
  }

  @override
  String get approvalsNextStepSuffix => ', rồi đính kèm biên lai để ghi sổ.';

  @override
  String get approvalsAttachReceipt => 'Đính kèm biên lai';

  @override
  String get approvalsAttachReceiptToast => 'Đã đính kèm biên lai chuyển khoản (giả lập)';

  @override
  String get approvalsViewRecord => 'Xem bản ghi';

  @override
  String approvalsDoneSubtitle(String code, String name, String date) {
    return '#$code · $name duyệt $date · có biên lai';
  }

  @override
  String approvalsCreatedSubtitle(String code, String name, String date) {
    return '#$code · $name tạo · $date';
  }

  @override
  String get approvalsStampApprove => 'DUYỆT';

  @override
  String get approvalsStampReject => 'TỪ CHỐI';

  @override
  String get approvalsAvailableAfter => 'Khả dụng sau khi chi: ';

  @override
  String approvalsShortfall(String amount, String month) {
    return 'Thiếu $amount so với khả dụng · chuyển khoản sau khi thu quỹ $month';
  }

  @override
  String get approvalsWaiting => 'Đang chờ';

  @override
  String get expenseCreateTitleRequired => 'Nhập tiêu đề cho khoản chi';

  @override
  String expenseCreateSentDual(String first, String second) {
    return 'Đã gửi · chờ $first và $second duyệt';
  }

  @override
  String expenseCreateSentSingle(String code, String name) {
    return 'Đã gửi #$code · chờ $name duyệt';
  }

  @override
  String get expenseCreateEnterAmount => 'Nhập số tiền';

  @override
  String get expenseCreateTitle => 'Tạo yêu cầu chi';

  @override
  String get expenseCreateSaveDraft => 'Lưu nháp';

  @override
  String get expenseCreateDraftSaved => 'Đã lưu bản nháp';

  @override
  String get expenseCreateSending => 'Đang gửi…';

  @override
  String expenseCreateSend(String amount) {
    return 'Gửi · $amount';
  }

  @override
  String expenseCreateAvailableBank(String bank) {
    return 'Khả dụng · $bank';
  }

  @override
  String expenseCreateHeld(String amount) {
    return 'Tạm giữ $amount';
  }

  @override
  String get expenseCreateAmountLabel => 'SỐ TIỀN CẦN CHI';

  @override
  String expenseCreateDualPrefix(String amount) {
    return 'Khoản từ $amount trở lên phải được ';
  }

  @override
  String expenseCreateDualTreasurer(String name) {
    return '$name (Thủ quỹ)';
  }

  @override
  String get expenseCreateDualAnd => ' và ';

  @override
  String expenseCreateDualChair(String name) {
    return '$name (Chủ nhiệm)';
  }

  @override
  String get expenseCreateDualSuffix => ' cùng duyệt.';

  @override
  String get expenseCreateOverBalance => 'Vượt số dư khả dụng. Thủ quỹ chỉ chi được khi quỹ đủ tiền.';

  @override
  String get expenseCreateCatCourt => 'Sân';

  @override
  String get expenseCreateCatShuttle => 'Cầu';

  @override
  String get expenseCreateCatWater => 'Nước';

  @override
  String get expenseCreateCategory => 'Hạng mục';

  @override
  String get expenseCreateCategoryHint => 'Khớp cơ cấu chi của quỹ';

  @override
  String get expenseCreateFieldTitle => 'Tiêu đề';

  @override
  String get expenseCreateFieldTitleHint => 'hiển thị trong sổ quỹ';

  @override
  String get expenseCreateFieldNote => 'Lý do / ghi chú';

  @override
  String get expenseCreateFieldSession => 'Gắn với buổi';

  @override
  String get expenseCreateFieldSessionHint => 'không bắt buộc';

  @override
  String get expenseCreateNoSession => 'Không gắn';

  @override
  String expenseCreateSessionChip(String weekday, String date) {
    return 'Giao lưu $weekday · $date';
  }

  @override
  String get expenseCreatePayee => 'Người nhận tiền';

  @override
  String get expenseCreatePayeeShop => 'Chuyển cho bên bán';

  @override
  String get expenseCreatePayeeMe => 'Hoàn ứng cho tôi';

  @override
  String expenseCreatePayeeMeName(String name) {
    return '$name (bạn)';
  }

  @override
  String get expenseCreateShopVerified => ' · đã xác minh tên';

  @override
  String get expenseCreatePrepaid => ' · đã trả trước';

  @override
  String get expenseCreateReceipt => 'Hoá đơn / chứng từ';

  @override
  String get expenseCreatePublicInClub => 'Công khai trong CLB';

  @override
  String get expenseCreatePickReceipt => 'Chụp hoặc chọn ảnh hoá đơn';

  @override
  String get expenseCreateAttached => 'Đã đính kèm';

  @override
  String get expenseCreateUploading => 'Đang tải lên…';

  @override
  String get expenseCreateRemovePhoto => 'Xoá ảnh';

  @override
  String get expenseCreateFlow => 'LUỒNG DUYỆT';

  @override
  String get expenseCreateYouSend => 'Bạn gửi';

  @override
  String expenseCreateFlowNote(String bank) {
    return 'Bạn không thể tự duyệt yêu cầu do mình tạo. Sau khi được duyệt, Thủ quỹ chuyển khoản thật từ $bank ';
  }

  @override
  String get expenseCreateFlowNoteSuffix => ' và đính kèm biên lai vào sổ.';

  @override
  String get topupCodeExpiredToast => 'Mã đã hết hạn, đang tạo mã mới';

  @override
  String topupPurposeMonthly(int month) {
    return 'Quỹ tháng $month';
  }

  @override
  String topupPurposeTonightDate(String date) {
    return 'Buổi tối nay $date';
  }

  @override
  String get topupPurposeCustom => 'Khoản tuỳ chọn';

  @override
  String topupReceivedToast(String amount) {
    return 'Đã nhận $amount vào quỹ CLB';
  }

  @override
  String topupSafetyNote(String bank) {
    return 'Tiền chuyển thẳng vào tài khoản $bank của CLB. SmashClub chỉ đọc biến động để ghi sổ, không giữ tiền hộ. Chuyển sai nội dung? ';
  }

  @override
  String topupReportTreasurerToast(String name) {
    return 'Đã nhắn Thủ quỹ $name để đối soát thủ công';
  }

  @override
  String get topupReportTreasurer => 'Báo Thủ quỹ';

  @override
  String get topupTitle => 'Nạp quỹ QR';

  @override
  String get topupHistory => 'Lịch sử nạp';

  @override
  String get topupSaveQr => 'Lưu ảnh QR';

  @override
  String get topupSaveQrToast => 'Đã lưu ảnh mã QR vào thư viện';

  @override
  String topupWaitingBank(String bank) {
    return 'Đang chờ $bank báo có…';
  }

  @override
  String get topupSimulate => 'Giả lập: ngân hàng báo có';

  @override
  String get topupPurposeTonight => 'Buổi tối nay';

  @override
  String get topupEnterAmount => 'Nhập số tiền';

  @override
  String get topupWhichPurpose => 'Bạn nạp cho khoản nào?';

  @override
  String get topupCustomHint => 'Nhập số tiền, ví dụ 200.000';

  @override
  String get topupCustomHelper => 'Tối thiểu 10.000 ₫. Số tiền được tự định dạng.';

  @override
  String get topupWaitingTransfer => 'Chờ chuyển khoản';

  @override
  String get topupExpiresIn => 'Mã hết hạn sau';

  @override
  String get topupAmount => 'Số tiền';

  @override
  String get topupScanPrefix => 'Mở app ngân hàng bất kỳ, chọn ';

  @override
  String get topupScanQr => 'Quét mã QR';

  @override
  String get topupScanSuffix => '. Thông tin bên dưới sẽ tự điền.';

  @override
  String topupBankConfirmed(String bank) {
    return '$bank ĐÃ BÁO CÓ';
  }

  @override
  String get topupReceivedPrefix => 'Đã nhận ';

  @override
  String topupSuccessLine(String purpose, String name, String code) {
    return '$purpose · $name · khớp nội dung $code';
  }

  @override
  String get topupTime => 'Thời điểm';

  @override
  String get topupToAccount => 'Vào tài khoản';

  @override
  String get topupLedger => 'Ghi sổ quỹ';

  @override
  String get topupAutoReconciled => 'Đã đối soát tự động';

  @override
  String get topupCopy => 'Chép';

  @override
  String get topupBank => 'Ngân hàng';

  @override
  String get topupRealAccount => 'Tài khoản thật của CLB';

  @override
  String get topupAccountNo => 'Số tài khoản';

  @override
  String topupAccountNoCopied(String masked) {
    return 'Đã sao chép số tài khoản $masked';
  }

  @override
  String get topupAccountHolder => 'Chủ tài khoản';

  @override
  String get topupAmountCopied => 'Đã sao chép số tiền';

  @override
  String get topupTransferNote => 'Nội dung chuyển khoản ';

  @override
  String get topupRequired => '(bắt buộc)';

  @override
  String topupNoteCopied(String code) {
    return 'Đã sao chép nội dung $code';
  }

  @override
  String get topupCodePrefix => 'Mã ';

  @override
  String get topupCodeOnlyFor => ' chỉ dùng cho ';

  @override
  String get topupThisTopup => 'lần nạp này';

  @override
  String get topupCodeExpiry => ' và hết hạn sau 15 phút. Giữ nguyên nội dung để hệ thống khớp biến động với khoản nạp của bạn.';

  @override
  String get walletTitle => 'Quỹ CLB';

  @override
  String walletExportStatement(int month) {
    return 'Xuất sao kê tháng $month';
  }

  @override
  String walletExportStatementSub(String bank) {
    return 'PDF · đối soát $bank';
  }

  @override
  String walletExportingToast(int month) {
    return 'Đang xuất sao kê tháng $month (PDF)';
  }

  @override
  String get walletUpgradePro => 'Nâng cấp CLB Pro';

  @override
  String get walletUpgradeProSub => 'VietQR tự đối soát · duyệt chi nhiều cấp';

  @override
  String get walletTotalBooked => 'TỔNG QUỸ ĐÃ GHI SỔ';

  @override
  String get walletToggleBalance => 'Ẩn hoặc hiện số dư';

  @override
  String get walletShow => 'Hiện';

  @override
  String get walletHide => 'Ẩn';

  @override
  String walletReconciledAt(String bank, String time) {
    return 'Đối soát với $bank lúc $time hôm nay';
  }

  @override
  String walletSplitSemantics(String available, String held) {
    return 'Khả dụng $available, tạm giữ $held';
  }

  @override
  String get walletAvailable => 'Khả dụng';

  @override
  String get walletHeldTonight => 'Tạm giữ · buổi tối nay';

  @override
  String get walletTopup => 'Nạp quỹ';

  @override
  String get walletRequestExpense => 'Yêu cầu chi';

  @override
  String get walletApproveExpenses => 'Duyệt chi';

  @override
  String walletPendingCount(int count) {
    return '$count yêu cầu chi đang chờ duyệt';
  }

  @override
  String get walletNeedsTwo => '(cần 2 người)';

  @override
  String get walletCashflowTitle => 'Thu chi 6 tháng';

  @override
  String get walletIncome => 'Thu';

  @override
  String get walletExpense => 'Chi';

  @override
  String walletMonthToDate(int month, String date) {
    return 'Tháng $month (đến $date)';
  }

  @override
  String walletMonthYear(String month, int year) {
    return 'Tháng $month/$year';
  }

  @override
  String get walletIncomePrefix => 'Thu ';

  @override
  String get walletExpensePrefix => ' · Chi ';

  @override
  String get walletCashflowSemantics => 'Biểu đồ thu chi 6 tháng';

  @override
  String walletMixTitle(int month) {
    return 'Cơ cấu chi tháng $month';
  }

  @override
  String walletCategoryCount(int count) {
    return '$count hạng mục';
  }

  @override
  String get walletDebtTitle => 'Công nợ thành viên';

  @override
  String walletRemindDuesToast(String month, int count) {
    return 'Đã gửi nhắc đóng quỹ $month cho $count thành viên';
  }

  @override
  String get walletRemindDues => 'Nhắc đóng quỹ';

  @override
  String get walletExtend => 'Gia hạn';

  @override
  String walletDuesPerPerson(int month, String amount) {
    return 'Quỹ tháng $month · $amount/người';
  }

  @override
  String get walletLedger => 'Sổ giao dịch';

  @override
  String get walletExport => 'Xuất sao kê';

  @override
  String get walletBankNoteTitle => 'Tiền nằm ở tài khoản ngân hàng của CLB';

  @override
  String get walletBankHolderPrefix => ' · chủ TK ';

  @override
  String get walletBankNoteBody =>
      '. SmashClub chỉ ghi sổ và đối soát biến động, không giữ tiền hộ. Chi dưới 2.000.000 ₫ cần 1 người duyệt, từ 2.000.000 ₫ cần 2 người.';

  @override
  String matchTeamName(String team) {
    return 'Đội $team';
  }

  @override
  String matchTeamUpper(String team) {
    return 'ĐỘI $team';
  }

  @override
  String get matchOptions => 'Tuỳ chọn trận';

  @override
  String matchLiveIntervalSwitch(String team) {
    return 'Đội $team chạm 11 · nghỉ 60 giây và đổi sân!';
  }

  @override
  String matchLiveInterval(String team) {
    return 'Đội $team chạm 11 · nghỉ 60 giây';
  }

  @override
  String get matchLiveBreakSwitch => 'Nghỉ & đổi sân';

  @override
  String get matchLiveBreakInGame => 'Nghỉ giữa game';

  @override
  String matchLiveGameWon(String team, int game, int a, int b) {
    return 'Đội $team thắng game $game · $a–$b. Đổi sân!';
  }

  @override
  String get matchLiveBreakBetweenGames => 'Nghỉ giữa hai game';

  @override
  String matchLiveMatchWon(String team) {
    return 'Đội $team thắng trận!';
  }

  @override
  String matchLiveUndone(int a, int b) {
    return 'Đã hoàn tác · $a–$b';
  }

  @override
  String matchLiveServeFixed(String team, String name) {
    return 'Đã sửa quyền giao: Đội $team · $name giao';
  }

  @override
  String get matchLiveWakeOn => 'Màn hình sẽ luôn sáng trong lúc ghi điểm';

  @override
  String get matchLiveWakeOff => 'Đã tắt giữ màn hình sáng';

  @override
  String get matchLiveNotFinishedTitle => 'Trận chưa kết thúc';

  @override
  String matchLiveNotFinishedBody(int game, int a, int b, int wonA, int wonB) {
    return 'Đang game $game · $a–$b (game $wonA–$wonB). Một đội cần thắng 2 game thì kết quả mới được ghi Elo.';
  }

  @override
  String get matchLiveKeepScoring => 'Tiếp tục ghi điểm';

  @override
  String get matchLiveSimulate => 'Mô phỏng nhanh đến hết trận';

  @override
  String get matchLiveCancelMatch => 'Hủy trận (không tính Elo)';

  @override
  String get matchLiveCancelled => 'Đã hủy trận · không tính Elo, sân 3 được trả lại';

  @override
  String matchLiveMatchOver(int wonA, int wonB) {
    return 'Hết trận · $wonA–$wonB';
  }

  @override
  String matchLiveGameTo21(int game) {
    return 'Game $game · chạm 21';
  }

  @override
  String get matchLiveServeDiagram => 'Sơ đồ giao cầu';

  @override
  String get matchLiveFinished => 'Trận đã kết thúc';

  @override
  String matchLiveServeBox(String team, String box) {
    return '$team giao · ô $box';
  }

  @override
  String get matchLiveBoxRight => 'phải (chẵn)';

  @override
  String get matchLiveBoxLeft => 'trái (lẻ)';

  @override
  String get matchLiveUndo => 'Hoàn tác';

  @override
  String get matchLiveSwitchServe => 'Đổi giao cầu';

  @override
  String get matchLiveBreak60 => 'Nghỉ 60s';

  @override
  String get matchLiveKeepScreenOn => 'Giữ màn hình sáng';

  @override
  String get matchLiveWakeOnHint => 'Đang bật · màn hình không tự tắt';

  @override
  String get matchLiveWakeOffHint => 'Không tự tắt màn hình khi đang ghi điểm';

  @override
  String matchLiveTimeline(int game) {
    return 'Diễn biến game $game';
  }

  @override
  String get matchLiveTimelineSuffix => ' điểm · mới nhất bên phải';

  @override
  String get matchLiveNoPoints => 'Game mới · chưa có điểm';

  @override
  String get matchLiveEloPending => 'Elo đang chờ';

  @override
  String get matchIfTeamAWins => 'Nếu A thắng';

  @override
  String get matchIfTeamBWins => 'Nếu B thắng';

  @override
  String get matchLiveEloNote => 'Elo được ghi khi đội trưởng hai bên xác nhận hoặc quét mã QR sau trận.';

  @override
  String matchLiveTitle(String court) {
    return '$court · Trực tiếp';
  }

  @override
  String get matchLiveLinkCopied => 'Đã sao chép link livescore cho khán giả';

  @override
  String get matchLiveShareLivescore => 'Chia sẻ livescore';

  @override
  String get matchLiveFinishAndElo => 'Kết thúc & xem Elo';

  @override
  String get matchLiveFinishMatch => 'Kết thúc trận';

  @override
  String get matchLiveBadge => 'TRỰC TIẾP';

  @override
  String get matchLiveGamesWon => 'Số game thắng';

  @override
  String get matchLiveServing => 'GIAO';

  @override
  String matchLiveTeamWonMatch(String team, int wonA, int wonB) {
    return 'Đội $team thắng trận $wonA–$wonB';
  }

  @override
  String get matchLiveGoldenPoint => 'ĐIỂM VÀNG · AI CHẠM 30 THẮNG';

  @override
  String get matchLiveDeuce => 'DEUCE · phải hơn 2 điểm';

  @override
  String matchLiveMatchPoint(String team) {
    return 'MATCH POINT · Đội $team';
  }

  @override
  String matchLiveGamePoint(String team) {
    return 'GAME POINT · Đội $team';
  }

  @override
  String get matchLiveServerPrefix => 'Giao: ';

  @override
  String get matchLiveReceiverPrefix => 'nhận: ';

  @override
  String get matchKindMd => 'Đôi nam';

  @override
  String get matchKindXd => 'Đôi nam nữ';

  @override
  String get matchKindWd => 'Đôi nữ';

  @override
  String get matchYou => 'Bạn';

  @override
  String matchSetupNotEligible(String name, String kind) {
    return '$name không phù hợp nội dung $kind';
  }

  @override
  String get matchSetupTeamFull => 'Đủ 4 người rồi — bỏ chọn một người trước';

  @override
  String get matchSetupNotEnough => 'Chưa đủ 4 người phù hợp nội dung này';

  @override
  String matchSetupBalanced(int diff) {
    return 'Đã ghép cân bằng nhất · chênh $diff Elo TB';
  }

  @override
  String get matchSetupDrawDone => 'Bốc thăm ngẫu nhiên xong';

  @override
  String get matchSetupFewWomen => 'Mới có 2 nữ check-in — cần 4 người cho đôi nữ';

  @override
  String get matchSetupFormatTitle => 'Thể thức trận';

  @override
  String get matchSetupFormatSubtitle => 'Luật tính điểm rally theo BWF';

  @override
  String get matchSetupGameCount => 'Số game';

  @override
  String matchSetupGames(int count) {
    return '$count game';
  }

  @override
  String get matchSetupBestOf3 => 'Thắng 2/3 game';

  @override
  String get matchSetupPointsPerGame => 'Điểm mỗi game';

  @override
  String get matchSetupRulesNote => 'Từ 20–20 phải hơn 2 điểm; 29–29 thì ai chạm 30 thắng. Nghỉ 60 giây khi một đội chạm 11.';

  @override
  String get matchSetupFormatUpdated => 'Đã cập nhật thể thức';

  @override
  String get matchSetupPickFour => 'Chọn đủ 4 người trước khi bắt đầu';

  @override
  String matchSetupFormatSummary(int games, int points) {
    return '$games game · chạm $points';
  }

  @override
  String get matchSetupRandomDraw => 'Bốc thăm ngẫu nhiên';

  @override
  String get matchSetupAutoHint => 'Chọn 4 người cân Elo nhất, ưu tiên người chờ lâu';

  @override
  String get matchSetupTitle => 'Ghép cặp & tạo trận';

  @override
  String get matchSetupDraftSaved => 'Đã lưu nháp · trận xếp hàng chờ sân 3';

  @override
  String get matchSetupStart => 'Bắt đầu trận & ghi điểm';

  @override
  String matchSetupCourtFree(String court) {
    return '$court trống';
  }

  @override
  String get matchSetupCheckedInSuffix => ' đã check-in';

  @override
  String get matchSetupNature => 'TÍNH CHẤT';

  @override
  String get matchSetupRated => 'Xếp hạng';

  @override
  String get matchSetupFriendly => 'Giao hữu';

  @override
  String get matchSetupNoElo => 'Không tính Elo';

  @override
  String get matchSetupFormat => 'THỂ THỨC';

  @override
  String get matchSetupChange => 'Đổi';

  @override
  String get matchSetupDeuceNote => 'Deuce +2 · tối đa 30';

  @override
  String matchSetupLineup(String court) {
    return '$court · ĐỘI HÌNH';
  }

  @override
  String get matchSetupTapToSwap => 'Chạm người bên dưới để đổi';

  @override
  String matchSetupNeedMore(int count) {
    return 'Cần thêm $count người';
  }

  @override
  String get matchSetupTotalPrefix => 'Tổng ';

  @override
  String get matchSetupAvgSep => ' · TB ';

  @override
  String get matchSetupPickPlayer => 'Chọn người';

  @override
  String get matchSetupForecastNeedFour => 'Chọn đủ 4 người để xem dự báo';

  @override
  String get matchSetupForecastFriendly => 'Trận giao hữu — không tính Elo';

  @override
  String get matchSetupForecastTitle => 'Dự kiến biến động Elo';

  @override
  String get matchSetupForecastFormula => 'Δ = 32 × (kết quả − khả năng thắng theo Elo TB đội). Cả hai người cùng đội nhận cùng mức.';

  @override
  String matchSetupWaited(int count) {
    return 'chờ $count lượt';
  }

  @override
  String get matchSetupIneligible => 'không phù hợp';

  @override
  String get matchSetupAutoPair => 'Ghép cặp tự động';

  @override
  String get matchSetupCheckedInPrefix => 'Đã check-in ';

  @override
  String matchSetupEligibleCount(int count) {
    return '($count phù hợp)';
  }

  @override
  String get matchSetupWinChance => 'khả năng thắng';

  @override
  String get matchCourtSemantics => 'Sân cầu lông nhìn từ trên xuống';

  @override
  String get matchResultBadge => 'KẾT QUẢ';

  @override
  String matchResultTeamWon(String team, int won, int lost) {
    return 'Đội $team thắng $won–$lost';
  }

  @override
  String matchResultTierUp(String tier) {
    return 'Bạn lên hạng $tier!';
  }

  @override
  String get matchResultConfirmCode => 'Mã xác nhận';

  @override
  String get matchResultShowQr => 'Đưa mã QR cho đội trưởng đội B quét để xác nhận';

  @override
  String get matchResultViewLeaderboard => 'Xem BXH';

  @override
  String get matchResultYouSuffix => ' (bạn)';

  @override
  String matchResultConfirmStatus(String confirmed, String waiting) {
    return '$confirmed đã xác nhận · đang chờ $waiting (đội B)';
  }

  @override
  String matchSetupKicker(String day, String date, String court) {
    return 'Buổi $day · $date · $court';
  }

  @override
  String get auditChainHint => 'Sửa bất kỳ bản ghi nào cũng làm hash không khớp với khối sau và bị phát hiện.';

  @override
  String auditRehashing(String block) {
    return 'Tính lại hash khối $block và so với khối sau…';
  }

  @override
  String auditChainIntactToast(int ok, int total) {
    return 'Chuỗi nhật ký toàn vẹn · $ok/$total khối khớp';
  }

  @override
  String get adminPrivacyNoteDevicePrefix => 'Nhật ký chỉ lưu thiết bị và IP đã che, ';

  @override
  String get adminPrivacyNoGps => 'không lưu vị trí GPS';

  @override
  String get adminPrivacyNoteMembersSuffix => '. Thành viên thường xem được bản rút gọn, không thấy IP.';

  @override
  String get securityLogTitle => 'Nhật ký bảo mật';

  @override
  String auditRecordTitle(String id) {
    return 'Bản ghi #$id';
  }

  @override
  String auditLinkCopied(String id) {
    return 'Đã sao chép link bản ghi #$id';
  }

  @override
  String get auditDownloadPdf => 'Tải PDF';

  @override
  String auditPdfGenerating(String id) {
    return 'Đang tạo PDF bản ghi #$id có chữ ký của server';
  }

  @override
  String get auditVerify => 'Xác minh toàn vẹn';

  @override
  String get auditVerifying => 'Đang kiểm tra…';

  @override
  String get auditVerified => 'Đã xác minh';

  @override
  String get auditTypeLimitChange => 'Đổi hạn mức';

  @override
  String get auditImmutable => 'Đã ghi · không thể sửa';

  @override
  String get auditAfter => 'SAU';

  @override
  String get auditBefore => 'TRƯỚC';

  @override
  String auditAppliedAt(String time) {
    return 'áp dụng ngay lúc $time';
  }

  @override
  String get auditLimitPerItem => 'hạn mức tự duyệt / khoản';

  @override
  String get auditBeforeAfter => 'Trước và sau';

  @override
  String get auditChangeDetails => 'Chi tiết thay đổi';

  @override
  String get auditAuthMethod => 'Phương thức xác thực';

  @override
  String get auditValid => 'Hợp lệ';

  @override
  String get auditDevice => 'Thiết bị';

  @override
  String get auditTrusted => 'Tin cậy';

  @override
  String get auditIpAddress => 'Địa chỉ IP';

  @override
  String get auditMasked => 'đã che';

  @override
  String get auditNotChecked => 'Chưa kiểm tra';

  @override
  String get auditChecking => 'Đang kiểm tra';

  @override
  String get auditIntact => 'Toàn vẹn';

  @override
  String get auditHashChain => 'CHUỖI HASH';

  @override
  String get auditLinkedToPrevious => 'Bản ghi nối với bản ghi trước';

  @override
  String get auditRecordHash => 'Hash bản ghi';

  @override
  String auditHashCopied(String hash) {
    return 'Đã sao chép hash $hash';
  }

  @override
  String get auditPrevHash => 'Hash bản ghi trước';

  @override
  String get auditAlgorithm => 'Thuật toán';

  @override
  String auditBlocksMatch(int ok, int total) {
    return '$ok/$total khối khớp hash.';
  }

  @override
  String auditNeverModified(String id) {
    return ' Bản ghi #$id chưa từng bị sửa.';
  }

  @override
  String get securityLogExportReady => 'Báo cáo kiểm toán 30 ngày đã sẵn sàng';

  @override
  String get securityLogFilterRole => 'Đổi quyền';

  @override
  String get securityLogFilterSpend => 'Duyệt chi';

  @override
  String get securityLogFilterLogin => 'Đăng nhập lạ';

  @override
  String get securityLogEmpty => 'Không có sự kiện nào thuộc loại này';

  @override
  String get securityLogHashNote =>
      'Mỗi bản ghi chứa hash của bản ghi trước, nên mọi chỉnh sửa đều làm đứt chuỗi và bị phát hiện ngay. Nhật ký chỉ lưu thiết bị và IP, ';

  @override
  String get securityLogSearch => 'Tìm trong nhật ký';

  @override
  String get securityLogAdvancedFilter => 'Lọc nâng cao';

  @override
  String get securityLogAdvancedFilterSoon => 'Lọc theo người thực hiện và khoảng ngày — bản sau';

  @override
  String get securityLogExport => 'Xuất báo cáo kiểm toán (PDF)';

  @override
  String securityLogExporting(int count) {
    return 'Đang ký và xuất $count bản ghi…';
  }

  @override
  String get securityLogExported => 'Đã gửi báo cáo tới email Ban quản trị';

  @override
  String get securityLogChainIntact => 'Chuỗi nhật ký toàn vẹn';

  @override
  String get securityLogAppendOnly => 'Chỉ ghi thêm · không ai sửa hay xoá được, kể cả Chủ nhiệm';

  @override
  String get securityLogStatEvents => 'sự kiện / 30 ngày';

  @override
  String get securityLogStatHashOk => 'khối khớp hash';

  @override
  String get securityLogStatOddLogins => 'đăng nhập lạ';

  @override
  String get securityLogLatestPrefix => 'mới nhất ';

  @override
  String securityLogDayCount(int count) {
    return '$count sự kiện';
  }

  @override
  String get securityLogOtpVerified => 'Đã xác thực OTP';

  @override
  String get securityLogNoRoleAction => 'Không có thao tác quyền';

  @override
  String get stepUpTitle => 'Xác thực lại để lưu';

  @override
  String stepUpSubtitle(String name) {
    return 'Thay đổi quyền của $name là thao tác nhạy cảm. Cần xác nhận đúng là bạn.';
  }

  @override
  String get stepUpStepOtp => 'Mã OTP';

  @override
  String get stepUpStepLog => 'Ghi nhật ký';

  @override
  String get stepUpWillLog => 'SẼ GHI VÀO NHẬT KÝ';

  @override
  String get stepUpLater => 'Để sau';

  @override
  String get stepUpFaceOk => 'FaceID khớp';

  @override
  String get stepUpFaceScanning => 'Đang quét khuôn mặt…';

  @override
  String stepUpTrustedDevice(String device) {
    return '$device · thiết bị tin cậy';
  }

  @override
  String get stepUpEnterOtp => 'Nhập mã 6 số đã gửi qua Zalo';

  @override
  String get stepUpFillDemo => 'Điền mã demo';

  @override
  String get stepUpExpiresIn => 'Mã hết hạn sau ';

  @override
  String get stepUpResent => 'Đã gửi lại mã OTP qua Zalo';

  @override
  String get stepUpResend => 'Gửi lại';

  @override
  String get adminRoleChairman => 'Chủ nhiệm';

  @override
  String get adminRoleTreasurer => 'Thủ quỹ';

  @override
  String get adminRoleReferee => 'Ban chuyên môn';

  @override
  String get memberAccessLockChairmanTransfer => 'Chủ nhiệm phải chuyển giao cho người khác trước khi đổi vai trò';

  @override
  String memberAccessLockSingleChairman(String name) {
    return 'CLB chỉ có 1 Chủ nhiệm ($name). Muốn đổi phải qua luồng chuyển giao.';
  }

  @override
  String get memberAccessLockCurrentChairman => 'Chủ nhiệm hiện tại · đổi qua luồng chuyển giao';

  @override
  String memberAccessLockDebt(String amount) {
    return 'Đang nợ $amount — tất toán trước khi nhận vai trò quản trị';
  }

  @override
  String get memberAccessOn => 'Bật';

  @override
  String get memberAccessOff => 'Tắt';

  @override
  String get memberAccessFieldRole => 'Vai trò';

  @override
  String get memberAccessFieldLimit => 'Hạn mức duyệt chi';

  @override
  String get memberAccessNone => 'Không có';

  @override
  String get memberAccessFieldScale => 'Quy mô giải';

  @override
  String get memberAccessFieldEloAdj => 'Chỉnh Elo sau trận';

  @override
  String get memberAccessFieldDraw => 'Bốc thăm & xếp lịch';

  @override
  String get memberAccessFieldReg => 'Đăng ký buổi';

  @override
  String get memberAccessFieldRanked => 'Trận xếp hạng';

  @override
  String get memberAccessFieldFeed => 'Đăng bài & bình luận';

  @override
  String get memberAccessNoChanges => 'Chưa có thay đổi nào để lưu';

  @override
  String memberAccessSaved(String id) {
    return 'Đã lưu · ghi nhật ký #$id';
  }

  @override
  String get memberAccessNotePrefix => 'Bấm Lưu sẽ yêu cầu ';

  @override
  String get memberAccessNoteAuth => 'FaceID + mã OTP';

  @override
  String get memberAccessNoteMiddle => '. Thay đổi được ghi vào ';

  @override
  String get memberAccessNoteSuffix => ', nối hash với bản ghi trước; không ai sửa hay xoá được.';

  @override
  String get memberAccessKicker => 'CLB Smashers Q7 · Phân quyền';

  @override
  String get memberAccessTitle => 'Quyền của thành viên';

  @override
  String get memberAccessHelp => 'Trợ giúp';

  @override
  String get memberAccessHelpToast => 'Chỉ Chủ nhiệm được gán vai trò. Người đang nợ không nhận vai trò quản trị.';

  @override
  String get memberAccessYouSuffix => ' (bạn)';

  @override
  String memberAccessRestrictedDebt(String amount) {
    return 'Bị hạn chế · nợ $amount';
  }

  @override
  String get memberAccessJustJoined => 'Vừa tham gia';

  @override
  String get memberAccessNoDebtChip => 'Không nợ';

  @override
  String get memberAccessRestrictedByDebt => ' · đang hạn chế do nợ';

  @override
  String get memberAccessPermNew => '+ mới';

  @override
  String get memberAccessPermRemoved => '− bỏ';

  @override
  String get memberAccessPickRole => 'Chọn vai trò';

  @override
  String get memberAccessOneRole => '1 vai trò / người';

  @override
  String get memberAccessRolePerms => 'Quyền đi kèm vai trò';

  @override
  String memberAccessPermCount(int count) {
    return '$count quyền';
  }

  @override
  String memberAccessRoleLocked(String role, String reason) {
    return '$role, bị khoá: $reason';
  }

  @override
  String get memberAccessCurrent => 'Hiện tại';

  @override
  String get memberAccessStartTransfer => 'Bắt đầu chuyển giao';

  @override
  String get memberAccessTransferToast => 'Chuyển giao Chủ nhiệm: người nhận phải đồng ý và cả hai cùng xác thực lại';

  @override
  String memberAccessLimitWhyChairman(String amount) {
    return 'Chủ nhiệm không có hạn mức riêng: là người duyệt thứ hai cho mọi khoản từ $amount.';
  }

  @override
  String memberAccessLimitWhyDebt(String name) {
    return 'Hạn mức chỉ dành cho Thủ quỹ. $name đang nợ nên không thể nhận vai trò này.';
  }

  @override
  String get memberAccessLimitWhyRole => 'Hạn mức duyệt chi chỉ áp dụng cho Thủ quỹ. Đổi vai trò ở tab Vai trò để cấp hạn mức.';

  @override
  String get memberAccessNoDebtTitle => 'Không có công nợ';

  @override
  String memberAccessDuesPaid(String amount) {
    return 'Đã đóng quỹ tháng 11 · $amount';
  }

  @override
  String get memberAccessFundDebt => 'CÔNG NỢ QUỸ';

  @override
  String get memberAccessRestrictedSince => 'Bị hạn chế quyền từ 13/11 · tự gỡ khi tất toán';

  @override
  String get memberAccessRemindVietQr => 'Nhắc qua VietQR';

  @override
  String memberAccessReminderSent(String amount, String name, String memo) {
    return 'Đã gửi VietQR nhắc nợ $amount cho $name (nội dung $memo)';
  }

  @override
  String get memberAccessGrace7 => 'Gia hạn nợ 7 ngày';

  @override
  String get memberAccessDebtRestrictions => 'Hạn chế khi đang nợ';

  @override
  String get memberAccessTemporary => 'tạm thời';

  @override
  String get memberAccessRegTitle => 'Đăng ký buổi giao lưu';

  @override
  String get memberAccessRegSubtitle => 'Tắt: không giữ slot của người đã đóng quỹ';

  @override
  String get memberAccessRankedTitle => 'Trận xếp hạng Elo';

  @override
  String get memberAccessRankedSubtitle => 'Vẫn được ghép khi có người mời';

  @override
  String get memberAccessFeedSubtitle => 'Trên Bảng tin CLB';

  @override
  String get memberAccessPeakTitle => 'Giữ sân giờ cao điểm';

  @override
  String get memberAccessPeakSubtitle => 'Tự khoá khi nợ trên 300.000 ₫';

  @override
  String get memberAccessLimitHeader => 'HẠN MỨC TỰ DUYỆT / KHOẢN';

  @override
  String memberAccessBefore(String value) {
    return 'Trước: $value';
  }

  @override
  String get memberAccessActive => 'Đang áp dụng';

  @override
  String memberAccessMillionShort(int n) {
    return '${n}tr';
  }

  @override
  String get memberAccessDualPrefix => 'Khoản từ ';

  @override
  String get memberAccessDualMiddle => ' luôn cần ';

  @override
  String get memberAccessDualApprovers => '2 người duyệt';

  @override
  String get memberAccessDualSuffix => ' (Thủ quỹ + Chủ nhiệm). Người tạo yêu cầu không được tự duyệt.';

  @override
  String get memberAccessPendingRequests => 'ÁP VÀO YÊU CẦU ĐANG CHỜ';

  @override
  String get memberAccessNeedsDual => 'Cần 2 người duyệt: Thủ quỹ + Chủ nhiệm';

  @override
  String memberAccessSelfApprove(String name) {
    return '$name tự duyệt được';
  }

  @override
  String get memberAccessOverLimit => 'Vượt hạn mức → chuyển Chủ nhiệm';

  @override
  String get memberAccessGotoRoleTab => 'Sang tab Vai trò';

  @override
  String get memberAccessProAuthority => 'Thẩm quyền chuyên môn';

  @override
  String memberAccessProWhyDebt(String name, String amount) {
    return '$name đang nợ $amount nên không thể nhận vai trò Ban chuyên môn.';
  }

  @override
  String get memberAccessProWhyRole => 'Chỉ Ban chuyên môn và Chủ nhiệm có quyền điều hành giải và chỉnh Elo.';

  @override
  String get memberAccessMaxScale => 'QUY MÔ GIẢI TỐI ĐA ĐƯỢC ĐIỀU HÀNH';

  @override
  String memberAccessScalePairs(int pairs, int players) {
    return 'tối đa $pairs cặp · $players VĐV';
  }

  @override
  String get memberAccessProPerms => 'Quyền chuyên môn';

  @override
  String get memberAccessEloAdjSubtitle => 'Cần biên bản xác nhận của cả 2 đội · K = 32';

  @override
  String get memberAccessDrawTitle => 'Bốc thăm & xếp lịch giải';

  @override
  String get memberAccessDrawSubtitle => 'Chia bảng cân bằng theo Elo';

  @override
  String get memberAccessPairingTitle => 'Ghép cặp buổi giao lưu';

  @override
  String get memberAccessPairingSubtitle => 'Luôn bật với Ban chuyên môn';

  @override
  String get memberAccessUnsaved => 'Thay đổi chưa lưu';

  @override
  String memberAccessItemCount(int count) {
    return '$count mục';
  }

  @override
  String get memberAccessNoChangesHint => 'Chưa có thay đổi. Chọn vai trò, kéo hạn mức hoặc bật tắt quyền để bắt đầu.';

  @override
  String memberAccessSaveSemantics(int count) {
    return 'Lưu thay đổi, $count mục';
  }

  @override
  String get memberAccessSaveChanges => 'Lưu thay đổi';

  @override
  String get memberAccessTabRole => 'Vai trò';

  @override
  String get memberAccessTabFinance => 'Tài chính';

  @override
  String get memberAccessTabPro => 'Chuyên môn';

  @override
  String get scanCodeHint => 'Không có chữ O, I, số 0, 1';

  @override
  String get scanNotSmashClub => 'QR không thuộc SmashClub';

  @override
  String scanCodeLength(int count) {
    return '$count/6 ký tự';
  }

  @override
  String get scanCodeRejected => 'Không dùng O, I, 0, 1 trong mã';

  @override
  String get scanCodeFound => 'Đã tìm thấy';

  @override
  String scanCodeNotFound(String code) {
    return 'Không tìm thấy mã $code';
  }

  @override
  String scanCodeInvalidToast(String code) {
    return 'Mã $code không tồn tại hoặc đã hết hạn';
  }

  @override
  String get scanCodeRetry => 'Thử lại · kiểm tra mã trên lời mời';

  @override
  String get scanTorchOnToast => 'Giả lập: đèn flash bật';

  @override
  String get scanTorchOffToast => 'Giả lập: đèn flash tắt';

  @override
  String get scanTitle => 'Quét mã QR';

  @override
  String get scanSubtitle => 'Buổi giao lưu hoặc lời mời vào CLB';

  @override
  String get scanTorch => 'Đèn flash';

  @override
  String get scanSimHeader => 'GIẢ LẬP QUÉT (DEMO)';

  @override
  String get scanSimSession => 'Quét QR buổi tối nay';

  @override
  String scanSimClub(String club) {
    return 'Quét QR CLB $club';
  }

  @override
  String get scanOrEnterCode => 'Hoặc nhập mã 6 ký tự';

  @override
  String get scanPickFromGallery => 'Chọn ảnh QR từ thư viện';

  @override
  String get scanPickFromGalleryToast => 'Chọn ảnh chụp màn hình có QR · bản sau sẽ đọc được QR từ ảnh';

  @override
  String get scanStatusOpening => 'Đang mở camera…';

  @override
  String get scanStatusSimulated => 'Camera sẽ có ở bản app thật · đang giả lập';

  @override
  String get scanStatusDetecting => 'Đang nhận diện…';

  @override
  String get scanStatusLocked => 'Đã nhận mã';

  @override
  String get scanSimulatedHint => 'Dùng nút giả lập hoặc nhập mã bên dưới';

  @override
  String get scanResultSession => 'BUỔI GIAO LƯU · ';

  @override
  String get scanResultClub => 'LỜI MỜI VÀO CLB · ';

  @override
  String get inviteCodeFieldLabel => 'Mã mời 6 ký tự';

  @override
  String get notificationsCatMatch => 'Buổi & trận';

  @override
  String get notificationsCatFund => 'Quỹ';

  @override
  String get notificationsCatClub => 'CLB';

  @override
  String get notificationsGroupToday => 'Hôm nay';

  @override
  String get notificationsGroupYesterday => 'Hôm qua';

  @override
  String get notificationsGroupWeek => 'Tuần này';

  @override
  String get notificationsNoneUnread => 'Không còn thông báo chưa đọc';

  @override
  String notificationsMarkedRead(int count) {
    return 'Đã đánh dấu $count thông báo là đã đọc';
  }

  @override
  String get notificationsEmptyTitle => 'Không có thông báo nào';

  @override
  String get notificationsEmptyMessage => 'Mục này đã trống. Thông báo mới sẽ hiện ở đây.';

  @override
  String get notificationsAllSeen => 'Bạn đã xem hết thông báo 7 ngày qua';

  @override
  String get notificationsKicker => 'Trung tâm';

  @override
  String get notificationsAllRead => 'Đã đọc hết';

  @override
  String get notificationsMarkAllRead => 'Đánh dấu đã đọc';

  @override
  String notificationsInboxHeader(String club) {
    return 'HỘP THƯ · CLB $club';
  }

  @override
  String get notificationsSummaryPrefix => 'Bạn có ';

  @override
  String notificationsSummaryCount(int count) {
    return '$count thông báo mới';
  }

  @override
  String get notificationsSummarySuffix => ' hôm nay';

  @override
  String get notificationsSummaryAllRead => 'Bạn đã đọc hết thông báo 🎉';

  @override
  String get notificationsSwipeToDelete => 'Vuốt để xoá';

  @override
  String get notificationsDeleted => 'Đã xoá thông báo';

  @override
  String notificationsTonightAt(String time) {
    return 'TỐI NAY $time';
  }

  @override
  String get notificationsRegisteredSuffix => ' đã đăng ký';

  @override
  String get notificationsViewSession => 'Xem buổi';

  @override
  String notificationsWonScore(String score) {
    return 'THẮNG $score';
  }

  @override
  String get notificationsNewElo => 'Elo mới';

  @override
  String get notificationsDuesReminder => 'NHẮC ĐÓNG QUỸ';

  @override
  String get notificationsDaysLeftPrefix => 'Còn ';

  @override
  String notificationsDays(int count) {
    return '$count ngày';
  }

  @override
  String get notificationsPayNow => 'Đóng ngay';

  @override
  String notificationsJoinRejectedToast(String name) {
    return 'Đã từ chối yêu cầu của $name';
  }

  @override
  String get notificationsApproveIntoClub => 'Duyệt vào CLB';

  @override
  String notificationsJoinApprovedToast(String name, String club) {
    return 'Đã duyệt $name vào CLB $club';
  }

  @override
  String notificationsJoinApproved(int count) {
    return 'Đã duyệt · CLB có $count thành viên';
  }

  @override
  String get notificationsJoinRejected => 'Đã từ chối yêu cầu';

  @override
  String get notificationsUndo => 'Hoàn tác';

  @override
  String get notificationsJoinRequest => 'YÊU CẦU GIA NHẬP';

  @override
  String get notificationsNoElo => 'Chưa có Elo';

  @override
  String notificationsInviteLinkOf(String name) {
    return 'link mời của $name';
  }

  @override
  String get notificationsAccept => 'Chấp nhận';

  @override
  String notificationsWelcomeToast(String club) {
    return 'Chào mừng bạn đến $club!';
  }

  @override
  String notificationsJoinedClub(String club) {
    return 'Đã vào $club';
  }

  @override
  String get notificationsMyClubs => 'CLB của tôi';

  @override
  String get notificationsInviteSkipped => 'Đã bỏ qua lời mời';

  @override
  String get offlineReconnectedToast => 'Đã kết nối lại';

  @override
  String offlinePendingTitle(int count) {
    return '$count thay đổi chờ đồng bộ';
  }

  @override
  String get offlinePendingSubtitle => 'Đã lưu an toàn trên máy, sẽ tự gửi lên khi có mạng.';

  @override
  String get offlinePendingChip => 'Chờ';

  @override
  String get offlineRetryConnection => 'Thử lại kết nối';

  @override
  String get offlineChecking => 'Đang kiểm tra mạng…';

  @override
  String get offlineConnected => 'Đã kết nối';

  @override
  String get offlineContinueScoring => 'Tiếp tục ghi điểm offline';

  @override
  String get offlineAutoSave => 'TỰ LƯU';

  @override
  String get offlineKicker => 'Hệ thống';

  @override
  String get offlineTitle => 'Mất kết nối';

  @override
  String get offlineChipConnected => 'ĐÃ KẾT NỐI';

  @override
  String get offlineChipDisconnected => 'MẤT KẾT NỐI MẠNG';

  @override
  String get offlineHeadingOnline => 'Đã có mạng trở lại';

  @override
  String get offlineHeadingOffline => 'Không có kết nối Internet';

  @override
  String get offlineBody => 'Kiểm tra Wi-Fi hoặc 4G. Điểm số trận đang ghi vẫn được lưu trên máy và sẽ đồng bộ khi có mạng.';

  @override
  String offlineSynced(int count) {
    return 'Đã đồng bộ $count thay đổi';
  }

  @override
  String get offlinePendingSuffix => ' thay đổi chờ đồng bộ';

  @override
  String get offlineOtherErrors => 'Lỗi khác';

  @override
  String get offlineSupport => 'Hỗ trợ sự cố';

  @override
  String get offlineNotFoundTitle => 'Không tìm thấy';

  @override
  String get offlineNotFoundBody => 'Buổi hoặc CLB đã bị xoá, hoặc mã mời đã hết hạn.';

  @override
  String get offlineGoHome => 'Về Trang chủ';

  @override
  String get offlineErrorTitle => 'Có lỗi xảy ra';

  @override
  String get offlineErrorCode => 'Mã lỗi';

  @override
  String get offlineReportError => 'Báo lỗi';

  @override
  String offlineReportedToast(String code) {
    return 'Đã gửi báo lỗi $code cho đội SmashClub';
  }

  @override
  String get offlineServerBusyToast => 'Máy chủ vẫn đang bận, thử lại sau ít phút';

  @override
  String get offlineSeeAllStates => 'Xem toàn bộ mẫu trạng thái';

  @override
  String get offlineBannerOnline => 'Đã kết nối lại';

  @override
  String get offlineBannerOffline => 'Đang ngoại tuyến';

  @override
  String offlineBannerSyncing(int count) {
    return ' · đang đồng bộ $count thay đổi';
  }

  @override
  String get offlineBannerWillSync => ' · dữ liệu sẽ đồng bộ khi có mạng';

  @override
  String offlineCopyErrorCode(String code) {
    return 'Sao chép mã lỗi $code';
  }

  @override
  String offlineErrorCodeCopied(String code) {
    return 'Đã sao chép mã lỗi $code';
  }

  @override
  String get statesIntro => 'Bộ mẫu cho các trạng thái mất mạng, lỗi, chưa có dữ liệu và khung tải (skeleton) dùng chung trong SmashClub.';

  @override
  String get statesOfflineDesc => 'Kiểm tra Wi-Fi hoặc 4G. Điểm số trận đang ghi vẫn được lưu và sẽ đồng bộ khi có mạng.';

  @override
  String get statesScoreOffline => 'Ghi điểm offline';

  @override
  String get statesNotFoundChip => 'LỖI 404 · KHÔNG TÌM THẤY';

  @override
  String get statesNotFoundTitle => 'Không tìm thấy nội dung';

  @override
  String get statesNotFoundDesc => 'Buổi hoặc CLB này đã bị xoá, hoặc mã mời đã hết hạn.';

  @override
  String get statesServerChip => 'LỖI 500 · MÁY CHỦ';

  @override
  String get statesServerDesc => 'SmashClub đang gặp sự cố, chúng tôi đã ghi nhận và đang xử lý.';

  @override
  String statesReportedToast(String code) {
    return 'Đã gửi báo lỗi $code';
  }

  @override
  String get statesEmptyChip => 'CHƯA CÓ DỮ LIỆU';

  @override
  String get statesEmptyTitle => 'Lịch đấu trống tuần này';

  @override
  String get statesEmptyDesc => 'Bạn chưa có buổi giao lưu nào tuần này. Tạo buổi mới cho CLB hoặc tham gia kèo đang mở.';

  @override
  String get statesCreateSession => 'Tạo buổi';

  @override
  String get statesFindOpenGames => 'Tìm kèo mở';

  @override
  String get statesKicker => 'Mẫu hiển thị';

  @override
  String get statesTitle => 'Trạng thái lỗi & rỗng';

  @override
  String get statesOfflineStripData => ' · dữ liệu lưu trên máy';

  @override
  String get statesSkeletonHeader => 'SKELETON (SHIMMER)';

  @override
  String get statesReload => 'Tải lại';

  @override
  String get statesSkeletonHintPrefix => 'Dùng class ';

  @override
  String get statesSkeletonHintSuffix => ' · tự thay bằng nội dung thật khi tải xong';

  @override
  String get statesToday => 'HÔM NAY';

  @override
  String statesSlotsLeft(int count) {
    return 'Còn $count slot';
  }

  @override
  String get statesCourt => 'Sân';

  @override
  String get statesPerPerson => 'Mỗi người';

  @override
  String statesRegistered(int registered, int capacity) {
    return '$registered/$capacity đã đăng ký';
  }

  @override
  String get searchTypeVenue => 'Sân';

  @override
  String get searchTypeSession => 'Kèo mở';

  @override
  String get searchTypePlayer => 'Người chơi';

  @override
  String get searchTypeClub => 'CLB';

  @override
  String get searchGroupVenue => 'Sân cầu lông';

  @override
  String get searchGroupSession => 'Kèo giao lưu đang mở';

  @override
  String get searchGroupClub => 'Câu lạc bộ';

  @override
  String get searchLinkLeaderboard => 'BXH';

  @override
  String get searchLinkFindClub => 'Tìm CLB';

  @override
  String get searchHistoryCleared => 'Đã xoá lịch sử tìm kiếm';

  @override
  String searchNoResults(String query) {
    return 'Không tìm thấy “$query”';
  }

  @override
  String get searchNoResultsHintPrefix => 'Thử tên sân, tên thành viên, mã CLB (ví dụ ';

  @override
  String get searchNoResultsHintSuffix => ') hoặc quét mã QR.';

  @override
  String get searchExploreVenues => 'Khám phá sân';

  @override
  String get searchScanQr => 'Quét QR';

  @override
  String get searchRecentHeader => 'TÌM KIẾM GẦN ĐÂY';

  @override
  String get searchRecentEmpty => 'Chưa có tìm kiếm gần đây.';

  @override
  String get searchHint => 'Sân, người chơi, CLB, kèo…';

  @override
  String get searchScanQrTooltip => 'Quét mã QR';

  @override
  String searchCourtsBadge(int count) {
    return '$count SÂN';
  }

  @override
  String get searchFreeTonight => 'Còn sân tối nay';

  @override
  String get searchPriceFrom => 'từ';

  @override
  String get searchPerHour => '/giờ';

  @override
  String searchSlotsLeft(int count) {
    return 'Còn $count slot';
  }

  @override
  String get searchYours => 'Của bạn';

  @override
  String get searchProfile => 'Hồ sơ';

  @override
  String get searchEnterClub => 'Vào CLB';

  @override
  String get searchView => 'Xem';

  @override
  String searchRemoveRecent(String label) {
    return 'Xoá mục $label';
  }

  @override
  String get exploreFilterTitle => 'Bộ lọc sân';

  @override
  String get exploreFilterSubtitle => 'Áp dụng cho bản đồ và danh sách';

  @override
  String get exploreFilterRadius => 'Bán kính';

  @override
  String get exploreFilterTimeSlot => 'Khung giờ';

  @override
  String get exploreSlotTonight => 'Tối nay';

  @override
  String get exploreSlotTomorrowMorning => 'Sáng mai';

  @override
  String get exploreSlotWeekend => 'Cuối tuần';

  @override
  String get exploreFilterAmenities => 'Tiện ích';

  @override
  String get exploreAmenityParking => 'Đỗ ô tô';

  @override
  String get exploreAmenityAircon => 'Máy lạnh';

  @override
  String get exploreAmenityStringing => 'Căng vợt';

  @override
  String get exploreAmenityHotShower => 'Tắm nóng lạnh';

  @override
  String get exploreFilterClear => 'Xoá lọc';

  @override
  String exploreFilterApplied(int count) {
    return 'Đã áp dụng bộ lọc · $count sân';
  }

  @override
  String get exploreSearchHint => 'Tìm sân, quận, CLB…';

  @override
  String get exploreFilterTooltip => 'Bộ lọc';

  @override
  String get exploreKicker => 'Khám phá · TP.HCM';

  @override
  String get exploreTitle => 'Sân & kèo quanh bạn';

  @override
  String get exploreSegVenues => 'Sân';

  @override
  String get exploreSegOpen => 'Kèo mở';

  @override
  String get exploreChipNearMe => 'Gần tôi';

  @override
  String get exploreChipFreeTonight => 'Còn trống tối nay';

  @override
  String get exploreChipUnder100k => 'Dưới 100.000 ₫';

  @override
  String get exploreChipRating45 => 'Từ 4,5';

  @override
  String exploreMapBadge(int count) {
    return '$count sân · giá cao điểm';
  }

  @override
  String get exploreNearest => 'Gần bạn nhất';

  @override
  String get exploreNearestHint => 'Kéo để xem · bấm pin để chọn';

  @override
  String get exploreFixedCourtPromoTitle => 'CLB giữ sân cố định: giảm 10%';

  @override
  String exploreFixedCourtPromoBody(String club, String venue) {
    return 'Áp dụng khi CLB đặt cùng sân, cùng khung giờ hằng tuần. $club đang hưởng ưu đãi này tại $venue.';
  }

  @override
  String get exploreLookingForPlayers => 'Kèo đang tìm người';

  @override
  String exploreSeeSessions(int count) {
    return 'Xem $count kèo';
  }

  @override
  String exploreSlotsLeft(int count) {
    return 'Còn $count slot';
  }

  @override
  String get exploreChipMatchMyElo => 'Hợp Elo của tôi';

  @override
  String get exploreChipMensDoubles => 'Đôi nam';

  @override
  String get exploreChipMixedDoubles => 'Đôi nam nữ';

  @override
  String get exploreYourElo => 'Elo của bạn ';

  @override
  String exploreYourEloNote(String tier) {
    return ' · $tier. Chỉ hiện kèo có khoảng Elo chứa bạn.';
  }

  @override
  String get exploreTonightChip => 'TỐI NAY';

  @override
  String exploreEloShuttle(String range, String shuttle) {
    return '$range · cầu $shuttle';
  }

  @override
  String get explorePerPersonSettleAfter => 'mỗi người · tất toán sau buổi';

  @override
  String get exploreHoldLastSlot => 'Xem & giữ slot cuối';

  @override
  String get exploreNoMatchTitle => 'Không thấy kèo hợp?';

  @override
  String get exploreNoMatchBody => 'Tạo buổi mới và mở slot cho người ngoài CLB';

  @override
  String venueOpenNow(String hours) {
    return 'Đang mở · $hours';
  }

  @override
  String venueRatingReviews(String rating, int count) {
    return '$rating · $count đánh giá';
  }

  @override
  String venueCompetitionCourts(int count) {
    return '$count sân thi đấu';
  }

  @override
  String get venueViewPhotos => 'Xem ảnh';

  @override
  String exploreMapLocated(String place) {
    return 'Đã định vị: gần $place';
  }

  @override
  String get exploreMapZoomIn => 'Phóng to';

  @override
  String get exploreMapZoomInToast => 'Phóng to — bản đồ thật dùng Google Maps SDK';

  @override
  String get exploreMapZoomOut => 'Thu nhỏ';

  @override
  String venueFreeCells(int count) {
    return '$count ô trống';
  }

  @override
  String venueClubFixedHold(String club) {
    return '$club · giữ cố định';
  }

  @override
  String venueCourtSlotLabel(int court, String time) {
    return 'Sân $court $time';
  }

  @override
  String venueCourtN(int court) {
    return 'Sân $court';
  }

  @override
  String get venueLegendFree => 'Trống';

  @override
  String get venueLegendPeak => 'Cao điểm';

  @override
  String get venueLegendBooked => 'Đã đặt';

  @override
  String get venueLegendClubHeld => 'CLB giữ';

  @override
  String get venueLegendSelected => 'Đang chọn';

  @override
  String exploreCardFreeTonight(int count) {
    return 'Còn $count sân tối nay';
  }

  @override
  String get exploreCardFullTonight => 'Hết sân tối nay';

  @override
  String exploreCardAddressCourts(String address, int count) {
    return '$address · $count sân';
  }

  @override
  String get venuePriceNormal => 'GIỜ THƯỜNG';

  @override
  String get venuePricePeak => 'CAO ĐIỂM';

  @override
  String venuePricePeakHours(String hours) {
    return 'CAO ĐIỂM $hours';
  }

  @override
  String get venueMaxThreeHours => 'Tối đa 3 giờ cho một lần chọn';

  @override
  String get venueNoSlotSelected => 'Chưa chọn khung giờ';

  @override
  String get venueNoSlotHint => 'Chạm ô trống, chạm ô liền kề để kéo dài';

  @override
  String venueSelLabel(int court, String from, String to) {
    return 'Sân $court · $from – $to';
  }

  @override
  String venueSelSub(String day, String date, String hours) {
    return '$day $date · $hours giờ';
  }

  @override
  String venueSelPeak(int minutes) {
    return ' · $minutes phút cao điểm';
  }

  @override
  String get venuePhotosSoon => 'Thư viện ảnh của sân sẽ có ở bản sau';

  @override
  String venueMotorbikeMinutes(int minutes) {
    return ' · ~$minutes phút xe máy';
  }

  @override
  String get venueDirections => 'Chỉ đường';

  @override
  String venueDirectionsToast(String place) {
    return 'Mở chỉ đường tới $place';
  }

  @override
  String get venueCall => 'Gọi sân';

  @override
  String venueCallToast(String venue) {
    return 'Gọi quản lý $venue';
  }

  @override
  String get venueFixedDiscount => 'CLB giữ sân cố định giảm 10%.';

  @override
  String venueClubHolding(String club, String courts, String time, String schedule) {
    return ' $club đang giữ $courts, $time các tối $schedule.';
  }

  @override
  String get venueFixedDiscountRule => ' Áp dụng khi CLB đặt cùng sân, cùng khung giờ hằng tuần.';

  @override
  String get venuePickSlot => 'Chọn khung giờ';

  @override
  String get venueCellIs30Min => 'mỗi ô 30 phút';

  @override
  String get venueNoCourtFee => 'SmashClub không thu tiền sân. Bạn tạo buổi, CLB thanh toán trực tiếp cho sân và ghi sổ vào quỹ.';

  @override
  String get venueSessionsHere => 'Kèo tại sân này';

  @override
  String venueKicker(String district) {
    return 'Chi tiết sân · $district';
  }

  @override
  String get venueUnsave => 'Bỏ lưu sân';

  @override
  String get venueSave => 'Lưu sân';

  @override
  String venueSavedToast(String venue) {
    return 'Đã lưu $venue';
  }

  @override
  String get venueUnsavedToast => 'Đã bỏ lưu';

  @override
  String get venueLinkCopied => 'Đã sao chép liên kết sân';

  @override
  String get venueAmenities => 'Tiện ích';

  @override
  String venueAmenitiesCount(int count) {
    return '$count tiện ích';
  }

  @override
  String get venuePeopleSuffix => ' người';

  @override
  String get venuePerPerson => 'mỗi người';

  @override
  String get venueReviews => 'Đánh giá';

  @override
  String get venueReviewCheckinOnly => 'Chỉ người đã check-in tại sân mới viết được đánh giá';

  @override
  String get venueWriteReview => 'Viết đánh giá';

  @override
  String venueReviewCount(int count) {
    return '$count lượt';
  }

  @override
  String venueReviewerCheckins(int count) {
    return 'Đã check-in $count buổi tại đây';
  }

  @override
  String venueSeeAllReviews(int count) {
    return 'Xem tất cả $count đánh giá';
  }

  @override
  String venueReviewListSoon(int count) {
    return 'Danh sách $count đánh giá sẽ có ở bản sau';
  }

  @override
  String get venueEstimated => 'tạm tính';

  @override
  String get venueCreateSessionHere => 'Tạo buổi tại khung giờ này';

  @override
  String homeGreetingEvening(String name) {
    return 'Chào buổi tối, $name';
  }

  @override
  String get homeScanQr => 'Quét QR';

  @override
  String homeEloDeltaYesterday(String delta) {
    return '$delta hôm qua';
  }

  @override
  String get homeEloToNextPrefix => 'Còn ';

  @override
  String homeEloToNextSuffix(String tier) {
    return ' nữa lên $tier';
  }

  @override
  String get homeTonight => 'TỐI NAY';

  @override
  String homePerPersonFundCovers(String amount) {
    return 'mỗi người · quỹ bù $amount';
  }

  @override
  String get homeDetailsCheckin => 'Chi tiết & điểm danh';

  @override
  String get homeInviteLinkCopied => 'Đã sao chép link mời vào buổi';

  @override
  String homeClubFund(String club) {
    return 'Quỹ CLB $club';
  }

  @override
  String homeFundAvailableHeld(String available, String held) {
    return 'Khả dụng $available · tạm giữ $held';
  }

  @override
  String get homeTopUp => 'Nạp';

  @override
  String get homeQuickCreateSession => 'Tạo buổi';

  @override
  String get homeQuickScore => 'Ghi điểm';

  @override
  String get homeQuickFindCourt => 'Tìm sân';

  @override
  String get homeQuickTopUpFund => 'Nạp quỹ';

  @override
  String get homeQuickActions => 'Hành động nhanh';

  @override
  String homeFormMonth(int month) {
    return 'Phong độ tháng $month';
  }

  @override
  String get homeLeaderboardShort => 'BXH';

  @override
  String get homeWinRate => 'Tỷ lệ thắng';

  @override
  String get homeWinStreak => 'Chuỗi thắng';

  @override
  String get homeMatches => 'Trận';

  @override
  String homeTodayElo(String elo) {
    return 'Hôm nay · $elo';
  }

  @override
  String homeSwitchClubSoon(String club) {
    return '$club — chuyển CLB ở bản sau';
  }

  @override
  String homeChairman(String name) {
    return 'Chủ nhiệm: $name';
  }

  @override
  String get homePrimaryClub => 'CLB chính';

  @override
  String get homeWeekend => 'Cuối tuần';

  @override
  String get homeFund => 'Quỹ';

  @override
  String get homeSchedule => 'Lịch';

  @override
  String homeMemberCount(int count) {
    return '$count thành viên';
  }

  @override
  String get homeEnterClub => 'Vào CLB ›';

  @override
  String get homeMyClubs => 'CLB của tôi';

  @override
  String homeAllCount(int count) {
    return 'Tất cả ($count)';
  }

  @override
  String get homeJoinNewClub => 'Gia nhập\nCLB mới';

  @override
  String get homeLastMatch => 'Trận gần nhất';

  @override
  String homeYesterdayAt(String time) {
    return 'Hôm qua · $time';
  }

  @override
  String get homeMensDoublesRanked => 'Đôi nam · Xếp hạng';

  @override
  String get homeWin => 'THẮNG';

  @override
  String homeCountdown(String time) {
    return 'Còn $time';
  }

  @override
  String get homeLive => 'Đang diễn ra';

  @override
  String get homeEnded => 'Đã kết thúc';

  @override
  String get sessionLoading => 'Đang tải…';

  @override
  String get sessionLoadErrorTitle => 'Không tải được dữ liệu';

  @override
  String get sessionLoadErrorBody => 'Đã có lỗi xảy ra. Thử lại sau ít phút.';

  @override
  String get sessionRegisterPendingToast => 'Đã gửi yêu cầu · chờ Ban chuyên môn duyệt';

  @override
  String sessionRegisteredToast(int slot) {
    return 'Đã giữ slot #$slot · hẹn gặp ở sân!';
  }

  @override
  String sessionWaitlistedToast(int pos) {
    return 'Buổi đã đủ · bạn đang ở hàng chờ #$pos';
  }

  @override
  String get sessionCancelledFree => 'Đã hủy vé · không mất phí';

  @override
  String get sessionCancelledLate => 'Đã hủy vé · quá hạn hủy miễn phí nên có thể mất phí';

  @override
  String get sessionFullTitle => 'Buổi đã đủ người';

  @override
  String get sessionFullWaitlistHint => 'Vào hàng chờ để tự động lên slot khi có người hủy.';

  @override
  String get sessionDetailJoinWaitlist => 'Vào hàng chờ';

  @override
  String get sessionDetailRegister => 'Đăng ký';

  @override
  String get sessionLeaveWaitlistTitle => 'Rời hàng chờ?';

  @override
  String get sessionLeaveWaitlist => 'Rời hàng chờ';

  @override
  String sessionCancelBodyFreePrefix(String time) {
    return 'Bạn đang hủy trước $time nên ';
  }

  @override
  String sessionCancelBodyLatePrefix(String time) {
    return 'Đã quá hạn hủy miễn phí ($time) nên ';
  }

  @override
  String get sessionCancelBodyLate => 'có thể mất phí';

  @override
  String get sessionCancelBodySuffix => '. Slot sẽ mở lại cho người trong hàng chờ.';

  @override
  String get sessionCheckInDone => 'Check-in thành công';

  @override
  String sessionTimeToday(String time) {
    return '$time hôm nay';
  }

  @override
  String sessionCountdownDays(int days) {
    return 'Còn $days ngày';
  }

  @override
  String get sessionStatusFull => 'ĐÃ ĐỦ NGƯỜI';

  @override
  String get sessionStatusClosed => 'ĐÃ ĐÓNG ĐĂNG KÝ';

  @override
  String get sessionStatusCancelled => 'ĐÃ HỦY';

  @override
  String get sessionUnranked => 'Giao hữu';

  @override
  String get sessionAudienceMembersOnly => 'Chỉ thành viên';

  @override
  String get sessionAudienceNoGuests => 'Không nhận khách';

  @override
  String get sessionGuestsAnyElo => 'Mọi trình độ';

  @override
  String sessionCancelledReason(String reason) {
    return 'Lý do hủy: $reason';
  }

  @override
  String sessionSlotsLeftChip(int count) {
    return 'Còn $count slot';
  }

  @override
  String get sessionDetailInviteHint => 'Mã 6 ký tự · người chơi quét và tự giữ slot';

  @override
  String get sessionRosterEmpty => 'Chưa có ai đăng ký. Chia sẻ mã mời để mọi người giữ slot.';

  @override
  String sessionWaitlistEmptyHint(int cap, int max) {
    return 'Khi đủ $cap slot, người đăng ký sau sẽ vào hàng chờ (tối đa $max) và tự động lên theo thứ tự khi có người hủy.';
  }

  @override
  String get sessionWaitlistOff => 'Buổi này không mở hàng chờ.';

  @override
  String get sessionNoExpenses => 'Chưa nhập chi phí cho buổi này.';

  @override
  String get sessionFixedFeeNote => 'Phí cố định mỗi người';

  @override
  String sessionSplitSuffix(int hours) {
    return ' ($hours tiếng) không mất phí.';
  }

  @override
  String get sessionNotRegistered => 'Chưa đăng ký';

  @override
  String sessionWaitlistPos(int pos) {
    return 'Hàng chờ #$pos';
  }

  @override
  String get sessionGuest => 'Khách';

  @override
  String get calendarFilterMyClubs => 'CLB của tôi';

  @override
  String get calendarOnWaitlist => 'Đang ở hàng chờ';

  @override
  String get sessionInviteCostEstimate => 'ước tính, chốt sau buổi';

  @override
  String sessionInviteActHeldLive(int slot) {
    return 'Giữ slot #$slot';
  }

  @override
  String sessionInviteActWaitlistedLive(int pos) {
    return 'Vào hàng chờ #$pos';
  }

  @override
  String get sessionJoinTakenSlot => 'Đã có người';

  @override
  String get sessionJoinExpiredGeneric => 'Mã đã hết hạn, bị huỷ hoặc buổi đã đóng đăng ký.';

  @override
  String get sessionJoinOrganiser => 'người tổ chức';

  @override
  String sessionJoinSlotsLeftCap(int left, int cap) {
    return 'CÒN $left/$cap SLOT';
  }

  @override
  String sessionJoinCondSlotsLeftCap(int left, int cap) {
    return 'Còn $left/$cap slot';
  }

  @override
  String get sessionJoinFindClub => 'Tìm CLB và gửi yêu cầu tham gia';

  @override
  String get sessionJoinCondSignIn => 'Bạn chưa đăng nhập';

  @override
  String get sessionJoinCondSignInSub => 'Đăng nhập để kiểm tra điều kiện và giữ slot';

  @override
  String get sessionJoinSignInToHold => 'Đăng nhập để giữ slot';

  @override
  String sessionCreateHostMeta(int count) {
    return '$count thành viên';
  }

  @override
  String get sessionCreatePickVenueTitle => 'Chọn sân';

  @override
  String get sessionCreateNoVenues => 'Chưa tìm thấy sân nào gần bạn.';

  @override
  String get sessionCreateVenueRequired => 'Chọn sân cho buổi chơi';

  @override
  String get sessionCreateNoManagedClubs => 'Bạn chưa quản lý CLB nào';

  @override
  String get sessionCreateNoManagedClubsHint => 'Chỉ Chủ nhiệm và Ban chuyên môn mới tạo được buổi. Lập CLB mới hoặc tìm kèo để chơi.';

  @override
  String get sessionCreateCreateClub => 'Lập CLB';

  @override
  String get homeNoSessionTitle => 'Chưa có buổi nào sắp tới';

  @override
  String get homeNoSessionBody => 'Tìm kèo hợp trình độ gần bạn hoặc tạo buổi cho CLB.';

  @override
  String get homeFindSession => 'Tìm kèo';

  @override
  String get homeCreateSession => 'Tạo buổi';

  @override
  String homeCourtsLower(String courts) {
    return 'sân $courts';
  }

  @override
  String get homeNextSessionChip => 'BUỔI SẮP TỚI';

  @override
  String get homePerPersonEstimate => 'mỗi người · ước tính';

  @override
  String get exploreNoVenuesTitle => 'Chưa có sân quanh đây';

  @override
  String get exploreNoVenuesBody => 'Thử mở rộng bán kính hoặc tìm theo tên sân.';

  @override
  String get scanGenericSession => 'Buổi giao lưu';

  @override
  String get scanGenericClub => 'Câu lạc bộ';

  @override
  String scanGenericSub(String code) {
    return 'Mã $code';
  }

  @override
  String get scanCodeChecking => 'Đang kiểm tra mã…';

  @override
  String get stepUpOtpTitle => 'Xác thực lại';

  @override
  String get stepUpOtpSubtitle => 'Thao tác nhạy cảm — nhập mã OTP để xác nhận đúng là bạn.';

  @override
  String stepUpOtpSentTo(String phone) {
    return 'Nhập mã 6 số đã gửi tới $phone';
  }

  @override
  String get stepUpSending => 'Đang gửi mã xác thực…';

  @override
  String get stepUpVerifying => 'Đang xác minh…';

  @override
  String stepUpResendIn(int seconds) {
    return 'Gửi lại sau ${seconds}s';
  }

  @override
  String stepUpDemoCode(String code) {
    return 'Mã demo: $code';
  }

  @override
  String get clubLoading => 'Đang tải dữ liệu CLB';

  @override
  String get clubLoadErrorTitle => 'Không tải được dữ liệu';

  @override
  String get clubLoadErrorMessage => 'Đã có lỗi xảy ra. Kiểm tra kết nối rồi thử lại.';

  @override
  String get clubNoAccessTitle => 'Bạn chưa có quyền xem mục này';

  @override
  String get clubNoAccessMessage => 'Mục này dành cho vai trò được giao trong CLB. Nếu cần, hãy nhờ Chủ nhiệm cấp quyền.';

  @override
  String get clubsNoClubsTitle => 'Bạn chưa tham gia CLB nào';

  @override
  String get clubsNoClubsMessage => 'Tạo CLB của riêng bạn hoặc nhập mã mời 6 ký tự từ bạn bè để bắt đầu.';

  @override
  String get clubsEnterCode => 'Nhập mã mời';

  @override
  String get clubOverviewNoJoinRequests => 'Không có yêu cầu nào đang chờ';

  @override
  String clubOverviewRequestsFrom(String name, int count) {
    return '$name · $count yêu cầu đang chờ';
  }

  @override
  String get clubOverviewSecurityLogSub => 'Thay đổi quyền, duyệt thành viên · không sửa được';

  @override
  String membersSentToday(String time) {
    return 'Gửi hôm nay $time';
  }

  @override
  String membersSentOn(String date) {
    return 'Gửi ngày $date';
  }

  @override
  String get membersViaInviteSuffix => ' · qua mã mời';

  @override
  String get membersSetPrimary => 'Đặt làm CLB chính';

  @override
  String get membersSetPrimarySub => 'Hiện đầu tiên ở Trang chủ và lịch đấu';

  @override
  String get membersAlreadyPrimary => 'Đây đã là CLB chính của bạn';

  @override
  String get membersLeaveClub => 'Rời CLB';

  @override
  String get membersLeaveClubSub => 'Bạn sẽ không còn nhận lịch buổi và thông báo';

  @override
  String membersLeaveConfirmTitle(String name) {
    return 'Rời $name?';
  }

  @override
  String get membersLeaveConfirmBody => 'Bạn có thể xin vào lại sau. Chủ nhiệm cần chuyển giao vai trò trước khi rời CLB.';

  @override
  String membersLeftToast(String name) {
    return 'Đã rời $name';
  }

  @override
  String get clubJoinApproveModeShort => 'CLB ở chế độ Duyệt · chủ nhiệm sẽ xem lời nhắn của bạn';

  @override
  String clubInviteViewRequests(int count) {
    return 'Xem $count yêu cầu ›';
  }

  @override
  String get memberAccessLockedGeneric => 'Không chọn được vai trò này cho thành viên';

  @override
  String get memberAccessSavedLive => 'Đã lưu thay đổi quyền · ghi vào nhật ký bảo mật';

  @override
  String get memberAccessNoteAuthOtp => 'mã OTP gửi về điện thoại';

  @override
  String memberAccessKickerClub(String club) {
    return '$club · Phân quyền';
  }

  @override
  String get memberAccessRemove => 'Mời khỏi CLB';

  @override
  String memberAccessRemoveTitle(String name) {
    return 'Mời $name khỏi CLB?';
  }

  @override
  String get memberAccessRemoveBody => 'Thành viên sẽ mất quyền truy cập CLB ngay. Thao tác cần xác thực lại và được ghi vào nhật ký bảo mật.';

  @override
  String get memberAccessRemoveReasonHint => 'Lý do (bắt buộc)';

  @override
  String get memberAccessRemoveBan => 'Chặn tham gia lại';

  @override
  String get memberAccessRemoveBanSub => 'Người này không thể gửi yêu cầu hoặc dùng mã mời của CLB';

  @override
  String memberAccessRemovedToast(String name) {
    return 'Đã mời $name khỏi CLB';
  }

  @override
  String get memberAccessRestrictedTitle => 'Đang bị hạn chế quyền';

  @override
  String get memberAccessRestrictedSub => 'Chi tiết công nợ sẽ hiện khi sổ quỹ CLB ra mắt';

  @override
  String get auditActionRoleGrant => 'Cấp vai trò';

  @override
  String get auditActionRoleRevoke => 'Thu hồi vai trò';

  @override
  String get auditActionScopeChange => 'Thẩm quyền';

  @override
  String get auditActionMemberJoin => 'Vào CLB';

  @override
  String get auditActionMemberLeave => 'Rời CLB';

  @override
  String get auditActionMemberRemove => 'Mời khỏi CLB';

  @override
  String get auditActionMemberBan => 'Chặn thành viên';

  @override
  String get auditActionRequestApprove => 'Duyệt yêu cầu';

  @override
  String get auditActionRequestReject => 'Từ chối yêu cầu';

  @override
  String get auditActionInvitationSend => 'Gửi lời mời';

  @override
  String get auditActionClubCreate => 'Tạo CLB';

  @override
  String get auditActionClubUpdate => 'Cập nhật CLB';

  @override
  String get auditActionInvite => 'Mã mời';

  @override
  String get auditActionDenied => 'Bị từ chối';

  @override
  String get auditActionOther => 'Thay đổi';

  @override
  String auditEventTitle(String actor, String action) {
    return '$actor: $action';
  }

  @override
  String get auditSystem => 'Hệ thống';

  @override
  String get auditYesterday => 'Hôm qua';

  @override
  String get auditLoadMore => 'Xem bản ghi cũ hơn';

  @override
  String get auditStatLoaded => 'sự kiện đã tải';

  @override
  String get auditBlockPrev => 'Trước';

  @override
  String get auditBlockThis => 'Bản này';

  @override
  String get auditBlockNext => 'Tiếp';

  @override
  String get auditBlockPending => 'đang chờ…';

  @override
  String auditChainBroken(int seq) {
    return 'Chuỗi bị đứt tại khối #$seq — báo ngay cho Chủ nhiệm';
  }

  @override
  String get auditTargetClub => 'CLB';

  @override
  String get auditActor => 'Người thực hiện';

  @override
  String get auditTarget => 'Đối tượng';

  @override
  String auditReason(String reason) {
    return 'Lý do: $reason';
  }

  @override
  String get auditNoDiff => 'Không có trường nào thay đổi';

  @override
  String get auditAuthOtp => 'Mã OTP xác thực lại';

  @override
  String get auditAuthSession => 'Phiên đăng nhập';

  @override
  String get fundLoading => 'Đang tải quỹ…';

  @override
  String get fundLoadErrorTitle => 'Chưa tải được quỹ';

  @override
  String get fundErrBankNotLinked => 'Quỹ chưa liên kết tài khoản ngân hàng. Nhờ Chủ nhiệm liên kết trong tab Quỹ.';

  @override
  String get fundErrPermission => 'Bạn chưa có quyền làm việc này. Nhờ Chủ nhiệm cấp quyền nếu cần.';

  @override
  String get fundErrPaymentAmount => 'Số tiền nạp không hợp lệ. Nhập trong khoảng cho phép rồi thử lại.';

  @override
  String get fundErrChargeNotOpen => 'Khoản này đã được trả hoặc miễn. Tải lại để xem số mới.';

  @override
  String get fundErrIntentLimit => 'Bạn đang có quá nhiều mã nạp chưa dùng. Huỷ bớt hoặc đợi mã cũ hết hạn.';

  @override
  String get fundErrIntentNotPending => 'Mã nạp này không còn chờ chuyển khoản. Tạo mã mới để nạp.';

  @override
  String get fundErrIntentPaid => 'Mã nạp này đã nhận tiền rồi.';

  @override
  String get fundErrTxnMatched => 'Khoản tiền này đã được gán. Tải lại hàng chờ.';

  @override
  String get fundErrAllocation => 'Tổng phân bổ vượt số tiền nhận được. Giảm bớt rồi thử lại.';

  @override
  String get fundErrExpenseAmount => 'Số tiền chi không hợp lệ. Nhập số lớn hơn 0.';

  @override
  String get fundErrApproversUnavailable => 'CLB chưa đủ người duyệt (Thủ quỹ, Chủ nhiệm). Nhờ Chủ nhiệm phân vai trò.';

  @override
  String get fundErrRestrictedDebt => 'Tài khoản đang bị hạn chế do còn nợ quỹ. Trả nợ qua VietQR để mở lại.';

  @override
  String get fundErrNotDraft => 'Phiếu đã gửi nên không sửa được nữa.';

  @override
  String get fundErrNotPending => 'Phiếu không còn chờ duyệt. Tải lại để xem trạng thái mới.';

  @override
  String get fundErrApproverLimit => 'Số tiền vượt hạn mức duyệt của bạn. Cần Chủ nhiệm duyệt.';

  @override
  String get fundErrChairmanRequired => 'Khoản chi này cần Chủ nhiệm duyệt.';

  @override
  String get fundErrDuplicateApprover => 'Bạn đã duyệt một bước của phiếu này. Bước còn lại cần người khác.';

  @override
  String get fundErrAlreadyDecided => 'Phiếu đã được người khác xử lý. Tải lại danh sách.';

  @override
  String get fundErrNotApproved => 'Phiếu chưa được duyệt đủ nên chưa ghi chi được.';

  @override
  String get fundErrNotRejected => 'Chỉ sao chép được phiếu đã bị từ chối.';

  @override
  String get fundErrRejectReason => 'Chọn lý do từ chối rồi thử lại.';

  @override
  String get fundErrInsufficient => 'Số dư khả dụng không đủ để chi khoản này. Đợi thu thêm quỹ rồi ghi chi.';

  @override
  String get fundErrReceiptRequired => 'Cần đính kèm biên lai chuyển khoản.';

  @override
  String get fundErrPaidMismatch => 'Số tiền đã chi khác số tiền được duyệt. Kiểm tra lại biên lai.';

  @override
  String get fundErrRemindLimited => 'Vừa nhắc gần đây. Thử lại sau 24 giờ.';

  @override
  String get fundErrGraceActive => 'Thành viên này đang trong thời gian ân hạn.';

  @override
  String get fundErrGraceNotEligible => 'Thành viên này chưa thuộc diện gia hạn (chưa bị hạn chế quyền).';

  @override
  String get fundErrGraceCommit => 'Tick ô cam kết bảo lãnh trước khi xác nhận.';

  @override
  String get fundErrGuarantorChairman => 'Chỉ Chủ nhiệm được đứng ra bảo lãnh.';

  @override
  String get fundErrGraceNotActive => 'Ân hạn đã kết thúc hoặc đã huỷ.';

  @override
  String get fundErrWaiverExceeds => 'Số tiền miễn vượt số còn nợ.';

  @override
  String get fundErrWaiverSelf => 'Bạn không thể tự miễn khoản của chính mình.';

  @override
  String get fundErrSelfConfirm => 'Bạn không thể tự xác nhận khoản nộp của chính mình.';

  @override
  String get fundErrRefundExceeds => 'Số tiền hoàn vượt tiền trả trước của thành viên.';

  @override
  String get fundErrEntryReversed => 'Bút toán này đã được đảo.';

  @override
  String get fundErrEntryNotReversible => 'Bút toán này không đảo được.';

  @override
  String get fundErrBankNotSupported => 'Ngân hàng này chưa hỗ trợ VietQR. Chọn ngân hàng khác trong danh sách.';

  @override
  String get fundErrBankInUse => 'Tài khoản này đang liên kết với một CLB khác.';

  @override
  String get fundErrOpeningSet => 'Số dư đầu kỳ đã được ghi. Muốn sửa thì đảo bút toán đó.';

  @override
  String get fundErrSessionNotFinished => 'Buổi chưa kết thúc nên chưa tất toán được.';

  @override
  String get fundErrSessionSettled => 'Buổi này đã tất toán.';

  @override
  String get fundErrSettleChairman => 'Chi phí buổi này cần Chủ nhiệm tất toán.';

  @override
  String fundErrSettleChairmanAmount(String amount) {
    return 'Chi phí từ $amount trở lên cần Chủ nhiệm tất toán.';
  }

  @override
  String get fundErrSessionNoExpenses => 'Buổi chưa có dòng chi phí nào. Thêm chi phí trước khi tất toán.';

  @override
  String get fundErrCursor => 'Danh sách đã thay đổi. Tải lại để xem mới nhất.';

  @override
  String get fundErrInProgress => 'Yêu cầu đang được xử lý, đợi vài giây rồi xem lại.';

  @override
  String get fundKindOpening => 'Số dư đầu kỳ';

  @override
  String get fundKindTopup => 'Nạp quỹ';

  @override
  String get fundKindDues => 'Quỹ tháng';

  @override
  String get fundKindSession => 'Phí buổi';

  @override
  String get fundKindExpense => 'Chi quỹ';

  @override
  String get fundKindRefund => 'Hoàn tiền';

  @override
  String get fundKindWaiver => 'Miễn giảm';

  @override
  String get fundKindCreditApply => 'Trừ tiền trả trước';

  @override
  String get fundKindGuarantee => 'Chuyển bảo lãnh';

  @override
  String get fundKindWriteOff => 'Xoá nợ';

  @override
  String get fundKindReversal => 'Đảo bút toán';

  @override
  String get fundKindAdjust => 'Điều chỉnh';

  @override
  String get fundAccBank => 'Tiền gửi ngân hàng';

  @override
  String get fundAccReceivable => 'Phải thu thành viên';

  @override
  String get fundAccCredit => 'Tiền trả trước';

  @override
  String get fundAccIncomeDues => 'Thu quỹ tháng';

  @override
  String get fundAccIncomeSession => 'Thu phí buổi';

  @override
  String get fundAccIncomeOther => 'Thu khác';

  @override
  String get fundAccSubsidy => 'Quỹ bù buổi';

  @override
  String get fundAccExpense => 'Chi phí';

  @override
  String get fundAccEquity => 'Vốn đầu kỳ';

  @override
  String get fundAccOther => 'Tài khoản khác';

  @override
  String get fundRejectMissingReceipt => 'Thiếu hoá đơn / chứng từ';

  @override
  String get fundRejectAmountMismatch => 'Số tiền không khớp hoá đơn';

  @override
  String get fundRejectNotAgreed => 'Chưa được Ban chủ nhiệm đồng ý';

  @override
  String get fundExpensePaid => 'Đã chi';

  @override
  String get fundExpenseRejected => 'Từ chối';

  @override
  String get fundExpenseCancelled => 'Đã huỷ';

  @override
  String get fundExpenseDraft => 'Nháp';

  @override
  String fundTimeToday(String time) {
    return '$time hôm nay';
  }

  @override
  String get fundToday => 'Nay';

  @override
  String get fundYesterday => 'Hôm qua';

  @override
  String get fundOn => 'Bật';

  @override
  String get fundOff => 'Tắt';

  @override
  String get fundView => 'Xem';

  @override
  String get fundCopied => 'Đã sao chép';

  @override
  String get fundLoadMore => 'Xem thêm giao dịch';

  @override
  String get fundHeldLabel => 'Đang tạm giữ';

  @override
  String get fundNotReconciledYet => 'Chưa có biến động nào được đối soát';

  @override
  String fundReconciledAtDate(String bank, String time, String date) {
    return 'Đối soát với $bank lúc $time ngày $date';
  }

  @override
  String get fundReconcileDelayed => 'Đối soát đang chậm. Số dư có thể chưa gồm các khoản vừa chuyển.';

  @override
  String get fundMyExpenses => 'Phiếu chi';

  @override
  String get fundBankNotLinkedTitle => 'Quỹ chưa liên kết tài khoản ngân hàng';

  @override
  String get fundBankNotLinkedChair =>
      'Liên kết tài khoản ngân hàng thật của CLB để thành viên nạp quỹ bằng VietQR và app tự đối soát. Tiền vẫn nằm ở ngân hàng của CLB.';

  @override
  String get fundBankNotLinkedMember => 'Chủ nhiệm chưa liên kết tài khoản ngân hàng của CLB nên chưa nạp quỹ bằng VietQR được. Nhắn Chủ nhiệm để liên kết.';

  @override
  String get fundLinkBank => 'Liên kết tài khoản';

  @override
  String get fundRelinkBank => 'Đổi tài khoản ngân hàng';

  @override
  String get fundPendingHint => 'Chạm để xem và duyệt trong Trung tâm phê duyệt';

  @override
  String fundUnmatchedCount(int count) {
    return '$count khoản tiền về chưa rõ người nộp';
  }

  @override
  String get fundUnmatchedHint => 'Gán cho thành viên hoặc đánh dấu không thuộc quỹ';

  @override
  String get fundMyDebt => 'Bạn đang nợ quỹ';

  @override
  String fundMyDebtSub(int count) {
    return '$count khoản chưa trả · chạm để xem';
  }

  @override
  String get fundMyCredit => 'Tiền trả trước của bạn';

  @override
  String get fundMyCreditSub => 'Tự trừ vào khoản phải đóng tiếp theo';

  @override
  String fundCreditLine(String amount) {
    return 'Tiền trả trước: $amount';
  }

  @override
  String get fundNoDebtors => 'Không ai nợ quỹ. Tuyệt vời!';

  @override
  String fundMoreDebtors(int count) {
    return 'Và $count thành viên khác';
  }

  @override
  String fundDebtSub(int count, String date) {
    return '$count khoản · hạn sớm nhất $date';
  }

  @override
  String get fundGraceChip => 'Ân hạn';

  @override
  String fundGraceUntilShort(String date) {
    return 'Ân hạn tới $date';
  }

  @override
  String fundRemindSent(int sent, int skipped) {
    return 'Đã nhắc $sent thành viên · bỏ qua $skipped';
  }

  @override
  String get fundLedgerEmpty => 'Chưa có giao dịch nào';

  @override
  String get fundLedgerEmptyBody => 'Khoản nạp, khoản chi và tất toán buổi sẽ hiện ở đây.';

  @override
  String get fundBankNoteBody => '. SmashClub chỉ ghi sổ và đối soát biến động, không giữ tiền hộ. Mọi khoản chi đều có phiếu được duyệt và biên lai.';

  @override
  String get fundPolicyTitle => 'Quy chế quỹ';

  @override
  String get fundPolicyEditHint => 'Chạm vào một dòng để sửa. Lưu cần xác thực lại.';

  @override
  String get fundPolicyViewHint => 'Quỹ tháng, ngưỡng duyệt 2 cấp, hạn chế khi nợ';

  @override
  String get fundPolicyMonthlyDues => 'Quỹ tháng mỗi người';

  @override
  String get fundPolicyDueDay => 'Hạn đóng (ngày trong tháng)';

  @override
  String get fundPolicyDualThreshold => 'Ngưỡng cần 2 người duyệt';

  @override
  String get fundPolicyGraceDays => 'Số ngày ân hạn';

  @override
  String get fundPolicyRestrictOver => 'Hạn chế quyền khi nợ trên';

  @override
  String get fundPolicyRestrictMonths => 'Hạn chế khi quá hạn (tháng)';

  @override
  String get fundPolicyPendingTtl => 'Phiếu chờ duyệt tự huỷ sau (ngày)';

  @override
  String get fundPolicyCancelFree => 'Huỷ buổi miễn phí trước (giờ)';

  @override
  String get fundPolicyNoSelfApprove => 'Người tạo không được tự duyệt';

  @override
  String get fundPolicySave => 'Lưu quy chế';

  @override
  String get fundPolicySaved => 'Đã lưu quy chế quỹ';

  @override
  String get fundHoldsTitle => 'Khoản đang tạm giữ';

  @override
  String get fundHoldsSubtitle => 'Tiền vẫn ở tài khoản CLB, chỉ chưa được dùng cho việc khác.';

  @override
  String get fundHoldsEmpty => 'Không có khoản tạm giữ';

  @override
  String get fundHoldsEmptyBody => 'Toàn bộ số dư đang khả dụng.';

  @override
  String get fundMyChargesTitle => 'Khoản bạn cần đóng';

  @override
  String get fundNoDebt => 'Bạn không nợ khoản nào';

  @override
  String get fundNoDebtBody => 'Các khoản quỹ tháng và phí buổi mới sẽ hiện ở đây.';

  @override
  String fundPayNow(String amount) {
    return 'Trả qua VietQR · $amount';
  }

  @override
  String fundChargeDue(String date) {
    return 'Hạn $date';
  }

  @override
  String fundGraceUntil(String time, String date, String name) {
    return 'Đang ân hạn tới $time $date · $name bảo lãnh';
  }

  @override
  String get fundLinkBankTitle => 'Liên kết tài khoản CLB';

  @override
  String get fundLinkBankSubtitle => 'Tài khoản ngân hàng thật đứng tên CLB. App chỉ đọc biến động để ghi sổ.';

  @override
  String get fundLinkBankNoHint => 'Ví dụ 108822468012';

  @override
  String get fundLinkBankHolderHint => 'đúng như trên ngân hàng';

  @override
  String get fundLinkBankPrefix => 'Tiền tố nội dung chuyển khoản';

  @override
  String get fundLinkBankNote => 'Sau khi lưu, bạn nhận một mã bí mật để cài webhook biến động số dư. Mã chỉ hiện một lần.';

  @override
  String get fundLinkBankSave => 'Lưu và liên kết';

  @override
  String get fundLinkBankStepUp => 'Đổi tài khoản nhận tiền của quỹ cần xác thực lại.';

  @override
  String fundLinkBankDone(String bank) {
    return 'Đã liên kết $bank';
  }

  @override
  String get fundWebhookTitle => 'Mã bí mật webhook';

  @override
  String get fundWebhookSubtitle => 'Chỉ hiện một lần. Chép vào cấu hình biến động số dư (Casso, SePay…) rồi lưu lại an toàn.';

  @override
  String get fundWebhookUrl => 'Địa chỉ webhook';

  @override
  String get fundWebhookSecret => 'Mã bí mật';

  @override
  String get fundWebhookSaved => 'Tôi đã lưu mã';

  @override
  String get fundOpeningTitle => 'Ghi số dư đầu kỳ';

  @override
  String get fundOpeningSubtitle => 'Số tiền đang có trong tài khoản CLB khi bắt đầu dùng app. Chỉ ghi một lần.';

  @override
  String get fundOpeningSave => 'Ghi số dư đầu kỳ';

  @override
  String fundOpeningDone(String amount) {
    return 'Đã ghi số dư đầu kỳ $amount';
  }

  @override
  String get fundUnmatchedTitle => 'Tiền về chưa khớp';

  @override
  String get fundUnmatchedSubtitle => 'Biến động không có mã nạp hợp lệ. Gán đúng người hoặc đánh dấu không thuộc quỹ.';

  @override
  String get fundUnmatchedEmpty => 'Đã khớp hết';

  @override
  String get fundUnmatchedEmptyBody => 'Không còn khoản tiền nào chờ đối soát.';

  @override
  String get fundUnmatchedNoContent => '(không có nội dung)';

  @override
  String get fundAssign => 'Gán người';

  @override
  String fundAssignTitle(String amount) {
    return 'Gán khoản $amount';
  }

  @override
  String fundAssignNote(String content) {
    return 'Gán thủ công · $content';
  }

  @override
  String fundAssignedToast(String amount) {
    return 'Đã gán khoản $amount và ghi sổ';
  }

  @override
  String fundAssignSuggested(String amount, String content) {
    return 'Có mã nạp $amount · $content';
  }

  @override
  String get fundAssignMatch => 'Gợi ý';

  @override
  String get fundAssignIncomeOther => 'Thu khác của CLB';

  @override
  String get fundAssignIncomeOtherSub => 'Tài trợ, tiền bán đồ… không thuộc thành viên nào';

  @override
  String get fundIgnore => 'Không thuộc quỹ';

  @override
  String get fundIgnoreTitle => 'Đánh dấu không thuộc quỹ';

  @override
  String get fundIgnoreHint => 'Ví dụ: tiền cá nhân chuyển nhầm vào tài khoản CLB';

  @override
  String get fundIgnoredToast => 'Đã đánh dấu khoản không thuộc quỹ';

  @override
  String get fundWaiveTitle => 'Miễn / giảm khoản';

  @override
  String get fundWaiveAmount => 'Số tiền miễn';

  @override
  String fundWaiveOutstanding(String amount) {
    return 'còn nợ $amount';
  }

  @override
  String get fundWaiveFull => 'Miễn toàn bộ';

  @override
  String get fundWaiveHalf => 'Giảm một nửa';

  @override
  String get fundWaiveHint => 'Ví dụ: chấn thương, nghỉ cả tháng';

  @override
  String get fundWaiveConfirm => 'Xác nhận miễn giảm';

  @override
  String fundWaived(String title) {
    return 'Đã miễn giảm $title';
  }

  @override
  String get fundMarkPaid => 'Ghi đã chi';

  @override
  String get fundMarkPaidTitle => 'Ghi nhận đã chi';

  @override
  String fundMarkPaidTo(String amount, String name, String bank) {
    return 'Chuyển $amount từ tài khoản CLB cho $name · $bank, rồi đính kèm biên lai.';
  }

  @override
  String fundMarkPaidReimburse(String name) {
    return 'Hoàn ứng cho $name từ tài khoản CLB, rồi đính kèm biên lai.';
  }

  @override
  String get fundMarkPaidNote => 'Bạn tự chuyển khoản bằng app ngân hàng. App chỉ ghi sổ khoản chi này.';

  @override
  String get fundMarkPaidConfirm => 'Xác nhận đã chi';

  @override
  String fundMarkPaidDone(String code) {
    return 'Đã ghi chi #$code kèm biên lai';
  }

  @override
  String get fundReceiptAttached => 'Đã đính kèm biên lai';

  @override
  String get fundTxMatched => 'Đã khớp';

  @override
  String get fundTxReversed => 'Đã đảo';

  @override
  String get fundTxHasReceipt => 'Có biên lai';

  @override
  String get fundTxMember => 'Thành viên';

  @override
  String get fundTxNoReceipt => 'Không có';

  @override
  String fundTxReceiptCount(int count) {
    return '$count ảnh';
  }

  @override
  String get fundTxPostings => 'BÚT TOÁN';

  @override
  String get fundTxReverse => 'Đảo bút toán';

  @override
  String get fundTxReverseTitle => 'Đảo bút toán này?';

  @override
  String get fundTxReverseBody => 'Sổ không sửa hay xoá. Đảo sẽ ghi một bút toán ngược lại và giữ lịch sử.';

  @override
  String get fundTxReverseHint => 'Ví dụ: ghi nhầm người nộp';

  @override
  String get fundTxReversedToast => 'Đã đảo bút toán';

  @override
  String fundTopupAllDebts(int count) {
    return 'Tất cả $count khoản';
  }

  @override
  String get fundTopupPrepayDues => 'Trả trước quỹ tháng';

  @override
  String fundTopupRange(String min, String max) {
    return 'Từ $min đến $max';
  }

  @override
  String fundTopupDebtTotal(String amount) {
    return 'Đang nợ $amount';
  }

  @override
  String fundTopupCreate(String amount) {
    return 'Tạo mã QR · $amount';
  }

  @override
  String get fundTopupNewCode => 'Tạo mã mới';

  @override
  String get fundTopupCancel => 'Huỷ mã nạp';

  @override
  String get fundTopupCancelled => 'Đã huỷ mã nạp';

  @override
  String get fundTopupExpired => 'Mã đã hết hạn. Tạo mã mới để nạp.';

  @override
  String get fundTopupExpiredChip => 'Hết hạn';

  @override
  String get fundTopupPickTitle => 'Chọn khoản rồi tạo mã QR';

  @override
  String get fundTopupPickBody => 'Mỗi mã chỉ dùng cho một lần nạp và hết hạn sau 15 phút.';

  @override
  String get fundTopupNoQr => 'Chưa tạo được ảnh QR. Chuyển khoản theo thông tin bên dưới, nhớ ghi đúng nội dung.';

  @override
  String get fundTopupMismatchTitle => 'Số tiền nhận được chưa khớp';

  @override
  String fundTopupMismatchBody(String paid, String amount) {
    return 'Ngân hàng báo có $paid, khác số tiền $amount của mã này. Thủ quỹ sẽ đối soát và báo lại bạn.';
  }

  @override
  String get fundExpensePayeeRequired => 'Nhập tên, ngân hàng và số tài khoản người nhận';

  @override
  String get fundExpensePayeeName => 'Tên người nhận';

  @override
  String get fundExpensePayeeNameHint => 'Ví dụ VNB Sports Q7';

  @override
  String get fundExpenseReimburseNote => 'Thủ quỹ chuyển hoàn ứng cho bạn sau khi phiếu được duyệt';

  @override
  String fundExpenseDraftSaved(String code) {
    return 'Đã lưu nháp #$code';
  }

  @override
  String fundExpenseSentTitle(String code) {
    return 'Đã gửi #$code';
  }

  @override
  String fundExpenseSentSub(String amount, int count) {
    return '$amount · cần $count người duyệt';
  }

  @override
  String get fundExpenseFlowUnknown => 'Người duyệt sẽ được báo qua thông báo.';

  @override
  String get fundExpenseOpenApprovals => 'Xem trung tâm phê duyệt';

  @override
  String get fundExpenseCancel => 'Huỷ phiếu';

  @override
  String fundExpenseCancelledToast(String code) {
    return 'Đã huỷ #$code';
  }

  @override
  String get fundExpenseSubmit => 'Gửi duyệt';

  @override
  String fundExpenseSubmitted(String code) {
    return 'Đã gửi #$code để duyệt';
  }

  @override
  String get fundExpenseCopy => 'Sao chép thành nháp mới';

  @override
  String fundExpenseCopied(String code) {
    return 'Đã tạo nháp #$code · sửa rồi gửi lại';
  }

  @override
  String fundApprovedStep(String code, int done, int total) {
    return 'Đã duyệt #$code · bước $done/$total';
  }

  @override
  String get fundApproveNotYours => 'Bạn không phải người duyệt của phiếu này.';

  @override
  String get fundApprovedEmpty => 'Chưa có phiếu nào chờ chi';

  @override
  String get fundHistoryEmpty => 'Chưa có lịch sử phiếu chi';

  @override
  String get fundListEmptyBody => 'Phiếu chi của CLB hiện ở đây, công khai cho mọi thành viên.';

  @override
  String get fundTabHistory => 'Lịch sử';

  @override
  String fundOtherPending(int count) {
    return '$count PHIẾU KHÁC ĐANG CHỜ';
  }

  @override
  String fundStepApproved(int step, int total, String when) {
    return 'Bước $step/$total · đã duyệt $when';
  }

  @override
  String fundStepWaiting(int step, int total) {
    return 'Bước $step/$total · chờ duyệt';
  }

  @override
  String fundReimburseTo(String name) {
    return 'Hoàn ứng cho $name';
  }

  @override
  String get fundNoInvoice => 'Chưa có hoá đơn';

  @override
  String fundInvoiceCount(int count) {
    return '$count ảnh hoá đơn';
  }

  @override
  String fundShortfall(String amount) {
    return 'Thiếu $amount so với khả dụng · chỉ chi được khi quỹ đủ tiền';
  }

  @override
  String fundPaidAt(String when) {
    return 'Chi lúc $when';
  }

  @override
  String get fundDetailStale => 'Chưa tải được chi tiết mới nhất.';

  @override
  String fundGraceTitle(int days) {
    return 'Gia hạn nợ $days ngày';
  }

  @override
  String fundGraceChipDays(int days) {
    return 'ÂN HẠN $days NGÀY';
  }

  @override
  String fundGraceRemainingFull(int days) {
    return 'còn $days ngày';
  }

  @override
  String get fundGraceActing => 'Bạn đang thao tác';

  @override
  String fundGraceStepUp(String amount, String name) {
    return 'Bảo lãnh $amount cho $name cần xác thực lại.';
  }

  @override
  String get fundGraceCancel => 'Huỷ ân hạn';

  @override
  String fundGraceCancelled(String name) {
    return 'Đã huỷ ân hạn của $name';
  }

  @override
  String get fundGraceNoDebtBody => 'Thành viên này không còn khoản nợ nào.';

  @override
  String get fundGraceNoPermission => 'Chỉ Chủ nhiệm và Thủ quỹ xem được công nợ của thành viên.';

  @override
  String get fundSettleTitle => 'Tất toán buổi';

  @override
  String get fundSettle => 'Tất toán';

  @override
  String get fundSettleBody => 'Chia chi phí cho người tham gia, ghi khoản phải thu và trừ tiền trả trước nếu có. Không hoàn tác được, chỉ đảo bút toán.';

  @override
  String get fundSettled => 'Đã tất toán';

  @override
  String get fundSettledBody => 'Chi phí buổi đã ghi vào sổ quỹ. Khoản của từng người hiện trong tab Quỹ.';

  @override
  String fundSettlePerHead(int count) {
    return 'Mỗi người ($count người)';
  }

  @override
  String get fundSettleConfirmTitle => 'Tất toán buổi này?';

  @override
  String get fundSettleConfirmBody => 'Số liệu theo danh sách check-in hiện tại.';

  @override
  String get fundSettleConfirm => 'Xác nhận tất toán';

  @override
  String get fundSettleStepUp => 'Tất toán ghi tiền vào sổ quỹ nên cần xác thực lại.';

  @override
  String get fundSettleDoneTitle => 'Đã tất toán buổi';

  @override
  String fundSettleDoneBody(int count, String amount) {
    return '$count người · $amount/người';
  }

  @override
  String get fundSettleCollected => 'Thu từ thành viên';

  @override
  String get fundSettleCharges => 'Khoản phải thu đã tạo';

  @override
  String get fundSettlePaidFromCredit => 'Trả bằng tiền trả trước';

  @override
  String get loginEmailLabel => 'EMAIL';

  @override
  String get loginEmailSemantics => 'Địa chỉ email';

  @override
  String get loginEmailHint => 'ten@gmail.com';

  @override
  String get loginEmailHelper => 'Mã 6 số sẽ gửi tới email này, không cần nhập mật khẩu';

  @override
  String get loginEmailInvalid => 'Email chưa đúng. Kiểm tra lại, ví dụ ten@gmail.com.';

  @override
  String get loginGetEmailCode => 'Nhận mã qua email';

  @override
  String get loginGmailHint => 'Dùng Gmail? Vào nhanh hơn, không cần chờ mã:';

  @override
  String get loginUsePhone => 'Dùng số điện thoại';

  @override
  String get loginUseEmail => 'Dùng email';

  @override
  String loginRetryIn(String time) {
    return 'Thử lại sau $time';
  }

  @override
  String get authErrEmailDisposable => 'Không dùng được email tạm thời. Hãy dùng email bạn dùng hằng ngày.';

  @override
  String authErrEmailLocked(String time) {
    return 'Email này đang tạm khoá vì nhập sai mã nhiều lần. Thử lại sau $time.';
  }

  @override
  String get authErrEmailLockedNoTime => 'Email này đang tạm khoá vì nhập sai mã nhiều lần. Thử lại sau 30 phút.';

  @override
  String get authErrEmailUndeliverable => 'Không gửi được thư tới email này. Kiểm tra lại địa chỉ hoặc đăng nhập bằng Google / Facebook.';

  @override
  String authErrRateLimited(String time) {
    return 'Bạn đã xin mã quá nhiều lần. Thử lại sau $time.';
  }

  @override
  String get authErrRateLimitedNoTime => 'Bạn đã xin mã quá nhiều lần. Thử lại sau ít phút.';

  @override
  String authErrResendTooSoon(int seconds) {
    return 'Chờ $seconds giây nữa rồi gửi lại mã.';
  }

  @override
  String get authErrCaptchaRequired => 'Cần xác minh thêm bạn không phải máy. Bước này sắp có trên app, tạm thời hãy đăng nhập bằng Google hoặc Facebook.';

  @override
  String get authErrAttestation => 'Không xác minh được ứng dụng. Cập nhật SmashClub từ cửa hàng chính thức rồi thử lại.';

  @override
  String get authErrMethodDisabled => 'Cách đăng nhập này đang tạm tắt. Hãy dùng Google hoặc Facebook.';

  @override
  String get authErrStepUpChannel => 'Tài khoản chưa có email hay số điện thoại để nhận mã xác thực. Thêm phương thức đăng nhập rồi thử lại.';

  @override
  String get authErrLastIdentity => 'Không gỡ được cách đăng nhập cuối cùng. Thêm một cách khác trước rồi gỡ.';

  @override
  String get authErrIdentityInUse => 'Cách đăng nhập này đã gắn với một tài khoản SmashClub khác. Đăng nhập tài khoản đó và gỡ trước.';

  @override
  String get otpEmailChip => 'Mã 6 số qua email';

  @override
  String get otpChangeEmail => 'Đổi email';

  @override
  String get otpExpiresIn => 'Mã hết hạn sau ';

  @override
  String get otpExpired => 'Mã đã hết hạn. Bấm Gửi lại để nhận mã mới.';

  @override
  String get otpOpenMail => 'Mở hộp thư';

  @override
  String get otpSpamHint => 'Chưa thấy thư? Kiểm tra mục Spam / Quảng cáo.';

  @override
  String get otpResentEmail => 'Đã gửi lại mã qua email';

  @override
  String get otpEmailQueued => 'Đang gửi thư…';

  @override
  String get otpEmailSent => 'Thư đã gửi, thường tới trong vài giây';

  @override
  String get otpDeliveryFailedTitle => 'Không gửi được email';

  @override
  String otpDeliveryFailedBody(String email) {
    return 'Chưa gửi được mã tới $email. Thử gửi lại sau ít phút, hoặc đăng nhập bằng Google / Facebook.';
  }

  @override
  String get otpEmailSecurityBody => 'Mã có hiệu lực trong 5 phút. SmashClub không bao giờ hỏi mã này, kể cả Ban quản trị CLB.';

  @override
  String get settingsSignInMethods => 'Phương thức đăng nhập';

  @override
  String get settingsSignInMethodsSub => 'Email, Google, Facebook';

  @override
  String get signInMethodsKicker => 'Tài khoản';

  @override
  String get signInMethodsInUse => 'Đang dùng';

  @override
  String get signInMethodsAddSection => 'Thêm cách đăng nhập';

  @override
  String signInMethodsLinkedOn(String date) {
    return 'Liên kết $date';
  }

  @override
  String get signInMethodsRemove => 'Gỡ';

  @override
  String get signInMethodsLink => 'Liên kết';

  @override
  String get signInMethodsHint => 'Giữ ít nhất 2 cách đăng nhập để không mất tài khoản khi đổi máy hoặc mất email.';

  @override
  String get signInMethodsLoadErrorTitle => 'Không tải được danh sách';

  @override
  String get signInMethodsLoadErrorBody => 'Kiểm tra kết nối mạng rồi thử lại.';

  @override
  String get signInMethodsEmpty => 'Chưa có cách đăng nhập nào';

  @override
  String get signInMethodsSignedOutTitle => 'Bạn chưa đăng nhập';

  @override
  String get signInMethodsSignedOutBody => 'Đăng nhập để xem và thêm cách đăng nhập cho tài khoản.';

  @override
  String get signInMethodsProviderEmail => 'Email';

  @override
  String get signInMethodsProviderPhone => 'Số điện thoại';

  @override
  String signInMethodsLinkedToast(String provider) {
    return 'Đã liên kết $provider';
  }

  @override
  String signInMethodsUnlinkedToast(String provider) {
    return 'Đã gỡ $provider';
  }

  @override
  String signInMethodsUnlinkTitle(String provider) {
    return 'Gỡ $provider?';
  }

  @override
  String signInMethodsUnlinkBody(String provider) {
    return 'Bạn sẽ không đăng nhập bằng $provider được nữa. Cần xác thực lại để gỡ.';
  }

  @override
  String get signInMethodsUnlinkConfirm => 'Gỡ liên kết';

  @override
  String get signInMethodsUnlinkStepUp => 'Gỡ cách đăng nhập là thao tác nhạy cảm, nhập mã để xác nhận đúng là bạn.';

  @override
  String get linkEmailTitle => 'Liên kết email';

  @override
  String get linkEmailSubtitle => 'Nhập email, mã 6 số sẽ gửi tới đó để xác nhận email là của bạn.';

  @override
  String get linkPhoneTitle => 'Liên kết số điện thoại';

  @override
  String get linkPhoneSubtitle => 'Nhập số di động, mã 6 số sẽ gửi qua SMS.';

  @override
  String get linkSendCode => 'Gửi mã';

  @override
  String linkCodeSentTo(String masked) {
    return 'Nhập mã 6 số đã gửi tới $masked';
  }

  @override
  String get linkCodeLabel => 'MÃ XÁC THỰC';

  @override
  String stepUpOtpSentToEmail(String email) {
    return 'Mã đã gửi tới $email';
  }

  @override
  String get stepUpAddMethod => 'Thêm phương thức đăng nhập';

  @override
  String get signInMethodsGoLogin => 'Đăng nhập';

  @override
  String get bioKindFace => 'Face ID / khuôn mặt';

  @override
  String get bioKindFingerprint => 'vân tay';

  @override
  String get bioKindGeneric => 'sinh trắc học';

  @override
  String bioUnlockWith(String method) {
    return 'Mở khoá bằng $method';
  }

  @override
  String get bioPromptReason => 'Xác nhận để mở khoá SmashClub';

  @override
  String get bioPromptEnableReason => 'Xác nhận để bật mở khoá nhanh cho SmashClub';

  @override
  String get bioPromptTitle => 'Mở khoá SmashClub';

  @override
  String get bioLockKicker => 'PHIÊN ĐANG KHOÁ';

  @override
  String get bioLockTitle => 'Mở khoá để tiếp tục';

  @override
  String bioLockBody(String name, String method) {
    return 'Phiên của $name được khoá trên máy này. Mở khoá bằng $method hoặc đăng nhập lại.';
  }

  @override
  String bioLockBodyNoBio(String name) {
    return 'Phiên của $name được khoá trên máy này. Sinh trắc học hiện không dùng được, hãy đăng nhập bằng Email OTP.';
  }

  @override
  String get bioUseEmailOtp => 'Dùng Email OTP';

  @override
  String get bioOtherMethods => 'Cách đăng nhập khác';

  @override
  String get bioFailed => 'Chưa nhận ra. Thử lại hoặc dùng Email OTP.';

  @override
  String get bioTempLockout => 'Thử sai quá nhiều lần. Đợi một lát rồi thử lại, hoặc dùng Email OTP.';

  @override
  String get bioPermLockout => 'Sinh trắc học đang bị khoá trên máy. Mở khoá máy bằng mật mã để bật lại, tạm thời hãy dùng Email OTP.';

  @override
  String get bioUnavailable => 'Sinh trắc học hiện không dùng được trên máy. Hãy đăng nhập bằng Email OTP.';

  @override
  String get bioSessionExpired => 'Phiên đã hết hạn, đăng nhập lại';

  @override
  String get bioNetwork => 'Không kết nối được máy chủ. Kiểm tra mạng rồi thử lại.';

  @override
  String get bioError => 'Không mở được sinh trắc học. Thử lại hoặc dùng Email OTP.';

  @override
  String get settingsSecurity => 'Bảo mật';

  @override
  String get bioToggleSub => 'Mở app không cần nhập mã. Dữ liệu sinh trắc học không rời khỏi máy.';

  @override
  String get bioUnsupported => 'Thiết bị này không hỗ trợ mở khoá bằng sinh trắc học.';

  @override
  String get bioNotEnrolled => 'Chưa cài vân tay hay khuôn mặt. Vào Cài đặt của máy để thêm, rồi quay lại đây.';

  @override
  String get bioWeakOnly => 'Cảm biến của máy chưa đủ an toàn để mở khoá phiên (cần sinh trắc học loại mạnh).';

  @override
  String bioEnabledToast(String method) {
    return 'Đã bật mở khoá bằng $method';
  }

  @override
  String bioDisabledToast(String method) {
    return 'Đã tắt mở khoá bằng $method';
  }

  @override
  String get bioEnableFailed => 'Chưa bật được mở khoá nhanh. Thử lại sau.';

  @override
  String get registerTitle => 'Tạo tài khoản';

  @override
  String get registerSubtitle => 'Xác nhận email, đặt mật khẩu là vào sân.';

  @override
  String get registerHeroTagline => 'Tham gia cộng đồng cầu lông quanh bạn';

  @override
  String get registerChip => 'TÀI KHOẢN MỚI';

  @override
  String get registerStepVerify => 'Email';

  @override
  String get registerStepProfile => 'Hồ sơ';

  @override
  String get registerStepPassword => 'Mật khẩu';

  @override
  String registerStepsSemantics(int step, int total, String label) {
    return 'Bước $step trên $total: $label';
  }

  @override
  String get registerSubmit => 'Tạo tài khoản';

  @override
  String get registerAgreePrefix => 'Tôi đồng ý với ';

  @override
  String get registerAgreeRequired => 'Hãy đồng ý Điều khoản sử dụng và Chính sách quyền riêng tư để tạo tài khoản.';

  @override
  String get registerHaveAccount => 'Đã có tài khoản?';

  @override
  String get registerGoLogin => 'Đăng nhập';

  @override
  String registerWith(String provider) {
    return 'Đăng ký với $provider';
  }

  @override
  String get loginNoAccount => 'Chưa có tài khoản?';

  @override
  String get loginGoRegister => 'Tạo tài khoản';

  @override
  String get splashCreateAccount => 'Tạo tài khoản';

  @override
  String get splashHaveAccount => 'Tôi đã có tài khoản';

  @override
  String get splashOrContinue => 'hoặc tiếp tục với';

  @override
  String get otpRegisterKicker => 'Bước 1/3 · Tạo tài khoản';

  @override
  String get otpRegisterTitle => 'Xác nhận email';

  @override
  String get authExistingAccountSignedIn => 'Email này đã có tài khoản, bạn đã được đăng nhập.';

  @override
  String get authNewAccountCreated => 'Chưa có tài khoản với email này, SmashClub đã tạo mới cho bạn.';

  @override
  String get loginPasswordLabel => 'MẬT KHẨU';

  @override
  String get loginPasswordHint => 'Nhập mật khẩu';

  @override
  String get loginForgotPassword => 'Quên mật khẩu?';

  @override
  String get loginSubmit => 'Đăng nhập';

  @override
  String get loginUseEmailCode => 'Đăng nhập bằng mã email';

  @override
  String get loginUsePassword => 'Đăng nhập bằng mật khẩu';

  @override
  String get passwordShow => 'Hiện mật khẩu';

  @override
  String get passwordHide => 'Ẩn mật khẩu';

  @override
  String get passwordNewLabel => 'MẬT KHẨU MỚI';

  @override
  String get passwordConfirmLabel => 'NHẬP LẠI MẬT KHẨU';

  @override
  String get passwordCurrentLabel => 'MẬT KHẨU HIỆN TẠI';

  @override
  String get passwordNewHint => 'Ít nhất 8 ký tự';

  @override
  String get passwordConfirmHint => 'Nhập lại mật khẩu';

  @override
  String get passwordCurrentHint => 'Mật khẩu đang dùng';

  @override
  String get passwordRuleLength => 'Ít nhất 8 ký tự';

  @override
  String get passwordRuleMatch => 'Hai lần nhập khớp nhau';

  @override
  String passwordRuleMet(String rule) {
    return 'Đạt: $rule';
  }

  @override
  String passwordRuleUnmet(String rule) {
    return 'Chưa đạt: $rule';
  }

  @override
  String get passwordStrengthLabel => 'Độ mạnh: ';

  @override
  String get passwordStrengthWeak => 'Yếu';

  @override
  String get passwordStrengthFair => 'Khá';

  @override
  String get passwordStrengthStrong => 'Mạnh';

  @override
  String get passwordStrengthTip => 'Thêm chữ hoa, số hoặc ký tự đặc biệt để mật khẩu mạnh hơn.';

  @override
  String get setPasswordTitle => 'Đặt mật khẩu';

  @override
  String get setPasswordHeading => 'Tạo mật khẩu';

  @override
  String setPasswordBody(String email) {
    return 'Lần sau bạn đăng nhập bằng $email và mật khẩu này.';
  }

  @override
  String get setPasswordBodyNoEmail => 'Lần sau bạn đăng nhập bằng email và mật khẩu này.';

  @override
  String get setPasswordSubmit => 'Lưu mật khẩu';

  @override
  String get setPasswordSaved => 'Đã lưu mật khẩu';

  @override
  String get setPasswordNote => 'SmashClub chỉ lưu bản mã hoá của mật khẩu. Quên thì đặt lại bằng mã gửi qua email.';

  @override
  String get forgotKicker => 'Quên mật khẩu';

  @override
  String get forgotTitle => 'Đặt lại mật khẩu';

  @override
  String get forgotHeading => 'Nhận mã đặt lại';

  @override
  String get forgotBody => 'Nhập email đã đăng ký. SmashClub gửi mã 6 số để bạn đặt mật khẩu mới.';

  @override
  String get forgotSendCode => 'Gửi mã';

  @override
  String get forgotCodeLabel => 'MÃ 6 SỐ';

  @override
  String forgotCodeSentTo(String email) {
    return 'Nếu $email có tài khoản, mã 6 số đã được gửi tới đó.';
  }

  @override
  String get forgotSubmit => 'Đặt lại mật khẩu';

  @override
  String get forgotDone => 'Đã đặt lại mật khẩu';

  @override
  String get forgotSessionsNote => 'Đặt lại xong, mọi thiết bị khác đang đăng nhập sẽ bị đăng xuất.';

  @override
  String get signInMethodsPasswordSection => 'Mật khẩu';

  @override
  String get signInMethodsPasswordTitle => 'Mật khẩu';

  @override
  String get signInMethodsPasswordOn => 'Đăng nhập bằng email và mật khẩu';

  @override
  String get signInMethodsPasswordOff => 'Chưa đặt · đang đăng nhập bằng mã email';

  @override
  String get signInMethodsSetPassword => 'Đặt mật khẩu';

  @override
  String get signInMethodsChangePassword => 'Đổi mật khẩu';

  @override
  String get changePasswordSubtitle => 'Đổi xong, các thiết bị khác đang đăng nhập sẽ bị đăng xuất.';

  @override
  String get setPasswordSheetSubtitle => 'Thêm mật khẩu để lần sau đăng nhập nhanh bằng email.';

  @override
  String get changePasswordDone => 'Đã đổi mật khẩu';

  @override
  String get passwordStepUp => 'Đổi mật khẩu là thao tác nhạy cảm, nhập mã để xác nhận đúng là bạn.';

  @override
  String get authErrInvalidCredentials => 'Email hoặc mật khẩu không đúng.';

  @override
  String authErrPasswordLocked(String time) {
    return 'Sai mật khẩu quá nhiều lần. Thử lại sau $time hoặc đăng nhập bằng mã email.';
  }

  @override
  String get authErrPasswordLockedNoTime => 'Sai mật khẩu quá nhiều lần. Thử lại sau 15 phút hoặc đăng nhập bằng mã email.';

  @override
  String authErrTooManyTries(String time) {
    return 'Bạn thử quá nhiều lần. Thử lại sau $time.';
  }

  @override
  String get authErrTooManyTriesNoTime => 'Bạn thử quá nhiều lần. Thử lại sau ít phút.';

  @override
  String get authErrInvalidPassword => 'Mật khẩu hiện tại không đúng.';

  @override
  String get authErrPasswordTooShort => 'Mật khẩu cần ít nhất 8 ký tự.';

  @override
  String get authErrPasswordTooLong => 'Mật khẩu tối đa 128 ký tự.';

  @override
  String get authErrPasswordCommon => 'Mật khẩu này quá phổ biến, hãy chọn mật khẩu khác.';

  @override
  String get authErrPasswordContainsEmail => 'Mật khẩu không được chứa phần tên email.';

  @override
  String get authErrPasswordWeak => 'Mật khẩu chưa đủ an toàn, hãy chọn mật khẩu khác.';

  @override
  String get authErrPasswordMismatch => 'Hai lần nhập mật khẩu chưa khớp.';

  @override
  String get authErrEmailRequired => 'Thêm email vào tài khoản trước khi đặt mật khẩu: mục \"Thêm cách đăng nhập\" → Email.';

  @override
  String get notifLiveGroupOlder => 'Cũ hơn';

  @override
  String get notifStateApproved => 'Đã duyệt';

  @override
  String get notifStateRejected => 'Đã từ chối';

  @override
  String get notifStateAccepted => 'Đã chấp nhận';

  @override
  String get notifStateDeclined => 'Đã bỏ qua';

  @override
  String get notifStateConfirmed => 'Đã xác nhận';

  @override
  String get notifStateHandled => 'Đã xử lý';

  @override
  String notifHandledBy(String name) {
    return 'bởi $name';
  }

  @override
  String get notifUndo => 'Hoàn tác';

  @override
  String get notifOpen => 'Xem';

  @override
  String get notifNoPermission => 'Bạn không còn quyền xử lý';

  @override
  String get notifActionExpired => 'Yêu cầu đã hết hạn';

  @override
  String get notifLoadMore => 'Tải thêm';

  @override
  String get notifLoadErrorTitle => 'Không tải được thông báo';

  @override
  String get notifQuietTitle => 'Giờ yên lặng';

  @override
  String get notifQuietSub => 'Tin thường được hoãn tới hết giờ yên lặng, tin khẩn vẫn đến ngay.';

  @override
  String get notifQuietEnable => 'Bật giờ yên lặng';

  @override
  String get notifQuietFrom => 'Từ';

  @override
  String get notifQuietTo => 'Đến';

  @override
  String get notifQuietSaved => 'Đã lưu giờ yên lặng';

  @override
  String get notifSettingsTooltip => 'Cài đặt thông báo';

  @override
  String notifUnreadBadge(int count) {
    return '$count thông báo chưa đọc';
  }

  @override
  String matchLiveOffline(int count) {
    return 'Đang offline · $count điểm chờ đồng bộ';
  }

  @override
  String matchLiveSyncing(int count) {
    return 'Đang đồng bộ $count sự kiện…';
  }

  @override
  String get matchLiveReadOnly => 'Chế độ xem · người khác đang giữ quyền ghi điểm';

  @override
  String matchLiveResynced(String message) {
    return 'Đã lấy lại tỉ số từ máy chủ: $message';
  }

  @override
  String get matchLiveVoided => 'Đã hủy trận · không tính Elo';

  @override
  String get matchLiveDefaultCourt => 'Sân';

  @override
  String get matchLiveVoidReason => 'Hủy khi đang ghi điểm';

  @override
  String get matchResultConfirm => 'Xác nhận kết quả';

  @override
  String matchResultConfirmedToast(String team) {
    return 'Đã xác nhận kết quả cho đội $team';
  }

  @override
  String matchResultTeamConfirmed(String name, String team) {
    return '$name đã xác nhận (đội $team)';
  }

  @override
  String matchResultTeamWaiting(String team) {
    return 'đang chờ đội $team';
  }

  @override
  String get matchResultBothConfirmed => 'Hai đội đã xác nhận · kết quả được ghi nhận';

  @override
  String get matchResultEloExpected => 'Elo dự kiến · tính khi hai đội xác nhận';

  @override
  String get matchResultEloApplied => 'Elo đã cập nhật';

  @override
  String get matchResultFriendly => 'Trận giao hữu · không tính Elo';

  @override
  String get matchResultQrTitle => 'Mã xác nhận kết quả';

  @override
  String get matchResultQrHint => 'Đại diện đội kia quét mã bằng app của mình · hết hạn sau 5 phút';

  @override
  String get leaderboardEmpty => 'Chưa có thành viên nào đủ 5 trận xếp hạng để lên bảng.';

  @override
  String leaderboardProvisional(int count) {
    return 'Elo tạm · còn $count trận xếp hạng để lên BXH';
  }

  @override
  String leaderboardMonthLabel(String month) {
    return 'Tháng $month';
  }

  @override
  String leaderboardSeasonLabel(String name) {
    return 'Mùa $name';
  }

  @override
  String leaderboardHeroMetaLive(int count, String time) {
    return '$count người trên bảng · cập nhật $time';
  }

  @override
  String get leaderboardTopTier => 'Đã ở hạng cao nhất';

  @override
  String homeEloDeltaToday(String delta) {
    return '$delta hôm nay';
  }

  @override
  String homeEloDeltaOn(String delta, String date) {
    return '$delta · $date';
  }

  @override
  String homeProvisional(int count) {
    return 'Tạm · còn $count trận';
  }

  @override
  String get homeFormEmpty => 'Chơi trận xếp hạng đầu tiên để có thống kê.';

  @override
  String get homeScoreNoSession => 'Chưa có buổi nào để ghi điểm';

  @override
  String get homeVenue => 'Sân';

  @override
  String get homeLoss => 'THUA';

  @override
  String homeTodayAt(String time) {
    return 'Hôm nay · $time';
  }

  @override
  String homeMatchKind(String event, String kind) {
    return '$event · $kind';
  }

  @override
  String get matchKindMs => 'Đơn nam';

  @override
  String get matchKindWs => 'Đơn nữ';

  @override
  String profileStatMatchesMonth(int month) {
    return 'Trận T$month';
  }

  @override
  String profileMonthStatsOf(int month) {
    return 'Thống kê tháng $month';
  }

  @override
  String profileBestDelta(String delta, String date) {
    return 'cao nhất $delta ($date)';
  }

  @override
  String profilePartnerRecord(int wins, int matches) {
    return 'thắng $wins/$matches trận';
  }

  @override
  String profileVenueSessions(int count) {
    return '$count buổi';
  }

  @override
  String get profileStatsEmptyTitle => 'Chưa có thống kê';

  @override
  String get profileStatsEmptyBody => 'Chơi trận xếp hạng đầu tiên để có thống kê.';

  @override
  String get profileNoClubTitle => 'Bạn chưa vào CLB nào';

  @override
  String get profileNoClubBody => 'Tìm CLB gần bạn hoặc quét mã QR mời.';

  @override
  String get profileFindClub => 'Tìm CLB';

  @override
  String get profileScanQr => 'Quét QR';

  @override
  String profileProvisional(int count) {
    return 'Tạm · còn $count trận';
  }

  @override
  String profileJoinRequestsCount(int count) {
    return '$count yêu cầu tham gia đang chờ';
  }

  @override
  String get profileNoJoinRequests => 'Không có yêu cầu đang chờ';

  @override
  String profilePeakElo(String elo) {
    return 'Elo cao nhất mùa: $elo';
  }

  @override
  String get profileEloNoChange => 'Chưa đổi';

  @override
  String profileEloChartSemanticsFlat(String elo) {
    return 'Biểu đồ Elo 30 ngày: $elo';
  }

  @override
  String get profileNoPartner => 'Cần 3 trận chung';

  @override
  String get profileNoVenue => 'Chưa điểm danh buổi nào';

  @override
  String get playerEloHidden => 'Elo được ẩn';

  @override
  String playerStatMatchesYear(int year) {
    return 'Trận $year';
  }

  @override
  String playerMatchWinOf(String score, String event) {
    return 'Thắng $score · $event';
  }

  @override
  String playerMatchLossOf(String score, String event) {
    return 'Thua $score · $event';
  }

  @override
  String playerMatchWith(String partner, String opponents) {
    return 'Cùng $partner vs $opponents';
  }

  @override
  String playerMatchVs(String opponents) {
    return 'vs $opponents';
  }

  @override
  String get playerH2hNever => 'Chưa chạm trán';

  @override
  String playerH2hLastWon(String date, String score) {
    return 'Gần nhất $date: bạn thắng $score';
  }

  @override
  String playerH2hLastLost(String date, String score) {
    return 'Gần nhất $date: bạn thua $score';
  }

  @override
  String get playerInviteNoSession => 'Bạn chưa có buổi sắp tới để mời';

  @override
  String get playerNoMatches => 'Chưa có trận nào được xác nhận';

  @override
  String get playerNotFoundTitle => 'Không tìm thấy người chơi';

  @override
  String get matchEntryTitle => 'Nhập kết quả đã đấu';

  @override
  String get matchEntrySubtitle => 'Nhập điểm từng game. Hai đội vẫn phải xác nhận kết quả.';

  @override
  String matchEntryGame(int no) {
    return 'Game $no';
  }

  @override
  String get matchEntryAddGame => 'Thêm game';

  @override
  String get matchEntryRemoveGame => 'Bỏ game cuối';

  @override
  String get matchEntrySave => 'Lưu kết quả';

  @override
  String matchEntryBadScore(int no) {
    return 'Game $no: tỉ số không hợp lệ (ví dụ đúng: 21–18, 22–20, 30–29)';
  }

  @override
  String matchEntryExtraGame(int no) {
    return 'Game $no thừa: trận đã có đội thắng';
  }

  @override
  String get matchEntryUnfinished => 'Chưa đội nào thắng đủ số game';

  @override
  String get matchEntryOption => 'Nhập kết quả đã đấu';

  @override
  String get matchEntryOptionSub => 'Trận đã đánh xong, không ghi điểm trực tiếp';

  @override
  String get matchEntryPickFour => 'Chọn đủ người chơi cho hai đội trước khi nhập kết quả';

  @override
  String get matchEntrySaved => 'Đã lưu kết quả, chờ hai đội xác nhận';

  @override
  String get matchEntryScoreA => 'Đội A';

  @override
  String get matchEntryScoreB => 'Đội B';

  @override
  String get matchDispute => 'Khiếu nại';

  @override
  String get matchDisputeTitle => 'Khiếu nại kết quả';

  @override
  String get matchDisputeSubtitle => 'Ban chuyên môn sẽ xem lại toàn bộ nhật ký ghi điểm và xử lý.';

  @override
  String get matchDisputeHint => 'Ví dụ: game 2 thực tế 19–21';

  @override
  String get matchDisputeSend => 'Gửi khiếu nại';

  @override
  String get matchDisputeSent => 'Đã gửi khiếu nại, chờ Ban chuyên môn xử lý';

  @override
  String matchDisputedBanner(String team, String note) {
    return 'Đội $team khiếu nại: $note';
  }

  @override
  String get matchDisputedWaiting => 'Đang chờ Ban chuyên môn xử lý khiếu nại';

  @override
  String get matchResolveKeep => 'Giữ kết quả';

  @override
  String get matchResolveEdit => 'Sửa điểm';

  @override
  String get matchResolveVoid => 'Huỷ trận';

  @override
  String get matchResolveNoteTitle => 'Biên bản xử lý';

  @override
  String get matchResolveNoteHint => 'Ghi lý do quyết định (bắt buộc)';

  @override
  String get matchResolveKeepConfirm => 'Giữ nguyên kết quả';

  @override
  String get matchResolveVoidConfirm => 'Huỷ trận, không tính Elo';

  @override
  String get matchResolvedKeep => 'Đã giữ kết quả, Elo đã được tính';

  @override
  String get matchResolvedEdit => 'Đã sửa điểm, Elo đã được tính';

  @override
  String get matchResolvedVoid => 'Đã huỷ trận, không tính Elo';

  @override
  String get matchVoidConfirmed => 'Huỷ kết quả';

  @override
  String get matchVoidTitle => 'Huỷ kết quả trận đã xác nhận';

  @override
  String get matchVoidSubtitle => 'Elo của cả bốn người được đảo lại. Cần xác thực lại bằng mã.';

  @override
  String get matchVoidHint => 'Lý do huỷ (bắt buộc)';

  @override
  String get matchVoidDone => 'Đã huỷ kết quả và đảo Elo';

  @override
  String matchVoidedBanner(String reason) {
    return 'Trận đã huỷ: $reason';
  }

  @override
  String get matchVoidedNoReason => 'Trận đã huỷ, không tính Elo';

  @override
  String get matchNoteTooShort => 'Cần ít nhất 3 ký tự';

  @override
  String get sessionMatchesTitle => 'Trận trong buổi';

  @override
  String get sessionMatchesEmpty => 'Chưa có trận nào';

  @override
  String get sessionMatchesLoadError => 'Chưa tải được danh sách trận';

  @override
  String get matchStatusScheduled => 'Chờ bắt đầu';

  @override
  String get matchStatusLive => 'Đang đấu';

  @override
  String get matchStatusPaused => 'Tạm nghỉ';

  @override
  String get matchStatusFinished => 'Chờ xác nhận';

  @override
  String get matchStatusConfirmed => 'Đã xác nhận';

  @override
  String get matchStatusDisputed => 'Khiếu nại';

  @override
  String get matchStatusVoided => 'Đã huỷ';

  @override
  String get matchLockTake => 'Chuyển khoá ghi điểm về máy này';

  @override
  String get matchLockTakeSub => 'Máy đang giữ khoá sẽ chuyển sang chế độ xem';

  @override
  String get matchLockConfirmTitle => 'Chuyển khoá ghi điểm về máy này?';

  @override
  String get matchLockConfirmBody =>
      'Mỗi lúc chỉ một máy được ghi điểm. Máy đang ghi sẽ chuyển sang chế độ xem; tỉ số trên máy chủ được giữ nguyên, điểm chưa gửi từ máy này sẽ bị bỏ.';

  @override
  String get matchLockConfirm => 'Chuyển về máy này';

  @override
  String get matchLockTaken => 'Máy này đang giữ khoá ghi điểm';

  @override
  String get matchLockShort => 'Chuyển khoá về máy này';

  @override
  String get matchOptionsVoidSub => 'Dừng trận ở tỉ số hiện tại, không tính Elo';

  @override
  String get matchVoidLiveTitle => 'Huỷ trận này?';

  @override
  String get matchVoidLiveBody => 'Trận dừng ở tỉ số hiện tại và không tính Elo. Không thể hoàn tác.';

  @override
  String get matchOptionsNone => 'Bạn đang xem trận này · không có thao tác nào';

  @override
  String get matchSetupQueue => 'Lưu đội hình chờ';

  @override
  String get matchSetupQueued => 'Đã lưu đội hình chờ · trận nằm trong \"Trận trong buổi\"';

  @override
  String get notifKindSecurity => 'Bảo mật tài khoản';

  @override
  String get notifKindJoinRequest => 'Yêu cầu gia nhập';

  @override
  String get notifKindJoinResult => 'Kết quả gia nhập';

  @override
  String get notifKindClubInvite => 'Lời mời vào CLB';

  @override
  String get notifKindMembers => 'Thành viên CLB';

  @override
  String get notifKindRole => 'Vai trò mới';

  @override
  String get notifKindSessionNew => 'Buổi giao lưu mới';

  @override
  String get notifKindLastSlot => 'Sắp hết slot';

  @override
  String get notifKindSessionChanged => 'Buổi đổi lịch';

  @override
  String get notifKindSessionCancelled => 'Buổi bị huỷ';

  @override
  String get notifKindReminder => 'Nhắc lịch chơi';

  @override
  String get notifKindGuestPending => 'Khách chờ duyệt';

  @override
  String get notifKindGuestApproved => 'Đã được duyệt';

  @override
  String get notifKindGuestRejected => 'Không được duyệt';

  @override
  String get notifKindWaitlist => 'Lên slot từ hàng chờ';

  @override
  String get notifKindInviteCode => 'Mã mời buổi';

  @override
  String get notifKindPairing => 'Ghép cặp';

  @override
  String get notifKindConfirmScore => 'Xác nhận tỉ số';

  @override
  String get notifKindDispute => 'Khiếu nại kết quả';

  @override
  String get notifKindVoided => 'Huỷ kết quả trận';

  @override
  String get notifKindElo => 'Elo';

  @override
  String get notifKindTier => 'Hạng';

  @override
  String get notifKindDues => 'Quỹ tháng';

  @override
  String get notifKindDebt => 'Nhắc đóng quỹ';

  @override
  String get notifKindSessionFee => 'Phí buổi';

  @override
  String get notifKindTopup => 'Nạp quỹ';

  @override
  String get notifKindUnmatched => 'Tiền về chưa khớp';

  @override
  String get notifKindExpense => 'Phiếu chi';

  @override
  String get notifKindRestricted => 'Hạn chế do nợ quỹ';

  @override
  String get notifKindGrace => 'Gia hạn nợ';

  @override
  String get notifKindWaiver => 'Miễn / giảm';

  @override
  String get notifKindRefund => 'Hoàn tiền';

  @override
  String get notifCatSession => 'Buổi chơi';

  @override
  String get notifCatMatch => 'Trận đấu';

  @override
  String get notifCatFund => 'Quỹ CLB';

  @override
  String get notifCatClub => 'CLB';

  @override
  String get notifCatSocial => 'Cộng đồng';

  @override
  String get notifCatSystem => 'Hệ thống';

  @override
  String fundLedgerTopupTitle(String kind, String memo) {
    return '$kind · $memo';
  }

  @override
  String get sessionOptionsInvite => 'Mã mời & chia sẻ';

  @override
  String get sessionOptionsEditSoon => 'Sửa giờ, sân, số slot · sắp ra mắt';

  @override
  String get sessionOptionsCancelSession => 'Huỷ buổi';

  @override
  String get sessionOptionsCancelSessionSub => 'Báo cho mọi người đã đăng ký';

  @override
  String get sessionOptionsCancelSessionBody => 'Mọi người đã đăng ký và hàng chờ sẽ nhận thông báo kèm lý do. Không hoàn tác được.';

  @override
  String get sessionOptionsCancelReasonHint => 'Lý do huỷ (vd: sân báo bảo trì)';

  @override
  String get sessionOptionsCancelledToast => 'Đã huỷ buổi và báo cho người đã đăng ký';

  @override
  String exploreYourEloLive(String tier) {
    return ' · $tier.';
  }

  @override
  String get searchLiveNoVenue => 'Không có sân nào khớp tên hoặc địa chỉ này.';

  @override
  String get searchLiveSoonTitle => 'Tìm người chơi, CLB, buổi chơi';

  @override
  String get searchLiveSoonBody => 'Sắp ra mắt. Hiện bạn tìm được sân theo tên hoặc địa chỉ; CLB thì xem danh bạ CLB hoặc quét mã QR mời.';

  @override
  String get clubComingSoonChip => 'Sắp ra mắt';

  @override
  String get feedComingSoonTitle => 'Bảng tin CLB sắp ra mắt';

  @override
  String get feedComingSoonBody =>
      'Đăng bài, bình luận và thả cảm xúc trong CLB sẽ có ở bản cập nhật tới. Lịch chơi, quỹ, xếp hạng và thành viên đã dùng được ngay.';

  @override
  String get feedComingSoonCta => 'Về tổng quan CLB';

  @override
  String get postComingSoonTitle => 'Bài viết chưa mở';

  @override
  String get postComingSoonBody => 'Bài viết và bình luận sẽ có khi Bảng tin CLB ra mắt ở bản cập nhật tới.';

  @override
  String get clubOverviewPinnedComingSoon => 'Thông báo ghim của CLB sẽ hiện ở đây khi Bảng tin ra mắt.';

  @override
  String get clubDiscoverComingSoonTitle => 'Tìm CLB quanh bạn sắp ra mắt';

  @override
  String get clubDiscoverComingSoonBody =>
      'Danh sách CLB theo khu vực và trình độ đang được hoàn thiện. Bạn vẫn vào được CLB bằng mã mời 6 ký tự ở trên, hoặc tự lập CLB mới.';

  @override
  String get paywallComingSoonTitle => 'CLB Pro sắp ra mắt';

  @override
  String get paywallComingSoonBody => 'Thanh toán gói Pro chưa mở trong bản này. CLB vẫn dùng gói Miễn phí và bạn không bị trừ tiền.';

  @override
  String paywallComingSoonLimit(int count, int limit) {
    return 'Gói Miễn phí: $count/$limit thành viên';
  }

  @override
  String get paywallComingSoonCta => 'Về CLB';

  @override
  String get clubOverviewNextSession => 'Buổi sắp tới';

  @override
  String get clubOverviewNoUpcoming => 'CLB chưa có buổi nào trong 2 tuần tới';

  @override
  String get clubOverviewTopElo => 'Top Elo CLB';

  @override
  String get clubOverviewTopEloLink => 'BXH';

  @override
  String get clubOverviewTopEloEmpty => 'Chưa có trận xếp hạng nào trong tháng này';

  @override
  String clubOverviewYourRankName(String name) {
    return ' · $name ';
  }

  @override
  String get auditActionExpenseApprove => 'Duyệt chi';

  @override
  String get auditActionExpenseReject => 'Từ chối khoản chi';

  @override
  String get auditActionExpensePay => 'Chi quỹ';

  @override
  String get auditActionExpenseCancel => 'Hủy khoản chi';

  @override
  String get auditActionChargeCreate => 'Tạo khoản thu';

  @override
  String get auditActionChargeWaive => 'Miễn khoản thu';

  @override
  String get auditActionGraceGrant => 'Gia hạn nợ';

  @override
  String get auditActionGraceCancel => 'Hủy gia hạn nợ';

  @override
  String get auditActionGraceExpire => 'Hết hạn gia hạn nợ';

  @override
  String get auditActionRefund => 'Hoàn tiền';

  @override
  String get auditActionEntryReverse => 'Đảo bút toán';

  @override
  String get auditActionOpeningBalance => 'Số dư đầu kỳ';

  @override
  String get auditActionFundAccount => 'Đổi tài khoản quỹ';

  @override
  String get auditActionFundPolicy => 'Đổi quy định quỹ';

  @override
  String get auditActionPaymentConfirm => 'Xác nhận khoản nạp';

  @override
  String get auditActionPaymentReceipt => 'Ghi nhận khoản nạp';

  @override
  String get auditActionPaymentIgnore => 'Bỏ qua giao dịch';

  @override
  String get auditActionSessionCreate => 'Tạo buổi chơi';

  @override
  String get auditActionSessionUpdate => 'Sửa buổi chơi';

  @override
  String get auditActionSessionCancel => 'Hủy buổi chơi';

  @override
  String get auditActionSessionExpenses => 'Cập nhật chi phí buổi';

  @override
  String get auditActionSessionSettle => 'Chốt chi phí buổi';

  @override
  String get auditActionRosterAdd => 'Thêm vào buổi';

  @override
  String get auditActionRosterRemove => 'Gỡ khỏi buổi';

  @override
  String get auditActionRosterMark => 'Điểm danh';

  @override
  String get auditActionGuestApprove => 'Duyệt khách';

  @override
  String get auditActionGuestReject => 'Từ chối khách';

  @override
  String get auditActionMatchVoid => 'Hủy trận';

  @override
  String get auditActionMatchResolve => 'Xử lý khiếu nại trận';

  @override
  String get auditActionMatchAutoConfirm => 'Tự xác nhận trận';

  @override
  String get auditActionRatingAdjust => 'Chỉnh Elo';

  @override
  String get auditActionInviteCreate => 'Tạo mã mời';

  @override
  String get auditActionInviteRegenerate => 'Đổi mã mời';

  @override
  String get auditActionInviteSettings => 'Đổi cài đặt mã mời';

  @override
  String get auditActionInviteRevoke => 'Thu hồi mã mời';

  @override
  String get auditTargetExpense => 'Khoản chi';

  @override
  String get auditTargetFund => 'Quỹ CLB';

  @override
  String get auditTargetCharge => 'Khoản thu';

  @override
  String get auditTargetGrace => 'Kỳ gia hạn nợ';

  @override
  String get auditTargetEntry => 'Bút toán';

  @override
  String get auditTargetBankTxn => 'Giao dịch ngân hàng';

  @override
  String get auditTargetSession => 'Buổi chơi';

  @override
  String get auditTargetRegistration => 'Đăng ký buổi';

  @override
  String get auditTargetMatch => 'Trận đấu';

  @override
  String get auditTargetPlayer => 'Người chơi';

  @override
  String get auditTargetJoinRequest => 'Yêu cầu vào CLB';

  @override
  String get auditTargetInvitation => 'Lời mời vào CLB';

  @override
  String get auditStatusDraft => 'Nháp';

  @override
  String get auditStatusPending => 'Chờ duyệt';

  @override
  String get auditStatusApproved => 'Đã duyệt';

  @override
  String get auditStatusRejected => 'Đã từ chối';

  @override
  String get auditStatusPaid => 'Đã chi';

  @override
  String get auditStatusCancelled => 'Đã hủy';

  @override
  String get auditStatusActive => 'Đang hoạt động';

  @override
  String get auditStatusLeft => 'Đã rời CLB';

  @override
  String get auditStatusRemoved => 'Đã mời khỏi CLB';

  @override
  String get auditStatusBanned => 'Bị chặn';

  @override
  String get auditStatusOpen => 'Đang mở';

  @override
  String get auditStatusFinished => 'Đã kết thúc';

  @override
  String get auditStatusSettled => 'Đã tất toán';

  @override
  String get auditStatusConfirmed => 'Đã xác nhận';

  @override
  String get auditStatusVoid => 'Đã hủy trận';

  @override
  String get auditStatusUnmatched => 'Chưa khớp';

  @override
  String get auditStatusIgnored => 'Đã bỏ qua';

  @override
  String get auditStatusManual => 'Khớp thủ công';

  @override
  String get auditStatusExpired => 'Hết hạn';

  @override
  String get auditStatusWaived => 'Đã miễn';

  @override
  String get auditFieldStatus => 'Trạng thái';

  @override
  String get auditFieldAmount => 'Số tiền';

  @override
  String get auditFieldApprovals => 'Lượt đã duyệt';

  @override
  String get auditFieldStep => 'Bước duyệt';

  @override
  String get auditFieldRole => 'Vai trò';

  @override
  String get auditFieldApprovalLimit => 'Hạn mức duyệt';

  @override
  String get auditFieldNote => 'Ghi chú';

  @override
  String get auditFieldTotal => 'Tổng chi phí';

  @override
  String get auditFieldPerHead => 'Mỗi người';

  @override
  String get auditFieldRejectReason => 'Lý do từ chối';

  @override
  String get auditFieldCode => 'Mã';

  @override
  String get auditFieldTitle => 'Tiêu đề';

  @override
  String get auditFieldRating => 'Elo';

  @override
  String get auditFieldDelta => 'Thay đổi Elo';

  @override
  String get auditFieldStanding => 'Tình trạng';

  @override
  String get memberAccessNoDebtLive => 'Không có khoản nợ quỹ quá hạn';

  @override
  String get profileEditAvatarSoon => 'Đổi ảnh đại diện sắp có ở bản cập nhật tới';

  @override
  String get profileEditAvatarSoonSemantics => 'Đổi ảnh đại diện, sắp có';

  @override
  String get profileEditAvatarUpdated => 'Đã cập nhật ảnh đại diện';

  @override
  String get profileEditAvatarFailed => 'Chưa đổi được ảnh đại diện. Thử lại sau nhé';

  @override
  String get profileEditBirthdayHint => 'dd/mm/yyyy';

  @override
  String get profileEditBirthdayInvalid => 'Nhập ngày theo dạng dd/mm/yyyy';

  @override
  String get profileEditSelfRating => 'Trình độ tự đánh giá';

  @override
  String get profileEditSelfRatingNote => 'Đổi được tới trận xếp hạng đầu tiên của mùa';

  @override
  String get profileEditNoChanges => 'Chưa có thay đổi nào';

  @override
  String get profileEditFixErrors => 'Kiểm tra lại các ô báo đỏ';

  @override
  String get profileEditFieldInvalid => 'Giá trị không hợp lệ';

  @override
  String get profileEditPhoneMissing => 'Chưa thêm số điện thoại';

  @override
  String get profileEditEmailMissing => 'Chưa thêm email';

  @override
  String get profileEditAddContact => 'Thêm';

  @override
  String get profileEditUnverified => 'Chưa xác thực';

  @override
  String get profileEditShowPhoneOnLive => 'Đang bật: thành viên các CLB của bạn thấy số của bạn.';

  @override
  String get profileEditShowPhoneOffLive => 'Đang tắt: chỉ ban quản trị CLB thấy số của bạn.';

  @override
  String get profileEditNoElo => 'Chưa có Elo';

  @override
  String get settingsInviteMembers => 'Thành viên CLB chung';

  @override
  String get settingsInviteNobody => 'Không ai';

  @override
  String get settingsInviteSub => 'Mã QR và mã mời công khai vẫn dùng được';

  @override
  String get settingsQuietHours => 'Giờ yên lặng';

  @override
  String settingsQuietHoursRange(String start, String end) {
    return '$start – $end · không gửi thông báo đẩy';
  }

  @override
  String get settingsQuietHoursOff => 'Đang tắt';

  @override
  String get settingsQuietStart => 'Bắt đầu giờ yên lặng';

  @override
  String get settingsQuietEnd => 'Kết thúc giờ yên lặng';

  @override
  String get settingsQuietOnToast => 'Đã bật giờ yên lặng';

  @override
  String get settingsQuietOffToast => 'Đã tắt giờ yên lặng';

  @override
  String settingsSaveFailed(String message) {
    return 'Chưa lưu được: $message';
  }

  @override
  String get settingsBlockListSoonToast => 'Danh sách chặn sắp có ở bản cập nhật tới';

  @override
  String get settingsLogoutSubtitleLive => 'Bạn sẽ cần đăng nhập lại trên máy này.';

  @override
  String get settingsNoContact => 'Chưa thêm SĐT hoặc email';

  @override
  String get playerSafetySoonToast => 'Chặn và báo cáo sắp có ở bản cập nhật tới. Cần gấp, hãy báo ban quản trị CLB.';

  @override
  String get stepUpCodeFieldLabel => 'Mã xác thực 6 số';

  @override
  String walletBalanceSemantics(String amount) {
    return 'Tổng quỹ đã ghi sổ: $amount';
  }

  @override
  String get walletBalanceHiddenSemantics => 'Tổng quỹ đã ghi sổ: đang ẩn';

  @override
  String get joinClubOnboardingDiscover => 'Tìm CLB gần bạn';

  @override
  String get joinClubOnboardingDiscoverSub => 'Xem các CLB đang nhận thành viên';

  @override
  String bookingSlotSemantics(String court, String time, String status) {
    return '$court, $time: $status';
  }

  @override
  String get bookingLegendMine => 'Của tôi';

  @override
  String get bookingLegendPast => 'Đã qua';

  @override
  String bookingHoldInfo(int minutes) {
    return 'Giữ chỗ $minutes phút để xác nhận — chưa thu tiền sân.';
  }

  @override
  String get bookingForSession => 'Tạo buổi';

  @override
  String get bookingHold => 'Giữ chỗ';

  @override
  String get bookingHoldTitle => 'Giữ chỗ sân';

  @override
  String get bookingHoldSubtitle => 'Sân được giữ 10 phút. Trả tiền trực tiếp tại sân.';

  @override
  String get bookingQuoteUpdated => 'Giá vừa cập nhật theo bảng giá mới của sân.';

  @override
  String get bookingFor => 'Đặt cho';

  @override
  String get bookingForMe => 'Cho tôi';

  @override
  String get bookingForMeHint => 'Đơn cá nhân, bạn xác nhận ở bước sau.';

  @override
  String get bookingForClubHint => 'Đặt nhân danh CLB để tạo buổi tại khung giờ này.';

  @override
  String get bookingHoldSubmit => 'Giữ chỗ 10 phút';

  @override
  String get bookingConfirmedToast => 'Đã xác nhận đặt sân';

  @override
  String get bookingCancelHoldTitle => 'Huỷ giữ chỗ?';

  @override
  String get bookingCancelTitle => 'Huỷ đặt sân?';

  @override
  String get bookingCancelBody => 'Khung giờ sẽ được trả lại cho người khác đặt. Bạn không thể hoàn tác.';

  @override
  String get bookingCancelYes => 'Huỷ đơn';

  @override
  String get bookingCancelledToast => 'Đã huỷ đơn đặt sân';

  @override
  String get bookingDetailTitle => 'Đơn đặt sân';

  @override
  String get bookingHoldLeft => 'Thời gian giữ chỗ còn lại';

  @override
  String get bookingPriceTitle => 'Chi tiết giá';

  @override
  String get bookingTotal => 'Tổng cộng';

  @override
  String get bookingLinkedSession => 'Xem buổi chơi gắn với đơn này';

  @override
  String get bookingExpiredTitle => 'Hết thời gian giữ chỗ';

  @override
  String get bookingExpiredBody => 'Khung giờ đã được trả lại. Chọn lại nếu sân vẫn còn trống.';

  @override
  String get bookingPickAgain => 'Chọn lại khung giờ';

  @override
  String get bookingCancelHold => 'Huỷ giữ chỗ';

  @override
  String get bookingCreateSessionHere => 'Tạo buổi ngay';

  @override
  String get bookingConfirm => 'Xác nhận';

  @override
  String get bookingCancel => 'Huỷ đặt sân';

  @override
  String get bookingStatusHeld => 'Đang giữ';

  @override
  String get bookingStatusConfirmed => 'Đã xác nhận';

  @override
  String get bookingStatusCancelled => 'Đã huỷ';

  @override
  String get bookingStatusExpired => 'Hết hạn';

  @override
  String get bookingSessionTitle => 'Tạo buổi từ sân đã giữ';

  @override
  String bookingSessionHoldLeft(String time) {
    return 'Còn $time để tạo buổi trước khi hết giữ chỗ';
  }

  @override
  String get bookingSessionTitleHint => 'Tên buổi, ví dụ: Cầu tối thứ 3';

  @override
  String get bookingSessionSlots => 'Số chỗ';

  @override
  String get bookingSessionGuests => 'Nhận khách ngoài CLB';

  @override
  String get bookingSessionGuestsHint => 'Khách cần được duyệt trước khi vào buổi.';

  @override
  String get bookingSessionCourtFee => 'Tiền sân';

  @override
  String bookingSessionCourtFeeHint(String amount) {
    return 'Điền sẵn theo đơn đặt sân: $amount';
  }

  @override
  String get bookingSessionSubmit => 'Tạo buổi';

  @override
  String get bookingSessionCreated => 'Đã tạo buổi tại sân đã giữ';

  @override
  String get bookingMineTitle => 'Đơn đặt sân';

  @override
  String get bookingTabUpcoming => 'Sắp tới';

  @override
  String get bookingTabHeld => 'Đang giữ';

  @override
  String get bookingTabPast => 'Đã qua';

  @override
  String get bookingMineEmptyTitle => 'Chưa có đơn nào';

  @override
  String get bookingMineEmptyBody => 'Chọn khung giờ trống ở sân đối tác để giữ chỗ và xác nhận ngay trong app.';

  @override
  String get bookingFindCourt => 'Tìm sân';

  @override
  String get bookingFixedHoldChip => 'Giữ cố định';

  @override
  String bookingHoldUntil(String time) {
    return 'Giữ đến $time';
  }

  @override
  String get bookingSavedTitle => 'Sân đã lưu';

  @override
  String get bookingSavedEmptyTitle => 'Chưa lưu sân nào';

  @override
  String get bookingSavedEmptyBody => 'Bấm biểu tượng dấu trang ở trang chi tiết sân để lưu lại.';

  @override
  String get bookingPartnerChip => 'Đặt trong app';

  @override
  String bookingClubHoldBadge(String club, String courts, String days, String time) {
    return '$club giữ $courts · $days $time.';
  }

  @override
  String get bookingEloMismatch => 'Ngoài Elo của bạn';

  @override
  String get bookingNotPartnerTitle => 'Sân chưa nhận đặt trong app';

  @override
  String get bookingNotPartnerBody => 'Gọi trực tiếp cho sân để đặt';

  @override
  String get bookingReviewAnonymous => 'Người chơi';

  @override
  String get bookingReviewBodyHint => 'Thảm, ánh sáng, chỗ gửi xe… (không bắt buộc)';

  @override
  String get bookingReviewDelete => 'Xoá đánh giá';

  @override
  String get bookingReviewDeleted => 'Đã xoá đánh giá';

  @override
  String get bookingReviewEdit => 'Sửa đánh giá';

  @override
  String get bookingReviewMore => 'Xem thêm';

  @override
  String get bookingReviewNoneInApp => 'Chưa có đánh giá nào trong app.';

  @override
  String get bookingReviewPickStars => 'Chọn số sao trước đã';

  @override
  String get bookingReviewSaved => 'Đã lưu đánh giá';

  @override
  String bookingReviewStarsN(int n) {
    return '$n sao';
  }

  @override
  String get bookingReviewSubmit => 'Gửi đánh giá';

  @override
  String get courtHoldsTitle => 'Giữ sân cố định';

  @override
  String get courtHoldNew => 'Giữ sân mới';

  @override
  String get courtHoldIntro => 'CLB giữ cùng sân, cùng khung giờ mỗi tuần được giảm 10% giá thuê. Lịch được tạo trước 8 tuần và tự gia hạn.';

  @override
  String get courtHoldsEmptyTitle => 'Chưa giữ sân cố định';

  @override
  String get courtHoldsEmptyBody => 'Giữ sân hằng tuần ở sân đối tác để có giá ưu đãi và tạo buổi nhanh hơn.';

  @override
  String get courtHoldsEnded => 'Đã kết thúc';

  @override
  String get courtHoldEndTitle => 'Kết thúc giữ sân?';

  @override
  String courtHoldEndBody(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n lượt sắp tới chưa gắn buổi sẽ được huỷ và trả sân.',
      zero: 'Không còn lượt nào sắp tới.',
    );
    return '$_temp0';
  }

  @override
  String get courtHoldEndYes => 'Kết thúc từ hôm nay';

  @override
  String get courtHoldEndedToast => 'Đã kết thúc giữ sân';

  @override
  String get courtHoldEnd => 'Kết thúc giữ sân';

  @override
  String courtHoldWhen(String day, String time) {
    return 'Mỗi $day · $time';
  }

  @override
  String courtHoldRange(String from, String to) {
    return 'Từ $from đến $to';
  }

  @override
  String get courtHoldPerSession => '/buổi';

  @override
  String courtHoldUpcoming(int n) {
    return '$n lượt đã đặt trước';
  }

  @override
  String courtHoldNext(String date) {
    return 'lượt tới $date';
  }

  @override
  String get courtHoldPickCourt => 'Chọn sân và ít nhất một sân con';

  @override
  String get courtHoldBadTime => 'Giờ kết thúc phải sau giờ bắt đầu';

  @override
  String courtHoldCreatedToast(int created, int skipped) {
    String _temp0 = intl.Intl.pluralLogic(skipped, locale: localeName, other: ', bỏ qua $skipped tuần trùng', zero: '');
    return 'Đã giữ sân: tạo $created lượt$_temp0';
  }

  @override
  String get courtHoldConflictTitle => 'Một số tuần đã có người đặt';

  @override
  String courtHoldConflictBody(int n) {
    return '$n lượt trùng với đơn đã có. Bạn có thể bỏ qua các tuần này và giữ những tuần còn lại.';
  }

  @override
  String get courtHoldSkipConflicts => 'Bỏ qua các tuần trùng';

  @override
  String get courtHoldSubmit => 'Giữ sân';

  @override
  String get courtHoldVenue => 'Sân đối tác';

  @override
  String get courtHoldNoPartner => 'Chưa có sân đối tác nào gần bạn.';

  @override
  String get courtHoldCourts => 'Sân con';

  @override
  String get courtHoldSchedule => 'Lịch hằng tuần';

  @override
  String get courtHoldFrom => 'Từ';

  @override
  String get courtHoldTo => 'Đến';

  @override
  String get courtHoldValidity => 'Thời hạn';

  @override
  String get courtHoldStartDate => 'Ngày bắt đầu';

  @override
  String courtHoldWeeks(int n) {
    return '$n tuần';
  }

  @override
  String get courtHoldRules => 'Tối thiểu 4 tuần. Kết thúc bất cứ lúc nào: các lượt chưa gắn buổi sẽ được trả sân.';

  @override
  String get profileCourtHoldsSubtitle => 'Sân, khung giờ CLB giữ mỗi tuần';

  @override
  String get profileMyBookingsSubtitle => 'Giữ chỗ, sắp tới, đã qua';

  @override
  String get profileSavedVenuesSubtitle => 'Sân bạn đã đánh dấu';

  @override
  String get feedTypeMoment => 'Khoảnh khắc';

  @override
  String get feedTypeAnnouncement => 'Thông báo';

  @override
  String get feedTypeFindPartner => 'Tìm kèo';

  @override
  String get feedTypeQa => 'Hỏi đáp';

  @override
  String get feedHintMoment => 'Ảnh pha cầu đẹp, khoảnh khắc trên sân. Gắn trận để mọi người xem Elo.';

  @override
  String get feedHintAnnouncement => 'Chỉ Chủ nhiệm và Ban chuyên môn đăng được. Có thể ghim lên đầu Bảng tin.';

  @override
  String get feedHintFindPartner => 'Thiếu mấy người, mấy giờ, khoảng Elo nào? Thành viên CLB sẽ thấy ngay.';

  @override
  String get feedHintQa => 'Hỏi về vợt, cước, giày, kỹ thuật.';

  @override
  String get feedPlaceholderMoment => 'Hôm nay trên sân có gì vui?';

  @override
  String get feedPlaceholderAnnouncement => 'Nội dung thông báo cho CLB…';

  @override
  String get feedPlaceholderFindPartner => 'Thiếu mấy người, mấy giờ, khoảng Elo nào?';

  @override
  String get feedPlaceholderQa => 'Bạn muốn hỏi gì?';

  @override
  String get feedReactLike => 'Thích';

  @override
  String get feedReactFire => 'Cháy';

  @override
  String get feedReactShuttle => 'Đỉnh';

  @override
  String get feedReactHaha => 'Haha';

  @override
  String feedTimeMinutes(int n) {
    return '$n phút trước';
  }

  @override
  String feedTimeHours(int n) {
    return '$n giờ trước';
  }

  @override
  String feedTimeYesterday(String time) {
    return 'Hôm qua $time';
  }

  @override
  String get feedEdited => 'đã chỉnh sửa';

  @override
  String get feedHiddenLabel => 'Đã bị ẩn';

  @override
  String feedHiddenReason(String reason) {
    return 'Đã bị ẩn · $reason';
  }

  @override
  String get feedProcessingVideo => 'Đang xử lý video';

  @override
  String get feedProcessingPhotos => 'Đang xử lý ảnh · chỉ bạn thấy bài này';

  @override
  String get feedMediaFailedLabel => 'Ảnh hoặc video chưa đăng được · chỉ bạn thấy bài này';

  @override
  String get feedPublicChip => 'Công khai';

  @override
  String get feedMatchDisputed => 'Kết quả đang khiếu nại';

  @override
  String get feedMatchVoid => 'Trận đã huỷ';

  @override
  String get feedMatchLose => 'THUA';

  @override
  String get feedMatchRanked => 'Xếp hạng';

  @override
  String get feedViewLeaderboardShort => 'Xem BXH ›';

  @override
  String feedMatchKind(String kind, String mode) {
    return '$kind · $mode';
  }

  @override
  String get feedStoriesTitle => 'Story 24h';

  @override
  String get feedLoadMore => 'Xem bài cũ hơn';

  @override
  String get feedSignInTitle => 'Đăng nhập để xem Bảng tin';

  @override
  String get feedSignInBody => 'Bảng tin chỉ dành cho thành viên CLB. Đăng nhập để xem bài, bình luận và thả cảm xúc.';

  @override
  String get feedSignInCta => 'Đăng nhập';

  @override
  String get feedForbiddenTitle => 'Bảng tin chỉ dành cho thành viên';

  @override
  String get feedEmptyAll => 'Bảng tin CLB chưa có bài nào';

  @override
  String get feedMenuTitle => 'Tuỳ chọn bài viết';

  @override
  String get feedMenuEdit => 'Sửa bài';

  @override
  String get feedMenuDelete => 'Xoá bài';

  @override
  String get feedMenuPin => 'Ghim lên đầu Bảng tin';

  @override
  String get feedMenuUnpin => 'Bỏ ghim';

  @override
  String get feedMenuHide => 'Ẩn bài vi phạm';

  @override
  String get feedMenuUnhide => 'Hiện lại bài';

  @override
  String get feedMenuReport => 'Báo cáo';

  @override
  String get feedPinnedToast => 'Đã ghim bài lên đầu Bảng tin';

  @override
  String get feedUnpinnedToast => 'Đã bỏ ghim';

  @override
  String get feedDeletedToast => 'Đã xoá bài';

  @override
  String get feedHiddenToast => 'Đã ẩn bài. Tác giả sẽ nhận thông báo.';

  @override
  String get feedUnhiddenToast => 'Đã hiện lại bài';

  @override
  String get feedEditedToast => 'Đã lưu thay đổi';

  @override
  String get feedReportedToast => 'Đã gửi báo cáo. Cảm ơn bạn!';

  @override
  String get feedDeleteTitle => 'Xoá bài này?';

  @override
  String get feedDeleteBody => 'Bình luận và cảm xúc của bài cũng ẩn theo. Không hoàn tác được.';

  @override
  String get feedEditTitle => 'Sửa bài viết';

  @override
  String get feedEditNote => 'Chỉ sửa được nội dung. Muốn đổi ảnh, hãy xoá bài và đăng lại.';

  @override
  String get feedHideTitle => 'Ẩn bài vi phạm';

  @override
  String get feedHideSubtitle => 'Tác giả sẽ nhận thông báo kèm lý do.';

  @override
  String get feedHideSubmit => 'Ẩn bài';

  @override
  String get feedHideCommentTitle => 'Ẩn bình luận vi phạm';

  @override
  String get feedReasonSpam => 'Spam / quảng cáo';

  @override
  String get feedReasonHarassment => 'Quấy rối, xúc phạm';

  @override
  String get feedReasonSensitive => 'Nội dung nhạy cảm';

  @override
  String get feedReasonViolence => 'Bạo lực';

  @override
  String get feedReasonMisinformation => 'Thông tin sai';

  @override
  String get feedReasonOther => 'Khác';

  @override
  String get feedReasonAuto => 'Hệ thống tự phát hiện';

  @override
  String get feedReportTitle => 'Báo cáo bài viết';

  @override
  String get feedReportCommentTitle => 'Báo cáo bình luận';

  @override
  String get feedReportSubtitle => 'Tác giả không biết ai đã báo cáo.';

  @override
  String get feedReportNoteHint => 'Ghi chú thêm (không bắt buộc)';

  @override
  String get feedReportSubmit => 'Gửi báo cáo';

  @override
  String get feedErrPostEmpty => 'Viết vài dòng hoặc thêm ảnh trước khi đăng nhé';

  @override
  String get feedErrBodyTooLong => 'Nội dung tối đa 1.000 ký tự';

  @override
  String get feedErrMediaTooMany => 'Tối đa 10 ảnh mỗi bài';

  @override
  String get feedErrMediaMixed => 'Mỗi bài chỉ có ảnh hoặc 1 video, không trộn hai loại';

  @override
  String get feedErrTypeForbidden => 'Chỉ Chủ nhiệm và Ban chuyên môn đăng được Thông báo';

  @override
  String get feedErrMatchTag => 'Chỉ gắn được trận đã xác nhận mà bạn tham gia';

  @override
  String get feedErrTagInvalid => 'Chỉ gắn được tối đa 10 thành viên cùng CLB';

  @override
  String get feedErrContentBlocked => 'Nội dung vi phạm quy tắc cộng đồng. Hãy sửa lại rồi đăng.';

  @override
  String get feedErrRateLimited => 'Bạn thao tác hơi nhanh. Thử lại sau ít phút.';

  @override
  String get feedErrMediaNotReady => 'Ảnh chưa xử lý xong, thử lại sau giây lát';

  @override
  String get feedErrMediaFailed => 'Có ảnh không xử lý được. Hãy bỏ ảnh đó rồi đăng lại.';

  @override
  String get feedErrMediaTooLarge => 'Ảnh tối đa 10 MB';

  @override
  String get feedErrMediaType => 'Chỉ nhận ảnh JPEG, PNG, HEIC hoặc WebP';

  @override
  String get feedErrUploadExpired => 'Liên kết tải lên đã hết hạn, hãy thử lại';

  @override
  String get feedErrPinLimit => 'Đã có 3 bài ghim. Bỏ ghim bài cũ nhất trước nhé.';

  @override
  String get feedErrPostHidden => 'Bài đang bị ẩn nên không ghim được';

  @override
  String get feedErrReportDuplicate => 'Bạn đã báo cáo nội dung này rồi';

  @override
  String get feedErrReportSelf => 'Không thể báo cáo nội dung của chính bạn';

  @override
  String get feedErrCommentsDisabled => 'Bài này đã tắt bình luận';

  @override
  String get feedErrCommentInvalid => 'Bình luận từ 1 đến 500 ký tự';

  @override
  String get feedErrRestricted => 'Bạn đang bị hạn chế đăng bài và bình luận do còn nợ quỹ CLB';

  @override
  String get feedErrForbidden => 'Chỉ thành viên CLB xem được Bảng tin này';

  @override
  String get feedErrNotFound => 'Bài viết không còn nữa';

  @override
  String get feedErrReasonRequired => 'Chọn lý do trước nhé';

  @override
  String get feedErrPermission => 'Bạn không có quyền làm việc này';

  @override
  String feedPhotoCount(int n, int max) {
    return '$n/$max ảnh';
  }

  @override
  String get feedPickPhotos => 'Chọn ảnh';

  @override
  String get feedVideoSoon => 'Video · Sắp có';

  @override
  String get feedVideoComingSoonToast => 'Đăng video sẽ có ở bản cập nhật tới';

  @override
  String get feedAddPhotosTitle => 'Thêm ảnh trên sân';

  @override
  String get feedPhotoLimits => 'JPEG, PNG, HEIC, WebP · tối đa 10 ảnh, mỗi ảnh 10 MB';

  @override
  String feedPhotoTooBig(String name) {
    return '$name lớn hơn 10 MB nên không thêm được';
  }

  @override
  String feedPhotoBadType(String name) {
    return '$name không phải ảnh JPEG, PNG, HEIC hoặc WebP';
  }

  @override
  String get feedPhotoMaxReached => 'Tối đa 10 ảnh mỗi bài';

  @override
  String feedPhotoUploading(int done, int total) {
    return 'Đang tải $done/$total ảnh…';
  }

  @override
  String get feedPhotoRemove => 'Bỏ ảnh';

  @override
  String get feedPhotoAdd => 'Thêm ảnh';

  @override
  String get feedPhotoFailed => 'Lỗi · chạm để thử lại';

  @override
  String get feedWaitUploads => 'Chờ ảnh tải xong';

  @override
  String get feedPosting => 'Đang đăng…';

  @override
  String get feedCommentDeleted => 'Bình luận đã bị xoá';

  @override
  String get feedCommentHidden => 'Bình luận đã bị ẩn';

  @override
  String get feedCommentEdited => 'đã sửa';

  @override
  String feedMoreReplies(int n) {
    return 'Xem thêm $n trả lời';
  }

  @override
  String get feedNoComments => 'Chưa có bình luận. Hãy là người đầu tiên!';

  @override
  String get feedCommentsOff => 'Bài này đã tắt bình luận';

  @override
  String get feedCommentMenuTitle => 'Tuỳ chọn bình luận';

  @override
  String get feedCommentEdit => 'Sửa bình luận';

  @override
  String get feedCommentDelete => 'Xoá bình luận';

  @override
  String get feedCommentHide => 'Ẩn bình luận';

  @override
  String get feedCommentDeletedToast => 'Đã xoá bình luận';

  @override
  String get feedCommentHiddenToast => 'Đã ẩn bình luận';

  @override
  String get feedCommentEditTitle => 'Sửa bình luận';

  @override
  String get feedLoadMoreComments => 'Xem thêm bình luận';

  @override
  String get feedReportsTitle => 'Báo cáo nội dung';

  @override
  String get feedReportsEmptyTitle => 'Không có báo cáo nào';

  @override
  String get feedReportsEmptyBody => 'Khi thành viên báo cáo bài hoặc bình luận, bạn sẽ xử lý ở đây.';

  @override
  String get feedReportsKeep => 'Giữ nguyên';

  @override
  String get feedReportsHide => 'Ẩn';

  @override
  String feedReportsCount(int n) {
    return '$n người báo cáo';
  }

  @override
  String get feedReportsAutoHidden => 'Đã tự ẩn tạm';

  @override
  String get feedReportsResolvedToast => 'Đã xử lý báo cáo';

  @override
  String get feedReportsEntry => 'Báo cáo chờ xử lý';

  @override
  String get feedReportTargetPost => 'Bài viết';

  @override
  String get feedReportTargetComment => 'Bình luận';

  @override
  String get feedReportTargetUser => 'Người dùng';

  @override
  String get feedReportOpenPost => 'Xem bài';

  @override
  String get feedNoMatches => 'Bạn chưa có trận đã xác nhận nào để gắn';

  @override
  String get feedTagMax => 'Gắn tối đa 10 người';

  @override
  String get feedNoVenues => 'Chưa tìm thấy sân nào';

  @override
  String get feedHashtagSuggestions => '#PhaCauCuaNgay,#GiaoLuu,#KeoToiNay';

  @override
  String get feedDraftRestored => 'Đã mở lại bản nháp';

  @override
  String feedSessionSlots(String taken, int total) {
    return '$taken/$total';
  }

  @override
  String feedReactionsA11y(int n) {
    return '$n lượt thích';
  }

  @override
  String feedPostedToast(String club) {
    return 'Đã đăng lên Bảng tin $club';
  }

  @override
  String get feedPostedProcessingToast => 'Đã đăng · ảnh đang xử lý, chỉ bạn thấy bài cho tới khi xong';

  @override
  String get clubOverviewNoPinned => 'CLB chưa ghim thông báo nào. Bài ghim trên Bảng tin sẽ hiện ở đây.';

  @override
  String get postCommentSend => 'Gửi bình luận';

  @override
  String get feedReportsTabOpen => 'Chờ xử lý';

  @override
  String get feedReportsTabAll => 'Tất cả';

  @override
  String get feedReportStatusOpen => 'Chờ xử lý';

  @override
  String get feedReportStatusReviewed => 'Đã xem';

  @override
  String get feedReportStatusActioned => 'Đã ẩn';

  @override
  String get feedReportStatusDismissed => 'Giữ nguyên';
}
