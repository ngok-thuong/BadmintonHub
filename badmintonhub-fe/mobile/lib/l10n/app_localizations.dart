import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('vi')];

  /// No description provided for @commonCancel.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ'**
  String get commonCancel;

  /// No description provided for @commonClose.
  ///
  /// In vi, this message translates to:
  /// **'Đóng'**
  String get commonClose;

  /// No description provided for @commonSave.
  ///
  /// In vi, this message translates to:
  /// **'Lưu'**
  String get commonSave;

  /// No description provided for @commonContinue.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục'**
  String get commonContinue;

  /// No description provided for @commonConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận'**
  String get commonConfirm;

  /// No description provided for @commonBack.
  ///
  /// In vi, this message translates to:
  /// **'Quay lại'**
  String get commonBack;

  /// No description provided for @commonRetry.
  ///
  /// In vi, this message translates to:
  /// **'Thử lại'**
  String get commonRetry;

  /// No description provided for @commonDone.
  ///
  /// In vi, this message translates to:
  /// **'Xong'**
  String get commonDone;

  /// No description provided for @commonSkip.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ qua'**
  String get commonSkip;

  /// No description provided for @commonDelete.
  ///
  /// In vi, this message translates to:
  /// **'Xoá'**
  String get commonDelete;

  /// No description provided for @commonAdd.
  ///
  /// In vi, this message translates to:
  /// **'Thêm'**
  String get commonAdd;

  /// No description provided for @commonMore.
  ///
  /// In vi, this message translates to:
  /// **'Thêm'**
  String get commonMore;

  /// No description provided for @commonShare.
  ///
  /// In vi, this message translates to:
  /// **'Chia sẻ'**
  String get commonShare;

  /// No description provided for @commonAll.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả'**
  String get commonAll;

  /// No description provided for @commonApprove.
  ///
  /// In vi, this message translates to:
  /// **'Duyệt'**
  String get commonApprove;

  /// No description provided for @commonReject.
  ///
  /// In vi, this message translates to:
  /// **'Từ chối'**
  String get commonReject;

  /// No description provided for @commonApply.
  ///
  /// In vi, this message translates to:
  /// **'Áp dụng'**
  String get commonApply;

  /// No description provided for @commonSearch.
  ///
  /// In vi, this message translates to:
  /// **'Tìm kiếm'**
  String get commonSearch;

  /// No description provided for @commonCopy.
  ///
  /// In vi, this message translates to:
  /// **'Sao chép'**
  String get commonCopy;

  /// No description provided for @commonToday.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay'**
  String get commonToday;

  /// No description provided for @commonOptions.
  ///
  /// In vi, this message translates to:
  /// **'Tuỳ chọn'**
  String get commonOptions;

  /// No description provided for @commonOther.
  ///
  /// In vi, this message translates to:
  /// **'Khác'**
  String get commonOther;

  /// No description provided for @commonOpen.
  ///
  /// In vi, this message translates to:
  /// **'Mở'**
  String get commonOpen;

  /// No description provided for @commonNotifications.
  ///
  /// In vi, this message translates to:
  /// **'Thông báo'**
  String get commonNotifications;

  /// No description provided for @commonMembers.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên'**
  String get commonMembers;

  /// No description provided for @commonPendingApproval.
  ///
  /// In vi, this message translates to:
  /// **'Chờ duyệt'**
  String get commonPendingApproval;

  /// No description provided for @commonFeature.
  ///
  /// In vi, this message translates to:
  /// **'Tính năng'**
  String get commonFeature;

  /// No description provided for @commonComingSoon.
  ///
  /// In vi, this message translates to:
  /// **'{feature} sẽ có ở bản sau'**
  String commonComingSoon(String feature);

  /// No description provided for @navHome.
  ///
  /// In vi, this message translates to:
  /// **'Trang chủ'**
  String get navHome;

  /// No description provided for @navSchedule.
  ///
  /// In vi, this message translates to:
  /// **'Lịch đấu'**
  String get navSchedule;

  /// No description provided for @navExplore.
  ///
  /// In vi, this message translates to:
  /// **'Khám phá'**
  String get navExplore;

  /// No description provided for @navClub.
  ///
  /// In vi, this message translates to:
  /// **'CLB'**
  String get navClub;

  /// No description provided for @navProfile.
  ///
  /// In vi, this message translates to:
  /// **'Cá nhân'**
  String get navProfile;

  /// No description provided for @clubTabOverview.
  ///
  /// In vi, this message translates to:
  /// **'Tổng quan'**
  String get clubTabOverview;

  /// No description provided for @clubTabFeed.
  ///
  /// In vi, this message translates to:
  /// **'Bảng tin'**
  String get clubTabFeed;

  /// No description provided for @clubTabFund.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ'**
  String get clubTabFund;

  /// No description provided for @clubTabRanking.
  ///
  /// In vi, this message translates to:
  /// **'Xếp hạng'**
  String get clubTabRanking;

  /// No description provided for @clubTabMembers.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên'**
  String get clubTabMembers;

  /// No description provided for @authOr.
  ///
  /// In vi, this message translates to:
  /// **'hoặc'**
  String get authOr;

  /// No description provided for @authLoginSuccess.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập thành công'**
  String get authLoginSuccess;

  /// No description provided for @loginWelcomeBack.
  ///
  /// In vi, this message translates to:
  /// **'Chào mừng trở lại'**
  String get loginWelcomeBack;

  /// No description provided for @loginSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập để vào sân cùng CLB của bạn'**
  String get loginSubtitle;

  /// No description provided for @loginPhoneLabel.
  ///
  /// In vi, this message translates to:
  /// **'SỐ ĐIỆN THOẠI DI ĐỘNG'**
  String get loginPhoneLabel;

  /// No description provided for @loginPhoneSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Số điện thoại'**
  String get loginPhoneSemantics;

  /// No description provided for @loginPhoneHelper.
  ///
  /// In vi, this message translates to:
  /// **'Nhập 9 số sau +84, bỏ số 0 ở đầu'**
  String get loginPhoneHelper;

  /// No description provided for @loginGetOtp.
  ///
  /// In vi, this message translates to:
  /// **'Nhận mã OTP'**
  String get loginGetOtp;

  /// No description provided for @loginTermsPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Bằng việc tiếp tục, bạn đồng ý với '**
  String get loginTermsPrefix;

  /// No description provided for @loginTerms.
  ///
  /// In vi, this message translates to:
  /// **'Điều khoản sử dụng'**
  String get loginTerms;

  /// No description provided for @loginTermsAnd.
  ///
  /// In vi, this message translates to:
  /// **' và '**
  String get loginTermsAnd;

  /// No description provided for @loginPrivacy.
  ///
  /// In vi, this message translates to:
  /// **'Chính sách quyền riêng tư'**
  String get loginPrivacy;

  /// No description provided for @loginTermsSuffix.
  ///
  /// In vi, this message translates to:
  /// **' của SmashClub.'**
  String get loginTermsSuffix;

  /// No description provided for @loginHeroTagline.
  ///
  /// In vi, this message translates to:
  /// **'Lên kèo, ghép cặp, ghi điểm, quản lý quỹ CLB'**
  String get loginHeroTagline;

  /// No description provided for @otpClipboardNoCode.
  ///
  /// In vi, this message translates to:
  /// **'Bộ nhớ tạm không có mã 6 số'**
  String get otpClipboardNoCode;

  /// No description provided for @otpClipboardError.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được bộ nhớ tạm, hãy dán vào ô mã'**
  String get otpClipboardError;

  /// No description provided for @otpCodeChip.
  ///
  /// In vi, this message translates to:
  /// **'Mã gồm 6 số'**
  String get otpCodeChip;

  /// No description provided for @otpHeading.
  ///
  /// In vi, this message translates to:
  /// **'Nhập mã xác thực'**
  String get otpHeading;

  /// No description provided for @otpSentTo.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi tới '**
  String get otpSentTo;

  /// No description provided for @otpChangeNumber.
  ///
  /// In vi, this message translates to:
  /// **'Đổi số'**
  String get otpChangeNumber;

  /// No description provided for @otpBoxesSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Mã OTP, đã nhập {count} trên 6 số'**
  String otpBoxesSemantics(int count);

  /// No description provided for @otpCanResendPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Bạn có thể '**
  String get otpCanResendPrefix;

  /// No description provided for @otpCanResendLink.
  ///
  /// In vi, this message translates to:
  /// **'gửi lại mã'**
  String get otpCanResendLink;

  /// No description provided for @otpCanResendSuffix.
  ///
  /// In vi, this message translates to:
  /// **' ngay'**
  String get otpCanResendSuffix;

  /// No description provided for @otpResendIn.
  ///
  /// In vi, this message translates to:
  /// **'Gửi lại mã sau '**
  String get otpResendIn;

  /// No description provided for @otpResend.
  ///
  /// In vi, this message translates to:
  /// **'Gửi lại'**
  String get otpResend;

  /// No description provided for @otpResentSms.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi lại mã qua SMS'**
  String get otpResentSms;

  /// No description provided for @otpSentZalo.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi mã qua Zalo OTP'**
  String get otpSentZalo;

  /// No description provided for @otpDemoTooltip.
  ///
  /// In vi, this message translates to:
  /// **'Bấm để điền nhanh'**
  String get otpDemoTooltip;

  /// No description provided for @otpDemoPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Demo: mã '**
  String get otpDemoPrefix;

  /// No description provided for @otpSecurityTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bảo mật tài khoản SmashClub'**
  String get otpSecurityTitle;

  /// No description provided for @otpSecurityBody.
  ///
  /// In vi, this message translates to:
  /// **'Mã có hiệu lực trong 5 phút. Không chia sẻ mã cho bất kỳ ai, kể cả Ban quản trị CLB.'**
  String get otpSecurityBody;

  /// No description provided for @otpKicker.
  ///
  /// In vi, this message translates to:
  /// **'Bước 1/3 · Xác thực'**
  String get otpKicker;

  /// No description provided for @otpTitle.
  ///
  /// In vi, this message translates to:
  /// **'Nhập mã OTP'**
  String get otpTitle;

  /// No description provided for @otpResendZalo.
  ///
  /// In vi, this message translates to:
  /// **'Gửi lại qua Zalo'**
  String get otpResendZalo;

  /// No description provided for @otpPasteCode.
  ///
  /// In vi, this message translates to:
  /// **'Dán mã'**
  String get otpPasteCode;

  /// No description provided for @otpPasteKeyHint.
  ///
  /// In vi, this message translates to:
  /// **'DÁN'**
  String get otpPasteKeyHint;

  /// No description provided for @otpVerified.
  ///
  /// In vi, this message translates to:
  /// **'Đã xác thực'**
  String get otpVerified;

  /// No description provided for @otpVerifiedNext.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục bước 2/3 · Hồ sơ chơi cầu'**
  String get otpVerifiedNext;

  /// No description provided for @onboardingStepOf.
  ///
  /// In vi, this message translates to:
  /// **'Bước {step} trên {total}'**
  String onboardingStepOf(int step, int total);

  /// No description provided for @onboardingContinueWith.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục với {provider}'**
  String onboardingContinueWith(String provider);

  /// No description provided for @joinClubOnboardingInvalidCode.
  ///
  /// In vi, this message translates to:
  /// **'Mã chỉ gồm chữ in hoa và số, không có O, I, 0, 1'**
  String get joinClubOnboardingInvalidCode;

  /// No description provided for @joinClubOnboardingLastStep.
  ///
  /// In vi, this message translates to:
  /// **'Bước cuối cùng'**
  String get joinClubOnboardingLastStep;

  /// No description provided for @joinClubOnboardingHeading.
  ///
  /// In vi, this message translates to:
  /// **'Tham gia một CLB'**
  String get joinClubOnboardingHeading;

  /// No description provided for @joinClubOnboardingIntro.
  ///
  /// In vi, this message translates to:
  /// **'Chơi cùng nhóm cố định để được ghép cặp, chia tiền sân minh bạch và leo bảng Elo.'**
  String get joinClubOnboardingIntro;

  /// No description provided for @joinClubOnboardingScanTitle.
  ///
  /// In vi, this message translates to:
  /// **'Quét QR / nhập mã mời'**
  String get joinClubOnboardingScanTitle;

  /// No description provided for @joinClubOnboardingScanBody.
  ///
  /// In vi, this message translates to:
  /// **'Nhận mã 6 ký tự từ Chủ nhiệm hoặc quét mã dán tại sân'**
  String get joinClubOnboardingScanBody;

  /// No description provided for @joinClubOnboardingExamplePrefix.
  ///
  /// In vi, this message translates to:
  /// **'Ví dụ: '**
  String get joinClubOnboardingExamplePrefix;

  /// No description provided for @joinClubOnboardingExampleSuffix.
  ///
  /// In vi, this message translates to:
  /// **' · tự mở trang CLB khi đủ 6 ký tự'**
  String get joinClubOnboardingExampleSuffix;

  /// No description provided for @joinClubOnboardingOpenCamera.
  ///
  /// In vi, this message translates to:
  /// **'Mở camera quét QR'**
  String get joinClubOnboardingOpenCamera;

  /// No description provided for @joinClubOnboardingSuggested.
  ///
  /// In vi, this message translates to:
  /// **'Gợi ý CLB cho bạn'**
  String get joinClubOnboardingSuggested;

  /// No description provided for @joinClubOnboardingSuggestedSub.
  ///
  /// In vi, this message translates to:
  /// **'TP.HCM · CLB đang mở cửa đón thành viên'**
  String get joinClubOnboardingSuggestedSub;

  /// No description provided for @joinClubOnboardingCreateTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tạo CLB mới'**
  String get joinClubOnboardingCreateTitle;

  /// No description provided for @joinClubOnboardingCreateBody.
  ///
  /// In vi, this message translates to:
  /// **'Làm Chủ nhiệm, tự xếp lịch sân và mời bạn bè'**
  String get joinClubOnboardingCreateBody;

  /// No description provided for @joinClubOnboardingKicker.
  ///
  /// In vi, this message translates to:
  /// **'Bước 3/3 · Gia nhập CLB'**
  String get joinClubOnboardingKicker;

  /// No description provided for @joinClubOnboardingTitle.
  ///
  /// In vi, this message translates to:
  /// **'Vào sân cùng CLB'**
  String get joinClubOnboardingTitle;

  /// No description provided for @joinClubOnboardingFinish.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tất & vào Trang chủ'**
  String get joinClubOnboardingFinish;

  /// No description provided for @joinClubOnboardingFinishToast.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tất! Chào mừng bạn đến SmashClub'**
  String get joinClubOnboardingFinishToast;

  /// No description provided for @joinClubOnboardingLaterToast.
  ///
  /// In vi, this message translates to:
  /// **'Bạn có thể tham gia CLB sau ở tab CLB'**
  String get joinClubOnboardingLaterToast;

  /// No description provided for @joinClubOnboardingLater.
  ///
  /// In vi, this message translates to:
  /// **'Để sau, xem Trang chủ trước'**
  String get joinClubOnboardingLater;

  /// No description provided for @joinClubOnboardingOpenBadge.
  ///
  /// In vi, this message translates to:
  /// **'MỞ'**
  String get joinClubOnboardingOpenBadge;

  /// No description provided for @profileSetupHeading.
  ///
  /// In vi, this message translates to:
  /// **'Bạn chơi cầu thế nào?'**
  String get profileSetupHeading;

  /// No description provided for @profileSetupIntro.
  ///
  /// In vi, this message translates to:
  /// **'Giúp SmashClub ghép cặp cân sức và gợi ý kèo, sân hợp với bạn.'**
  String get profileSetupIntro;

  /// No description provided for @profileSetupLevelTitle.
  ///
  /// In vi, this message translates to:
  /// **'Trình độ tự đánh giá '**
  String get profileSetupLevelTitle;

  /// No description provided for @profileSetupPickOne.
  ///
  /// In vi, this message translates to:
  /// **'CHỌN 1 MỨC'**
  String get profileSetupPickOne;

  /// No description provided for @profileSetupStartElo.
  ///
  /// In vi, this message translates to:
  /// **'Elo khởi điểm'**
  String get profileSetupStartElo;

  /// No description provided for @profileSetupEloAdjustPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Tự điều chỉnh sau '**
  String get profileSetupEloAdjustPrefix;

  /// No description provided for @profileSetupEloAdjustMatches.
  ///
  /// In vi, this message translates to:
  /// **'5 trận xếp hạng'**
  String get profileSetupEloAdjustMatches;

  /// No description provided for @profileSetupEloAdjustSuffix.
  ///
  /// In vi, this message translates to:
  /// **' đầu tiên'**
  String get profileSetupEloAdjustSuffix;

  /// No description provided for @profileSetupFormats.
  ///
  /// In vi, this message translates to:
  /// **'Nội dung thi đấu'**
  String get profileSetupFormats;

  /// No description provided for @profileSetupMultiSelect.
  ///
  /// In vi, this message translates to:
  /// **'Chọn nhiều'**
  String get profileSetupMultiSelect;

  /// No description provided for @profileSetupHand.
  ///
  /// In vi, this message translates to:
  /// **'Tay thuận'**
  String get profileSetupHand;

  /// No description provided for @profileSetupHandHint.
  ///
  /// In vi, this message translates to:
  /// **'Giúp xếp cặp đôi'**
  String get profileSetupHandHint;

  /// No description provided for @profileSetupHandRight.
  ///
  /// In vi, this message translates to:
  /// **'Tay phải'**
  String get profileSetupHandRight;

  /// No description provided for @profileSetupHandLeft.
  ///
  /// In vi, this message translates to:
  /// **'Tay trái'**
  String get profileSetupHandLeft;

  /// No description provided for @profileSetupAreas.
  ///
  /// In vi, this message translates to:
  /// **'Khu vực hay chơi'**
  String get profileSetupAreas;

  /// No description provided for @profileSetupOtherArea.
  ///
  /// In vi, this message translates to:
  /// **'Khu vực khác'**
  String get profileSetupOtherArea;

  /// No description provided for @profileSetupDistrictList.
  ///
  /// In vi, this message translates to:
  /// **'Danh sách quận/huyện'**
  String get profileSetupDistrictList;

  /// No description provided for @profileSetupSlots.
  ///
  /// In vi, this message translates to:
  /// **'Khung giờ rảnh'**
  String get profileSetupSlots;

  /// No description provided for @profileSetupSlotsHint.
  ///
  /// In vi, this message translates to:
  /// **'Gợi ý kèo đúng giờ'**
  String get profileSetupSlotsHint;

  /// No description provided for @profileSetupKicker.
  ///
  /// In vi, this message translates to:
  /// **'Bước 2/3 · Hồ sơ'**
  String get profileSetupKicker;

  /// No description provided for @profileSetupTitle.
  ///
  /// In vi, this message translates to:
  /// **'Hồ sơ chơi cầu'**
  String get profileSetupTitle;

  /// No description provided for @splashYourElo.
  ///
  /// In vi, this message translates to:
  /// **'Elo của bạn'**
  String get splashYourElo;

  /// No description provided for @splashCheckedIn.
  ///
  /// In vi, this message translates to:
  /// **'{registered}/{capacity} đã vào sân'**
  String splashCheckedIn(int registered, int capacity);

  /// No description provided for @splashTonightAt.
  ///
  /// In vi, this message translates to:
  /// **'Tối nay · {time}'**
  String splashTonightAt(String time);

  /// No description provided for @splashDragHint.
  ///
  /// In vi, this message translates to:
  /// **'Kéo để xoay · chạm đúp để smash'**
  String get splashDragHint;

  /// No description provided for @splashTagline.
  ///
  /// In vi, this message translates to:
  /// **'Lên kèo, ghép cặp, ghi điểm và quản lý quỹ CLB, gói gọn trong một app.'**
  String get splashTagline;

  /// No description provided for @splashStart.
  ///
  /// In vi, this message translates to:
  /// **'Bắt đầu'**
  String get splashStart;

  /// No description provided for @billingUnitYear.
  ///
  /// In vi, this message translates to:
  /// **'năm'**
  String get billingUnitYear;

  /// No description provided for @billingUnitMonth.
  ///
  /// In vi, this message translates to:
  /// **'tháng'**
  String get billingUnitMonth;

  /// No description provided for @paywallLegalPro.
  ///
  /// In vi, this message translates to:
  /// **'Sau đó {price}/{unit}, thanh toán qua Google Play. Huỷ bất cứ lúc nào.'**
  String paywallLegalPro(String price, String unit);

  /// No description provided for @paywallLegalFree.
  ///
  /// In vi, this message translates to:
  /// **'Gói Miễn phí giới hạn {limit} thành viên.'**
  String paywallLegalFree(int limit);

  /// No description provided for @paywallStayFreeToast.
  ///
  /// In vi, this message translates to:
  /// **'CLB vẫn ở gói Miễn phí (tối đa {limit} thành viên)'**
  String paywallStayFreeToast(int limit);

  /// No description provided for @paywallActivatedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã kích hoạt CLB Pro · dùng thử {days} ngày'**
  String paywallActivatedToast(int days);

  /// No description provided for @paywallCycleMonth.
  ///
  /// In vi, this message translates to:
  /// **'Theo tháng'**
  String get paywallCycleMonth;

  /// No description provided for @paywallCycleYear.
  ///
  /// In vi, this message translates to:
  /// **'Theo năm'**
  String get paywallCycleYear;

  /// No description provided for @paywallYearDiscount.
  ///
  /// In vi, this message translates to:
  /// **'-2 tháng'**
  String get paywallYearDiscount;

  /// No description provided for @paywallTitle.
  ///
  /// In vi, this message translates to:
  /// **'Nâng cấp CLB'**
  String get paywallTitle;

  /// No description provided for @paywallCtaTrial.
  ///
  /// In vi, this message translates to:
  /// **'Dùng thử miễn phí {days} ngày'**
  String paywallCtaTrial(int days);

  /// No description provided for @paywallCtaFree.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục với gói Miễn phí'**
  String get paywallCtaFree;

  /// No description provided for @paywallRestoreNone.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy giao dịch trước đây trên tài khoản Google Play này'**
  String get paywallRestoreNone;

  /// No description provided for @paywallRestore.
  ///
  /// In vi, this message translates to:
  /// **'Khôi phục giao dịch'**
  String get paywallRestore;

  /// No description provided for @paywallHeroTitle.
  ///
  /// In vi, this message translates to:
  /// **'Quản lý CLB chuyên nghiệp hơn với '**
  String get paywallHeroTitle;

  /// No description provided for @paywallHeroMembersOnly.
  ///
  /// In vi, this message translates to:
  /// **'{members} thành viên · chỉ '**
  String paywallHeroMembersOnly(int members);

  /// No description provided for @paywallPerHeadMonth.
  ///
  /// In vi, this message translates to:
  /// **'/người/tháng'**
  String get paywallPerHeadMonth;

  /// No description provided for @paywallFreeCurrent.
  ///
  /// In vi, this message translates to:
  /// **'Gói Miễn phí đang dùng'**
  String get paywallFreeCurrent;

  /// No description provided for @paywallMemberLimitSuffix.
  ///
  /// In vi, this message translates to:
  /// **'/{limit} thành viên'**
  String paywallMemberLimitSuffix(int limit);

  /// No description provided for @paywallOverLimit.
  ///
  /// In vi, this message translates to:
  /// **'Đã vượt mức {over} người: thành viên mới không thể vào CLB cho tới khi nâng cấp.'**
  String paywallOverLimit(int over);

  /// No description provided for @paywallRecommended.
  ///
  /// In vi, this message translates to:
  /// **'Khuyên dùng'**
  String get paywallRecommended;

  /// No description provided for @paywallProPlan.
  ///
  /// In vi, this message translates to:
  /// **'Gói CLB Pro'**
  String get paywallProPlan;

  /// No description provided for @paywallProTrial.
  ///
  /// In vi, this message translates to:
  /// **'Dùng thử {days} ngày miễn phí'**
  String paywallProTrial(int days);

  /// No description provided for @paywallPriceYearSub.
  ///
  /// In vi, this message translates to:
  /// **'/năm · ~{perMonth}/tháng'**
  String paywallPriceYearSub(String perMonth);

  /// No description provided for @paywallPriceMonthSub.
  ///
  /// In vi, this message translates to:
  /// **'/tháng · trả theo tháng'**
  String get paywallPriceMonthSub;

  /// No description provided for @paywallProFeatureMembers.
  ///
  /// In vi, this message translates to:
  /// **'Không giới hạn thành viên'**
  String get paywallProFeatureMembers;

  /// No description provided for @paywallProFeatureFund.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ & VietQR tự đối soát, duyệt chi nhiều cấp'**
  String get paywallProFeatureFund;

  /// No description provided for @paywallProFeatureTournament.
  ///
  /// In vi, this message translates to:
  /// **'Giải nội bộ, nhật ký kiểm toán, xuất Excel/PDF'**
  String get paywallProFeatureTournament;

  /// No description provided for @paywallFreePlan.
  ///
  /// In vi, this message translates to:
  /// **'Miễn phí'**
  String get paywallFreePlan;

  /// No description provided for @paywallInUse.
  ///
  /// In vi, this message translates to:
  /// **'Đang dùng'**
  String get paywallInUse;

  /// No description provided for @paywallFreeDesc.
  ///
  /// In vi, this message translates to:
  /// **'Tối đa {limit} thành viên · lịch, điểm danh, ghi điểm, BXH cơ bản'**
  String paywallFreeDesc(int limit);

  /// No description provided for @paywallForever.
  ///
  /// In vi, this message translates to:
  /// **'mãi mãi'**
  String get paywallForever;

  /// No description provided for @paywallCompareTitle.
  ///
  /// In vi, this message translates to:
  /// **'So sánh chi tiết'**
  String get paywallCompareTitle;

  /// No description provided for @paywallCompareFeature.
  ///
  /// In vi, this message translates to:
  /// **'TÍNH NĂNG'**
  String get paywallCompareFeature;

  /// No description provided for @paywallCompareFree.
  ///
  /// In vi, this message translates to:
  /// **'MIỄN PHÍ'**
  String get paywallCompareFree;

  /// No description provided for @paywallSimulated.
  ///
  /// In vi, this message translates to:
  /// **'Mô phỏng'**
  String get paywallSimulated;

  /// No description provided for @paywallSheetProduct.
  ///
  /// In vi, this message translates to:
  /// **'SmashClub Pro · {cycle}'**
  String paywallSheetProduct(String cycle);

  /// No description provided for @paywallSheetYear.
  ///
  /// In vi, this message translates to:
  /// **'Năm'**
  String get paywallSheetYear;

  /// No description provided for @paywallSheetMonth.
  ///
  /// In vi, this message translates to:
  /// **'Tháng'**
  String get paywallSheetMonth;

  /// No description provided for @paywallSheetTrial.
  ///
  /// In vi, this message translates to:
  /// **'Dùng thử miễn phí'**
  String get paywallSheetTrial;

  /// No description provided for @paywallSheetTrialValue.
  ///
  /// In vi, this message translates to:
  /// **'{days} ngày · từ hôm nay'**
  String paywallSheetTrialValue(int days);

  /// No description provided for @paywallSheetThen.
  ///
  /// In vi, this message translates to:
  /// **'Sau đó'**
  String get paywallSheetThen;

  /// No description provided for @paywallSheetThenValue.
  ///
  /// In vi, this message translates to:
  /// **'{price}/{unit} từ {date}'**
  String paywallSheetThenValue(String price, String unit, String date);

  /// No description provided for @paywallSheetPayment.
  ///
  /// In vi, this message translates to:
  /// **'Thanh toán'**
  String get paywallSheetPayment;

  /// No description provided for @paywallSheetPlayBalance.
  ///
  /// In vi, this message translates to:
  /// **'Số dư Google Play'**
  String get paywallSheetPlayBalance;

  /// No description provided for @paywallSheetDisclaimer.
  ///
  /// In vi, this message translates to:
  /// **'Bạn sẽ không bị tính phí nếu huỷ trước {date}. Quản lý trong Google Play › Thanh toán và gói thuê bao. Đây là màn mô phỏng trong prototype.'**
  String paywallSheetDisclaimer(String date);

  /// No description provided for @paywallSheetProcessing.
  ///
  /// In vi, this message translates to:
  /// **'Đang xử lý…'**
  String get paywallSheetProcessing;

  /// No description provided for @paywallSheetSubscribe.
  ///
  /// In vi, this message translates to:
  /// **'Đăng ký'**
  String get paywallSheetSubscribe;

  /// No description provided for @loginPhoneInvalid.
  ///
  /// In vi, this message translates to:
  /// **'Số điện thoại không hợp lệ. Vui lòng nhập số di động Việt Nam.'**
  String get loginPhoneInvalid;

  /// No description provided for @authLinkVerifyToast.
  ///
  /// In vi, this message translates to:
  /// **'Xác thực {phone} để liên kết tài khoản'**
  String authLinkVerifyToast(String phone);

  /// No description provided for @otpLinkHint.
  ///
  /// In vi, this message translates to:
  /// **'Email này đã thuộc tài khoản dùng số điện thoại trên. Nhập mã để liên kết và đăng nhập.'**
  String get otpLinkHint;

  /// No description provided for @otpRequestNewCode.
  ///
  /// In vi, this message translates to:
  /// **'Yêu cầu mã mới'**
  String get otpRequestNewCode;

  /// Server error message followed by the remaining OTP attempts
  ///
  /// In vi, this message translates to:
  /// **'{message} (còn {count} lần)'**
  String otpAttemptsLeft(String message, int count);

  /// No description provided for @profileSetupNameError.
  ///
  /// In vi, this message translates to:
  /// **'Vui lòng nhập họ và tên (2–50 ký tự)'**
  String get profileSetupNameError;

  /// No description provided for @profileSetupFullName.
  ///
  /// In vi, this message translates to:
  /// **'Họ và tên '**
  String get profileSetupFullName;

  /// No description provided for @profileSetupNameHint.
  ///
  /// In vi, this message translates to:
  /// **'Ví dụ: Trần Tuấn Kiệt'**
  String get profileSetupNameHint;

  /// No description provided for @profileSetupPickLevel.
  ///
  /// In vi, this message translates to:
  /// **'Chọn mức'**
  String get profileSetupPickLevel;

  /// No description provided for @clubCreateStepInfo.
  ///
  /// In vi, this message translates to:
  /// **'Thông tin'**
  String get clubCreateStepInfo;

  /// No description provided for @clubCreateStepVenue.
  ///
  /// In vi, this message translates to:
  /// **'Sân & lịch'**
  String get clubCreateStepVenue;

  /// No description provided for @clubCreateStepJoin.
  ///
  /// In vi, this message translates to:
  /// **'Gia nhập'**
  String get clubCreateStepJoin;

  /// No description provided for @clubCreateNameTooShort.
  ///
  /// In vi, this message translates to:
  /// **'Tên CLB cần ít nhất 3 ký tự'**
  String get clubCreateNameTooShort;

  /// No description provided for @clubCreateDaysRequired.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ít nhất 1 ngày chơi cố định'**
  String get clubCreateDaysRequired;

  /// No description provided for @clubCreateCreatedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã tạo {name} · bạn là Chủ nhiệm'**
  String clubCreateCreatedToast(String name);

  /// No description provided for @clubCreateKicker.
  ///
  /// In vi, this message translates to:
  /// **'Bước {step}/3 · {label}'**
  String clubCreateKicker(int step, String label);

  /// No description provided for @clubCreateTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tạo CLB mới'**
  String get clubCreateTitle;

  /// No description provided for @clubCreatePrevStep.
  ///
  /// In vi, this message translates to:
  /// **'Bước trước'**
  String get clubCreatePrevStep;

  /// No description provided for @clubCreateCreating.
  ///
  /// In vi, this message translates to:
  /// **'Đang tạo…'**
  String get clubCreateCreating;

  /// No description provided for @clubCreateSubmit.
  ///
  /// In vi, this message translates to:
  /// **'Tạo CLB'**
  String get clubCreateSubmit;

  /// No description provided for @clubCreatePreview.
  ///
  /// In vi, this message translates to:
  /// **'XEM TRƯỚC'**
  String get clubCreatePreview;

  /// No description provided for @clubCreateNamePlaceholder.
  ///
  /// In vi, this message translates to:
  /// **'Tên CLB của bạn'**
  String get clubCreateNamePlaceholder;

  /// No description provided for @clubCreateDescPlaceholder.
  ///
  /// In vi, this message translates to:
  /// **'Mô tả ngắn sẽ hiện ở đây'**
  String get clubCreateDescPlaceholder;

  /// No description provided for @clubCreateYouOwner.
  ///
  /// In vi, this message translates to:
  /// **'Bạn: Chủ nhiệm'**
  String get clubCreateYouOwner;

  /// No description provided for @clubCreateOneMember.
  ///
  /// In vi, this message translates to:
  /// **'1 thành viên'**
  String get clubCreateOneMember;

  /// No description provided for @clubCreateNameLabel.
  ///
  /// In vi, this message translates to:
  /// **'Tên CLB'**
  String get clubCreateNameLabel;

  /// No description provided for @clubCreateNameHint.
  ///
  /// In vi, this message translates to:
  /// **'VD: Cầu Lông Sáng Phú Mỹ Hưng'**
  String get clubCreateNameHint;

  /// No description provided for @clubCreateMonoLabel.
  ///
  /// In vi, this message translates to:
  /// **'Monogram & màu'**
  String get clubCreateMonoLabel;

  /// No description provided for @clubCreateMonoHint.
  ///
  /// In vi, this message translates to:
  /// **'tối đa 3 ký tự'**
  String get clubCreateMonoHint;

  /// No description provided for @clubCreateDescLabel.
  ///
  /// In vi, this message translates to:
  /// **'Mô tả'**
  String get clubCreateDescLabel;

  /// No description provided for @clubCreateDescHint.
  ///
  /// In vi, this message translates to:
  /// **'Nhóm chơi sáng sớm, ưu tiên đánh đôi, vui là chính…'**
  String get clubCreateDescHint;

  /// No description provided for @clubCreateAreaLabel.
  ///
  /// In vi, this message translates to:
  /// **'Khu vực'**
  String get clubCreateAreaLabel;

  /// No description provided for @clubCreateHomeVenueLabel.
  ///
  /// In vi, this message translates to:
  /// **'Sân nhà'**
  String get clubCreateHomeVenueLabel;

  /// No description provided for @clubCreateHomeVenueHint.
  ///
  /// In vi, this message translates to:
  /// **'giữ sân cố định được giảm 10%'**
  String get clubCreateHomeVenueHint;

  /// No description provided for @clubCreateVenueMeta.
  ///
  /// In vi, this message translates to:
  /// **'{address} · {courts} sân · ★ {rating}'**
  String clubCreateVenueMeta(String address, int courts, String rating);

  /// No description provided for @clubCreateScheduleLabel.
  ///
  /// In vi, this message translates to:
  /// **'Lịch cố định'**
  String get clubCreateScheduleLabel;

  /// No description provided for @clubCreateScheduleHintEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ít nhất 1 ngày'**
  String get clubCreateScheduleHintEmpty;

  /// No description provided for @clubCreateScheduleHint.
  ///
  /// In vi, this message translates to:
  /// **'{count} buổi/tuần · {time}'**
  String clubCreateScheduleHint(int count, String time);

  /// No description provided for @clubCreateEloOpen.
  ///
  /// In vi, this message translates to:
  /// **'Khoảng Elo mở cho người ngoài'**
  String get clubCreateEloOpen;

  /// No description provided for @clubCreateEloUnlimited.
  ///
  /// In vi, this message translates to:
  /// **'Không giới hạn'**
  String get clubCreateEloUnlimited;

  /// No description provided for @clubCreateYourElo.
  ///
  /// In vi, this message translates to:
  /// **'Elo của bạn {elo}'**
  String clubCreateYourElo(String elo);

  /// No description provided for @clubCreateModeOpenDesc.
  ///
  /// In vi, this message translates to:
  /// **'Ai có link, QR hoặc tìm thấy CLB đều vào ngay, không cần duyệt.'**
  String get clubCreateModeOpenDesc;

  /// No description provided for @clubCreateModeApproveDesc.
  ///
  /// In vi, this message translates to:
  /// **'Người chơi gửi yêu cầu kèm lời nhắn. Chủ nhiệm hoặc người có quyền duyệt sẽ chấp nhận. Yêu cầu tự hết hạn sau 14 ngày.'**
  String get clubCreateModeApproveDesc;

  /// No description provided for @clubCreateModeInvite.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ mời'**
  String get clubCreateModeInvite;

  /// No description provided for @clubCreateModeInviteDesc.
  ///
  /// In vi, this message translates to:
  /// **'Không hiện trong tìm kiếm. Chỉ vào được bằng QR hoặc mã mời bạn chia sẻ.'**
  String get clubCreateModeInviteDesc;

  /// No description provided for @clubCreateDefaultName.
  ///
  /// In vi, this message translates to:
  /// **'CLB mới'**
  String get clubCreateDefaultName;

  /// No description provided for @clubCreateJoinModeLabel.
  ///
  /// In vi, this message translates to:
  /// **'Chế độ gia nhập'**
  String get clubCreateJoinModeLabel;

  /// No description provided for @clubCreateRecommended.
  ///
  /// In vi, this message translates to:
  /// **'Khuyên dùng'**
  String get clubCreateRecommended;

  /// No description provided for @clubCreateVisibleInSearch.
  ///
  /// In vi, this message translates to:
  /// **'Hiện trong tìm kiếm'**
  String get clubCreateVisibleInSearch;

  /// No description provided for @clubCreateHiddenFromSearch.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn khỏi tìm kiếm'**
  String get clubCreateHiddenFromSearch;

  /// No description provided for @clubCreateQuestionsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Câu hỏi khi xin vào'**
  String get clubCreateQuestionsTitle;

  /// No description provided for @clubCreateQuestionsOptional.
  ///
  /// In vi, this message translates to:
  /// **'Tuỳ chọn · tối đa 2 câu'**
  String get clubCreateQuestionsOptional;

  /// No description provided for @clubCreateQuestionsApproveOnly.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ dùng cho chế độ Duyệt'**
  String get clubCreateQuestionsApproveOnly;

  /// No description provided for @clubCreateQuestion2Hint.
  ///
  /// In vi, this message translates to:
  /// **'Câu hỏi 2 (không bắt buộc)'**
  String get clubCreateQuestion2Hint;

  /// No description provided for @clubCreateFeeLabel.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ tháng mỗi người'**
  String get clubCreateFeeLabel;

  /// No description provided for @clubCreateFeeHint.
  ///
  /// In vi, this message translates to:
  /// **'có thể đổi sau'**
  String get clubCreateFeeHint;

  /// No description provided for @clubCreateFeeNone.
  ///
  /// In vi, this message translates to:
  /// **'Không thu'**
  String get clubCreateFeeNone;

  /// No description provided for @clubCreateFeeNote.
  ///
  /// In vi, this message translates to:
  /// **'Tiền nằm ở tài khoản ngân hàng của CLB. App chỉ ghi sổ và đối soát, không giữ tiền hộ.'**
  String get clubCreateFeeNote;

  /// No description provided for @clubCreateSummary.
  ///
  /// In vi, this message translates to:
  /// **'TÓM TẮT'**
  String get clubCreateSummary;

  /// No description provided for @clubCreateSummaryLine.
  ///
  /// In vi, this message translates to:
  /// **'{venue} · {days} {time} · {mode} · quỹ {fee}/tháng'**
  String clubCreateSummaryLine(String venue, String days, String time, String mode, String fee);

  /// No description provided for @clubDiscoverFilterNear.
  ///
  /// In vi, this message translates to:
  /// **'Gần tôi'**
  String get clubDiscoverFilterNear;

  /// No description provided for @clubDiscoverFilterLevel.
  ///
  /// In vi, this message translates to:
  /// **'Cùng trình độ'**
  String get clubDiscoverFilterLevel;

  /// No description provided for @clubDiscoverFilterMorning.
  ///
  /// In vi, this message translates to:
  /// **'Sáng'**
  String get clubDiscoverFilterMorning;

  /// No description provided for @clubDiscoverFilterEvening.
  ///
  /// In vi, this message translates to:
  /// **'Tối'**
  String get clubDiscoverFilterEvening;

  /// No description provided for @clubDiscoverFilterWeekend.
  ///
  /// In vi, this message translates to:
  /// **'Cuối tuần'**
  String get clubDiscoverFilterWeekend;

  /// No description provided for @clubDiscoverFilterOpen.
  ///
  /// In vi, this message translates to:
  /// **'Mở tự do'**
  String get clubDiscoverFilterOpen;

  /// No description provided for @clubDiscoverCodeInvalidChars.
  ///
  /// In vi, this message translates to:
  /// **'Mã mời không dùng 0, O, 1, I'**
  String get clubDiscoverCodeInvalidChars;

  /// No description provided for @clubDiscoverOpeningCode.
  ///
  /// In vi, this message translates to:
  /// **'Đang mở mã {code}…'**
  String clubDiscoverOpeningCode(String code);

  /// No description provided for @clubDiscoverSearchHint.
  ///
  /// In vi, this message translates to:
  /// **'Tên CLB, quận, sân…'**
  String get clubDiscoverSearchHint;

  /// No description provided for @clubDiscoverSuggested.
  ///
  /// In vi, this message translates to:
  /// **'Gợi ý cho bạn'**
  String get clubDiscoverSuggested;

  /// No description provided for @clubDiscoverResultCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} CLB'**
  String clubDiscoverResultCount(int count);

  /// No description provided for @clubDiscoverMatchBasis.
  ///
  /// In vi, this message translates to:
  /// **'Độ khớp tính theo Elo của bạn '**
  String get clubDiscoverMatchBasis;

  /// No description provided for @clubDiscoverEmptyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không có CLB phù hợp'**
  String get clubDiscoverEmptyTitle;

  /// No description provided for @clubDiscoverEmptyBody.
  ///
  /// In vi, this message translates to:
  /// **'Thử bỏ bớt bộ lọc, hoặc tự tạo CLB cho nhóm của bạn.'**
  String get clubDiscoverEmptyBody;

  /// No description provided for @clubDiscoverClearFilters.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ lọc'**
  String get clubDiscoverClearFilters;

  /// No description provided for @clubDiscoverInviteOnlyNote.
  ///
  /// In vi, this message translates to:
  /// **'CLB ở chế độ “Chỉ mời” không hiện trong tìm kiếm. Hãy xin mã hoặc QR từ chủ nhiệm.'**
  String get clubDiscoverInviteOnlyNote;

  /// No description provided for @clubDiscoverTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tìm CLB'**
  String get clubDiscoverTitle;

  /// No description provided for @clubDiscoverScanQr.
  ///
  /// In vi, this message translates to:
  /// **'Quét QR'**
  String get clubDiscoverScanQr;

  /// No description provided for @clubDiscoverHaveCode.
  ///
  /// In vi, this message translates to:
  /// **'Có mã mời?'**
  String get clubDiscoverHaveCode;

  /// No description provided for @clubDiscoverCodeLength.
  ///
  /// In vi, this message translates to:
  /// **'6 ký tự'**
  String get clubDiscoverCodeLength;

  /// No description provided for @clubDiscoverOpenJoinNow.
  ///
  /// In vi, this message translates to:
  /// **'Mở · vào ngay'**
  String get clubDiscoverOpenJoinNow;

  /// No description provided for @clubDiscoverRequestSent.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi yêu cầu'**
  String get clubDiscoverRequestSent;

  /// No description provided for @clubDiscoverAlreadyMember.
  ///
  /// In vi, this message translates to:
  /// **'Đã là thành viên'**
  String get clubDiscoverAlreadyMember;

  /// No description provided for @clubDiscoverMembersShort.
  ///
  /// In vi, this message translates to:
  /// **'{count} TV'**
  String clubDiscoverMembersShort(int count);

  /// No description provided for @clubDiscoverSchedule.
  ///
  /// In vi, this message translates to:
  /// **'Lịch'**
  String get clubDiscoverSchedule;

  /// No description provided for @clubDiscoverAvgElo.
  ///
  /// In vi, this message translates to:
  /// **'Elo trung bình'**
  String get clubDiscoverAvgElo;

  /// No description provided for @clubInviteModeOpenTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chế độ Mở · vào ngay'**
  String get clubInviteModeOpenTitle;

  /// No description provided for @clubInviteModeOpenDesc.
  ///
  /// In vi, this message translates to:
  /// **'Ai quét mã hoặc mở link đều vào CLB ngay, không cần duyệt.'**
  String get clubInviteModeOpenDesc;

  /// No description provided for @clubInviteModeApproveTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chế độ Duyệt · cần được duyệt'**
  String get clubInviteModeApproveTitle;

  /// No description provided for @clubInviteModeApproveDesc.
  ///
  /// In vi, this message translates to:
  /// **'Người quét gửi yêu cầu kèm lời nhắn. Chủ nhiệm hoặc người có quyền duyệt sẽ chấp nhận.'**
  String get clubInviteModeApproveDesc;

  /// No description provided for @clubInviteModeInviteTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ mời · ẩn khỏi tìm kiếm'**
  String get clubInviteModeInviteTitle;

  /// No description provided for @clubInviteModeInviteDesc.
  ///
  /// In vi, this message translates to:
  /// **'CLB không hiện trong tìm kiếm. Chỉ người có QR hoặc mã này mới vào được (vẫn cần duyệt).'**
  String get clubInviteModeInviteDesc;

  /// No description provided for @clubInviteNoOneYet.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có ai'**
  String get clubInviteNoOneYet;

  /// No description provided for @clubInviteRegenTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tạo mã mới?'**
  String get clubInviteRegenTitle;

  /// No description provided for @clubInviteRegenOldCode.
  ///
  /// In vi, this message translates to:
  /// **'Mã cũ '**
  String get clubInviteRegenOldCode;

  /// No description provided for @clubInviteRegenWill.
  ///
  /// In vi, this message translates to:
  /// **' sẽ '**
  String get clubInviteRegenWill;

  /// No description provided for @clubInviteRegenStopNow.
  ///
  /// In vi, this message translates to:
  /// **'ngừng hoạt động ngay'**
  String get clubInviteRegenStopNow;

  /// No description provided for @clubInviteRegenTail.
  ///
  /// In vi, this message translates to:
  /// **'. Ảnh QR và link đã chia sẻ trước đó sẽ không dùng được nữa.'**
  String get clubInviteRegenTail;

  /// No description provided for @clubInviteRegenNote.
  ///
  /// In vi, this message translates to:
  /// **'Yêu cầu đang chờ duyệt vẫn giữ nguyên. Thao tác này được ghi vào nhật ký kiểm toán.'**
  String get clubInviteRegenNote;

  /// No description provided for @clubInviteRegenConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Tạo mã mới'**
  String get clubInviteRegenConfirm;

  /// No description provided for @clubInviteRegenToast.
  ///
  /// In vi, this message translates to:
  /// **'Mã mới {code} đã sẵn sàng · {old} đã bị huỷ'**
  String clubInviteRegenToast(String code, String old);

  /// No description provided for @clubInviteModeChanged.
  ///
  /// In vi, this message translates to:
  /// **'Đã đổi sang chế độ {mode}'**
  String clubInviteModeChanged(String mode);

  /// No description provided for @clubInvitePrivacyNote.
  ///
  /// In vi, this message translates to:
  /// **'QR chỉ chứa link, không chứa dữ liệu cá nhân. Mọi thao tác tạo mã, huỷ mã, duyệt và từ chối đều được ghi vào nhật ký kiểm toán.'**
  String get clubInvitePrivacyNote;

  /// No description provided for @clubInviteTitle.
  ///
  /// In vi, this message translates to:
  /// **'Mời vào CLB'**
  String get clubInviteTitle;

  /// No description provided for @clubInviteShareLinkCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép link chia sẻ'**
  String get clubInviteShareLinkCopied;

  /// No description provided for @clubInviteSaveImage.
  ///
  /// In vi, this message translates to:
  /// **'Lưu ảnh'**
  String get clubInviteSaveImage;

  /// No description provided for @clubInviteImageSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu ảnh QR vào thư viện'**
  String get clubInviteImageSaved;

  /// No description provided for @clubInvitePrintPoster.
  ///
  /// In vi, this message translates to:
  /// **'In poster'**
  String get clubInvitePrintPoster;

  /// No description provided for @clubInvitePrintingPoster.
  ///
  /// In vi, this message translates to:
  /// **'Đang tạo poster A5 để in và dán ở sân…'**
  String get clubInvitePrintingPoster;

  /// No description provided for @clubInviteCreatedTitle.
  ///
  /// In vi, this message translates to:
  /// **'CLB đã được tạo 🎉'**
  String get clubInviteCreatedTitle;

  /// No description provided for @clubInviteCreatedBody.
  ///
  /// In vi, this message translates to:
  /// **'Chia sẻ mã bên dưới để mời thành viên đầu tiên. Bạn là Chủ nhiệm.'**
  String get clubInviteCreatedBody;

  /// No description provided for @clubInviteNewCode.
  ///
  /// In vi, this message translates to:
  /// **'Mã mới'**
  String get clubInviteNewCode;

  /// No description provided for @clubInviteScanHint.
  ///
  /// In vi, this message translates to:
  /// **'Quét bằng camera điện thoại hoặc trong app SmashClub'**
  String get clubInviteScanHint;

  /// No description provided for @clubInviteCopyCodeLabel.
  ///
  /// In vi, this message translates to:
  /// **'Sao chép mã mời'**
  String get clubInviteCopyCodeLabel;

  /// No description provided for @clubInviteCodeCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép mã {code}'**
  String clubInviteCodeCopied(String code);

  /// No description provided for @clubInviteTapToCopy.
  ///
  /// In vi, this message translates to:
  /// **'Chạm để sao chép mã'**
  String get clubInviteTapToCopy;

  /// No description provided for @clubInviteLinkCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép link mời'**
  String get clubInviteLinkCopied;

  /// No description provided for @clubInviteCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã chép'**
  String get clubInviteCopied;

  /// No description provided for @clubInviteOpeningApp.
  ///
  /// In vi, this message translates to:
  /// **'Đang mở {app} để gửi link mời…'**
  String clubInviteOpeningApp(String app);

  /// No description provided for @clubInvitePendingToast.
  ///
  /// In vi, this message translates to:
  /// **'{count} yêu cầu vào {club} — duyệt ở trang Thành viên của CLB'**
  String clubInvitePendingToast(int count, String club);

  /// No description provided for @clubInviteNoRequests.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có yêu cầu nào'**
  String get clubInviteNoRequests;

  /// No description provided for @clubInviteStatUsed.
  ///
  /// In vi, this message translates to:
  /// **'Đã dùng'**
  String get clubInviteStatUsed;

  /// No description provided for @clubInviteStatTimesSuffix.
  ///
  /// In vi, this message translates to:
  /// **' lần'**
  String get clubInviteStatTimesSuffix;

  /// No description provided for @clubInviteUnlimitedLower.
  ///
  /// In vi, this message translates to:
  /// **'không giới hạn'**
  String get clubInviteUnlimitedLower;

  /// No description provided for @clubInviteMaxUses.
  ///
  /// In vi, this message translates to:
  /// **'tối đa {count} lượt'**
  String clubInviteMaxUses(int count);

  /// No description provided for @clubInviteStatExpires.
  ///
  /// In vi, this message translates to:
  /// **'Hết hạn'**
  String get clubInviteStatExpires;

  /// No description provided for @clubInviteExpiryNone.
  ///
  /// In vi, this message translates to:
  /// **'Không'**
  String get clubInviteExpiryNone;

  /// No description provided for @clubInviteNoExpiryLower.
  ///
  /// In vi, this message translates to:
  /// **'không hết hạn'**
  String get clubInviteNoExpiryLower;

  /// No description provided for @clubInvite24hLeft.
  ///
  /// In vi, this message translates to:
  /// **'còn 24 giờ'**
  String get clubInvite24hLeft;

  /// No description provided for @clubInviteDaysLeft.
  ///
  /// In vi, this message translates to:
  /// **'còn {count} ngày'**
  String clubInviteDaysLeft(int count);

  /// No description provided for @clubInviteStatRequestsSuffix.
  ///
  /// In vi, this message translates to:
  /// **' yêu cầu'**
  String get clubInviteStatRequestsSuffix;

  /// No description provided for @clubInviteSettingsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt mã mời'**
  String get clubInviteSettingsTitle;

  /// No description provided for @clubInviteExpiryLabel.
  ///
  /// In vi, this message translates to:
  /// **'Hạn dùng'**
  String get clubInviteExpiryLabel;

  /// No description provided for @clubInvite24h.
  ///
  /// In vi, this message translates to:
  /// **'24 giờ'**
  String get clubInvite24h;

  /// No description provided for @clubInviteDays.
  ///
  /// In vi, this message translates to:
  /// **'{count} ngày'**
  String clubInviteDays(int count);

  /// No description provided for @clubInviteNoExpiry.
  ///
  /// In vi, this message translates to:
  /// **'Không hết hạn'**
  String get clubInviteNoExpiry;

  /// No description provided for @clubInviteMaxUsesLabel.
  ///
  /// In vi, this message translates to:
  /// **'Số lượt tối đa'**
  String get clubInviteMaxUsesLabel;

  /// No description provided for @clubInviteMaxUsesHint.
  ///
  /// In vi, this message translates to:
  /// **'đếm cả lượt gửi yêu cầu'**
  String get clubInviteMaxUsesHint;

  /// No description provided for @clubInviteListedOffInviteOnly.
  ///
  /// In vi, this message translates to:
  /// **'Tắt vì CLB ở chế độ Chỉ mời'**
  String get clubInviteListedOffInviteOnly;

  /// No description provided for @clubInviteListedDesc.
  ///
  /// In vi, this message translates to:
  /// **'Người chơi gần đây có thể tìm thấy CLB'**
  String get clubInviteListedDesc;

  /// No description provided for @clubInviteListedOnToast.
  ///
  /// In vi, this message translates to:
  /// **'CLB sẽ hiện trong tìm kiếm'**
  String get clubInviteListedOnToast;

  /// No description provided for @clubInviteListedOffToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã ẩn CLB khỏi tìm kiếm'**
  String get clubInviteListedOffToast;

  /// No description provided for @clubInviteQrSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Mã QR mời vào CLB'**
  String get clubInviteQrSemantics;

  /// No description provided for @clubJoinMessageRequired.
  ///
  /// In vi, this message translates to:
  /// **'Viết vài dòng giới thiệu để chủ nhiệm duyệt nhanh hơn'**
  String get clubJoinMessageRequired;

  /// No description provided for @clubJoinSentToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi yêu cầu tới {club}'**
  String clubJoinSentToast(String club);

  /// No description provided for @clubJoinWithdrawnToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã rút yêu cầu vào {club}'**
  String clubJoinWithdrawnToast(String club);

  /// No description provided for @clubJoinWelcomeToast.
  ///
  /// In vi, this message translates to:
  /// **'Chào mừng bạn đến {club}!'**
  String clubJoinWelcomeToast(String club);

  /// No description provided for @clubJoinTitle.
  ///
  /// In vi, this message translates to:
  /// **'Lời mời vào CLB'**
  String get clubJoinTitle;

  /// No description provided for @clubJoinJoined.
  ///
  /// In vi, this message translates to:
  /// **'Đã vào CLB'**
  String get clubJoinJoined;

  /// No description provided for @clubJoinJoining.
  ///
  /// In vi, this message translates to:
  /// **'Đang vào…'**
  String get clubJoinJoining;

  /// No description provided for @clubJoinJoinNow.
  ///
  /// In vi, this message translates to:
  /// **'Tham gia ngay'**
  String get clubJoinJoinNow;

  /// No description provided for @clubJoinSending.
  ///
  /// In vi, this message translates to:
  /// **'Đang gửi…'**
  String get clubJoinSending;

  /// No description provided for @clubJoinSendRequest.
  ///
  /// In vi, this message translates to:
  /// **'Gửi yêu cầu tham gia'**
  String get clubJoinSendRequest;

  /// No description provided for @clubJoinWithdraw.
  ///
  /// In vi, this message translates to:
  /// **'Rút yêu cầu'**
  String get clubJoinWithdraw;

  /// No description provided for @clubJoinMyClubs.
  ///
  /// In vi, this message translates to:
  /// **'CLB của tôi'**
  String get clubJoinMyClubs;

  /// No description provided for @clubJoinEnterClub.
  ///
  /// In vi, this message translates to:
  /// **'Vào CLB'**
  String get clubJoinEnterClub;

  /// No description provided for @clubJoinMessageOwner.
  ///
  /// In vi, this message translates to:
  /// **'Nhắn chủ nhiệm'**
  String get clubJoinMessageOwner;

  /// No description provided for @clubJoinOwnerChatOpened.
  ///
  /// In vi, this message translates to:
  /// **'Đã mở tin nhắn với chủ nhiệm'**
  String get clubJoinOwnerChatOpened;

  /// No description provided for @clubJoinFindOtherClub.
  ///
  /// In vi, this message translates to:
  /// **'Tìm CLB khác'**
  String get clubJoinFindOtherClub;

  /// No description provided for @clubJoinNeedsApproval.
  ///
  /// In vi, this message translates to:
  /// **'Cần duyệt'**
  String get clubJoinNeedsApproval;

  /// No description provided for @clubJoinFounded.
  ///
  /// In vi, this message translates to:
  /// **'Lập {since}'**
  String clubJoinFounded(String since);

  /// No description provided for @clubJoinSchedule.
  ///
  /// In vi, this message translates to:
  /// **'Lịch chơi'**
  String get clubJoinSchedule;

  /// No description provided for @clubJoinPerWeek.
  ///
  /// In vi, this message translates to:
  /// **'buổi/tuần'**
  String get clubJoinPerWeek;

  /// No description provided for @clubJoinMonthlyFee.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ tháng'**
  String get clubJoinMonthlyFee;

  /// No description provided for @clubJoinOwner.
  ///
  /// In vi, this message translates to:
  /// **'Chủ nhiệm'**
  String get clubJoinOwner;

  /// No description provided for @clubJoinMessage.
  ///
  /// In vi, this message translates to:
  /// **'Nhắn'**
  String get clubJoinMessage;

  /// No description provided for @clubJoinMessageOwnerHint.
  ///
  /// In vi, this message translates to:
  /// **'Vào CLB để nhắn {owner}, hoặc gửi lời nhắn kèm yêu cầu'**
  String clubJoinMessageOwnerHint(String owner);

  /// No description provided for @clubJoinFeaturedPosts.
  ///
  /// In vi, this message translates to:
  /// **'Bài nổi bật'**
  String get clubJoinFeaturedPosts;

  /// No description provided for @clubJoinPublicPosts.
  ///
  /// In vi, this message translates to:
  /// **'{count} bài công khai'**
  String clubJoinPublicPosts(int count);

  /// No description provided for @clubJoinPublicNotePrefix.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang xem '**
  String get clubJoinPublicNotePrefix;

  /// No description provided for @clubJoinPublicNoteBold.
  ///
  /// In vi, this message translates to:
  /// **'thông tin công khai'**
  String get clubJoinPublicNoteBold;

  /// No description provided for @clubJoinPublicNoteTail.
  ///
  /// In vi, this message translates to:
  /// **'. Danh sách thành viên, số điện thoại và sổ quỹ chỉ hiện sau khi bạn vào CLB.'**
  String get clubJoinPublicNoteTail;

  /// No description provided for @clubJoinClubWillSee.
  ///
  /// In vi, this message translates to:
  /// **'CLB sẽ thấy: '**
  String get clubJoinClubWillSee;

  /// No description provided for @clubJoinPostPinned.
  ///
  /// In vi, this message translates to:
  /// **'Thông báo · ghim'**
  String get clubJoinPostPinned;

  /// No description provided for @clubJoinPostMoment.
  ///
  /// In vi, this message translates to:
  /// **'Khoảnh khắc'**
  String get clubJoinPostMoment;

  /// No description provided for @clubJoinPostFindGame.
  ///
  /// In vi, this message translates to:
  /// **'Tìm kèo'**
  String get clubJoinPostFindGame;

  /// No description provided for @clubJoinPostQa.
  ///
  /// In vi, this message translates to:
  /// **'Hỏi đáp'**
  String get clubJoinPostQa;

  /// No description provided for @clubJoinPostLocked.
  ///
  /// In vi, this message translates to:
  /// **'Vào CLB để xem đầy đủ bài viết và bình luận'**
  String get clubJoinPostLocked;

  /// No description provided for @clubJoinApproveModeExpiry.
  ///
  /// In vi, this message translates to:
  /// **'CLB ở chế độ Duyệt · {expiry}'**
  String clubJoinApproveModeExpiry(String expiry);

  /// No description provided for @clubJoinMessageLabel.
  ///
  /// In vi, this message translates to:
  /// **'Lời nhắn'**
  String get clubJoinMessageLabel;

  /// No description provided for @clubJoinMessageHint.
  ///
  /// In vi, this message translates to:
  /// **'Giới thiệu ngắn: bạn chơi bao lâu, hay đánh đôi hay đơn…'**
  String get clubJoinMessageHint;

  /// No description provided for @clubJoinQuestionDays.
  ///
  /// In vi, this message translates to:
  /// **'Bạn thường chơi được những buổi nào?'**
  String get clubJoinQuestionDays;

  /// No description provided for @clubJoinQuestionReferrer.
  ///
  /// In vi, this message translates to:
  /// **'Bạn biết CLB qua ai?'**
  String get clubJoinQuestionReferrer;

  /// No description provided for @clubJoinOptionalLower.
  ///
  /// In vi, this message translates to:
  /// **'không bắt buộc'**
  String get clubJoinOptionalLower;

  /// No description provided for @clubJoinReferrerHint.
  ///
  /// In vi, this message translates to:
  /// **'VD: Bích Phương'**
  String get clubJoinReferrerHint;

  /// No description provided for @clubJoinToPrefix.
  ///
  /// In vi, this message translates to:
  /// **'tới '**
  String get clubJoinToPrefix;

  /// No description provided for @clubJoinAwaitingApproval.
  ///
  /// In vi, this message translates to:
  /// **'Đang chờ duyệt'**
  String get clubJoinAwaitingApproval;

  /// No description provided for @clubJoinStepSend.
  ///
  /// In vi, this message translates to:
  /// **'Gửi yêu cầu'**
  String get clubJoinStepSend;

  /// No description provided for @clubJoinViaSearch.
  ///
  /// In vi, this message translates to:
  /// **'{since} · qua tìm kiếm'**
  String clubJoinViaSearch(String since);

  /// No description provided for @clubJoinUnlistedTitle.
  ///
  /// In vi, this message translates to:
  /// **'CLB không còn hiện trong tìm kiếm'**
  String get clubJoinUnlistedTitle;

  /// No description provided for @clubJoinUnlistedBody.
  ///
  /// In vi, this message translates to:
  /// **'CLB đã tắt hiển thị hoặc chuyển sang chế độ Chỉ mời. Hãy xin mã hoặc QR từ Chủ nhiệm.'**
  String get clubJoinUnlistedBody;

  /// No description provided for @clubJoinViaCode.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay {date} · qua mã {code}'**
  String clubJoinViaCode(String date, String code);

  /// No description provided for @clubJoinStepWaitDesc.
  ///
  /// In vi, this message translates to:
  /// **'{owner} (Chủ nhiệm) hoặc người có quyền duyệt sẽ xem lời nhắn của bạn'**
  String clubJoinStepWaitDesc(String owner);

  /// No description provided for @clubJoinStepEnterDesc.
  ///
  /// In vi, this message translates to:
  /// **'Nhận vai trò Thành viên, lịch buổi và xem quỹ ở chế độ chỉ đọc'**
  String get clubJoinStepEnterDesc;

  /// No description provided for @clubJoinExpiryNote.
  ///
  /// In vi, this message translates to:
  /// **'Yêu cầu tự hết hạn sau 14 ngày ({date}). Mỗi CLB bạn chỉ có 1 yêu cầu đang chờ.'**
  String clubJoinExpiryNote(String date);

  /// No description provided for @clubJoinAlreadyMember.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã là thành viên'**
  String get clubJoinAlreadyMember;

  /// No description provided for @clubJoinOfPrefix.
  ///
  /// In vi, this message translates to:
  /// **'của '**
  String get clubJoinOfPrefix;

  /// No description provided for @clubJoinRole.
  ///
  /// In vi, this message translates to:
  /// **'Vai trò'**
  String get clubJoinRole;

  /// No description provided for @clubJoinNextSession.
  ///
  /// In vi, this message translates to:
  /// **'Buổi tới'**
  String get clubJoinNextSession;

  /// No description provided for @clubJoinCodeNotFound.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy mã'**
  String get clubJoinCodeNotFound;

  /// No description provided for @clubJoinCodeExpired.
  ///
  /// In vi, this message translates to:
  /// **'Mã mời đã hết hạn'**
  String get clubJoinCodeExpired;

  /// No description provided for @clubJoinCodePrefix.
  ///
  /// In vi, this message translates to:
  /// **'Mã '**
  String get clubJoinCodePrefix;

  /// No description provided for @clubJoinCodeInvalidTail.
  ///
  /// In vi, this message translates to:
  /// **' không đúng hoặc đã bị huỷ. Kiểm tra lại 6 ký tự, hoặc nhờ người mời gửi lại link.'**
  String get clubJoinCodeInvalidTail;

  /// No description provided for @clubJoinCodeExpiredTail.
  ///
  /// In vi, this message translates to:
  /// **' đã hết hạn hoặc vừa được chủ nhiệm thay bằng mã mới. Đừng lo, nhắn chủ nhiệm để xin mã mới nhé.'**
  String get clubJoinCodeExpiredTail;

  /// No description provided for @clubJoinScanOther.
  ///
  /// In vi, this message translates to:
  /// **'Quét mã khác'**
  String get clubJoinScanOther;

  /// No description provided for @clubJoinScanOtherSub.
  ///
  /// In vi, this message translates to:
  /// **'Hoặc nhập mã 6 ký tự'**
  String get clubJoinScanOtherSub;

  /// No description provided for @clubJoinFindOtherSub.
  ///
  /// In vi, this message translates to:
  /// **'Gần bạn, cùng trình độ'**
  String get clubJoinFindOtherSub;

  /// No description provided for @clubOverviewKicker.
  ///
  /// In vi, this message translates to:
  /// **'CLB · Lập {since}'**
  String clubOverviewKicker(String since);

  /// No description provided for @clubOverviewMainClub.
  ///
  /// In vi, this message translates to:
  /// **'CLB chính'**
  String get clubOverviewMainClub;

  /// No description provided for @clubOverviewYouRole.
  ///
  /// In vi, this message translates to:
  /// **'Bạn: {role}'**
  String clubOverviewYouRole(String role);

  /// No description provided for @clubOverviewClubFund.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ CLB'**
  String get clubOverviewClubFund;

  /// No description provided for @clubOverviewMemberCap.
  ///
  /// In vi, this message translates to:
  /// **'{count}/{max} thành viên'**
  String clubOverviewMemberCap(int count, int max);

  /// No description provided for @clubOverviewProPitch.
  ///
  /// In vi, this message translates to:
  /// **'Không giới hạn thành viên · dùng thử 30 ngày'**
  String get clubOverviewProPitch;

  /// No description provided for @clubOverviewUpgrade.
  ///
  /// In vi, this message translates to:
  /// **'Nâng cấp'**
  String get clubOverviewUpgrade;

  /// No description provided for @clubOverviewTonightSession.
  ///
  /// In vi, this message translates to:
  /// **'Buổi tối nay'**
  String get clubOverviewTonightSession;

  /// No description provided for @clubOverviewTonightChip.
  ///
  /// In vi, this message translates to:
  /// **'TỐI NAY'**
  String get clubOverviewTonightChip;

  /// No description provided for @clubOverviewPerPersonSettle.
  ///
  /// In vi, this message translates to:
  /// **'mỗi người · tất toán sau buổi'**
  String get clubOverviewPerPersonSettle;

  /// No description provided for @clubOverviewSlotsLeft.
  ///
  /// In vi, this message translates to:
  /// **'Còn {count} slot'**
  String clubOverviewSlotsLeft(int count);

  /// No description provided for @clubOverviewPinnedPost.
  ///
  /// In vi, this message translates to:
  /// **'Bài ghim'**
  String get clubOverviewPinnedPost;

  /// No description provided for @clubOverviewComments.
  ///
  /// In vi, this message translates to:
  /// **'{count} bình luận'**
  String clubOverviewComments(int count);

  /// No description provided for @clubOverviewRegister.
  ///
  /// In vi, this message translates to:
  /// **'Đăng ký'**
  String get clubOverviewRegister;

  /// No description provided for @clubOverviewRegisteredToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã đăng ký {event}'**
  String clubOverviewRegisteredToast(String event);

  /// No description provided for @clubOverviewYourRankPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang hạng '**
  String get clubOverviewYourRankPrefix;

  /// No description provided for @clubOverviewAdmin.
  ///
  /// In vi, this message translates to:
  /// **'Quản trị'**
  String get clubOverviewAdmin;

  /// No description provided for @clubOverviewExpenseApprovals.
  ///
  /// In vi, this message translates to:
  /// **'Phê duyệt chi'**
  String get clubOverviewExpenseApprovals;

  /// No description provided for @clubOverviewExpensesPending.
  ///
  /// In vi, this message translates to:
  /// **'{codes} đang chờ'**
  String clubOverviewExpensesPending(String codes);

  /// No description provided for @clubOverviewPendingCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} chờ'**
  String clubOverviewPendingCount(int count);

  /// No description provided for @clubOverviewJoinRequests.
  ///
  /// In vi, this message translates to:
  /// **'Yêu cầu tham gia'**
  String get clubOverviewJoinRequests;

  /// No description provided for @clubOverviewInviteMembers.
  ///
  /// In vi, this message translates to:
  /// **'Mời thành viên'**
  String get clubOverviewInviteMembers;

  /// No description provided for @clubOverviewInviteSub.
  ///
  /// In vi, this message translates to:
  /// **'QR · link · đã dùng {count} lần'**
  String clubOverviewInviteSub(int count);

  /// No description provided for @clubOverviewSecurityLog.
  ///
  /// In vi, this message translates to:
  /// **'Nhật ký bảo mật'**
  String get clubOverviewSecurityLog;

  /// No description provided for @clubsSetMainToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã đặt {name} làm CLB chính'**
  String clubsSetMainToast(String name);

  /// No description provided for @clubsWithdrawnToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã rút yêu cầu vào {name}'**
  String clubsWithdrawnToast(String name);

  /// No description provided for @clubsWelcomeToast.
  ///
  /// In vi, this message translates to:
  /// **'Chào mừng bạn đến {name}!'**
  String clubsWelcomeToast(String name);

  /// No description provided for @clubsDeclinedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã từ chối lời mời của {name}'**
  String clubsDeclinedToast(String name);

  /// No description provided for @clubsTabManaged.
  ///
  /// In vi, this message translates to:
  /// **'Đang quản lý'**
  String get clubsTabManaged;

  /// No description provided for @clubsTabJoined.
  ///
  /// In vi, this message translates to:
  /// **'Đã tham gia'**
  String get clubsTabJoined;

  /// No description provided for @clubsTabInvites.
  ///
  /// In vi, this message translates to:
  /// **'Lời mời'**
  String get clubsTabInvites;

  /// No description provided for @clubsLongPressHint.
  ///
  /// In vi, this message translates to:
  /// **'Nhấn giữ thẻ CLB để đặt làm CLB chính'**
  String get clubsLongPressHint;

  /// No description provided for @clubsLongPressCardHint.
  ///
  /// In vi, this message translates to:
  /// **'Nhấn giữ thẻ để đặt làm CLB chính'**
  String get clubsLongPressCardHint;

  /// No description provided for @clubsTitle.
  ///
  /// In vi, this message translates to:
  /// **'CLB của tôi'**
  String get clubsTitle;

  /// No description provided for @clubsScanQr.
  ///
  /// In vi, this message translates to:
  /// **'Quét QR'**
  String get clubsScanQr;

  /// No description provided for @clubsFixedSchedule.
  ///
  /// In vi, this message translates to:
  /// **'Lịch cố định'**
  String get clubsFixedSchedule;

  /// No description provided for @clubsFund.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ CLB'**
  String get clubsFund;

  /// No description provided for @clubsMainChip.
  ///
  /// In vi, this message translates to:
  /// **'CLB chính'**
  String get clubsMainChip;

  /// No description provided for @clubsRoleCommittee.
  ///
  /// In vi, this message translates to:
  /// **'Ban chuyên môn'**
  String get clubsRoleCommittee;

  /// No description provided for @clubsRoleChairman.
  ///
  /// In vi, this message translates to:
  /// **'Chủ nhiệm'**
  String get clubsRoleChairman;

  /// No description provided for @clubsMemberCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} thành viên'**
  String clubsMemberCount(int count);

  /// No description provided for @clubsTodoExpenses.
  ///
  /// In vi, this message translates to:
  /// **'phiếu chi'**
  String get clubsTodoExpenses;

  /// No description provided for @clubsTodoRequests.
  ///
  /// In vi, this message translates to:
  /// **'yêu cầu'**
  String get clubsTodoRequests;

  /// No description provided for @clubsInvite.
  ///
  /// In vi, this message translates to:
  /// **'Mời'**
  String get clubsInvite;

  /// No description provided for @clubsPageComingSoon.
  ///
  /// In vi, this message translates to:
  /// **'{name} — trang CLB này có ở bản sau'**
  String clubsPageComingSoon(String name);

  /// No description provided for @clubsRequestsToast.
  ///
  /// In vi, this message translates to:
  /// **'{count} yêu cầu vào {name} — duyệt ở trang Thành viên của CLB'**
  String clubsRequestsToast(int count, String name);

  /// No description provided for @clubsApprovalMode.
  ///
  /// In vi, this message translates to:
  /// **'Chế độ Duyệt'**
  String get clubsApprovalMode;

  /// No description provided for @clubsFundReadOnly.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ: chỉ xem'**
  String get clubsFundReadOnly;

  /// No description provided for @clubsChairmanShort.
  ///
  /// In vi, this message translates to:
  /// **'CN: {name}'**
  String clubsChairmanShort(String name);

  /// No description provided for @clubsReferralCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép link giới thiệu {name}'**
  String clubsReferralCopied(String name);

  /// No description provided for @clubsNewcomer.
  ///
  /// In vi, this message translates to:
  /// **'Mới vào'**
  String get clubsNewcomer;

  /// No description provided for @clubsInvitedBy.
  ///
  /// In vi, this message translates to:
  /// **'Mời bởi {name}'**
  String clubsInvitedBy(String name);

  /// No description provided for @clubsNewcomerNote.
  ///
  /// In vi, this message translates to:
  /// **'Bạn sẽ nhận lịch buổi và xem quỹ ở chế độ chỉ đọc.'**
  String get clubsNewcomerNote;

  /// No description provided for @clubsPendingToast.
  ///
  /// In vi, this message translates to:
  /// **'{name} — đang chờ chủ nhiệm duyệt'**
  String clubsPendingToast(String name);

  /// No description provided for @clubsRequestSent.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi yêu cầu'**
  String get clubsRequestSent;

  /// No description provided for @clubsAwaitingChairman.
  ///
  /// In vi, this message translates to:
  /// **'Chờ chủ nhiệm hoặc người được uỷ quyền duyệt'**
  String get clubsAwaitingChairman;

  /// No description provided for @clubsAutoExpire.
  ///
  /// In vi, this message translates to:
  /// **'Tự hết hạn nếu chưa duyệt · {date}'**
  String clubsAutoExpire(String date);

  /// No description provided for @clubsWithdrawRequest.
  ///
  /// In vi, this message translates to:
  /// **'Rút yêu cầu'**
  String get clubsWithdrawRequest;

  /// No description provided for @clubsInvitedYouOn.
  ///
  /// In vi, this message translates to:
  /// **' mời bạn · {date}'**
  String clubsInvitedYouOn(String date);

  /// No description provided for @clubsJoining.
  ///
  /// In vi, this message translates to:
  /// **'Đang vào…'**
  String get clubsJoining;

  /// No description provided for @clubsAccept.
  ///
  /// In vi, this message translates to:
  /// **'Chấp nhận'**
  String get clubsAccept;

  /// No description provided for @clubsSummaryManaged.
  ///
  /// In vi, this message translates to:
  /// **'Đang\nquản lý'**
  String get clubsSummaryManaged;

  /// No description provided for @clubsSummaryJoined.
  ///
  /// In vi, this message translates to:
  /// **'Đã\ntham gia'**
  String get clubsSummaryJoined;

  /// No description provided for @clubsSummaryPending.
  ///
  /// In vi, this message translates to:
  /// **'Chờ\nduyệt'**
  String get clubsSummaryPending;

  /// No description provided for @clubsSummaryInvites.
  ///
  /// In vi, this message translates to:
  /// **'Lời\nmời'**
  String get clubsSummaryInvites;

  /// No description provided for @clubsNoMainClub.
  ///
  /// In vi, this message translates to:
  /// **'Chưa chọn CLB chính'**
  String get clubsNoMainClub;

  /// No description provided for @clubsMainClubName.
  ///
  /// In vi, this message translates to:
  /// **'CLB chính: {name}'**
  String clubsMainClubName(String name);

  /// No description provided for @clubsYouAreIn.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang ở {count} CLB'**
  String clubsYouAreIn(int count);

  /// No description provided for @clubsNoneYet.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có CLB nào'**
  String get clubsNoneYet;

  /// No description provided for @clubsCreate.
  ///
  /// In vi, this message translates to:
  /// **'Tạo CLB'**
  String get clubsCreate;

  /// No description provided for @clubsFind.
  ///
  /// In vi, this message translates to:
  /// **'Tìm CLB'**
  String get clubsFind;

  /// No description provided for @clubsScanOrCodeTile.
  ///
  /// In vi, this message translates to:
  /// **'Quét QR /\nNhập mã'**
  String get clubsScanOrCodeTile;

  /// No description provided for @clubsScanOrCode.
  ///
  /// In vi, this message translates to:
  /// **'Quét QR / Nhập mã'**
  String get clubsScanOrCode;

  /// No description provided for @clubsEmptyManagedTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bạn chưa quản lý CLB nào'**
  String get clubsEmptyManagedTitle;

  /// No description provided for @clubsEmptyManagedDesc.
  ///
  /// In vi, this message translates to:
  /// **'Tạo CLB riêng, chọn sân nhà, lịch cố định và chia sẻ mã QR để mời bạn bè.'**
  String get clubsEmptyManagedDesc;

  /// No description provided for @clubsEmptyJoinedTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tham gia CLB nào'**
  String get clubsEmptyJoinedTitle;

  /// No description provided for @clubsEmptyJoinedDesc.
  ///
  /// In vi, this message translates to:
  /// **'Tìm CLB gần bạn, cùng trình độ hoặc hợp lịch chơi.'**
  String get clubsEmptyJoinedDesc;

  /// No description provided for @clubsEmptyPendingTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không có yêu cầu nào đang chờ'**
  String get clubsEmptyPendingTitle;

  /// No description provided for @clubsEmptyPendingDesc.
  ///
  /// In vi, this message translates to:
  /// **'Yêu cầu bạn gửi tới CLB ở chế độ Duyệt sẽ hiện ở đây. Bạn có thể rút lại bất cứ lúc nào.'**
  String get clubsEmptyPendingDesc;

  /// No description provided for @clubsEmptyInvitesTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có lời mời mới'**
  String get clubsEmptyInvitesTitle;

  /// No description provided for @clubsEmptyInvitesDesc.
  ///
  /// In vi, this message translates to:
  /// **'Khi CLB mời bạn, lời mời sẽ hiện ở đây. Có mã từ bạn bè? Quét QR hoặc nhập mã.'**
  String get clubsEmptyInvitesDesc;

  /// No description provided for @feedEmptyFilter.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có bài ở mục này'**
  String get feedEmptyFilter;

  /// No description provided for @feedWriteFirst.
  ///
  /// In vi, this message translates to:
  /// **'Viết bài đầu tiên ›'**
  String get feedWriteFirst;

  /// No description provided for @feedAllCaughtUp.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã xem hết bài trong tuần'**
  String get feedAllCaughtUp;

  /// No description provided for @feedWritePost.
  ///
  /// In vi, this message translates to:
  /// **'Viết bài'**
  String get feedWritePost;

  /// No description provided for @feedSoon.
  ///
  /// In vi, this message translates to:
  /// **'Sắp có'**
  String get feedSoon;

  /// No description provided for @feedNextRelease.
  ///
  /// In vi, this message translates to:
  /// **'Bản sau'**
  String get feedNextRelease;

  /// No description provided for @feedStoryComingSoon.
  ///
  /// In vi, this message translates to:
  /// **'Story 24 giờ sẽ có ở bản sau'**
  String get feedStoryComingSoon;

  /// No description provided for @feedYourStory.
  ///
  /// In vi, this message translates to:
  /// **'Tin của bạn'**
  String get feedYourStory;

  /// No description provided for @feedComposerHint.
  ///
  /// In vi, this message translates to:
  /// **'Chia sẻ khoảnh khắc, tìm kèo…'**
  String get feedComposerHint;

  /// No description provided for @feedAttachMatch.
  ///
  /// In vi, this message translates to:
  /// **'Gắn trận'**
  String get feedAttachMatch;

  /// No description provided for @feedFindGame.
  ///
  /// In vi, this message translates to:
  /// **'Tìm kèo'**
  String get feedFindGame;

  /// No description provided for @feedMoreActionsPinned.
  ///
  /// In vi, this message translates to:
  /// **'Lưu · Bỏ ghim · Báo cáo'**
  String get feedMoreActionsPinned;

  /// No description provided for @feedMoreActionsMine.
  ///
  /// In vi, this message translates to:
  /// **'Sửa · Xoá bài'**
  String get feedMoreActionsMine;

  /// No description provided for @feedMoreActionsOther.
  ///
  /// In vi, this message translates to:
  /// **'Lưu · Ẩn · Báo cáo'**
  String get feedMoreActionsOther;

  /// No description provided for @feedPinnedLabel.
  ///
  /// In vi, this message translates to:
  /// **'Bài ghim · {type}'**
  String feedPinnedLabel(String type);

  /// No description provided for @feedVideoEnded.
  ///
  /// In vi, this message translates to:
  /// **'Hết video · chạm để xem lại'**
  String get feedVideoEnded;

  /// No description provided for @feedLinkCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép liên kết bài viết'**
  String get feedLinkCopied;

  /// No description provided for @feedDeadline.
  ///
  /// In vi, this message translates to:
  /// **'HẠN'**
  String get feedDeadline;

  /// No description provided for @feedEventProgress.
  ///
  /// In vi, this message translates to:
  /// **'Còn {days} ngày · {count}/{total} đã đăng ký'**
  String feedEventProgress(int days, int count, int total);

  /// No description provided for @feedRegistered.
  ///
  /// In vi, this message translates to:
  /// **'Đã đăng ký'**
  String get feedRegistered;

  /// No description provided for @feedRegister.
  ///
  /// In vi, this message translates to:
  /// **'Đăng ký'**
  String get feedRegister;

  /// No description provided for @feedRegisteredToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã đăng ký {event}'**
  String feedRegisteredToast(String event);

  /// No description provided for @feedTonight.
  ///
  /// In vi, this message translates to:
  /// **'TỐI NAY'**
  String get feedTonight;

  /// No description provided for @feedVotedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã bình chọn {option}'**
  String feedVotedToast(String option);

  /// No description provided for @feedPollVotes.
  ///
  /// In vi, this message translates to:
  /// **'{percent} · {votes} phiếu'**
  String feedPollVotes(String percent, int votes);

  /// No description provided for @postJustNow.
  ///
  /// In vi, this message translates to:
  /// **'Vừa xong'**
  String get postJustNow;

  /// No description provided for @postDetailMeta.
  ///
  /// In vi, this message translates to:
  /// **'{time} · {type} · Thành viên CLB'**
  String postDetailMeta(String time, String type);

  /// No description provided for @postLikesSuffix.
  ///
  /// In vi, this message translates to:
  /// **' lượt thích'**
  String get postLikesSuffix;

  /// No description provided for @postCommentsSuffix.
  ///
  /// In vi, this message translates to:
  /// **' bình luận'**
  String get postCommentsSuffix;

  /// No description provided for @postComments.
  ///
  /// In vi, this message translates to:
  /// **'Bình luận'**
  String get postComments;

  /// No description provided for @postDetailKicker.
  ///
  /// In vi, this message translates to:
  /// **'Bảng tin · {club}'**
  String postDetailKicker(String club);

  /// No description provided for @postDetailTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bài viết'**
  String get postDetailTitle;

  /// No description provided for @postSortTop.
  ///
  /// In vi, this message translates to:
  /// **'Nổi bật'**
  String get postSortTop;

  /// No description provided for @postSortLatest.
  ///
  /// In vi, this message translates to:
  /// **'Mới nhất'**
  String get postSortLatest;

  /// No description provided for @postReplyingTo.
  ///
  /// In vi, this message translates to:
  /// **'Đang trả lời '**
  String get postReplyingTo;

  /// No description provided for @postCommentHint.
  ///
  /// In vi, this message translates to:
  /// **'Viết bình luận…'**
  String get postCommentHint;

  /// No description provided for @leaderboardPeriodMonth.
  ///
  /// In vi, this message translates to:
  /// **'Tháng'**
  String get leaderboardPeriodMonth;

  /// No description provided for @leaderboardPeriodSeason.
  ///
  /// In vi, this message translates to:
  /// **'Mùa'**
  String get leaderboardPeriodSeason;

  /// No description provided for @leaderboardDaysLeft.
  ///
  /// In vi, this message translates to:
  /// **'Còn {days} ngày'**
  String leaderboardDaysLeft(int days);

  /// No description provided for @leaderboardEndsOn.
  ///
  /// In vi, this message translates to:
  /// **'Kết thúc {date}'**
  String leaderboardEndsOn(String date);

  /// No description provided for @leaderboardAllTime.
  ///
  /// In vi, this message translates to:
  /// **'Toàn thời gian'**
  String get leaderboardAllTime;

  /// No description provided for @leaderboardHeadMonth.
  ///
  /// In vi, this message translates to:
  /// **'Elo · thay đổi tháng'**
  String get leaderboardHeadMonth;

  /// No description provided for @leaderboardHeadSeason.
  ///
  /// In vi, this message translates to:
  /// **'Elo · thay đổi mùa'**
  String get leaderboardHeadSeason;

  /// No description provided for @leaderboardHeadAll.
  ///
  /// In vi, this message translates to:
  /// **'Elo · tổng trận'**
  String get leaderboardHeadAll;

  /// No description provided for @leaderboardMatches.
  ///
  /// In vi, this message translates to:
  /// **'{count} trận'**
  String leaderboardMatches(int count);

  /// No description provided for @leaderboardYouName.
  ///
  /// In vi, this message translates to:
  /// **'Bạn · {name}'**
  String leaderboardYouName(String name);

  /// No description provided for @leaderboardRecord.
  ///
  /// In vi, this message translates to:
  /// **'{played} trận · {wins}T – {losses}B · {rate}%'**
  String leaderboardRecord(int played, int wins, int losses, int rate);

  /// No description provided for @leaderboardLeading.
  ///
  /// In vi, this message translates to:
  /// **' · Dẫn đầu'**
  String get leaderboardLeading;

  /// No description provided for @leaderboardProfileComingSoon.
  ///
  /// In vi, this message translates to:
  /// **'Hồ sơ {name} sẽ có ở bản sau'**
  String leaderboardProfileComingSoon(String name);

  /// No description provided for @leaderboardByCurrentElo.
  ///
  /// In vi, this message translates to:
  /// **'theo Elo hiện tại'**
  String get leaderboardByCurrentElo;

  /// No description provided for @leaderboardTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bảng xếp hạng Elo'**
  String get leaderboardTitle;

  /// No description provided for @leaderboardDetailTable.
  ///
  /// In vi, this message translates to:
  /// **'Bảng chi tiết'**
  String get leaderboardDetailTable;

  /// No description provided for @leaderboardShowMore.
  ///
  /// In vi, this message translates to:
  /// **'Xem thêm thành viên'**
  String get leaderboardShowMore;

  /// No description provided for @leaderboardCollapse.
  ///
  /// In vi, this message translates to:
  /// **'Thu gọn'**
  String get leaderboardCollapse;

  /// No description provided for @leaderboardShowingToast.
  ///
  /// In vi, this message translates to:
  /// **'Hiện {shown}/{total} thành viên đã có trận xếp hạng'**
  String leaderboardShowingToast(int shown, int total);

  /// No description provided for @leaderboardRulesTitle.
  ///
  /// In vi, this message translates to:
  /// **'Quy tắc Elo CLB'**
  String get leaderboardRulesTitle;

  /// No description provided for @leaderboardRulesSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Áp dụng cho mọi trận xếp hạng trong CLB {club}'**
  String leaderboardRulesSubtitle(String club);

  /// No description provided for @leaderboardRulesWinChance.
  ///
  /// In vi, this message translates to:
  /// **'Khả năng thắng'**
  String get leaderboardRulesWinChance;

  /// No description provided for @leaderboardRulesWinChanceFormula.
  ///
  /// In vi, this message translates to:
  /// **'E = 1 / (1 + 10^((Elo TB đối thủ − Elo TB đội) / 400))'**
  String get leaderboardRulesWinChanceFormula;

  /// No description provided for @leaderboardRulesDelta.
  ///
  /// In vi, this message translates to:
  /// **'Điểm thay đổi'**
  String get leaderboardRulesDelta;

  /// No description provided for @leaderboardRulesDeltaFormula.
  ///
  /// In vi, this message translates to:
  /// **'Δ = 32 × (kết quả − E) · thắng = 1, thua = 0'**
  String get leaderboardRulesDeltaFormula;

  /// No description provided for @leaderboardRulesDeltaExample.
  ///
  /// In vi, this message translates to:
  /// **'Ví dụ 18/11: đội Tuấn Kiệt (TB 1.396) thắng đội TB 1.443 → E ≈ 0,43 → +18.'**
  String get leaderboardRulesDeltaExample;

  /// No description provided for @leaderboardRulesRecord.
  ///
  /// In vi, this message translates to:
  /// **'Ghi nhận'**
  String get leaderboardRulesRecord;

  /// No description provided for @leaderboardRulesRecordBody.
  ///
  /// In vi, this message translates to:
  /// **'Kết quả chỉ tính khi đội trưởng hai bên xác nhận hoặc quét mã QR. Trận giao hữu không tính Elo.'**
  String get leaderboardRulesRecordBody;

  /// No description provided for @leaderboardGotIt.
  ///
  /// In vi, this message translates to:
  /// **'Đã hiểu'**
  String get leaderboardGotIt;

  /// No description provided for @leaderboardHeroTitle.
  ///
  /// In vi, this message translates to:
  /// **'{club} · Xếp hạng Elo'**
  String leaderboardHeroTitle(String club);

  /// No description provided for @leaderboardHeroMeta.
  ///
  /// In vi, this message translates to:
  /// **'{count} thành viên · cập nhật {minutes} phút trước'**
  String leaderboardHeroMeta(int count, int minutes);

  /// No description provided for @leaderboardKFactorPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Hệ số '**
  String get leaderboardKFactorPrefix;

  /// No description provided for @leaderboardKFactorSuffix.
  ///
  /// In vi, this message translates to:
  /// **' mọi trận xếp hạng'**
  String get leaderboardKFactorSuffix;

  /// No description provided for @leaderboardRecordLong.
  ///
  /// In vi, this message translates to:
  /// **'{played} trận · {wins}T – {losses}B · thắng {rate}%'**
  String leaderboardRecordLong(int played, int wins, int losses, int rate);

  /// No description provided for @leaderboardDeltaYesterday.
  ///
  /// In vi, this message translates to:
  /// **'{delta} hôm qua'**
  String leaderboardDeltaYesterday(String delta);

  /// No description provided for @leaderboardStreak.
  ///
  /// In vi, this message translates to:
  /// **'Chuỗi {count}'**
  String leaderboardStreak(int count);

  /// No description provided for @leaderboardTierBronze.
  ///
  /// In vi, this message translates to:
  /// **'Đồng'**
  String get leaderboardTierBronze;

  /// No description provided for @leaderboardTierSilver.
  ///
  /// In vi, this message translates to:
  /// **'Bạc'**
  String get leaderboardTierSilver;

  /// No description provided for @leaderboardTierGold.
  ///
  /// In vi, this message translates to:
  /// **'Vàng'**
  String get leaderboardTierGold;

  /// No description provided for @leaderboardTierPlatinum.
  ///
  /// In vi, this message translates to:
  /// **'Bạch Kim'**
  String get leaderboardTierPlatinum;

  /// No description provided for @leaderboardTierDiamond.
  ///
  /// In vi, this message translates to:
  /// **'Kim Cương'**
  String get leaderboardTierDiamond;

  /// No description provided for @leaderboardLadderTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thang hạng Elo'**
  String get leaderboardLadderTitle;

  /// No description provided for @leaderboardLadderContinuous.
  ///
  /// In vi, this message translates to:
  /// **'liên tục · III → I'**
  String get leaderboardLadderContinuous;

  /// No description provided for @leaderboardRemainingPrefix.
  ///
  /// In vi, this message translates to:
  /// **'còn '**
  String get leaderboardRemainingPrefix;

  /// No description provided for @leaderboardLadderNote.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi hạng chia 3 bậc đều nhau, III thấp → I cao (ví dụ Vàng III 1.300–1.366 · II 1.367–1.433 · I 1.434–1.499).'**
  String get leaderboardLadderNote;

  /// No description provided for @leaderboardRulesShort.
  ///
  /// In vi, this message translates to:
  /// **'Quy tắc Elo'**
  String get leaderboardRulesShort;

  /// No description provided for @leaderboardHistory.
  ///
  /// In vi, this message translates to:
  /// **'Lịch sử điểm'**
  String get leaderboardHistory;

  /// No description provided for @membersApprovedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã duyệt {name} vào CLB · ghi nhật ký'**
  String membersApprovedToast(String name);

  /// No description provided for @membersRejectedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã từ chối yêu cầu của {name}'**
  String membersRejectedToast(String name);

  /// No description provided for @membersSearchHint.
  ///
  /// In vi, this message translates to:
  /// **'Tìm theo tên, vai trò, Elo…'**
  String get membersSearchHint;

  /// No description provided for @membersFilterAdmin.
  ///
  /// In vi, this message translates to:
  /// **'Quản trị'**
  String get membersFilterAdmin;

  /// No description provided for @membersFilterDebt.
  ///
  /// In vi, this message translates to:
  /// **'Đang nợ'**
  String get membersFilterDebt;

  /// No description provided for @membersNoPendingRequests.
  ///
  /// In vi, this message translates to:
  /// **'Không còn yêu cầu nào chờ duyệt'**
  String get membersNoPendingRequests;

  /// No description provided for @membersNotePrefix.
  ///
  /// In vi, this message translates to:
  /// **'CLB chỉ có '**
  String get membersNotePrefix;

  /// No description provided for @membersNoteOneChairman.
  ///
  /// In vi, this message translates to:
  /// **'1 Chủ nhiệm'**
  String get membersNoteOneChairman;

  /// No description provided for @membersNoteBody.
  ///
  /// In vi, this message translates to:
  /// **'. Người đang nợ quỹ không được giao vai trò quản trị. Mọi thay đổi quyền đều cần xác thực lại và được ghi vào '**
  String get membersNoteBody;

  /// No description provided for @membersSecurityLog.
  ///
  /// In vi, this message translates to:
  /// **'Nhật ký bảo mật'**
  String get membersSecurityLog;

  /// No description provided for @membersNoteBodyNoLog.
  ///
  /// In vi, this message translates to:
  /// **'. Người đang nợ quỹ không được giao vai trò quản trị. Mọi thay đổi quyền đều cần xác thực lại và được ghi vào nhật ký bảo mật'**
  String get membersNoteBodyNoLog;

  /// No description provided for @membersInviteTooltip.
  ///
  /// In vi, this message translates to:
  /// **'Mời thành viên'**
  String get membersInviteTooltip;

  /// No description provided for @membersInviteLinkCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép link mời vào {name}'**
  String membersInviteLinkCopied(String name);

  /// No description provided for @membersMoreOptions.
  ///
  /// In vi, this message translates to:
  /// **'Tuỳ chọn thêm'**
  String get membersMoreOptions;

  /// No description provided for @membersTotal.
  ///
  /// In vi, this message translates to:
  /// **'TỔNG SỐ'**
  String get membersTotal;

  /// No description provided for @membersUnit.
  ///
  /// In vi, this message translates to:
  /// **'thành viên'**
  String get membersUnit;

  /// No description provided for @membersPendingCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} chờ duyệt'**
  String membersPendingCount(int count);

  /// No description provided for @membersNoneWaiting.
  ///
  /// In vi, this message translates to:
  /// **'Không còn chờ'**
  String get membersNoneWaiting;

  /// No description provided for @membersRoleTreasurer.
  ///
  /// In vi, this message translates to:
  /// **'Thủ quỹ'**
  String get membersRoleTreasurer;

  /// No description provided for @membersFreePlanPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Gói Miễn phí · '**
  String get membersFreePlanPrefix;

  /// No description provided for @membersUnitSuffix.
  ///
  /// In vi, this message translates to:
  /// **' thành viên'**
  String get membersUnitSuffix;

  /// No description provided for @membersOverLimit.
  ///
  /// In vi, this message translates to:
  /// **'Đã vượt mức {limit} người'**
  String membersOverLimit(int limit);

  /// No description provided for @membersUpgradePro.
  ///
  /// In vi, this message translates to:
  /// **'Nâng cấp Pro'**
  String get membersUpgradePro;

  /// No description provided for @membersPhoneVerified.
  ///
  /// In vi, this message translates to:
  /// **'SĐT đã xác minh'**
  String get membersPhoneVerified;

  /// No description provided for @membersNoElo.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có Elo'**
  String get membersNoElo;

  /// No description provided for @membersApproveIntoClub.
  ///
  /// In vi, this message translates to:
  /// **'Duyệt vào CLB'**
  String get membersApproveIntoClub;

  /// No description provided for @membersApprovedStamp.
  ///
  /// In vi, this message translates to:
  /// **'ĐÃ DUYỆT'**
  String get membersApprovedStamp;

  /// No description provided for @membersJoinRequests.
  ///
  /// In vi, this message translates to:
  /// **'Yêu cầu tham gia'**
  String get membersJoinRequests;

  /// No description provided for @membersList.
  ///
  /// In vi, this message translates to:
  /// **'Danh sách'**
  String get membersList;

  /// No description provided for @membersResults.
  ///
  /// In vi, this message translates to:
  /// **'{count} kết quả'**
  String membersResults(int count);

  /// No description provided for @membersNoMatch.
  ///
  /// In vi, this message translates to:
  /// **'Không có thành viên khớp bộ lọc'**
  String get membersNoMatch;

  /// No description provided for @membersLoadMoreToast.
  ///
  /// In vi, this message translates to:
  /// **'{names} — tải thêm ở bản sau'**
  String membersLoadMoreToast(String names);

  /// No description provided for @membersShowMore.
  ///
  /// In vi, this message translates to:
  /// **'Xem thêm {count} thành viên'**
  String membersShowMore(int count);

  /// No description provided for @membersRolePro.
  ///
  /// In vi, this message translates to:
  /// **'Chuyên môn'**
  String get membersRolePro;

  /// No description provided for @membersNew.
  ///
  /// In vi, this message translates to:
  /// **'Mới'**
  String get membersNew;

  /// No description provided for @membersYouSuffix.
  ///
  /// In vi, this message translates to:
  /// **' (bạn)'**
  String get membersYouSuffix;

  /// No description provided for @membersUnrankedNew.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có hạng · vừa tham gia'**
  String get membersUnrankedNew;

  /// No description provided for @membersTreasurerLimit.
  ///
  /// In vi, this message translates to:
  /// **' · duyệt ≤ 2tr'**
  String get membersTreasurerLimit;

  /// No description provided for @membersRestricted.
  ///
  /// In vi, this message translates to:
  /// **' · bị hạn chế'**
  String get membersRestricted;

  /// No description provided for @membersViewDebt.
  ///
  /// In vi, this message translates to:
  /// **'Xem công nợ {name}'**
  String membersViewDebt(String name);

  /// No description provided for @membersDebt.
  ///
  /// In vi, this message translates to:
  /// **'Nợ {amount}'**
  String membersDebt(String amount);

  /// No description provided for @membersInviteByQr.
  ///
  /// In vi, this message translates to:
  /// **'Mời bằng QR'**
  String get membersInviteByQr;

  /// No description provided for @postCreateEmptyToast.
  ///
  /// In vi, this message translates to:
  /// **'Viết vài dòng trước khi đăng nhé'**
  String get postCreateEmptyToast;

  /// No description provided for @postCreatePostedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã đăng lên Bảng tin {club}'**
  String postCreatePostedToast(String club);

  /// No description provided for @postCreateAudienceTitle.
  ///
  /// In vi, this message translates to:
  /// **'Ai xem được bài này?'**
  String get postCreateAudienceTitle;

  /// No description provided for @postCreateAudienceSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Bài luôn thuộc về một CLB. Bạn chọn phạm vi hiển thị.'**
  String get postCreateAudienceSubtitle;

  /// No description provided for @postCreateAudienceMembers.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên CLB'**
  String get postCreateAudienceMembers;

  /// No description provided for @postCreateAudienceMembersSub.
  ///
  /// In vi, this message translates to:
  /// **'{count} người trong {club}'**
  String postCreateAudienceMembersSub(int count, String club);

  /// No description provided for @postCreateAudiencePublic.
  ///
  /// In vi, this message translates to:
  /// **'Công khai'**
  String get postCreateAudiencePublic;

  /// No description provided for @postCreateAudiencePublicSub.
  ///
  /// In vi, this message translates to:
  /// **'Hiện cả ở Khám phá cho người ngoài CLB'**
  String get postCreateAudiencePublicSub;

  /// No description provided for @postCreateMatchSheetTitle.
  ///
  /// In vi, this message translates to:
  /// **'Gắn trận đấu'**
  String get postCreateMatchSheetTitle;

  /// No description provided for @postCreateMatchSheetSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Trận xếp hạng đã xác nhận của bạn'**
  String get postCreateMatchSheetSubtitle;

  /// No description provided for @postCreateTagVenue.
  ///
  /// In vi, this message translates to:
  /// **'Gắn sân'**
  String get postCreateTagVenue;

  /// No description provided for @postCreateNearest.
  ///
  /// In vi, this message translates to:
  /// **'Gần bạn nhất'**
  String get postCreateNearest;

  /// No description provided for @postCreateTagFriends.
  ///
  /// In vi, this message translates to:
  /// **'Gắn bạn bè'**
  String get postCreateTagFriends;

  /// No description provided for @postCreateFriendSearchHint.
  ///
  /// In vi, this message translates to:
  /// **'Tìm thành viên CLB'**
  String get postCreateFriendSearchHint;

  /// No description provided for @postCreateNoMemberFound.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy thành viên'**
  String get postCreateNoMemberFound;

  /// No description provided for @postCreateTagCount.
  ///
  /// In vi, this message translates to:
  /// **'Gắn {count} người'**
  String postCreateTagCount(int count);

  /// No description provided for @postCreateTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tạo bài viết'**
  String get postCreateTitle;

  /// No description provided for @postCreateSaving.
  ///
  /// In vi, this message translates to:
  /// **'Đang lưu…'**
  String get postCreateSaving;

  /// No description provided for @postCreateDraftSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu nháp'**
  String get postCreateDraftSaved;

  /// No description provided for @postCreatePublish.
  ///
  /// In vi, this message translates to:
  /// **'Đăng'**
  String get postCreatePublish;

  /// No description provided for @postCreatePublicInExplore.
  ///
  /// In vi, this message translates to:
  /// **'Công khai trong Khám phá'**
  String get postCreatePublicInExplore;

  /// No description provided for @postCreateMembersOf.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên {club}'**
  String postCreateMembersOf(String club);

  /// No description provided for @postCreateTypeLabel.
  ///
  /// In vi, this message translates to:
  /// **'LOẠI BÀI'**
  String get postCreateTypeLabel;

  /// No description provided for @postCreateMedia.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh & video'**
  String get postCreateMedia;

  /// No description provided for @postCreateVideoLimit.
  ///
  /// In vi, this message translates to:
  /// **'Video tối đa {seconds} giây'**
  String postCreateVideoLimit(int seconds);

  /// No description provided for @postCreateSmashSpeedSoon.
  ///
  /// In vi, this message translates to:
  /// **'Đo tốc độ smash · Sắp có'**
  String get postCreateSmashSpeedSoon;

  /// No description provided for @postCreateOutOfScope.
  ///
  /// In vi, this message translates to:
  /// **'Ngoài phạm vi bản đầu'**
  String get postCreateOutOfScope;

  /// No description provided for @postCreateUntag.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ gắn'**
  String get postCreateUntag;

  /// No description provided for @postCreateAttachments.
  ///
  /// In vi, this message translates to:
  /// **'Gắn kèm'**
  String get postCreateAttachments;

  /// No description provided for @postCreateNotifyMembers.
  ///
  /// In vi, this message translates to:
  /// **'Báo cho thành viên'**
  String get postCreateNotifyMembers;

  /// No description provided for @postCreateNotifyMembersSub.
  ///
  /// In vi, this message translates to:
  /// **'Gửi thông báo tới {count} thành viên'**
  String postCreateNotifyMembersSub(int count);

  /// No description provided for @postCreateAllowComments.
  ///
  /// In vi, this message translates to:
  /// **'Cho phép bình luận'**
  String get postCreateAllowComments;

  /// No description provided for @postCreateAllowCommentsSub.
  ///
  /// In vi, this message translates to:
  /// **'Tắt nếu chỉ là thông báo'**
  String get postCreateAllowCommentsSub;

  /// No description provided for @clubWidgetsMatchPercent.
  ///
  /// In vi, this message translates to:
  /// **'Độ khớp {percent}%'**
  String clubWidgetsMatchPercent(int percent);

  /// No description provided for @clubWidgetsMatch.
  ///
  /// In vi, this message translates to:
  /// **'khớp'**
  String get clubWidgetsMatch;

  /// No description provided for @clubWidgetsYou.
  ///
  /// In vi, this message translates to:
  /// **'Bạn'**
  String get clubWidgetsYou;

  /// No description provided for @clubWidgetsDoublesRanked.
  ///
  /// In vi, this message translates to:
  /// **'Đôi nam · Xếp hạng'**
  String get clubWidgetsDoublesRanked;

  /// No description provided for @clubWidgetsVenuePrefix.
  ///
  /// In vi, this message translates to:
  /// **'Sân '**
  String get clubWidgetsVenuePrefix;

  /// No description provided for @clubWidgetsWin.
  ///
  /// In vi, this message translates to:
  /// **'THẮNG'**
  String get clubWidgetsWin;

  /// No description provided for @clubWidgetsExpectedWin.
  ///
  /// In vi, this message translates to:
  /// **'Kỳ vọng thắng {percent}% · K = 32'**
  String clubWidgetsExpectedWin(String percent);

  /// No description provided for @clubWidgetsViewLeaderboard.
  ///
  /// In vi, this message translates to:
  /// **'Xem bảng xếp hạng ›'**
  String get clubWidgetsViewLeaderboard;

  /// No description provided for @clubWidgetsAuthor.
  ///
  /// In vi, this message translates to:
  /// **'Tác giả'**
  String get clubWidgetsAuthor;

  /// No description provided for @clubWidgetsReply.
  ///
  /// In vi, this message translates to:
  /// **'Trả lời'**
  String get clubWidgetsReply;

  /// No description provided for @clubWidgetsLiked.
  ///
  /// In vi, this message translates to:
  /// **'Đã thích'**
  String get clubWidgetsLiked;

  /// No description provided for @clubWidgetsLike.
  ///
  /// In vi, this message translates to:
  /// **'Thích'**
  String get clubWidgetsLike;

  /// No description provided for @clubWidgetsVideoUploaded.
  ///
  /// In vi, this message translates to:
  /// **'Tải video xong · {duration}'**
  String clubWidgetsVideoUploaded(String duration);

  /// No description provided for @clubWidgetsUploadCancelled.
  ///
  /// In vi, this message translates to:
  /// **'Đã huỷ tải lên'**
  String get clubWidgetsUploadCancelled;

  /// No description provided for @clubWidgetsAddRally.
  ///
  /// In vi, this message translates to:
  /// **'Thêm pha cầu của bạn'**
  String get clubWidgetsAddRally;

  /// No description provided for @clubWidgetsMediaLimits.
  ///
  /// In vi, this message translates to:
  /// **'MP4, MOV · tối đa 200 MB · hoặc tối đa 10 ảnh'**
  String get clubWidgetsMediaLimits;

  /// No description provided for @clubWidgetsPickVideo.
  ///
  /// In vi, this message translates to:
  /// **'Chọn video'**
  String get clubWidgetsPickVideo;

  /// No description provided for @clubWidgetsPhoto.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh'**
  String get clubWidgetsPhoto;

  /// No description provided for @clubWidgetsPhotoLibraryNote.
  ///
  /// In vi, this message translates to:
  /// **'Thư viện ảnh sẽ mở trên thiết bị thật'**
  String get clubWidgetsPhotoLibraryNote;

  /// No description provided for @clubWidgetsUploading.
  ///
  /// In vi, this message translates to:
  /// **'đang tải lên'**
  String get clubWidgetsUploading;

  /// No description provided for @clubWidgetsProcessing.
  ///
  /// In vi, this message translates to:
  /// **'đang xử lý'**
  String get clubWidgetsProcessing;

  /// No description provided for @clubWidgetsReady.
  ///
  /// In vi, this message translates to:
  /// **'Sẵn sàng'**
  String get clubWidgetsReady;

  /// No description provided for @clubWidgetsDeleteVideo.
  ///
  /// In vi, this message translates to:
  /// **'Xoá video'**
  String get clubWidgetsDeleteVideo;

  /// No description provided for @clubWidgetsPickCover.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ảnh bìa'**
  String get clubWidgetsPickCover;

  /// No description provided for @clubWidgetsCoverPicked.
  ///
  /// In vi, this message translates to:
  /// **'Đã chọn khung hình {time} làm ảnh bìa'**
  String clubWidgetsCoverPicked(String time);

  /// No description provided for @clubWidgetsTrim.
  ///
  /// In vi, this message translates to:
  /// **'Cắt đoạn'**
  String get clubWidgetsTrim;

  /// No description provided for @clubWidgetsTrimComingSoon.
  ///
  /// In vi, this message translates to:
  /// **'Cắt đoạn video sẽ có ở bản sau'**
  String get clubWidgetsTrimComingSoon;

  /// No description provided for @clubWidgetsPlayVideo.
  ///
  /// In vi, this message translates to:
  /// **'Phát video'**
  String get clubWidgetsPlayVideo;

  /// No description provided for @calendarDowMon.
  ///
  /// In vi, this message translates to:
  /// **'Thứ Hai'**
  String get calendarDowMon;

  /// No description provided for @calendarDowTue.
  ///
  /// In vi, this message translates to:
  /// **'Thứ Ba'**
  String get calendarDowTue;

  /// No description provided for @calendarDowWed.
  ///
  /// In vi, this message translates to:
  /// **'Thứ Tư'**
  String get calendarDowWed;

  /// No description provided for @calendarDowThu.
  ///
  /// In vi, this message translates to:
  /// **'Thứ Năm'**
  String get calendarDowThu;

  /// No description provided for @calendarDowFri.
  ///
  /// In vi, this message translates to:
  /// **'Thứ Sáu'**
  String get calendarDowFri;

  /// No description provided for @calendarDowSat.
  ///
  /// In vi, this message translates to:
  /// **'Thứ Bảy'**
  String get calendarDowSat;

  /// No description provided for @calendarDowSun.
  ///
  /// In vi, this message translates to:
  /// **'Chủ nhật'**
  String get calendarDowSun;

  /// No description provided for @calendarDowShortMon.
  ///
  /// In vi, this message translates to:
  /// **'T2'**
  String get calendarDowShortMon;

  /// No description provided for @calendarDowShortTue.
  ///
  /// In vi, this message translates to:
  /// **'T3'**
  String get calendarDowShortTue;

  /// No description provided for @calendarDowShortWed.
  ///
  /// In vi, this message translates to:
  /// **'T4'**
  String get calendarDowShortWed;

  /// No description provided for @calendarDowShortThu.
  ///
  /// In vi, this message translates to:
  /// **'T5'**
  String get calendarDowShortThu;

  /// No description provided for @calendarDowShortFri.
  ///
  /// In vi, this message translates to:
  /// **'T6'**
  String get calendarDowShortFri;

  /// No description provided for @calendarDowShortSat.
  ///
  /// In vi, this message translates to:
  /// **'T7'**
  String get calendarDowShortSat;

  /// No description provided for @calendarDowShortSun.
  ///
  /// In vi, this message translates to:
  /// **'CN'**
  String get calendarDowShortSun;

  /// No description provided for @calendarKicker.
  ///
  /// In vi, this message translates to:
  /// **'Tuần {week} · Tháng {monthYear}'**
  String calendarKicker(String week, String monthYear);

  /// No description provided for @calendarTitle.
  ///
  /// In vi, this message translates to:
  /// **'Lịch đấu'**
  String get calendarTitle;

  /// No description provided for @calendarViewWeek.
  ///
  /// In vi, this message translates to:
  /// **'Theo tuần'**
  String get calendarViewWeek;

  /// No description provided for @calendarViewMonth.
  ///
  /// In vi, this message translates to:
  /// **'Theo tháng'**
  String get calendarViewMonth;

  /// No description provided for @calendarViewList.
  ///
  /// In vi, this message translates to:
  /// **'Danh sách'**
  String get calendarViewList;

  /// No description provided for @calendarFilterReserved.
  ///
  /// In vi, this message translates to:
  /// **'Đã giữ chỗ'**
  String get calendarFilterReserved;

  /// No description provided for @calendarFilterSlots.
  ///
  /// In vi, this message translates to:
  /// **'Còn slot'**
  String get calendarFilterSlots;

  /// No description provided for @calendarTomorrow.
  ///
  /// In vi, this message translates to:
  /// **'Ngày mai'**
  String get calendarTomorrow;

  /// No description provided for @calendarYesterday.
  ///
  /// In vi, this message translates to:
  /// **'Hôm qua'**
  String get calendarYesterday;

  /// No description provided for @calendarPrevWeek.
  ///
  /// In vi, this message translates to:
  /// **'Tuần trước'**
  String get calendarPrevWeek;

  /// No description provided for @calendarNextWeek.
  ///
  /// In vi, this message translates to:
  /// **'Tuần sau'**
  String get calendarNextWeek;

  /// No description provided for @calendarLegendReserved.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã giữ chỗ'**
  String get calendarLegendReserved;

  /// No description provided for @calendarLegendMyClub.
  ///
  /// In vi, this message translates to:
  /// **'CLB của bạn'**
  String get calendarLegendMyClub;

  /// No description provided for @calendarLegendOpen.
  ///
  /// In vi, this message translates to:
  /// **'Kèo mở · CLB khác'**
  String get calendarLegendOpen;

  /// No description provided for @calendarLegendPast.
  ///
  /// In vi, this message translates to:
  /// **'Đã qua'**
  String get calendarLegendPast;

  /// No description provided for @calendarSessionCountParen.
  ///
  /// In vi, this message translates to:
  /// **'({count} buổi)'**
  String calendarSessionCountParen(int count);

  /// No description provided for @calendarSessionCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} buổi'**
  String calendarSessionCount(int count);

  /// No description provided for @calendarMonthTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tháng {monthYear}'**
  String calendarMonthTitle(String monthYear);

  /// No description provided for @calendarMonthHint.
  ///
  /// In vi, this message translates to:
  /// **'Chạm vào một ngày để xem các buổi trong tuần đó.'**
  String get calendarMonthHint;

  /// No description provided for @calendarThisMorning.
  ///
  /// In vi, this message translates to:
  /// **'Sáng nay'**
  String get calendarThisMorning;

  /// No description provided for @calendarThisAfternoon.
  ///
  /// In vi, this message translates to:
  /// **'Chiều nay'**
  String get calendarThisAfternoon;

  /// No description provided for @calendarTonight.
  ///
  /// In vi, this message translates to:
  /// **'Tối nay'**
  String get calendarTonight;

  /// No description provided for @calendarMenuDetail.
  ///
  /// In vi, this message translates to:
  /// **'Xem chi tiết buổi'**
  String get calendarMenuDetail;

  /// No description provided for @calendarMenuAddToCalendar.
  ///
  /// In vi, this message translates to:
  /// **'Thêm vào lịch điện thoại'**
  String get calendarMenuAddToCalendar;

  /// No description provided for @calendarMenuAddedToCalendar.
  ///
  /// In vi, this message translates to:
  /// **'Đã thêm vào Lịch Google · nhắc trước 1 giờ'**
  String get calendarMenuAddedToCalendar;

  /// No description provided for @calendarMenuShareInvite.
  ///
  /// In vi, this message translates to:
  /// **'Chia sẻ link mời'**
  String get calendarMenuShareInvite;

  /// No description provided for @calendarInviteLinkCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép link mời vào buổi'**
  String get calendarInviteLinkCopied;

  /// No description provided for @calendarMenuCancelTicket.
  ///
  /// In vi, this message translates to:
  /// **'Hủy vé'**
  String get calendarMenuCancelTicket;

  /// No description provided for @calendarMenuCancelTicketHint.
  ///
  /// In vi, this message translates to:
  /// **'Hủy trước 15:30 hôm nay để không mất phí — mở chi tiết buổi để hủy vé'**
  String get calendarMenuCancelTicketHint;

  /// No description provided for @calendarDaySemantics.
  ///
  /// In vi, this message translates to:
  /// **'{weekday} {date} · {count} buổi'**
  String calendarDaySemantics(String weekday, String date, int count);

  /// No description provided for @calendarReservedSlot.
  ///
  /// In vi, this message translates to:
  /// **'Đã giữ chỗ · slot #{slot}'**
  String calendarReservedSlot(String slot);

  /// No description provided for @calendarInviteQr.
  ///
  /// In vi, this message translates to:
  /// **'Mời bằng QR'**
  String get calendarInviteQr;

  /// No description provided for @calendarRegistered.
  ///
  /// In vi, this message translates to:
  /// **'Đã đăng ký '**
  String get calendarRegistered;

  /// No description provided for @calendarSpotsLeft.
  ///
  /// In vi, this message translates to:
  /// **'Còn {count} chỗ!'**
  String calendarSpotsLeft(int count);

  /// No description provided for @calendarEstimatePerPerson.
  ///
  /// In vi, this message translates to:
  /// **'Dự kiến / người'**
  String get calendarEstimatePerPerson;

  /// No description provided for @calendarDetailCheckIn.
  ///
  /// In vi, this message translates to:
  /// **'Chi tiết & điểm danh'**
  String get calendarDetailCheckIn;

  /// No description provided for @calendarDirections.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ đường'**
  String get calendarDirections;

  /// No description provided for @calendarOpenMaps.
  ///
  /// In vi, this message translates to:
  /// **'Mở Google Maps: {venue} · khoảng 4 phút đi xe máy'**
  String calendarOpenMaps(String venue);

  /// No description provided for @calendarEnded.
  ///
  /// In vi, this message translates to:
  /// **'Đã kết thúc'**
  String get calendarEnded;

  /// No description provided for @calendarPastMeta.
  ///
  /// In vi, this message translates to:
  /// **'{club} · {venue} · {filled}/{cap} người'**
  String calendarPastMeta(String club, String venue, int filled, int cap);

  /// No description provided for @calendarResultsElo.
  ///
  /// In vi, this message translates to:
  /// **'Kết quả & Elo'**
  String get calendarResultsElo;

  /// No description provided for @calendarFull.
  ///
  /// In vi, this message translates to:
  /// **'Hết chỗ {filled}/{cap}'**
  String calendarFull(int filled, int cap);

  /// No description provided for @calendarSlotsLeft.
  ///
  /// In vi, this message translates to:
  /// **'Còn {left}/{cap} slot'**
  String calendarSlotsLeft(int left, int cap);

  /// No description provided for @calendarWaitlist.
  ///
  /// In vi, this message translates to:
  /// **'Hàng chờ: {count} người'**
  String calendarWaitlist(int count);

  /// No description provided for @calendarWaitlistAutoPromote.
  ///
  /// In vi, this message translates to:
  /// **'Người đầu hàng chờ tự động lên khi có người hủy'**
  String get calendarWaitlistAutoPromote;

  /// No description provided for @calendarSettleAfter.
  ///
  /// In vi, this message translates to:
  /// **'Tất toán sau buổi theo người check-in'**
  String get calendarSettleAfter;

  /// No description provided for @calendarFixedFee.
  ///
  /// In vi, this message translates to:
  /// **'Phí cố định'**
  String get calendarFixedFee;

  /// No description provided for @calendarJoinWaitlist.
  ///
  /// In vi, this message translates to:
  /// **'Vào hàng chờ'**
  String get calendarJoinWaitlist;

  /// No description provided for @calendarJoinedWaitlist.
  ///
  /// In vi, this message translates to:
  /// **'Đã vào hàng chờ · bạn đứng thứ #{position}. Tự động lên khi có người hủy.'**
  String calendarJoinedWaitlist(int position);

  /// No description provided for @calendarRegisterFee.
  ///
  /// In vi, this message translates to:
  /// **'Đăng ký · {fee}'**
  String calendarRegisterFee(String fee);

  /// No description provided for @calendarReservedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã giữ chỗ · {title} {when}'**
  String calendarReservedToast(String title, String when);

  /// No description provided for @calendarDetail.
  ///
  /// In vi, this message translates to:
  /// **'Chi tiết'**
  String get calendarDetail;

  /// No description provided for @calendarViewVenue.
  ///
  /// In vi, this message translates to:
  /// **'Xem sân'**
  String get calendarViewVenue;

  /// No description provided for @calendarEmptyDay.
  ///
  /// In vi, this message translates to:
  /// **'{weekday} {date} chưa có buổi nào'**
  String calendarEmptyDay(String weekday, String date);

  /// No description provided for @calendarEmptyFiltered.
  ///
  /// In vi, this message translates to:
  /// **'Không có buổi phù hợp bộ lọc. Thử chọn \"Tất cả\".'**
  String get calendarEmptyFiltered;

  /// No description provided for @calendarEmptyHint.
  ///
  /// In vi, this message translates to:
  /// **'Rủ anh em CLB một kèo nhé — tạo buổi chỉ mất 1 phút.'**
  String get calendarEmptyHint;

  /// No description provided for @calendarCreateOnDay.
  ///
  /// In vi, this message translates to:
  /// **'Tạo buổi ngày này'**
  String get calendarCreateOnDay;

  /// No description provided for @calendarFabSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Tạo buổi giao lưu'**
  String get calendarFabSemantics;

  /// No description provided for @calendarFab.
  ///
  /// In vi, this message translates to:
  /// **'Tạo buổi'**
  String get calendarFab;

  /// No description provided for @sessionCreateLevelAny.
  ///
  /// In vi, this message translates to:
  /// **'Mọi hạng'**
  String get sessionCreateLevelAny;

  /// No description provided for @sessionCreateLevelUnlimited.
  ///
  /// In vi, this message translates to:
  /// **'Không giới hạn'**
  String get sessionCreateLevelUnlimited;

  /// No description provided for @sessionCreateLevelSilverGold.
  ///
  /// In vi, this message translates to:
  /// **'Bạc – Vàng'**
  String get sessionCreateLevelSilverGold;

  /// No description provided for @sessionCreateLevelGoldPlatinum.
  ///
  /// In vi, this message translates to:
  /// **'Vàng – Bạch Kim'**
  String get sessionCreateLevelGoldPlatinum;

  /// No description provided for @sessionCreateLevelPlatinumUp.
  ///
  /// In vi, this message translates to:
  /// **'Bạch Kim trở lên'**
  String get sessionCreateLevelPlatinumUp;

  /// No description provided for @sessionCreateTagShuttleMachine.
  ///
  /// In vi, this message translates to:
  /// **'Có máy bắn cầu'**
  String get sessionCreateTagShuttleMachine;

  /// No description provided for @sessionCreateTagDinner.
  ///
  /// In vi, this message translates to:
  /// **'Ăn tối sau buổi'**
  String get sessionCreateTagDinner;

  /// No description provided for @sessionCreateTagOwnRacket.
  ///
  /// In vi, this message translates to:
  /// **'Tự túc vợt'**
  String get sessionCreateTagOwnRacket;

  /// No description provided for @sessionCreateTagWarmUp.
  ///
  /// In vi, this message translates to:
  /// **'Khởi động kỹ'**
  String get sessionCreateTagWarmUp;

  /// No description provided for @sessionCreateMinOneCourt.
  ///
  /// In vi, this message translates to:
  /// **'Cần chọn ít nhất 1 sân'**
  String get sessionCreateMinOneCourt;

  /// No description provided for @sessionCreateMinPlayers.
  ///
  /// In vi, this message translates to:
  /// **'Tối thiểu {min} người cho {courts} sân'**
  String sessionCreateMinPlayers(int min, int courts);

  /// No description provided for @sessionCreatePickHostTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chọn đơn vị tổ chức'**
  String get sessionCreatePickHostTitle;

  /// No description provided for @sessionCreatePickHostSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Bạn có quyền tạo buổi ở các CLB sau'**
  String get sessionCreatePickHostSubtitle;

  /// No description provided for @sessionCreateHostFund.
  ///
  /// In vi, this message translates to:
  /// **'{role} · quỹ {amount}'**
  String sessionCreateHostFund(String role, String amount);

  /// No description provided for @sessionCreateHostFundAvailableSuffix.
  ///
  /// In vi, this message translates to:
  /// **' khả dụng'**
  String get sessionCreateHostFundAvailableSuffix;

  /// No description provided for @sessionCreateHostPicked.
  ///
  /// In vi, this message translates to:
  /// **'Tổ chức bởi {name}'**
  String sessionCreateHostPicked(String name);

  /// No description provided for @sessionCreatePickDateTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ngày'**
  String get sessionCreatePickDateTitle;

  /// No description provided for @sessionCreatePickDateSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Ngày CLB thường chơi được đánh dấu'**
  String get sessionCreatePickDateSubtitle;

  /// No description provided for @sessionCreateTimeSlot.
  ///
  /// In vi, this message translates to:
  /// **'Khung giờ'**
  String get sessionCreateTimeSlot;

  /// No description provided for @sessionCreatePickTimeSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Giờ cao điểm 17:00 – 22:00 · 120.000 ₫/h, giờ thường 90.000 ₫/h'**
  String get sessionCreatePickTimeSubtitle;

  /// No description provided for @sessionCreatePeak.
  ///
  /// In vi, this message translates to:
  /// **'Cao điểm'**
  String get sessionCreatePeak;

  /// No description provided for @sessionCreateOffPeak.
  ///
  /// In vi, this message translates to:
  /// **'Giờ thường'**
  String get sessionCreateOffPeak;

  /// No description provided for @sessionCreateNameRequired.
  ///
  /// In vi, this message translates to:
  /// **'Đặt tên cho buổi giao lưu trước khi tạo'**
  String get sessionCreateNameRequired;

  /// No description provided for @sessionCreateCreated.
  ///
  /// In vi, this message translates to:
  /// **'Đã tạo buổi · đã gửi thông báo tới 24 thành viên'**
  String get sessionCreateCreated;

  /// No description provided for @sessionCreateNotifyPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Thông báo sẽ gửi tới '**
  String get sessionCreateNotifyPrefix;

  /// No description provided for @sessionCreateNotifyMembers.
  ///
  /// In vi, this message translates to:
  /// **'{members} thành viên'**
  String sessionCreateNotifyMembers(String members);

  /// No description provided for @sessionCreateNotifySuffix.
  ///
  /// In vi, this message translates to:
  /// **' CLB'**
  String get sessionCreateNotifySuffix;

  /// No description provided for @sessionCreateTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tạo buổi giao lưu'**
  String get sessionCreateTitle;

  /// No description provided for @sessionCreateSaveDraft.
  ///
  /// In vi, this message translates to:
  /// **'Lưu nháp'**
  String get sessionCreateSaveDraft;

  /// No description provided for @sessionCreateDraftSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu nháp · tiếp tục bất cứ lúc nào từ Lịch đấu'**
  String get sessionCreateDraftSaved;

  /// No description provided for @sessionCreatePreview.
  ///
  /// In vi, this message translates to:
  /// **'Xem trước'**
  String get sessionCreatePreview;

  /// No description provided for @sessionCreatePreviewToast.
  ///
  /// In vi, this message translates to:
  /// **'Xem trước: thẻ buổi hiển thị như trong Lịch đấu'**
  String get sessionCreatePreviewToast;

  /// No description provided for @sessionCreateStepHost.
  ///
  /// In vi, this message translates to:
  /// **'Đơn vị tổ chức'**
  String get sessionCreateStepHost;

  /// No description provided for @sessionCreateRequired.
  ///
  /// In vi, this message translates to:
  /// **'Bắt buộc'**
  String get sessionCreateRequired;

  /// No description provided for @sessionCreateChange.
  ///
  /// In vi, this message translates to:
  /// **'Đổi'**
  String get sessionCreateChange;

  /// No description provided for @sessionCreateAvailableFund.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ khả dụng'**
  String get sessionCreateAvailableFund;

  /// No description provided for @sessionCreateOpenToGuests.
  ///
  /// In vi, this message translates to:
  /// **'Mở cho người ngoài CLB'**
  String get sessionCreateOpenToGuests;

  /// No description provided for @sessionCreateOpenToGuestsHint.
  ///
  /// In vi, this message translates to:
  /// **'Hiện ở Khám phá · giới hạn Elo '**
  String get sessionCreateOpenToGuestsHint;

  /// No description provided for @sessionCreateStepInfo.
  ///
  /// In vi, this message translates to:
  /// **'Thông tin buổi'**
  String get sessionCreateStepInfo;

  /// No description provided for @sessionCreateNameLabel.
  ///
  /// In vi, this message translates to:
  /// **'Tên buổi giao lưu'**
  String get sessionCreateNameLabel;

  /// No description provided for @sessionCreateRecommendedLevel.
  ///
  /// In vi, this message translates to:
  /// **'Hạng khuyến nghị'**
  String get sessionCreateRecommendedLevel;

  /// No description provided for @sessionCreateByClubElo.
  ///
  /// In vi, this message translates to:
  /// **'theo Elo CLB'**
  String get sessionCreateByClubElo;

  /// No description provided for @sessionCreateRated.
  ///
  /// In vi, this message translates to:
  /// **'Tính Elo cho các trận'**
  String get sessionCreateRated;

  /// No description provided for @sessionCreateRatedHint.
  ///
  /// In vi, this message translates to:
  /// **'Trận xếp hạng · hệ số K = 32 · ghép cặp cân bằng'**
  String get sessionCreateRatedHint;

  /// No description provided for @sessionCreateStepTimePlace.
  ///
  /// In vi, this message translates to:
  /// **'Thời gian & địa điểm'**
  String get sessionCreateStepTimePlace;

  /// No description provided for @sessionCreateDate.
  ///
  /// In vi, this message translates to:
  /// **'Ngày'**
  String get sessionCreateDate;

  /// No description provided for @sessionCreateRepeatWeekly.
  ///
  /// In vi, this message translates to:
  /// **'Lặp lại hằng tuần vào '**
  String get sessionCreateRepeatWeekly;

  /// No description provided for @sessionCreateFavoriteVenue.
  ///
  /// In vi, this message translates to:
  /// **'Sân quen'**
  String get sessionCreateFavoriteVenue;

  /// No description provided for @sessionCreateChangeVenue.
  ///
  /// In vi, this message translates to:
  /// **'Đổi sân'**
  String get sessionCreateChangeVenue;

  /// No description provided for @sessionCreateRatePeakSuffix.
  ///
  /// In vi, this message translates to:
  /// **' giờ cao điểm'**
  String get sessionCreateRatePeakSuffix;

  /// No description provided for @sessionCreateRateOffPeakSuffix.
  ///
  /// In vi, this message translates to:
  /// **' giờ thường'**
  String get sessionCreateRateOffPeakSuffix;

  /// No description provided for @sessionCreatePickCourts.
  ///
  /// In vi, this message translates to:
  /// **'Chọn sân '**
  String get sessionCreatePickCourts;

  /// No description provided for @sessionCreateCourtCount.
  ///
  /// In vi, this message translates to:
  /// **'({count} sân)'**
  String sessionCreateCourtCount(int count);

  /// No description provided for @sessionCreateCourtBusy.
  ///
  /// In vi, this message translates to:
  /// **'Sân {n} đã có người đặt'**
  String sessionCreateCourtBusy(int n);

  /// No description provided for @sessionCreateCourtLabel.
  ///
  /// In vi, this message translates to:
  /// **'Sân {n}'**
  String sessionCreateCourtLabel(int n);

  /// No description provided for @sessionCreateCourtBusySuffix.
  ///
  /// In vi, this message translates to:
  /// **' đã có người đặt'**
  String get sessionCreateCourtBusySuffix;

  /// No description provided for @sessionCreateStepPlayers.
  ///
  /// In vi, this message translates to:
  /// **'Người chơi & đăng ký'**
  String get sessionCreateStepPlayers;

  /// No description provided for @sessionCreateSlots.
  ///
  /// In vi, this message translates to:
  /// **'Số slot'**
  String get sessionCreateSlots;

  /// No description provided for @sessionCreatePerCourtHint.
  ///
  /// In vi, this message translates to:
  /// **'{ratio} người/sân · nên 5–6 để luân phiên'**
  String sessionCreatePerCourtHint(String ratio);

  /// No description provided for @sessionCreateDecrease.
  ///
  /// In vi, this message translates to:
  /// **'Giảm'**
  String get sessionCreateDecrease;

  /// No description provided for @sessionCreateIncrease.
  ///
  /// In vi, this message translates to:
  /// **'Tăng'**
  String get sessionCreateIncrease;

  /// No description provided for @sessionCreateWaitlist.
  ///
  /// In vi, this message translates to:
  /// **'Mở hàng chờ'**
  String get sessionCreateWaitlist;

  /// No description provided for @sessionCreateWaitlistHint.
  ///
  /// In vi, this message translates to:
  /// **'Tối đa 4 người · tự động lên theo thứ tự khi có người hủy'**
  String get sessionCreateWaitlistHint;

  /// No description provided for @sessionCreateFreeCancel.
  ///
  /// In vi, this message translates to:
  /// **'Hủy miễn phí trước giờ chơi'**
  String get sessionCreateFreeCancel;

  /// No description provided for @sessionCreateHours.
  ///
  /// In vi, this message translates to:
  /// **'{hours} tiếng'**
  String sessionCreateHours(int hours);

  /// No description provided for @sessionCreateStepCost.
  ///
  /// In vi, this message translates to:
  /// **'Dự toán chi phí'**
  String get sessionCreateStepCost;

  /// No description provided for @sessionCreateAutoCalc.
  ///
  /// In vi, this message translates to:
  /// **'Tự tính'**
  String get sessionCreateAutoCalc;

  /// No description provided for @sessionCreateCourtFee.
  ///
  /// In vi, this message translates to:
  /// **'Tiền sân · '**
  String get sessionCreateCourtFee;

  /// No description provided for @sessionCreateCourtFormula.
  ///
  /// In vi, this message translates to:
  /// **'{courts} sân × {hours} giờ × {rate}'**
  String sessionCreateCourtFormula(int courts, int hours, String rate);

  /// No description provided for @sessionCreateWater.
  ///
  /// In vi, this message translates to:
  /// **'Nước uống'**
  String get sessionCreateWater;

  /// No description provided for @sessionCreateTotalCost.
  ///
  /// In vi, this message translates to:
  /// **'Tổng chi phí'**
  String get sessionCreateTotalCost;

  /// No description provided for @sessionCreateClubSubsidy.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ CLB bù'**
  String get sessionCreateClubSubsidy;

  /// No description provided for @sessionCreateFundHold.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ khả dụng {amount} · tạm giữ khi buổi được tạo'**
  String sessionCreateFundHold(String amount);

  /// No description provided for @sessionCreatePerPerson.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi người trả'**
  String get sessionCreatePerPerson;

  /// No description provided for @sessionCreateNoSubsidy.
  ///
  /// In vi, this message translates to:
  /// **'Không bù: '**
  String get sessionCreateNoSubsidy;

  /// No description provided for @sessionCreateSettleAfter.
  ///
  /// In vi, this message translates to:
  /// **'Tất toán sau buổi'**
  String get sessionCreateSettleAfter;

  /// No description provided for @sessionCreateSettleAfterDetail.
  ///
  /// In vi, this message translates to:
  /// **' theo số người đã check-in: trừ vào số dư cá nhân trong quỹ hoặc trả qua VietQR. App chỉ ghi sổ, tiền nằm ở tài khoản VietinBank của CLB.'**
  String get sessionCreateSettleAfterDetail;

  /// No description provided for @sessionCreateStepRules.
  ///
  /// In vi, this message translates to:
  /// **'Quy định & lưu ý'**
  String get sessionCreateStepRules;

  /// No description provided for @sessionCreateNotRequired.
  ///
  /// In vi, this message translates to:
  /// **'Không bắt buộc'**
  String get sessionCreateNotRequired;

  /// No description provided for @sessionDetailCountdown.
  ///
  /// In vi, this message translates to:
  /// **'Còn {time}'**
  String sessionDetailCountdown(String time);

  /// No description provided for @sessionDetailLive.
  ///
  /// In vi, this message translates to:
  /// **'Đang diễn ra'**
  String get sessionDetailLive;

  /// No description provided for @sessionDetailEnded.
  ///
  /// In vi, this message translates to:
  /// **'Đã kết thúc'**
  String get sessionDetailEnded;

  /// No description provided for @sessionDetailAlreadyCheckedIn.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã check-in lúc này rồi'**
  String get sessionDetailAlreadyCheckedIn;

  /// No description provided for @sessionDetailCheckInSuccess.
  ///
  /// In vi, this message translates to:
  /// **'Check-in thành công · cách sân 18 m'**
  String get sessionDetailCheckInSuccess;

  /// No description provided for @sessionDetailCancelTitle.
  ///
  /// In vi, this message translates to:
  /// **'Hủy giữ slot #{slot}?'**
  String sessionDetailCancelTitle(String slot);

  /// No description provided for @sessionDetailCancelBodyPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang hủy trước 15:30 nên '**
  String get sessionDetailCancelBodyPrefix;

  /// No description provided for @sessionDetailCancelBodyFree.
  ///
  /// In vi, this message translates to:
  /// **'không mất phí'**
  String get sessionDetailCancelBodyFree;

  /// No description provided for @sessionDetailCancelBodySuffix.
  ///
  /// In vi, this message translates to:
  /// **'. Slot sẽ mở lại cho người khác đăng ký (hàng chờ hiện trống).'**
  String get sessionDetailCancelBodySuffix;

  /// No description provided for @sessionDetailKeepSpot.
  ///
  /// In vi, this message translates to:
  /// **'Giữ chỗ'**
  String get sessionDetailKeepSpot;

  /// No description provided for @sessionDetailConfirmCancel.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận hủy'**
  String get sessionDetailConfirmCancel;

  /// No description provided for @sessionDetailCancelled.
  ///
  /// In vi, this message translates to:
  /// **'Đã hủy vé · slot #{slot} đã mở lại'**
  String sessionDetailCancelled(String slot);

  /// No description provided for @sessionDetailPairing.
  ///
  /// In vi, this message translates to:
  /// **'Ghép cặp & tạo trận'**
  String get sessionDetailPairing;

  /// No description provided for @sessionDetailPairingHint.
  ///
  /// In vi, this message translates to:
  /// **'Ban chuyên môn · chọn 4 người đã check-in, cân Elo'**
  String get sessionDetailPairingHint;

  /// No description provided for @sessionDetailRules.
  ///
  /// In vi, this message translates to:
  /// **'Lưu ý & quy định'**
  String get sessionDetailRules;

  /// No description provided for @sessionDetailRuleWarmUpPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Khởi động lúc '**
  String get sessionDetailRuleWarmUpPrefix;

  /// No description provided for @sessionDetailRuleWarmUpSuffix.
  ///
  /// In vi, this message translates to:
  /// **', bốc thăm cặp đấu đầu tiên.'**
  String get sessionDetailRuleWarmUpSuffix;

  /// No description provided for @sessionDetailRuleShuttlePrefix.
  ///
  /// In vi, this message translates to:
  /// **'Dùng quả cầu '**
  String get sessionDetailRuleShuttlePrefix;

  /// No description provided for @sessionDetailRuleShuttleSuffix.
  ///
  /// In vi, this message translates to:
  /// **', CLB mua sẵn (đã tính trong chi phí).'**
  String get sessionDetailRuleShuttleSuffix;

  /// No description provided for @sessionDetailRuleShoesPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Bắt buộc giày đế kếp '**
  String get sessionDetailRuleShoesPrefix;

  /// No description provided for @sessionDetailRuleShoesSuffix.
  ///
  /// In vi, this message translates to:
  /// **' để bảo vệ thảm.'**
  String get sessionDetailRuleShoesSuffix;

  /// No description provided for @sessionDetailTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chi tiết buổi giao lưu'**
  String get sessionDetailTitle;

  /// No description provided for @sessionDetailEditSession.
  ///
  /// In vi, this message translates to:
  /// **'Sửa buổi'**
  String get sessionDetailEditSession;

  /// No description provided for @sessionDetailOpenRegistration.
  ///
  /// In vi, this message translates to:
  /// **'ĐANG MỞ ĐĂNG KÝ'**
  String get sessionDetailOpenRegistration;

  /// No description provided for @sessionDetailCreatedBy.
  ///
  /// In vi, this message translates to:
  /// **'Tạo bởi '**
  String get sessionDetailCreatedBy;

  /// No description provided for @sessionDetailChairmanSuffix.
  ///
  /// In vi, this message translates to:
  /// **' · Chủ nhiệm'**
  String get sessionDetailChairmanSuffix;

  /// No description provided for @sessionDetailTime.
  ///
  /// In vi, this message translates to:
  /// **'Thời gian'**
  String get sessionDetailTime;

  /// No description provided for @sessionDetailCourt.
  ///
  /// In vi, this message translates to:
  /// **'Sân'**
  String get sessionDetailCourt;

  /// No description provided for @sessionDetailCourts.
  ///
  /// In vi, this message translates to:
  /// **'Sân {courtList}'**
  String sessionDetailCourts(String courtList);

  /// No description provided for @sessionDetailShuttle.
  ///
  /// In vi, this message translates to:
  /// **'Cầu {shuttle}'**
  String sessionDetailShuttle(String shuttle);

  /// No description provided for @sessionDetailMatch.
  ///
  /// In vi, this message translates to:
  /// **'Trận'**
  String get sessionDetailMatch;

  /// No description provided for @sessionDetailRanked.
  ///
  /// In vi, this message translates to:
  /// **'Xếp hạng'**
  String get sessionDetailRanked;

  /// No description provided for @sessionDetailGuests.
  ///
  /// In vi, this message translates to:
  /// **'Người ngoài CLB'**
  String get sessionDetailGuests;

  /// No description provided for @sessionDetailRegistrationOpen.
  ///
  /// In vi, this message translates to:
  /// **'Mở đăng ký'**
  String get sessionDetailRegistrationOpen;

  /// No description provided for @sessionDetailSlots.
  ///
  /// In vi, this message translates to:
  /// **'Slot'**
  String get sessionDetailSlots;

  /// No description provided for @sessionDetailSlotsChip.
  ///
  /// In vi, this message translates to:
  /// **'{filled}/{cap} · {count} đã check-in'**
  String sessionDetailSlotsChip(int filled, int cap, int count);

  /// No description provided for @sessionDetailYou.
  ///
  /// In vi, this message translates to:
  /// **'Bạn'**
  String get sessionDetailYou;

  /// No description provided for @sessionDetailCheckedInSuffix.
  ///
  /// In vi, this message translates to:
  /// **' · đã check-in'**
  String get sessionDetailCheckedInSuffix;

  /// No description provided for @sessionDetailInviteFriend.
  ///
  /// In vi, this message translates to:
  /// **'Mời bạn'**
  String get sessionDetailInviteFriend;

  /// No description provided for @sessionDetailSlotInviteCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép link mời vào slot #{slot}'**
  String sessionDetailSlotInviteCopied(String slot);

  /// No description provided for @sessionDetailCheckedIn.
  ///
  /// In vi, this message translates to:
  /// **'Đã check-in'**
  String get sessionDetailCheckedIn;

  /// No description provided for @sessionDetailChairman.
  ///
  /// In vi, this message translates to:
  /// **'Chủ nhiệm'**
  String get sessionDetailChairman;

  /// No description provided for @sessionDetailEmptySlot.
  ///
  /// In vi, this message translates to:
  /// **'Slot trống'**
  String get sessionDetailEmptySlot;

  /// No description provided for @sessionDetailInviteQr.
  ///
  /// In vi, this message translates to:
  /// **'Mời bằng QR'**
  String get sessionDetailInviteQr;

  /// No description provided for @sessionDetailOneSlotLeft.
  ///
  /// In vi, this message translates to:
  /// **'Còn 1 slot'**
  String get sessionDetailOneSlotLeft;

  /// No description provided for @sessionDetailCodePrefix.
  ///
  /// In vi, this message translates to:
  /// **'Mã '**
  String get sessionDetailCodePrefix;

  /// No description provided for @sessionDetailCodeSuffix.
  ///
  /// In vi, this message translates to:
  /// **' · người chơi quét và tự giữ slot'**
  String get sessionDetailCodeSuffix;

  /// No description provided for @sessionDetailRegistered.
  ///
  /// In vi, this message translates to:
  /// **'Đã đăng ký'**
  String get sessionDetailRegistered;

  /// No description provided for @sessionDetailWaitlist.
  ///
  /// In vi, this message translates to:
  /// **'Hàng chờ'**
  String get sessionDetailWaitlist;

  /// No description provided for @sessionDetailWaitlistEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa ai trong hàng chờ'**
  String get sessionDetailWaitlistEmpty;

  /// No description provided for @sessionDetailWaitlistEmptyHint.
  ///
  /// In vi, this message translates to:
  /// **'Khi đủ 8 slot, người đăng ký sau sẽ vào hàng chờ (tối đa 4) và tự động lên theo thứ tự khi có người hủy.'**
  String get sessionDetailWaitlistEmptyHint;

  /// No description provided for @sessionDetailNotifyMe.
  ///
  /// In vi, this message translates to:
  /// **'Báo cho tôi'**
  String get sessionDetailNotifyMe;

  /// No description provided for @sessionDetailNotifyMeToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã bật thông báo khi có người vào hàng chờ'**
  String get sessionDetailNotifyMeToast;

  /// No description provided for @sessionDetailDirections.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ đường'**
  String get sessionDetailDirections;

  /// No description provided for @sessionDetailOpenMaps.
  ///
  /// In vi, this message translates to:
  /// **'Mở Google Maps chỉ đường tới {venue}'**
  String sessionDetailOpenMaps(String venue);

  /// No description provided for @sessionDetailCourtFee.
  ///
  /// In vi, this message translates to:
  /// **'Tiền sân'**
  String get sessionDetailCourtFee;

  /// No description provided for @sessionDetailCourtFormula.
  ///
  /// In vi, this message translates to:
  /// **'{courts} sân × {hours} giờ × {rate}'**
  String sessionDetailCourtFormula(int courts, int hours, String rate);

  /// No description provided for @sessionDetailWater.
  ///
  /// In vi, this message translates to:
  /// **'Nước uống'**
  String get sessionDetailWater;

  /// No description provided for @sessionDetailCostTransparency.
  ///
  /// In vi, this message translates to:
  /// **'Minh bạch chi phí'**
  String get sessionDetailCostTransparency;

  /// No description provided for @sessionDetailSettleAfter.
  ///
  /// In vi, this message translates to:
  /// **'Tất toán sau buổi'**
  String get sessionDetailSettleAfter;

  /// No description provided for @sessionDetailTotalCost.
  ///
  /// In vi, this message translates to:
  /// **'Tổng chi phí'**
  String get sessionDetailTotalCost;

  /// No description provided for @sessionDetailClubSubsidy.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ CLB bù'**
  String get sessionDetailClubSubsidy;

  /// No description provided for @sessionDetailPerPerson.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi người'**
  String get sessionDetailPerPerson;

  /// No description provided for @sessionDetailPerSlot.
  ///
  /// In vi, this message translates to:
  /// **'{amount} / {count} slot'**
  String sessionDetailPerSlot(String amount, int count);

  /// No description provided for @sessionDetailSplitPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Chia theo số người đã check-in, trừ vào số dư của bạn trong quỹ hoặc trả qua VietQR. Hủy trước '**
  String get sessionDetailSplitPrefix;

  /// No description provided for @sessionDetailSplitDeadline.
  ///
  /// In vi, this message translates to:
  /// **'15:30 hôm nay'**
  String get sessionDetailSplitDeadline;

  /// No description provided for @sessionDetailSplitSuffix.
  ///
  /// In vi, this message translates to:
  /// **' (4 tiếng) không mất phí.'**
  String get sessionDetailSplitSuffix;

  /// No description provided for @sessionDetailTopUp.
  ///
  /// In vi, this message translates to:
  /// **'Nạp quỹ / Thanh toán VietQR'**
  String get sessionDetailTopUp;

  /// No description provided for @sessionDetailYourStatus.
  ///
  /// In vi, this message translates to:
  /// **'Trạng thái của bạn'**
  String get sessionDetailYourStatus;

  /// No description provided for @sessionDetailPresent.
  ///
  /// In vi, this message translates to:
  /// **'Có mặt tại sân · slot #{slot}'**
  String sessionDetailPresent(String slot);

  /// No description provided for @sessionDetailHeld.
  ///
  /// In vi, this message translates to:
  /// **'Đã giữ slot #{slot}'**
  String sessionDetailHeld(String slot);

  /// No description provided for @sessionDetailCancelTicket.
  ///
  /// In vi, this message translates to:
  /// **'Hủy vé'**
  String get sessionDetailCancelTicket;

  /// No description provided for @sessionDetailLocating.
  ///
  /// In vi, this message translates to:
  /// **'Đang định vị…'**
  String get sessionDetailLocating;

  /// No description provided for @sessionDetailCheckIn.
  ///
  /// In vi, this message translates to:
  /// **'Check-in'**
  String get sessionDetailCheckIn;

  /// No description provided for @sessionsWidgetsSlotFree.
  ///
  /// In vi, this message translates to:
  /// **'còn trống'**
  String get sessionsWidgetsSlotFree;

  /// No description provided for @sessionsWidgetsTravelTime.
  ///
  /// In vi, this message translates to:
  /// **'Khoảng 4 phút'**
  String get sessionsWidgetsTravelTime;

  /// No description provided for @sessionsWidgetsQrSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Mã QR {data}'**
  String sessionsWidgetsQrSemantics(String data);

  /// No description provided for @sessionInviteCloseFixed.
  ///
  /// In vi, this message translates to:
  /// **'Đóng đăng ký {when}'**
  String sessionInviteCloseFixed(String when);

  /// No description provided for @sessionInviteClose1h.
  ///
  /// In vi, this message translates to:
  /// **'Đóng đăng ký 1 giờ trước giờ đấu ({time})'**
  String sessionInviteClose1h(String time);

  /// No description provided for @sessionInviteCloseAtStart.
  ///
  /// In vi, this message translates to:
  /// **'Đóng đăng ký khi buổi bắt đầu ({time})'**
  String sessionInviteCloseAtStart(String time);

  /// No description provided for @sessionInviteClosed.
  ///
  /// In vi, this message translates to:
  /// **'Đã đóng đăng ký'**
  String get sessionInviteClosed;

  /// No description provided for @sessionInviteCountdownDays.
  ///
  /// In vi, this message translates to:
  /// **'Còn {days} ngày {hm}'**
  String sessionInviteCountdownDays(int days, String hm);

  /// No description provided for @sessionInviteCountdown.
  ///
  /// In vi, this message translates to:
  /// **'Còn {hms}'**
  String sessionInviteCountdown(String hms);

  /// No description provided for @sessionInviteSlotsLeft.
  ///
  /// In vi, this message translates to:
  /// **'Còn {left}/{cap} slot'**
  String sessionInviteSlotsLeft(int left, int cap);

  /// No description provided for @sessionInviteFullWaitlist.
  ///
  /// In vi, this message translates to:
  /// **'Hết slot · hàng chờ {wait}/4'**
  String sessionInviteFullWaitlist(int wait);

  /// No description provided for @sessionInviteFullOpenWaitlist.
  ///
  /// In vi, this message translates to:
  /// **'Hết slot · mở hàng chờ'**
  String get sessionInviteFullOpenWaitlist;

  /// No description provided for @sessionInviteSwitchedDate.
  ///
  /// In vi, this message translates to:
  /// **'Đã chuyển sang QR buổi {date}'**
  String sessionInviteSwitchedDate(String date);

  /// No description provided for @sessionInviteCodeCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép mã {code}'**
  String sessionInviteCodeCopied(String code);

  /// No description provided for @sessionInviteShareText.
  ///
  /// In vi, this message translates to:
  /// **'{title} · {time} · {court}. {slots}, quét hoặc mở link để giữ slot (mã {code})\n{link}'**
  String sessionInviteShareText(String title, String time, String court, String slots, String code, String link);

  /// No description provided for @sessionInviteShareCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép lời mời kèm link'**
  String get sessionInviteShareCopied;

  /// No description provided for @sessionInviteWaitlistFull.
  ///
  /// In vi, this message translates to:
  /// **'Hàng chờ đã đầy (4/4) · mã không nhận thêm'**
  String get sessionInviteWaitlistFull;

  /// No description provided for @sessionInviteFullWaitlistOff.
  ///
  /// In vi, this message translates to:
  /// **'Đã hết slot và hàng chờ đang tắt'**
  String get sessionInviteFullWaitlistOff;

  /// No description provided for @sessionInviteActHeld.
  ///
  /// In vi, this message translates to:
  /// **'Giữ slot #{n} qua mã · Elo {elo}'**
  String sessionInviteActHeld(int n, String elo);

  /// No description provided for @sessionInviteActWaitlisted.
  ///
  /// In vi, this message translates to:
  /// **'Vào hàng chờ #{n} · Elo {elo}'**
  String sessionInviteActWaitlisted(int n, String elo);

  /// No description provided for @sessionInviteToastHeld.
  ///
  /// In vi, this message translates to:
  /// **'{name} vừa giữ slot #{n}'**
  String sessionInviteToastHeld(String name, int n);

  /// No description provided for @sessionInviteToastFull.
  ///
  /// In vi, this message translates to:
  /// **'Đã đủ {cap}/{cap} slot · người quét tiếp sẽ vào hàng chờ'**
  String sessionInviteToastFull(int cap);

  /// No description provided for @sessionInviteToastWaitlisted.
  ///
  /// In vi, this message translates to:
  /// **'{name} vào hàng chờ vị trí #{n}'**
  String sessionInviteToastWaitlisted(String name, int n);

  /// No description provided for @sessionInviteRegenTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tạo mã mới?'**
  String get sessionInviteRegenTitle;

  /// No description provided for @sessionInviteRegenCodePrefix.
  ///
  /// In vi, this message translates to:
  /// **'Mã '**
  String get sessionInviteRegenCodePrefix;

  /// No description provided for @sessionInviteRegenBody1.
  ///
  /// In vi, this message translates to:
  /// **' và mọi ảnh QR đã chia sẻ sẽ '**
  String get sessionInviteRegenBody1;

  /// No description provided for @sessionInviteRegenBodyStrong.
  ///
  /// In vi, this message translates to:
  /// **'ngừng hoạt động ngay'**
  String get sessionInviteRegenBodyStrong;

  /// No description provided for @sessionInviteRegenBody2.
  ///
  /// In vi, this message translates to:
  /// **'. Người đã đăng ký qua mã cũ vẫn giữ slot.'**
  String get sessionInviteRegenBody2;

  /// No description provided for @sessionInviteRegenAudit.
  ///
  /// In vi, this message translates to:
  /// **'Hành động được ghi vào nhật ký kiểm toán'**
  String get sessionInviteRegenAudit;

  /// No description provided for @sessionInviteRegenKeepSettings.
  ///
  /// In vi, this message translates to:
  /// **'Giữ nguyên cài đặt đối tượng, Elo và hạn đăng ký'**
  String get sessionInviteRegenKeepSettings;

  /// No description provided for @sessionInviteKeepOld.
  ///
  /// In vi, this message translates to:
  /// **'Giữ mã cũ'**
  String get sessionInviteKeepOld;

  /// No description provided for @sessionInviteRevokeAndNew.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ mã cũ & tạo mới'**
  String get sessionInviteRevokeAndNew;

  /// No description provided for @sessionInviteActRevoked.
  ///
  /// In vi, this message translates to:
  /// **'Đã huỷ mã {code}'**
  String sessionInviteActRevoked(String code);

  /// No description provided for @sessionInviteActRevokedSub.
  ///
  /// In vi, this message translates to:
  /// **'Bạn · ghi vào nhật ký kiểm toán'**
  String get sessionInviteActRevokedSub;

  /// No description provided for @sessionInviteActNewCode.
  ///
  /// In vi, this message translates to:
  /// **'Mã mới {code}'**
  String sessionInviteActNewCode(String code);

  /// No description provided for @sessionInviteActNewCodeSub.
  ///
  /// In vi, this message translates to:
  /// **'Bạn tạo · sẵn sàng chia sẻ'**
  String get sessionInviteActNewCodeSub;

  /// No description provided for @sessionInviteRegenToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã huỷ {old} · mã mới {code}'**
  String sessionInviteRegenToast(String old, String code);

  /// No description provided for @sessionInvitePickDate.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ngày'**
  String get sessionInvitePickDate;

  /// No description provided for @sessionInviteRepeatWeekly.
  ///
  /// In vi, this message translates to:
  /// **'Lặp lại hằng tuần'**
  String get sessionInviteRepeatWeekly;

  /// No description provided for @sessionInviteDateSub.
  ///
  /// In vi, this message translates to:
  /// **'{time} · còn {left}/{cap} slot'**
  String sessionInviteDateSub(String time, int left, int cap);

  /// No description provided for @sessionInviteDateSubFull.
  ///
  /// In vi, this message translates to:
  /// **'{time} · hết slot'**
  String sessionInviteDateSubFull(String time);

  /// No description provided for @sessionInvitePerDateHint.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi ngày có QR và mã riêng, người quét đăng ký đúng buổi đó.'**
  String get sessionInvitePerDateHint;

  /// No description provided for @sessionInviteLeakedTitle.
  ///
  /// In vi, this message translates to:
  /// **'Lỡ chia sẻ ra ngoài?'**
  String get sessionInviteLeakedTitle;

  /// No description provided for @sessionInviteLeakedBody.
  ///
  /// In vi, this message translates to:
  /// **'Tạo mã mới để huỷ ngay mã và QR cũ'**
  String get sessionInviteLeakedBody;

  /// No description provided for @sessionInviteNewCode.
  ///
  /// In vi, this message translates to:
  /// **'Tạo mã mới'**
  String get sessionInviteNewCode;

  /// No description provided for @sessionInviteTitle.
  ///
  /// In vi, this message translates to:
  /// **'Mời vào buổi bằng QR'**
  String get sessionInviteTitle;

  /// No description provided for @sessionInviteFullscreen.
  ///
  /// In vi, this message translates to:
  /// **'Toàn màn hình'**
  String get sessionInviteFullscreen;

  /// No description provided for @sessionInviteShareInvite.
  ///
  /// In vi, this message translates to:
  /// **'Chia sẻ lời mời'**
  String get sessionInviteShareInvite;

  /// No description provided for @sessionInviteOpenBadge.
  ///
  /// In vi, this message translates to:
  /// **'ĐANG MỞ ĐĂNG KÝ'**
  String get sessionInviteOpenBadge;

  /// No description provided for @sessionInviteScans.
  ///
  /// In vi, this message translates to:
  /// **'{count} lượt quét'**
  String sessionInviteScans(int count);

  /// No description provided for @sessionInviteShowFullscreen.
  ///
  /// In vi, this message translates to:
  /// **'Hiển thị toàn màn hình'**
  String get sessionInviteShowFullscreen;

  /// No description provided for @sessionInviteSaveImage.
  ///
  /// In vi, this message translates to:
  /// **'Lưu ảnh'**
  String get sessionInviteSaveImage;

  /// No description provided for @sessionInviteImageSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu ảnh QR vào thư viện'**
  String get sessionInviteImageSaved;

  /// No description provided for @sessionInviteCodeHeader.
  ///
  /// In vi, this message translates to:
  /// **'Mã đăng ký'**
  String get sessionInviteCodeHeader;

  /// No description provided for @sessionInviteTapToCopy.
  ///
  /// In vi, this message translates to:
  /// **'Chạm để sao chép'**
  String get sessionInviteTapToCopy;

  /// No description provided for @sessionInviteCopyCode.
  ///
  /// In vi, this message translates to:
  /// **'Sao chép mã'**
  String get sessionInviteCopyCode;

  /// No description provided for @sessionInviteHowToPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Người chơi mở '**
  String get sessionInviteHowToPrefix;

  /// No description provided for @sessionInviteHowToPath.
  ///
  /// In vi, this message translates to:
  /// **'SmashClub → Quét QR → Nhập mã'**
  String get sessionInviteHowToPath;

  /// No description provided for @sessionInviteCopyLink.
  ///
  /// In vi, this message translates to:
  /// **'Sao chép link'**
  String get sessionInviteCopyLink;

  /// No description provided for @sessionInviteLinkCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép link mời'**
  String get sessionInviteLinkCopied;

  /// No description provided for @sessionInviteZaloToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã mở Zalo · chọn nhóm {club} để gửi'**
  String sessionInviteZaloToast(String club);

  /// No description provided for @sessionInvitePoster.
  ///
  /// In vi, this message translates to:
  /// **'Poster'**
  String get sessionInvitePoster;

  /// No description provided for @sessionInvitePosterToast.
  ///
  /// In vi, this message translates to:
  /// **'Đang tạo poster A5 có QR · bản sau sẽ có'**
  String get sessionInvitePosterToast;

  /// No description provided for @sessionInviteNewCodeShort.
  ///
  /// In vi, this message translates to:
  /// **'Mã mới'**
  String get sessionInviteNewCodeShort;

  /// No description provided for @sessionInviteActivityTitle.
  ///
  /// In vi, this message translates to:
  /// **'Hoạt động của mã'**
  String get sessionInviteActivityTitle;

  /// No description provided for @sessionInviteSimulate.
  ///
  /// In vi, this message translates to:
  /// **'+1 đăng ký'**
  String get sessionInviteSimulate;

  /// No description provided for @sessionInviteStatScans.
  ///
  /// In vi, this message translates to:
  /// **'Lượt quét'**
  String get sessionInviteStatScans;

  /// No description provided for @sessionInviteStatRegs.
  ///
  /// In vi, this message translates to:
  /// **'Đăng ký'**
  String get sessionInviteStatRegs;

  /// No description provided for @sessionInviteStatWaitlist.
  ///
  /// In vi, this message translates to:
  /// **'Hàng chờ'**
  String get sessionInviteStatWaitlist;

  /// No description provided for @sessionInviteStatSlotsLeft.
  ///
  /// In vi, this message translates to:
  /// **'Slot còn'**
  String get sessionInviteStatSlotsLeft;

  /// No description provided for @sessionInviteNoScans.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có lượt quét nào cho mã {code}'**
  String sessionInviteNoScans(String code);

  /// No description provided for @sessionInviteTagScanned.
  ///
  /// In vi, this message translates to:
  /// **'Quét'**
  String get sessionInviteTagScanned;

  /// No description provided for @sessionInviteTagHeld.
  ///
  /// In vi, this message translates to:
  /// **'Đã giữ slot'**
  String get sessionInviteTagHeld;

  /// No description provided for @sessionInviteSettingsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt mã mời'**
  String get sessionInviteSettingsTitle;

  /// No description provided for @sessionInviteSaving.
  ///
  /// In vi, this message translates to:
  /// **'Đang lưu'**
  String get sessionInviteSaving;

  /// No description provided for @sessionInviteSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu'**
  String get sessionInviteSaved;

  /// No description provided for @sessionInviteAudience.
  ///
  /// In vi, this message translates to:
  /// **'Đối tượng'**
  String get sessionInviteAudience;

  /// No description provided for @sessionInviteAudienceMembers.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên CLB'**
  String get sessionInviteAudienceMembers;

  /// No description provided for @sessionInviteAudienceGuests.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên + khách'**
  String get sessionInviteAudienceGuests;

  /// No description provided for @sessionInviteAudienceGuestsToast.
  ///
  /// In vi, this message translates to:
  /// **'Mở cho thành viên và khách trong khoảng Elo'**
  String get sessionInviteAudienceGuestsToast;

  /// No description provided for @sessionInviteAudienceMembersToast.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ thành viên CLB quét được mã này'**
  String get sessionInviteAudienceMembersToast;

  /// No description provided for @sessionInviteGuestEloRange.
  ///
  /// In vi, this message translates to:
  /// **'Khoảng Elo cho khách'**
  String get sessionInviteGuestEloRange;

  /// No description provided for @sessionInviteMin.
  ///
  /// In vi, this message translates to:
  /// **'Tối thiểu'**
  String get sessionInviteMin;

  /// No description provided for @sessionInviteMax.
  ///
  /// In vi, this message translates to:
  /// **'Tối đa'**
  String get sessionInviteMax;

  /// No description provided for @sessionInviteGuestEloToast.
  ///
  /// In vi, this message translates to:
  /// **'Khách cần Elo {min} – {max}'**
  String sessionInviteGuestEloToast(String min, String max);

  /// No description provided for @sessionInviteMembersNoElo.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên CLB không bị giới hạn Elo. Quản trị vẫn có thể thêm tay.'**
  String get sessionInviteMembersNoElo;

  /// No description provided for @sessionInviteDeadline.
  ///
  /// In vi, this message translates to:
  /// **'Hạn đăng ký'**
  String get sessionInviteDeadline;

  /// No description provided for @sessionInviteDeadline1h.
  ///
  /// In vi, this message translates to:
  /// **'1 giờ trước'**
  String get sessionInviteDeadline1h;

  /// No description provided for @sessionInviteDeadlineStart.
  ///
  /// In vi, this message translates to:
  /// **'Khi bắt đầu'**
  String get sessionInviteDeadlineStart;

  /// No description provided for @sessionInviteWaitlistTitle.
  ///
  /// In vi, this message translates to:
  /// **'Cho vào hàng chờ khi hết slot'**
  String get sessionInviteWaitlistTitle;

  /// No description provided for @sessionInviteWaitlistSub.
  ///
  /// In vi, this message translates to:
  /// **'Tối đa 4 người, tự đôn lên khi có người huỷ'**
  String get sessionInviteWaitlistSub;

  /// No description provided for @sessionInviteWaitlistOnToast.
  ///
  /// In vi, this message translates to:
  /// **'Bật hàng chờ khi hết slot (tối đa 4)'**
  String get sessionInviteWaitlistOnToast;

  /// No description provided for @sessionInviteWaitlistOffToast.
  ///
  /// In vi, this message translates to:
  /// **'Tắt hàng chờ · hết slot thì mã báo đầy'**
  String get sessionInviteWaitlistOffToast;

  /// No description provided for @sessionInviteApproveGuests.
  ///
  /// In vi, this message translates to:
  /// **'Duyệt khách vãng lai'**
  String get sessionInviteApproveGuests;

  /// No description provided for @sessionInviteApproveGuestsSub.
  ///
  /// In vi, this message translates to:
  /// **'Khách ngoài CLB cần bạn duyệt trước khi giữ slot'**
  String get sessionInviteApproveGuestsSub;

  /// No description provided for @sessionInviteApproveGuestsOn.
  ///
  /// In vi, this message translates to:
  /// **'Khách vãng lai cần bạn duyệt'**
  String get sessionInviteApproveGuestsOn;

  /// No description provided for @sessionInviteApproveGuestsOff.
  ///
  /// In vi, this message translates to:
  /// **'Khách đủ điều kiện được giữ slot ngay'**
  String get sessionInviteApproveGuestsOff;

  /// No description provided for @sessionInviteCreatedTitle.
  ///
  /// In vi, this message translates to:
  /// **'Buổi đã được tạo'**
  String get sessionInviteCreatedTitle;

  /// No description provided for @sessionInviteCreatedBody.
  ///
  /// In vi, this message translates to:
  /// **'Chia sẻ QR để mọi người đăng ký. Đã gửi thông báo tới {count} thành viên.'**
  String sessionInviteCreatedBody(int count);

  /// No description provided for @sessionInviteYou.
  ///
  /// In vi, this message translates to:
  /// **'Bạn'**
  String get sessionInviteYou;

  /// No description provided for @sessionInviteBrightness.
  ///
  /// In vi, this message translates to:
  /// **'Độ sáng tối đa · giữ màn hình sáng'**
  String get sessionInviteBrightness;

  /// No description provided for @sessionInviteScanToHold.
  ///
  /// In vi, this message translates to:
  /// **'QUÉT ĐỂ GIỮ SLOT · {club}'**
  String sessionInviteScanToHold(String club);

  /// No description provided for @sessionInviteScanHint.
  ///
  /// In vi, this message translates to:
  /// **'Mở camera điện thoại hoặc app SmashClub để quét'**
  String get sessionInviteScanHint;

  /// No description provided for @sessionJoinAlreadyHeld.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã giữ slot · mở chi tiết buổi để đổi ngày'**
  String get sessionJoinAlreadyHeld;

  /// No description provided for @sessionJoinViewingDate.
  ///
  /// In vi, this message translates to:
  /// **'Đang xem buổi {date}'**
  String sessionJoinViewingDate(String date);

  /// No description provided for @sessionJoinHeldToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã giữ slot #{no} · {title}'**
  String sessionJoinHeldToast(int no, String title);

  /// No description provided for @sessionJoinWaitlistedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã vào hàng chờ vị trí #1 · sẽ báo khi có slot'**
  String get sessionJoinWaitlistedToast;

  /// No description provided for @sessionJoinCancelTitle.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ slot #{no}?'**
  String sessionJoinCancelTitle(int no);

  /// No description provided for @sessionJoinCancelBody1.
  ///
  /// In vi, this message translates to:
  /// **'Còn hơn 4 giờ trước giờ đấu nên '**
  String get sessionJoinCancelBody1;

  /// No description provided for @sessionJoinCancelBodyStrong.
  ///
  /// In vi, this message translates to:
  /// **'huỷ miễn phí'**
  String get sessionJoinCancelBodyStrong;

  /// No description provided for @sessionJoinCancelBody2.
  ///
  /// In vi, this message translates to:
  /// **'. Slot #{no} sẽ mở lại; nếu có người trong hàng chờ, họ được tự đôn lên.'**
  String sessionJoinCancelBody2(int no);

  /// No description provided for @sessionJoinKeepSlot.
  ///
  /// In vi, this message translates to:
  /// **'Giữ slot'**
  String get sessionJoinKeepSlot;

  /// No description provided for @sessionJoinConfirmCancel.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận huỷ'**
  String get sessionJoinConfirmCancel;

  /// No description provided for @sessionJoinCancelledToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã huỷ slot #{no} · không mất phí'**
  String sessionJoinCancelledToast(int no);

  /// No description provided for @sessionJoinGuestTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đăng ký vãng lai'**
  String get sessionJoinGuestTitle;

  /// No description provided for @sessionJoinGuestSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Chủ nhiệm duyệt khách trước khi giữ slot. Bạn sẽ nhận thông báo khi được duyệt.'**
  String get sessionJoinGuestSubtitle;

  /// No description provided for @sessionJoinYouGuest.
  ///
  /// In vi, this message translates to:
  /// **'Bạn · khách'**
  String get sessionJoinYouGuest;

  /// No description provided for @sessionJoinInRange.
  ///
  /// In vi, this message translates to:
  /// **' · trong khoảng {range}'**
  String sessionJoinInRange(String range);

  /// No description provided for @sessionJoinMessageLabel.
  ///
  /// In vi, this message translates to:
  /// **'Lời nhắn cho chủ nhiệm'**
  String get sessionJoinMessageLabel;

  /// No description provided for @sessionJoinOptionalLower.
  ///
  /// In vi, this message translates to:
  /// **'tuỳ chọn'**
  String get sessionJoinOptionalLower;

  /// No description provided for @sessionJoinMessageHint.
  ///
  /// In vi, this message translates to:
  /// **'Ví dụ: Mình chơi đôi nam, hay đánh ở sân Tân Phong…'**
  String get sessionJoinMessageHint;

  /// No description provided for @sessionJoinLater.
  ///
  /// In vi, this message translates to:
  /// **'Để sau'**
  String get sessionJoinLater;

  /// No description provided for @sessionJoinSendRequest.
  ///
  /// In vi, this message translates to:
  /// **'Gửi yêu cầu'**
  String get sessionJoinSendRequest;

  /// No description provided for @sessionJoinGuestSentToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi yêu cầu vãng lai · chờ {name} duyệt'**
  String sessionJoinGuestSentToast(String name);

  /// No description provided for @sessionJoinKicker.
  ///
  /// In vi, this message translates to:
  /// **'Lời mời qua QR'**
  String get sessionJoinKicker;

  /// No description provided for @sessionJoinTitleExpired.
  ///
  /// In vi, this message translates to:
  /// **'Mã mời không còn hiệu lực'**
  String get sessionJoinTitleExpired;

  /// No description provided for @sessionJoinTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đăng ký buổi giao lưu'**
  String get sessionJoinTitle;

  /// No description provided for @sessionJoinInvitedBy.
  ///
  /// In vi, this message translates to:
  /// **' · {role} mời bạn đăng ký'**
  String sessionJoinInvitedBy(String role);

  /// No description provided for @sessionJoinExpiredCodePrefix.
  ///
  /// In vi, this message translates to:
  /// **'Mã '**
  String get sessionJoinExpiredCodePrefix;

  /// No description provided for @sessionJoinExpiredCodeSuffix.
  ///
  /// In vi, this message translates to:
  /// **' đã hết hạn'**
  String get sessionJoinExpiredCodeSuffix;

  /// No description provided for @sessionJoinExpiredBodyPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Buổi '**
  String get sessionJoinExpiredBodyPrefix;

  /// No description provided for @sessionJoinExpiredBodySuffix.
  ///
  /// In vi, this message translates to:
  /// **' đã đóng đăng ký lúc {time}, hoặc chủ nhiệm đã tạo mã mới nên mã cũ không còn dùng được.'**
  String sessionJoinExpiredBodySuffix(String time);

  /// No description provided for @sessionJoinExpiredTipPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Nhắn chủ nhiệm '**
  String get sessionJoinExpiredTipPrefix;

  /// No description provided for @sessionJoinExpiredTipSuffix.
  ///
  /// In vi, this message translates to:
  /// **' để xin mã mới, hoặc nhờ Ban chuyên môn thêm bạn vào buổi.'**
  String get sessionJoinExpiredTipSuffix;

  /// No description provided for @sessionJoinHasSlot.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã có slot #{no}'**
  String sessionJoinHasSlot(String no);

  /// No description provided for @sessionJoinFullOpenWaitlist.
  ///
  /// In vi, this message translates to:
  /// **'Hết slot · mở hàng chờ'**
  String get sessionJoinFullOpenWaitlist;

  /// No description provided for @sessionJoinSlotsLeftBadge.
  ///
  /// In vi, this message translates to:
  /// **'CÒN {left}/8 SLOT'**
  String sessionJoinSlotsLeftBadge(int left);

  /// No description provided for @sessionJoinTime.
  ///
  /// In vi, this message translates to:
  /// **'Thời gian'**
  String get sessionJoinTime;

  /// No description provided for @sessionJoinCourt.
  ///
  /// In vi, this message translates to:
  /// **'Sân'**
  String get sessionJoinCourt;

  /// No description provided for @sessionJoinPickDate.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ngày đăng ký'**
  String get sessionJoinPickDate;

  /// No description provided for @sessionJoinWeekly.
  ///
  /// In vi, this message translates to:
  /// **'Hằng tuần'**
  String get sessionJoinWeekly;

  /// No description provided for @sessionJoinTonight.
  ///
  /// In vi, this message translates to:
  /// **'Tối nay'**
  String get sessionJoinTonight;

  /// No description provided for @sessionJoinNextSession.
  ///
  /// In vi, this message translates to:
  /// **'Buổi sau'**
  String get sessionJoinNextSession;

  /// No description provided for @sessionJoinDateFull.
  ///
  /// In vi, this message translates to:
  /// **'đủ 8/8'**
  String get sessionJoinDateFull;

  /// No description provided for @sessionJoinDateLeft.
  ///
  /// In vi, this message translates to:
  /// **'còn {left}/8'**
  String sessionJoinDateLeft(int left);

  /// No description provided for @sessionJoinFreeCancelBefore.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ miễn phí trước {time}'**
  String sessionJoinFreeCancelBefore(String time);

  /// No description provided for @sessionJoinFullTitle.
  ///
  /// In vi, this message translates to:
  /// **'Buổi đã đủ 8/8 slot'**
  String get sessionJoinFullTitle;

  /// No description provided for @sessionJoinFullBody1.
  ///
  /// In vi, this message translates to:
  /// **'Hàng chờ đang trống, bạn sẽ đứng '**
  String get sessionJoinFullBody1;

  /// No description provided for @sessionJoinFullBodyStrong.
  ///
  /// In vi, this message translates to:
  /// **'vị trí #1'**
  String get sessionJoinFullBodyStrong;

  /// No description provided for @sessionJoinFullStep1.
  ///
  /// In vi, this message translates to:
  /// **'Có người huỷ slot → bạn tự được đôn lên, không cần thao tác.'**
  String get sessionJoinFullStep1;

  /// No description provided for @sessionJoinFullStep2.
  ///
  /// In vi, this message translates to:
  /// **'App gửi thông báo ngay khi bạn có slot.'**
  String get sessionJoinFullStep2;

  /// No description provided for @sessionJoinFullStep3.
  ///
  /// In vi, this message translates to:
  /// **'Không được vào thì không mất phí. Rời hàng chờ bất cứ lúc nào.'**
  String get sessionJoinFullStep3;

  /// No description provided for @sessionJoinMembersOnlyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Buổi dành cho thành viên CLB'**
  String get sessionJoinMembersOnlyTitle;

  /// No description provided for @sessionJoinMembersOnlyBody1.
  ///
  /// In vi, this message translates to:
  /// **'Tham gia {club} để đăng ký mọi buổi T3 · T5 · T7 · CN. Buổi này cũng nhận '**
  String sessionJoinMembersOnlyBody1(String club);

  /// No description provided for @sessionJoinMembersOnlyBodyStrong.
  ///
  /// In vi, this message translates to:
  /// **'khách vãng lai'**
  String get sessionJoinMembersOnlyBodyStrong;

  /// No description provided for @sessionJoinMembersOnlyBody2.
  ///
  /// In vi, this message translates to:
  /// **' có Elo {range}, cần chủ nhiệm duyệt.'**
  String sessionJoinMembersOnlyBody2(String range);

  /// No description provided for @sessionJoinClubMeta.
  ///
  /// In vi, this message translates to:
  /// **'{count} thành viên · chế độ Duyệt · mã '**
  String sessionJoinClubMeta(int count);

  /// No description provided for @sessionJoinEloTitle.
  ///
  /// In vi, this message translates to:
  /// **'Ngoài khoảng Elo của buổi'**
  String get sessionJoinEloTitle;

  /// No description provided for @sessionJoinEloBody1.
  ///
  /// In vi, this message translates to:
  /// **'Buổi mở cho khách có Elo '**
  String get sessionJoinEloBody1;

  /// No description provided for @sessionJoinEloBody2.
  ///
  /// In vi, this message translates to:
  /// **' để các trận cân sức. Elo của bạn là '**
  String get sessionJoinEloBody2;

  /// No description provided for @sessionJoinEloBody3.
  ///
  /// In vi, this message translates to:
  /// **', thấp hơn mức tối thiểu '**
  String get sessionJoinEloBody3;

  /// No description provided for @sessionJoinEloBody4.
  ///
  /// In vi, this message translates to:
  /// **' điểm.'**
  String get sessionJoinEloBody4;

  /// No description provided for @sessionJoinEloHint.
  ///
  /// In vi, this message translates to:
  /// **'Quản trị vẫn có thể thêm tay nếu thấy phù hợp. Bạn có thể thử các buổi Bạc – Vàng gần đây.'**
  String get sessionJoinEloHint;

  /// No description provided for @sessionJoinDebtTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang nợ quỹ quá hạn'**
  String get sessionJoinDebtTitle;

  /// No description provided for @sessionJoinDebtBody.
  ///
  /// In vi, this message translates to:
  /// **'Quyền đăng ký buổi tạm khoá cho đến khi thanh toán xong.'**
  String get sessionJoinDebtBody;

  /// No description provided for @sessionJoinTotalDue.
  ///
  /// In vi, this message translates to:
  /// **'Tổng cần trả'**
  String get sessionJoinTotalDue;

  /// No description provided for @sessionJoinDebtPayHint.
  ///
  /// In vi, this message translates to:
  /// **'Thanh toán qua VietQR vào tài khoản CLB ({bank}). Slot #8 vẫn còn trống tới khi có người khác giữ.'**
  String sessionJoinDebtPayHint(String bank);

  /// No description provided for @sessionJoinRegisteredAt.
  ///
  /// In vi, this message translates to:
  /// **'Đăng ký lúc {time} ngày {date}'**
  String sessionJoinRegisteredAt(String time, String date);

  /// No description provided for @sessionJoinRegisteredSub.
  ///
  /// In vi, this message translates to:
  /// **'{registered} · huỷ miễn phí trước {time}'**
  String sessionJoinRegisteredSub(String registered, String time);

  /// No description provided for @sessionJoinSlotHeader.
  ///
  /// In vi, this message translates to:
  /// **'Slot'**
  String get sessionJoinSlotHeader;

  /// No description provided for @sessionJoinWaitlistSuffix.
  ///
  /// In vi, this message translates to:
  /// **' · hàng chờ {n}'**
  String sessionJoinWaitlistSuffix(int n);

  /// No description provided for @sessionJoinSlotYours.
  ///
  /// In vi, this message translates to:
  /// **'Slot của bạn'**
  String get sessionJoinSlotYours;

  /// No description provided for @sessionJoinSlotEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Trống'**
  String get sessionJoinSlotEmpty;

  /// No description provided for @sessionJoinWaitlistedFooter.
  ///
  /// In vi, this message translates to:
  /// **'Hàng chờ 1/4 · Bạn ở vị trí #1'**
  String get sessionJoinWaitlistedFooter;

  /// No description provided for @sessionJoinWaitlistFooter.
  ///
  /// In vi, this message translates to:
  /// **'Hàng chờ 0/4 · bạn sẽ ở vị trí #1'**
  String get sessionJoinWaitlistFooter;

  /// No description provided for @sessionJoinCondMember.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên {club}'**
  String sessionJoinCondMember(String club);

  /// No description provided for @sessionJoinCondMemberSub.
  ///
  /// In vi, this message translates to:
  /// **'Được đăng ký trực tiếp'**
  String get sessionJoinCondMemberSub;

  /// No description provided for @sessionJoinCondNotMember.
  ///
  /// In vi, this message translates to:
  /// **'Bạn chưa thuộc {club}'**
  String sessionJoinCondNotMember(String club);

  /// No description provided for @sessionJoinCondNotMemberSub.
  ///
  /// In vi, this message translates to:
  /// **'Buổi ưu tiên thành viên · khách cần chủ nhiệm duyệt'**
  String get sessionJoinCondNotMemberSub;

  /// No description provided for @sessionJoinCondElo.
  ///
  /// In vi, this message translates to:
  /// **'Elo của bạn {elo} · {tier}'**
  String sessionJoinCondElo(String elo, String tier);

  /// No description provided for @sessionJoinCondEloLow.
  ///
  /// In vi, this message translates to:
  /// **'Thấp hơn mức tối thiểu {min} là {diff} điểm'**
  String sessionJoinCondEloLow(String min, int diff);

  /// No description provided for @sessionJoinCondEloMember.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên không giới hạn Elo'**
  String get sessionJoinCondEloMember;

  /// No description provided for @sessionJoinCondEloGuest.
  ///
  /// In vi, this message translates to:
  /// **'Trong khoảng mở cho khách {range}'**
  String sessionJoinCondEloGuest(String range);

  /// No description provided for @sessionJoinCondDebt.
  ///
  /// In vi, this message translates to:
  /// **'Đang nợ quỹ {amount} quá hạn'**
  String sessionJoinCondDebt(String amount);

  /// No description provided for @sessionJoinCondDebtSub.
  ///
  /// In vi, this message translates to:
  /// **'Thanh toán để mở lại quyền đăng ký'**
  String get sessionJoinCondDebtSub;

  /// No description provided for @sessionJoinCondNoDebt.
  ///
  /// In vi, this message translates to:
  /// **'Không nợ quỹ'**
  String get sessionJoinCondNoDebt;

  /// No description provided for @sessionJoinCondNoDebtSub.
  ///
  /// In vi, this message translates to:
  /// **'Đã thanh toán đủ đến hôm nay'**
  String get sessionJoinCondNoDebtSub;

  /// No description provided for @sessionJoinCondJustRegistered.
  ///
  /// In vi, this message translates to:
  /// **'Vừa đăng ký qua mã {code}'**
  String sessionJoinCondJustRegistered(String code);

  /// No description provided for @sessionJoinCondFull.
  ///
  /// In vi, this message translates to:
  /// **'Hết slot (8/8)'**
  String get sessionJoinCondFull;

  /// No description provided for @sessionJoinCondFullSub.
  ///
  /// In vi, this message translates to:
  /// **'Có thể vào hàng chờ, tối đa 4 người'**
  String get sessionJoinCondFullSub;

  /// No description provided for @sessionJoinCondSlotsLeft.
  ///
  /// In vi, this message translates to:
  /// **'Còn {left}/8 slot'**
  String sessionJoinCondSlotsLeft(int left);

  /// No description provided for @sessionJoinCondSlotsLeftSub.
  ///
  /// In vi, this message translates to:
  /// **'Đăng ký xong là giữ slot ngay'**
  String get sessionJoinCondSlotsLeftSub;

  /// No description provided for @sessionJoinConditionsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Điều kiện đăng ký'**
  String get sessionJoinConditionsTitle;

  /// No description provided for @sessionJoinNotEligible.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đủ điều kiện'**
  String get sessionJoinNotEligible;

  /// No description provided for @sessionJoinNeedsAttention.
  ///
  /// In vi, this message translates to:
  /// **'Cần lưu ý'**
  String get sessionJoinNeedsAttention;

  /// No description provided for @sessionJoinEligible.
  ///
  /// In vi, this message translates to:
  /// **'Đủ điều kiện'**
  String get sessionJoinEligible;

  /// No description provided for @sessionJoinCostTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chi phí dự kiến'**
  String get sessionJoinCostTitle;

  /// No description provided for @sessionJoinSettleAfter.
  ///
  /// In vi, this message translates to:
  /// **'Tất toán sau buổi'**
  String get sessionJoinSettleAfter;

  /// No description provided for @sessionJoinPerPerson.
  ///
  /// In vi, this message translates to:
  /// **'mỗi người · {note}'**
  String sessionJoinPerPerson(String note);

  /// No description provided for @sessionJoinCostCourtPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Sân '**
  String get sessionJoinCostCourtPrefix;

  /// No description provided for @sessionJoinCostCourtCalc.
  ///
  /// In vi, this message translates to:
  /// **'{courts} sân × {hours} giờ × {price}'**
  String sessionJoinCostCourtCalc(int courts, int hours, String price);

  /// No description provided for @sessionJoinCostShuttle.
  ///
  /// In vi, this message translates to:
  /// **'Cầu {shuttle} · nước'**
  String sessionJoinCostShuttle(String shuttle);

  /// No description provided for @sessionJoinCostSubsidy.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ CLB bù'**
  String get sessionJoinCostSubsidy;

  /// No description provided for @sessionJoinCostSplit.
  ///
  /// In vi, this message translates to:
  /// **'Chia {n} slot'**
  String sessionJoinCostSplit(int n);

  /// No description provided for @sessionJoinNoChargeYet.
  ///
  /// In vi, this message translates to:
  /// **'Chưa trừ tiền khi giữ slot.'**
  String get sessionJoinNoChargeYet;

  /// No description provided for @sessionJoinSplitAfter.
  ///
  /// In vi, this message translates to:
  /// **' Sau buổi, chi phí chia theo người đã check-in.'**
  String get sessionJoinSplitAfter;

  /// No description provided for @sessionJoinPayFromFund.
  ///
  /// In vi, this message translates to:
  /// **'Trừ vào số dư của bạn trong quỹ, hoặc trả qua VietQR.'**
  String get sessionJoinPayFromFund;

  /// No description provided for @sessionJoinCancelBeforePrefix.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ trước '**
  String get sessionJoinCancelBeforePrefix;

  /// No description provided for @sessionJoinCancelBeforeHours.
  ///
  /// In vi, this message translates to:
  /// **'4 tiếng'**
  String get sessionJoinCancelBeforeHours;

  /// No description provided for @sessionJoinCancelBeforeSuffix.
  ///
  /// In vi, this message translates to:
  /// **' (trước {time}) thì không mất phí.'**
  String sessionJoinCancelBeforeSuffix(String time);

  /// No description provided for @sessionJoinDemoToggle.
  ///
  /// In vi, this message translates to:
  /// **'Xem trạng thái khác'**
  String get sessionJoinDemoToggle;

  /// No description provided for @sessionJoinDemoSimulating.
  ///
  /// In vi, this message translates to:
  /// **'Đang giả lập: {label}'**
  String sessionJoinDemoSimulating(String label);

  /// No description provided for @sessionJoinViewDetail.
  ///
  /// In vi, this message translates to:
  /// **'Xem chi tiết buổi'**
  String get sessionJoinViewDetail;

  /// No description provided for @sessionJoinLeaveWaitlist.
  ///
  /// In vi, this message translates to:
  /// **'Rời hàng chờ'**
  String get sessionJoinLeaveWaitlist;

  /// No description provided for @sessionJoinLeftWaitlistToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã rời hàng chờ'**
  String get sessionJoinLeftWaitlistToast;

  /// No description provided for @sessionJoinWaitingPos.
  ///
  /// In vi, this message translates to:
  /// **'Đang chờ · vị trí #1'**
  String get sessionJoinWaitingPos;

  /// No description provided for @sessionJoinScanOther.
  ///
  /// In vi, this message translates to:
  /// **'Quét mã khác'**
  String get sessionJoinScanOther;

  /// No description provided for @sessionJoinMessageOwner.
  ///
  /// In vi, this message translates to:
  /// **'Nhắn chủ nhiệm'**
  String get sessionJoinMessageOwner;

  /// No description provided for @sessionJoinChatNewCodeToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã mở chat với {name} · gợi ý: “Anh gửi em mã mới buổi tối nay nhé”'**
  String sessionJoinChatNewCodeToast(String name);

  /// No description provided for @sessionJoinRequestGrace.
  ///
  /// In vi, this message translates to:
  /// **'Xin gia hạn'**
  String get sessionJoinRequestGrace;

  /// No description provided for @sessionJoinPay.
  ///
  /// In vi, this message translates to:
  /// **'Thanh toán {amount}'**
  String sessionJoinPay(String amount);

  /// No description provided for @sessionJoinMessage.
  ///
  /// In vi, this message translates to:
  /// **'Nhắn'**
  String get sessionJoinMessage;

  /// No description provided for @sessionJoinChatAddToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã mở chat với {name} để xin thêm tay vào buổi'**
  String sessionJoinChatAddToast(String name);

  /// No description provided for @sessionJoinFindSession.
  ///
  /// In vi, this message translates to:
  /// **'Tìm buổi phù hợp'**
  String get sessionJoinFindSession;

  /// No description provided for @sessionJoinJoinClub.
  ///
  /// In vi, this message translates to:
  /// **'Tham gia CLB để đăng ký'**
  String get sessionJoinJoinClub;

  /// No description provided for @sessionJoinSentPending.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi · chờ duyệt'**
  String get sessionJoinSentPending;

  /// No description provided for @sessionJoinPendingToast.
  ///
  /// In vi, this message translates to:
  /// **'Yêu cầu đang chờ duyệt · bạn sẽ nhận thông báo'**
  String get sessionJoinPendingToast;

  /// No description provided for @sessionJoinGuestPending.
  ///
  /// In vi, this message translates to:
  /// **'Đăng ký vãng lai · chờ duyệt'**
  String get sessionJoinGuestPending;

  /// No description provided for @sessionJoinQueueing.
  ///
  /// In vi, this message translates to:
  /// **'Đang xếp hàng…'**
  String get sessionJoinQueueing;

  /// No description provided for @sessionJoinJoinWaitlist.
  ///
  /// In vi, this message translates to:
  /// **'Vào hàng chờ (vị trí #1)'**
  String get sessionJoinJoinWaitlist;

  /// No description provided for @sessionJoinClaiming.
  ///
  /// In vi, this message translates to:
  /// **'Đang giữ slot…'**
  String get sessionJoinClaiming;

  /// No description provided for @sessionJoinClaim.
  ///
  /// In vi, this message translates to:
  /// **'Giữ slot #{no} · {fee} dự kiến'**
  String sessionJoinClaim(int no, String fee);

  /// No description provided for @sessionJoinTicketKicker.
  ///
  /// In vi, this message translates to:
  /// **'Đã giữ chỗ'**
  String get sessionJoinTicketKicker;

  /// No description provided for @sessionJoinTicketSlot.
  ///
  /// In vi, this message translates to:
  /// **'SLOT'**
  String get sessionJoinTicketSlot;

  /// No description provided for @sessionJoinTicketDate.
  ///
  /// In vi, this message translates to:
  /// **'Ngày'**
  String get sessionJoinTicketDate;

  /// No description provided for @sessionJoinTicketTime.
  ///
  /// In vi, this message translates to:
  /// **'Giờ'**
  String get sessionJoinTicketTime;

  /// No description provided for @sessionJoinTicketEstimate.
  ///
  /// In vi, this message translates to:
  /// **'Dự kiến'**
  String get sessionJoinTicketEstimate;

  /// No description provided for @sessionJoinAddToCalendar.
  ///
  /// In vi, this message translates to:
  /// **'Thêm vào lịch'**
  String get sessionJoinAddToCalendar;

  /// No description provided for @sessionJoinAddedToCalendar.
  ///
  /// In vi, this message translates to:
  /// **'Đã thêm ‘{title}’ vào Lịch Google · nhắc trước 1 giờ'**
  String sessionJoinAddedToCalendar(String title);

  /// No description provided for @sessionJoinDirections.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ đường'**
  String get sessionJoinDirections;

  /// No description provided for @sessionJoinDirectionsToast.
  ///
  /// In vi, this message translates to:
  /// **'Mở Google Maps: {venue} · khoảng 4 phút'**
  String sessionJoinDirectionsToast(String venue);

  /// No description provided for @sessionJoinYouElo.
  ///
  /// In vi, this message translates to:
  /// **'Bạn {elo}'**
  String sessionJoinYouElo(String elo);

  /// No description provided for @profileKicker.
  ///
  /// In vi, this message translates to:
  /// **'Cá nhân'**
  String get profileKicker;

  /// No description provided for @profileSettingsTooltip.
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt'**
  String get profileSettingsTooltip;

  /// No description provided for @profileShareTooltip.
  ///
  /// In vi, this message translates to:
  /// **'Chia sẻ hồ sơ'**
  String get profileShareTooltip;

  /// No description provided for @profileLinkCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép link hồ sơ'**
  String get profileLinkCopied;

  /// No description provided for @profileShuttleSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Quả cầu 3D, chạm để smash'**
  String get profileShuttleSemantics;

  /// No description provided for @profileToNextTierPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Còn '**
  String get profileToNextTierPrefix;

  /// No description provided for @profileToNextTierSuffix.
  ///
  /// In vi, this message translates to:
  /// **' lên {tier}'**
  String profileToNextTierSuffix(String tier);

  /// No description provided for @profileJoined.
  ///
  /// In vi, this message translates to:
  /// **'Tham gia {date}'**
  String profileJoined(String date);

  /// No description provided for @profileEdit.
  ///
  /// In vi, this message translates to:
  /// **'Sửa hồ sơ'**
  String get profileEdit;

  /// No description provided for @profileStatMatches.
  ///
  /// In vi, this message translates to:
  /// **'Trận T11'**
  String get profileStatMatches;

  /// No description provided for @profileStatWinRate.
  ///
  /// In vi, this message translates to:
  /// **'Tỷ lệ thắng'**
  String get profileStatWinRate;

  /// No description provided for @profileStatStreak.
  ///
  /// In vi, this message translates to:
  /// **'Chuỗi thắng'**
  String get profileStatStreak;

  /// No description provided for @profileElo30d.
  ///
  /// In vi, this message translates to:
  /// **'Elo 30 ngày'**
  String get profileElo30d;

  /// No description provided for @profileClubLeaderboard.
  ///
  /// In vi, this message translates to:
  /// **'BXH CLB'**
  String get profileClubLeaderboard;

  /// No description provided for @profileEloFrom.
  ///
  /// In vi, this message translates to:
  /// **'từ {elo}'**
  String profileEloFrom(String elo);

  /// No description provided for @profileEloChartSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Biểu đồ Elo 30 ngày: từ {from} lên {to}'**
  String profileEloChartSemantics(String from, String to);

  /// No description provided for @profileMonthStats.
  ///
  /// In vi, this message translates to:
  /// **'Thống kê tháng 11'**
  String get profileMonthStats;

  /// No description provided for @profileWinLoss.
  ///
  /// In vi, this message translates to:
  /// **'Thắng / Thua'**
  String get profileWinLoss;

  /// No description provided for @profileEloPerMatch.
  ///
  /// In vi, this message translates to:
  /// **'Elo đổi / trận'**
  String get profileEloPerMatch;

  /// No description provided for @profileBestPartner.
  ///
  /// In vi, this message translates to:
  /// **'Đồng đội ăn ý'**
  String get profileBestPartner;

  /// No description provided for @profileFavCourt.
  ///
  /// In vi, this message translates to:
  /// **'Sân hay chơi'**
  String get profileFavCourt;

  /// No description provided for @profileBadges.
  ///
  /// In vi, this message translates to:
  /// **'Huy hiệu'**
  String get profileBadges;

  /// No description provided for @profileBadgesHint.
  ///
  /// In vi, this message translates to:
  /// **'Chạm để lật · {unlocked}/{total}'**
  String profileBadgesHint(int unlocked, int total);

  /// No description provided for @profileMyClubs.
  ///
  /// In vi, this message translates to:
  /// **'CLB của tôi'**
  String get profileMyClubs;

  /// No description provided for @profileClubSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'{members} thành viên · {schedule}'**
  String profileClubSubtitle(int members, String schedule);

  /// No description provided for @profileMainClub.
  ///
  /// In vi, this message translates to:
  /// **'CLB chính'**
  String get profileMainClub;

  /// No description provided for @profileSwitchClubLater.
  ///
  /// In vi, this message translates to:
  /// **'{club} — chuyển CLB ở bản sau'**
  String profileSwitchClubLater(String club);

  /// No description provided for @profileClubAdmin.
  ///
  /// In vi, this message translates to:
  /// **'Quản trị CLB'**
  String get profileClubAdmin;

  /// No description provided for @profileMembersRoles.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên & phân quyền'**
  String get profileMembersRoles;

  /// No description provided for @profileJoinRequestsPending.
  ///
  /// In vi, this message translates to:
  /// **'1 yêu cầu tham gia đang chờ'**
  String get profileJoinRequestsPending;

  /// No description provided for @profileSecurityLog.
  ///
  /// In vi, this message translates to:
  /// **'Nhật ký bảo mật'**
  String get profileSecurityLog;

  /// No description provided for @profileSecurityLogSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Phần chuyên môn & giải đấu'**
  String get profileSecurityLogSubtitle;

  /// No description provided for @profileSettings.
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt'**
  String get profileSettings;

  /// No description provided for @profileAllSettings.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả cài đặt'**
  String get profileAllSettings;

  /// No description provided for @profileNotiOnSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Buổi mới, nhắc phí, kết quả trận'**
  String get profileNotiOnSubtitle;

  /// No description provided for @profileNotiOffSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Đã tắt · vẫn nhận thông báo bảo mật'**
  String get profileNotiOffSubtitle;

  /// No description provided for @profileLanguage.
  ///
  /// In vi, this message translates to:
  /// **'Ngôn ngữ'**
  String get profileLanguage;

  /// No description provided for @profilePrivacy.
  ///
  /// In vi, this message translates to:
  /// **'Quyền riêng tư'**
  String get profilePrivacy;

  /// No description provided for @profilePrivacySubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Hồ sơ: chỉ thành viên CLB'**
  String get profilePrivacySubtitle;

  /// No description provided for @profileLogout.
  ///
  /// In vi, this message translates to:
  /// **'Đăng xuất'**
  String get profileLogout;

  /// No description provided for @profileVersion.
  ///
  /// In vi, this message translates to:
  /// **'SmashClub · bản prototype 0.1'**
  String get profileVersion;

  /// No description provided for @profileNotiOn.
  ///
  /// In vi, this message translates to:
  /// **'Đã bật thông báo'**
  String get profileNotiOn;

  /// No description provided for @profileNotiOff.
  ///
  /// In vi, this message translates to:
  /// **'Đã tắt thông báo'**
  String get profileNotiOff;

  /// No description provided for @accountLogoutSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Lịch đăng ký buổi tối nay của bạn vẫn được giữ.'**
  String get accountLogoutSubtitle;

  /// No description provided for @accountLogoutTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đăng xuất khỏi SmashClub?'**
  String get accountLogoutTitle;

  /// No description provided for @accountStay.
  ///
  /// In vi, this message translates to:
  /// **'Ở lại'**
  String get accountStay;

  /// No description provided for @accountLoggedOut.
  ///
  /// In vi, this message translates to:
  /// **'Đã đăng xuất'**
  String get accountLoggedOut;

  /// No description provided for @accountLanguageSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Áp dụng cho toàn bộ app'**
  String get accountLanguageSubtitle;

  /// No description provided for @accountEnglishLater.
  ///
  /// In vi, this message translates to:
  /// **'Bản tiếng Anh sẽ có ở bản sau'**
  String get accountEnglishLater;

  /// No description provided for @accountVietnameseChosen.
  ///
  /// In vi, this message translates to:
  /// **'Đã chọn Tiếng Việt'**
  String get accountVietnameseChosen;

  /// No description provided for @profileRankProgressSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Tiến độ lên hạng tiếp theo: {percent}'**
  String profileRankProgressSemantics(String percent);

  /// No description provided for @profileBadgeSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Huy hiệu {title}'**
  String profileBadgeSemantics(String title);

  /// No description provided for @profileBadgeSemanticsLocked.
  ///
  /// In vi, this message translates to:
  /// **'Huy hiệu {title} (chưa mở)'**
  String profileBadgeSemanticsLocked(String title);

  /// No description provided for @settingsRemind30m.
  ///
  /// In vi, this message translates to:
  /// **'30 phút'**
  String get settingsRemind30m;

  /// No description provided for @settingsRemind1h.
  ///
  /// In vi, this message translates to:
  /// **'1 giờ'**
  String get settingsRemind1h;

  /// No description provided for @settingsRemind2h.
  ///
  /// In vi, this message translates to:
  /// **'2 giờ'**
  String get settingsRemind2h;

  /// No description provided for @settingsRemind4h.
  ///
  /// In vi, this message translates to:
  /// **'4 giờ'**
  String get settingsRemind4h;

  /// No description provided for @settingsRemind4hNote.
  ///
  /// In vi, this message translates to:
  /// **'trùng hạn huỷ miễn phí'**
  String get settingsRemind4hNote;

  /// No description provided for @settingsEloVisEveryone.
  ///
  /// In vi, this message translates to:
  /// **'Mọi người'**
  String get settingsEloVisEveryone;

  /// No description provided for @settingsEloVisMembers.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên CLB'**
  String get settingsEloVisMembers;

  /// No description provided for @settingsEloVisOnlyMe.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ mình tôi'**
  String get settingsEloVisOnlyMe;

  /// No description provided for @settingsSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu: {value}'**
  String settingsSaved(String value);

  /// No description provided for @settingsNotiSessions.
  ///
  /// In vi, this message translates to:
  /// **'Buổi & trận đấu'**
  String get settingsNotiSessions;

  /// No description provided for @settingsNotiSessionsSub.
  ///
  /// In vi, this message translates to:
  /// **'Slot trống, ghép cặp, kết quả & Elo'**
  String get settingsNotiSessionsSub;

  /// No description provided for @settingsNotiFund.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ & thanh toán'**
  String get settingsNotiFund;

  /// No description provided for @settingsNotiFundSub.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc đóng quỹ, phiếu chi được duyệt'**
  String get settingsNotiFundSub;

  /// No description provided for @settingsNotiFeed.
  ///
  /// In vi, this message translates to:
  /// **'Bảng tin CLB'**
  String get settingsNotiFeed;

  /// No description provided for @settingsNotiFeedSub.
  ///
  /// In vi, this message translates to:
  /// **'Bài mới, nhắc tên, bình luận'**
  String get settingsNotiFeedSub;

  /// No description provided for @settingsNotiEnabledCount.
  ///
  /// In vi, this message translates to:
  /// **'Đã bật {count}/3'**
  String settingsNotiEnabledCount(int count);

  /// No description provided for @settingsRemindTitle.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc trước giờ đấu'**
  String get settingsRemindTitle;

  /// No description provided for @settingsRemindSub.
  ///
  /// In vi, this message translates to:
  /// **'Áp dụng cho mọi buổi bạn đã đăng ký'**
  String get settingsRemindSub;

  /// No description provided for @settingsPrivacy.
  ///
  /// In vi, this message translates to:
  /// **'Quyền riêng tư'**
  String get settingsPrivacy;

  /// No description provided for @settingsEloVisTitle.
  ///
  /// In vi, this message translates to:
  /// **'Ai xem được Elo của tôi'**
  String get settingsEloVisTitle;

  /// No description provided for @settingsEloVisSub.
  ///
  /// In vi, this message translates to:
  /// **'BXH trong CLB luôn hiện Elo của thành viên'**
  String get settingsEloVisSub;

  /// No description provided for @settingsDiscoverTitle.
  ///
  /// In vi, this message translates to:
  /// **'Hiện tôi trong tìm kiếm'**
  String get settingsDiscoverTitle;

  /// No description provided for @settingsDiscoverSub.
  ///
  /// In vi, this message translates to:
  /// **'Cho người khác tìm & mời vào kèo'**
  String get settingsDiscoverSub;

  /// No description provided for @settingsAllowInvite.
  ///
  /// In vi, this message translates to:
  /// **'Cho phép mời vào CLB'**
  String get settingsAllowInvite;

  /// No description provided for @settingsAllowInviteToast.
  ///
  /// In vi, this message translates to:
  /// **'Hiện mọi người đều có thể mời bạn vào CLB'**
  String get settingsAllowInviteToast;

  /// No description provided for @settingsBlockList.
  ///
  /// In vi, this message translates to:
  /// **'Danh sách chặn'**
  String get settingsBlockList;

  /// No description provided for @settingsBlockedCount.
  ///
  /// In vi, this message translates to:
  /// **'0 người'**
  String get settingsBlockedCount;

  /// No description provided for @settingsNoBlocked.
  ///
  /// In vi, this message translates to:
  /// **'Bạn chưa chặn ai'**
  String get settingsNoBlocked;

  /// No description provided for @settingsApp.
  ///
  /// In vi, this message translates to:
  /// **'Ứng dụng'**
  String get settingsApp;

  /// No description provided for @settingsLanguageValue.
  ///
  /// In vi, this message translates to:
  /// **'Tiếng Việt'**
  String get settingsLanguageValue;

  /// No description provided for @settingsTheme.
  ///
  /// In vi, this message translates to:
  /// **'Giao diện'**
  String get settingsTheme;

  /// No description provided for @settingsThemeSub.
  ///
  /// In vi, this message translates to:
  /// **'Nền sáng như sân trong nhà'**
  String get settingsThemeSub;

  /// No description provided for @settingsThemeLight.
  ///
  /// In vi, this message translates to:
  /// **'Sáng'**
  String get settingsThemeLight;

  /// No description provided for @settingsThemeSystem.
  ///
  /// In vi, this message translates to:
  /// **'Theo hệ thống'**
  String get settingsThemeSystem;

  /// No description provided for @settingsThemeDark.
  ///
  /// In vi, this message translates to:
  /// **'Tối'**
  String get settingsThemeDark;

  /// No description provided for @settingsThemeSystemToast.
  ///
  /// In vi, this message translates to:
  /// **'Theo hệ thống: nền sáng, tự đổi khi có giao diện tối'**
  String get settingsThemeSystemToast;

  /// No description provided for @settingsThemeLightToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã chọn giao diện Sáng'**
  String get settingsThemeLightToast;

  /// No description provided for @settingsCurrency.
  ///
  /// In vi, this message translates to:
  /// **'Đơn vị tiền tệ'**
  String get settingsCurrency;

  /// No description provided for @settingsCurrencyToast.
  ///
  /// In vi, this message translates to:
  /// **'App chỉ dùng VND (₫)'**
  String get settingsCurrencyToast;

  /// No description provided for @settingsSupport.
  ///
  /// In vi, this message translates to:
  /// **'Hỗ trợ'**
  String get settingsSupport;

  /// No description provided for @settingsHelpCenter.
  ///
  /// In vi, this message translates to:
  /// **'Trung tâm trợ giúp'**
  String get settingsHelpCenter;

  /// No description provided for @settingsHelpCenterToast.
  ///
  /// In vi, this message translates to:
  /// **'Trung tâm trợ giúp sẽ có ở bản sau'**
  String get settingsHelpCenterToast;

  /// No description provided for @settingsFeedback.
  ///
  /// In vi, this message translates to:
  /// **'Báo lỗi hoặc góp ý'**
  String get settingsFeedback;

  /// No description provided for @settingsFeedbackToast.
  ///
  /// In vi, this message translates to:
  /// **'Cảm ơn bạn! Form góp ý sẽ có ở bản sau'**
  String get settingsFeedbackToast;

  /// No description provided for @settingsTerms.
  ///
  /// In vi, this message translates to:
  /// **'Điều khoản sử dụng'**
  String get settingsTerms;

  /// No description provided for @settingsTermsToast.
  ///
  /// In vi, this message translates to:
  /// **'Điều khoản sử dụng sẽ có ở bản sau'**
  String get settingsTermsToast;

  /// No description provided for @settingsPrivacyPolicy.
  ///
  /// In vi, this message translates to:
  /// **'Chính sách quyền riêng tư'**
  String get settingsPrivacyPolicy;

  /// No description provided for @settingsPrivacyPolicyToast.
  ///
  /// In vi, this message translates to:
  /// **'Chính sách quyền riêng tư sẽ có ở bản sau'**
  String get settingsPrivacyPolicyToast;

  /// No description provided for @settingsAppVersion.
  ///
  /// In vi, this message translates to:
  /// **'Phiên bản ứng dụng'**
  String get settingsAppVersion;

  /// No description provided for @settingsAppVersionValue.
  ///
  /// In vi, this message translates to:
  /// **'bản prototype 0.1'**
  String get settingsAppVersionValue;

  /// No description provided for @settingsAccount.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản'**
  String get settingsAccount;

  /// No description provided for @settingsLogoutSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Slot của bạn ở buổi tối nay vẫn được giữ.'**
  String get settingsLogoutSubtitle;

  /// No description provided for @settingsDeleteAccount.
  ///
  /// In vi, this message translates to:
  /// **'Xoá tài khoản'**
  String get settingsDeleteAccount;

  /// No description provided for @settingsDeleteAccountSub.
  ///
  /// In vi, this message translates to:
  /// **'Xoá vĩnh viễn hồ sơ, lịch sử trận và Elo'**
  String get settingsDeleteAccountSub;

  /// No description provided for @settingsHelpTooltip.
  ///
  /// In vi, this message translates to:
  /// **'Trợ giúp'**
  String get settingsHelpTooltip;

  /// No description provided for @settingsSoon.
  ///
  /// In vi, this message translates to:
  /// **'Sắp có'**
  String get settingsSoon;

  /// No description provided for @settingsDiscoverOn.
  ///
  /// In vi, this message translates to:
  /// **'Người khác có thể tìm thấy bạn'**
  String get settingsDiscoverOn;

  /// No description provided for @settingsDiscoverOff.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã ẩn khỏi tìm kiếm'**
  String get settingsDiscoverOff;

  /// No description provided for @settingsDeleteTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xoá tài khoản {name}'**
  String settingsDeleteTitle(String name);

  /// No description provided for @settingsDeleteIrreversible.
  ///
  /// In vi, this message translates to:
  /// **'Không thể hoàn tác'**
  String get settingsDeleteIrreversible;

  /// No description provided for @settingsDeleteAdminPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang giữ vai trò quản trị ở '**
  String get settingsDeleteAdminPrefix;

  /// No description provided for @settingsDeleteAdminClubs.
  ///
  /// In vi, this message translates to:
  /// **'{count} CLB'**
  String settingsDeleteAdminClubs(int count);

  /// No description provided for @settingsDeleteAdminSuffix.
  ///
  /// In vi, this message translates to:
  /// **'. Hãy chuyển giao trước khi xoá:'**
  String get settingsDeleteAdminSuffix;

  /// No description provided for @settingsClubRoleMembers.
  ///
  /// In vi, this message translates to:
  /// **'{role} · {members} thành viên'**
  String settingsClubRoleMembers(String role, int members);

  /// No description provided for @settingsTransfer.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển giao'**
  String get settingsTransfer;

  /// No description provided for @settingsDeleteEffect1.
  ///
  /// In vi, this message translates to:
  /// **'Xoá hồ sơ, Elo 1.420 và lịch sử 16 trận tháng 11'**
  String get settingsDeleteEffect1;

  /// No description provided for @settingsDeleteEffect2.
  ///
  /// In vi, this message translates to:
  /// **'Rời mọi CLB, huỷ slot buổi tối nay'**
  String get settingsDeleteEffect2;

  /// No description provided for @settingsDeleteEffect3.
  ///
  /// In vi, this message translates to:
  /// **'Sổ quỹ CLB vẫn giữ các giao dịch của bạn để đối soát'**
  String get settingsDeleteEffect3;

  /// No description provided for @settingsDeleteTypePrefix.
  ///
  /// In vi, this message translates to:
  /// **'Gõ '**
  String get settingsDeleteTypePrefix;

  /// No description provided for @settingsDeleteConfirmWord.
  ///
  /// In vi, this message translates to:
  /// **'XOÁ'**
  String get settingsDeleteConfirmWord;

  /// No description provided for @settingsDeleteTypeSuffix.
  ///
  /// In vi, this message translates to:
  /// **' để xác nhận'**
  String get settingsDeleteTypeSuffix;

  /// No description provided for @settingsRequired.
  ///
  /// In vi, this message translates to:
  /// **'bắt buộc'**
  String get settingsRequired;

  /// No description provided for @settingsDeleteForever.
  ///
  /// In vi, this message translates to:
  /// **'Xoá vĩnh viễn'**
  String get settingsDeleteForever;

  /// No description provided for @settingsDeletedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã xoá tài khoản. Hẹn gặp lại!'**
  String get settingsDeletedToast;

  /// No description provided for @profileEditNameTooShort.
  ///
  /// In vi, this message translates to:
  /// **'Họ và tên cần ít nhất 2 ký tự'**
  String get profileEditNameTooShort;

  /// No description provided for @profileEditSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu hồ sơ'**
  String get profileEditSaved;

  /// No description provided for @profileEditPickPhoto.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ảnh từ thư viện hoặc chụp mới'**
  String get profileEditPickPhoto;

  /// No description provided for @profileEditChangeAvatar.
  ///
  /// In vi, this message translates to:
  /// **'Đổi ảnh đại diện'**
  String get profileEditChangeAvatar;

  /// No description provided for @profileEditPersonalInfo.
  ///
  /// In vi, this message translates to:
  /// **'Thông tin cá nhân'**
  String get profileEditPersonalInfo;

  /// No description provided for @profileEditRequiredChip.
  ///
  /// In vi, this message translates to:
  /// **'Bắt buộc *'**
  String get profileEditRequiredChip;

  /// No description provided for @profileEditFullName.
  ///
  /// In vi, this message translates to:
  /// **'Họ và tên *'**
  String get profileEditFullName;

  /// No description provided for @profileEditNickname.
  ///
  /// In vi, this message translates to:
  /// **'Tên hiển thị'**
  String get profileEditNickname;

  /// No description provided for @profileEditBio.
  ///
  /// In vi, this message translates to:
  /// **'Giới thiệu ngắn'**
  String get profileEditBio;

  /// No description provided for @profileEditBirthday.
  ///
  /// In vi, this message translates to:
  /// **'Ngày sinh'**
  String get profileEditBirthday;

  /// No description provided for @profileEditGender.
  ///
  /// In vi, this message translates to:
  /// **'Giới tính'**
  String get profileEditGender;

  /// No description provided for @profileEditGenderMale.
  ///
  /// In vi, this message translates to:
  /// **'Nam'**
  String get profileEditGenderMale;

  /// No description provided for @profileEditGenderFemale.
  ///
  /// In vi, this message translates to:
  /// **'Nữ'**
  String get profileEditGenderFemale;

  /// No description provided for @profileEditPlayerProfile.
  ///
  /// In vi, this message translates to:
  /// **'Hồ sơ chơi cầu'**
  String get profileEditPlayerProfile;

  /// No description provided for @profileEditEloReadOnlySemantics.
  ///
  /// In vi, this message translates to:
  /// **'Elo chỉ đọc'**
  String get profileEditEloReadOnlySemantics;

  /// No description provided for @profileEditEloReadOnlyKicker.
  ///
  /// In vi, this message translates to:
  /// **'ELO XẾP HẠNG · CHỈ ĐỌC'**
  String get profileEditEloReadOnlyKicker;

  /// No description provided for @profileEditEloYesterday.
  ///
  /// In vi, this message translates to:
  /// **'{delta} hôm qua'**
  String profileEditEloYesterday(String delta);

  /// No description provided for @profileEditEloNote.
  ///
  /// In vi, this message translates to:
  /// **'Elo chỉ tự cập nhật sau trận xếp hạng, không sửa tay được.'**
  String get profileEditEloNote;

  /// No description provided for @profileEditHand.
  ///
  /// In vi, this message translates to:
  /// **'Tay thuận'**
  String get profileEditHand;

  /// No description provided for @profileEditHandRight.
  ///
  /// In vi, this message translates to:
  /// **'Tay phải'**
  String get profileEditHandRight;

  /// No description provided for @profileEditHandLeft.
  ///
  /// In vi, this message translates to:
  /// **'Tay trái'**
  String get profileEditHandLeft;

  /// No description provided for @profileEditEvents.
  ///
  /// In vi, this message translates to:
  /// **'Nội dung thi đấu'**
  String get profileEditEvents;

  /// No description provided for @profileEditMultiHint.
  ///
  /// In vi, this message translates to:
  /// **'chọn nhiều'**
  String get profileEditMultiHint;

  /// No description provided for @profileEditAreas.
  ///
  /// In vi, this message translates to:
  /// **'Khu vực chơi thường xuyên'**
  String get profileEditAreas;

  /// No description provided for @profileEditRacket.
  ///
  /// In vi, this message translates to:
  /// **'Vợt chính đang dùng'**
  String get profileEditRacket;

  /// No description provided for @profileEditContactPrivacy.
  ///
  /// In vi, this message translates to:
  /// **'Liên hệ & quyền riêng tư'**
  String get profileEditContactPrivacy;

  /// No description provided for @profileEditPhone.
  ///
  /// In vi, this message translates to:
  /// **'Số điện thoại'**
  String get profileEditPhone;

  /// No description provided for @profileEditVerified.
  ///
  /// In vi, this message translates to:
  /// **'Đã xác thực'**
  String get profileEditVerified;

  /// No description provided for @profileEditEmail.
  ///
  /// In vi, this message translates to:
  /// **'Email liên lạc'**
  String get profileEditEmail;

  /// No description provided for @profileEditVerifyEmailSent.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi email xác minh tới {email}'**
  String profileEditVerifyEmailSent(String email);

  /// No description provided for @profileEditVerify.
  ///
  /// In vi, this message translates to:
  /// **'Xác minh'**
  String get profileEditVerify;

  /// No description provided for @profileEditShowPhone.
  ///
  /// In vi, this message translates to:
  /// **'Hiện SĐT cho thành viên CLB'**
  String get profileEditShowPhone;

  /// No description provided for @profileEditShowPhoneOn.
  ///
  /// In vi, this message translates to:
  /// **'Đang bật: thành viên CLB Smashers Q7 thấy số của bạn.'**
  String get profileEditShowPhoneOn;

  /// No description provided for @profileEditShowPhoneOff.
  ///
  /// In vi, this message translates to:
  /// **'Đang tắt: chỉ ban quản trị CLB Smashers Q7 thấy số của bạn.'**
  String get profileEditShowPhoneOff;

  /// No description provided for @profileEditSaveChanges.
  ///
  /// In vi, this message translates to:
  /// **'Lưu thay đổi'**
  String get profileEditSaveChanges;

  /// No description provided for @playerKicker.
  ///
  /// In vi, this message translates to:
  /// **'Hồ sơ'**
  String get playerKicker;

  /// No description provided for @playerTitle.
  ///
  /// In vi, this message translates to:
  /// **'Người chơi'**
  String get playerTitle;

  /// No description provided for @playerIsMeTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đây là hồ sơ của bạn'**
  String get playerIsMeTitle;

  /// No description provided for @playerPendingTitle.
  ///
  /// In vi, this message translates to:
  /// **'{name} đang chờ duyệt'**
  String playerPendingTitle(String name);

  /// No description provided for @playerIsMeMessage.
  ///
  /// In vi, this message translates to:
  /// **'Xem Elo, thống kê và huy hiệu của bạn ở tab Cá nhân.'**
  String get playerIsMeMessage;

  /// No description provided for @playerPendingMessage.
  ///
  /// In vi, this message translates to:
  /// **'Hồ sơ thi đấu sẽ hiện sau khi được duyệt vào CLB và chơi trận xếp hạng đầu tiên.'**
  String get playerPendingMessage;

  /// No description provided for @playerOpenProfileTab.
  ///
  /// In vi, this message translates to:
  /// **'Mở tab Cá nhân'**
  String get playerOpenProfileTab;

  /// No description provided for @playerBackToMembers.
  ///
  /// In vi, this message translates to:
  /// **'Về danh sách thành viên'**
  String get playerBackToMembers;

  /// No description provided for @playerReportOrBlock.
  ///
  /// In vi, this message translates to:
  /// **'Báo cáo hoặc chặn người chơi này'**
  String get playerReportOrBlock;

  /// No description provided for @playerMoreOptions.
  ///
  /// In vi, this message translates to:
  /// **'Tuỳ chọn khác'**
  String get playerMoreOptions;

  /// No description provided for @playerLinkCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép liên kết hồ sơ'**
  String get playerLinkCopied;

  /// No description provided for @playerTopTier.
  ///
  /// In vi, this message translates to:
  /// **'Hạng cao nhất'**
  String get playerTopTier;

  /// No description provided for @playerTierProgress.
  ///
  /// In vi, this message translates to:
  /// **'{percent} đường lên {tier} ({elo})'**
  String playerTierProgress(String percent, String tier, String elo);

  /// No description provided for @playerInvite.
  ///
  /// In vi, this message translates to:
  /// **'Mời vào kèo'**
  String get playerInvite;

  /// No description provided for @playerMessage.
  ///
  /// In vi, this message translates to:
  /// **'Nhắn tin'**
  String get playerMessage;

  /// No description provided for @playerMessageLater.
  ///
  /// In vi, this message translates to:
  /// **'Tin nhắn với {name} sẽ có ở bản sau'**
  String playerMessageLater(String name);

  /// No description provided for @playerStatMatches.
  ///
  /// In vi, this message translates to:
  /// **'Trận 2026'**
  String get playerStatMatches;

  /// No description provided for @playerWinsLosses.
  ///
  /// In vi, this message translates to:
  /// **'{wins} thắng · {losses} thua'**
  String playerWinsLosses(int wins, int losses);

  /// No description provided for @playerStatWinRate.
  ///
  /// In vi, this message translates to:
  /// **'Tỉ lệ thắng'**
  String get playerStatWinRate;

  /// No description provided for @playerStatPeakElo.
  ///
  /// In vi, this message translates to:
  /// **'Elo cao nhất'**
  String get playerStatPeakElo;

  /// No description provided for @playerH2hTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đối đầu với bạn'**
  String get playerH2hTitle;

  /// No description provided for @playerH2hCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} lần chạm trán'**
  String playerH2hCount(int count);

  /// No description provided for @playerEloYou.
  ///
  /// In vi, this message translates to:
  /// **'{elo} · bạn'**
  String playerEloYou(String elo);

  /// No description provided for @playerYouPercent.
  ///
  /// In vi, this message translates to:
  /// **'Bạn {percent}%'**
  String playerYouPercent(int percent);

  /// No description provided for @playerWinProbability.
  ///
  /// In vi, this message translates to:
  /// **'Xác suất thắng trận đơn theo Elo: '**
  String get playerWinProbability;

  /// No description provided for @playerEloTrend90d.
  ///
  /// In vi, this message translates to:
  /// **'Biến động Elo · 90 ngày'**
  String get playerEloTrend90d;

  /// No description provided for @playerEloTrendUp.
  ///
  /// In vi, this message translates to:
  /// **'Từ {from} lên {to} · đỉnh {peak}'**
  String playerEloTrendUp(String from, String to, String peak);

  /// No description provided for @playerEloTrendDown.
  ///
  /// In vi, this message translates to:
  /// **'Từ {from} xuống {to} · đỉnh {peak}'**
  String playerEloTrendDown(String from, String to, String peak);

  /// No description provided for @playerEloChart90dSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Biểu đồ Elo 90 ngày'**
  String get playerEloChart90dSemantics;

  /// No description provided for @playerAxisOctober.
  ///
  /// In vi, this message translates to:
  /// **'Tháng 10'**
  String get playerAxisOctober;

  /// No description provided for @playerRecentMatches.
  ///
  /// In vi, this message translates to:
  /// **'Trận gần đây'**
  String get playerRecentMatches;

  /// No description provided for @playerLeaderboardLink.
  ///
  /// In vi, this message translates to:
  /// **'BXH'**
  String get playerLeaderboardLink;

  /// No description provided for @playerWinShort.
  ///
  /// In vi, this message translates to:
  /// **'T'**
  String get playerWinShort;

  /// No description provided for @playerLossShort.
  ///
  /// In vi, this message translates to:
  /// **'B'**
  String get playerLossShort;

  /// No description provided for @playerMatchWin.
  ///
  /// In vi, this message translates to:
  /// **'Thắng {score} · Đôi nam'**
  String playerMatchWin(String score);

  /// No description provided for @playerMatchLoss.
  ///
  /// In vi, this message translates to:
  /// **'Thua {score} · Đôi nam'**
  String playerMatchLoss(String score);

  /// No description provided for @playerBadgeCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} huy hiệu'**
  String playerBadgeCount(int count);

  /// No description provided for @playerOptionsSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Tuỳ chọn với người chơi này'**
  String get playerOptionsSubtitle;

  /// No description provided for @playerCopyLink.
  ///
  /// In vi, this message translates to:
  /// **'Sao chép liên kết hồ sơ'**
  String get playerCopyLink;

  /// No description provided for @playerBlock.
  ///
  /// In vi, this message translates to:
  /// **'Chặn'**
  String get playerBlock;

  /// No description provided for @playerBlockSub.
  ///
  /// In vi, this message translates to:
  /// **'Không thấy nhau trong tìm kiếm & kèo'**
  String get playerBlockSub;

  /// No description provided for @playerReport.
  ///
  /// In vi, this message translates to:
  /// **'Báo cáo'**
  String get playerReport;

  /// No description provided for @playerReportSub.
  ///
  /// In vi, this message translates to:
  /// **'Gửi ban quản trị CLB và SmashClub'**
  String get playerReportSub;

  /// No description provided for @playerBlockTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chặn {name}?'**
  String playerBlockTitle(String name);

  /// No description provided for @playerBlockMessage.
  ///
  /// In vi, this message translates to:
  /// **'Hai bạn vẫn ở chung CLB, nhưng sẽ không được ghép cặp chung và không thấy tin nhắn của nhau.'**
  String get playerBlockMessage;

  /// No description provided for @playerBlocked.
  ///
  /// In vi, this message translates to:
  /// **'Đã chặn {name}'**
  String playerBlocked(String name);

  /// No description provided for @playerReportTitle.
  ///
  /// In vi, this message translates to:
  /// **'Báo cáo {name}'**
  String playerReportTitle(String name);

  /// No description provided for @playerReportSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Chọn lý do. Báo cáo được giữ kín danh tính.'**
  String get playerReportSubtitle;

  /// No description provided for @playerReportSent.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi báo cáo. Cảm ơn bạn!'**
  String get playerReportSent;

  /// No description provided for @playerReportHint.
  ///
  /// In vi, this message translates to:
  /// **'Mô tả thêm (không bắt buộc)'**
  String get playerReportHint;

  /// No description provided for @playerSendReport.
  ///
  /// In vi, this message translates to:
  /// **'Gửi báo cáo'**
  String get playerSendReport;

  /// No description provided for @settingsLogoutAll.
  ///
  /// In vi, this message translates to:
  /// **'Đăng xuất mọi thiết bị'**
  String get settingsLogoutAll;

  /// No description provided for @settingsLogoutAllSub.
  ///
  /// In vi, this message translates to:
  /// **'Thu hồi mọi phiên đăng nhập, kể cả máy này'**
  String get settingsLogoutAllSub;

  /// No description provided for @settingsDeleteOtpPrompt.
  ///
  /// In vi, this message translates to:
  /// **'Nhập mã OTP đã gửi tới {phone}'**
  String settingsDeleteOtpPrompt(String phone);

  /// No description provided for @settingsDeleteDemoCode.
  ///
  /// In vi, this message translates to:
  /// **'Mã demo: {code}'**
  String settingsDeleteDemoCode(String code);

  /// No description provided for @accountLogoutAllTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đăng xuất khỏi tất cả thiết bị?'**
  String get accountLogoutAllTitle;

  /// No description provided for @accountLogoutAllDevices.
  ///
  /// In vi, this message translates to:
  /// **'Đang đăng nhập trên {count} thiết bị. Các thiết bị sẽ phải đăng nhập lại.'**
  String accountLogoutAllDevices(int count);

  /// No description provided for @accountLogoutAllGeneric.
  ///
  /// In vi, this message translates to:
  /// **'Mọi thiết bị sẽ phải đăng nhập lại.'**
  String get accountLogoutAllGeneric;

  /// No description provided for @accountLogoutAllButton.
  ///
  /// In vi, this message translates to:
  /// **'Đăng xuất tất cả'**
  String get accountLogoutAllButton;

  /// No description provided for @accountLoggedOutAll.
  ///
  /// In vi, this message translates to:
  /// **'Đã đăng xuất khỏi mọi thiết bị'**
  String get accountLoggedOutAll;

  /// No description provided for @debtGraceRemainingFull.
  ///
  /// In vi, this message translates to:
  /// **'còn 7 ngày'**
  String get debtGraceRemainingFull;

  /// No description provided for @debtGraceRemaining.
  ///
  /// In vi, this message translates to:
  /// **'còn {days} ngày {time}'**
  String debtGraceRemaining(int days, String time);

  /// No description provided for @debtGraceExtendedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã gia hạn cho {name} đến {deadline}'**
  String debtGraceExtendedToast(String name, String deadline);

  /// No description provided for @debtGraceReasonLabel.
  ///
  /// In vi, this message translates to:
  /// **'Lý do gia hạn'**
  String get debtGraceReasonLabel;

  /// No description provided for @debtGraceReasonHint.
  ///
  /// In vi, this message translates to:
  /// **'chỉ Ban chủ nhiệm thấy'**
  String get debtGraceReasonHint;

  /// No description provided for @debtGraceAuditNote.
  ///
  /// In vi, this message translates to:
  /// **'Thao tác được ghi vào nhật ký kiểm toán của CLB và gửi thông báo cho {name}.'**
  String debtGraceAuditNote(String name);

  /// No description provided for @debtGraceKicker.
  ///
  /// In vi, this message translates to:
  /// **'Công nợ thành viên'**
  String get debtGraceKicker;

  /// No description provided for @debtGraceTitle.
  ///
  /// In vi, this message translates to:
  /// **'Gia hạn nợ 7 ngày'**
  String get debtGraceTitle;

  /// No description provided for @debtGraceConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận gia hạn'**
  String get debtGraceConfirm;

  /// No description provided for @debtGraceActingDemo.
  ///
  /// In vi, this message translates to:
  /// **'Đang thao tác (bản demo)'**
  String get debtGraceActingDemo;

  /// No description provided for @debtGraceGuarantor.
  ///
  /// In vi, this message translates to:
  /// **'Người bảo lãnh'**
  String get debtGraceGuarantor;

  /// No description provided for @debtGraceMemberSince.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên từ {date}'**
  String debtGraceMemberSince(String date);

  /// No description provided for @debtGraceRestricted.
  ///
  /// In vi, this message translates to:
  /// **'Hạn chế quyền'**
  String get debtGraceRestricted;

  /// No description provided for @debtGraceTotalDebt.
  ///
  /// In vi, this message translates to:
  /// **'TỔNG NỢ HIỆN TẠI'**
  String get debtGraceTotalDebt;

  /// No description provided for @debtGraceRemind.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc trả'**
  String get debtGraceRemind;

  /// No description provided for @debtGraceRemindToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã nhắc {name} trả nợ qua thông báo trong app'**
  String debtGraceRemindToast(String name);

  /// No description provided for @debtGraceOverdue.
  ///
  /// In vi, this message translates to:
  /// **'Quá hạn'**
  String get debtGraceOverdue;

  /// No description provided for @debtGraceUnpaid.
  ///
  /// In vi, this message translates to:
  /// **'Chưa trả'**
  String get debtGraceUnpaid;

  /// No description provided for @debtGraceGraceChip.
  ///
  /// In vi, this message translates to:
  /// **'ÂN HẠN 7 NGÀY'**
  String get debtGraceGraceChip;

  /// No description provided for @debtGraceStart.
  ///
  /// In vi, this message translates to:
  /// **'Bắt đầu'**
  String get debtGraceStart;

  /// No description provided for @debtGraceStartDate.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay · {date}'**
  String debtGraceStartDate(String date);

  /// No description provided for @debtGraceStartNote.
  ///
  /// In vi, this message translates to:
  /// **'{weekday}, khi bạn xác nhận'**
  String debtGraceStartNote(String weekday);

  /// No description provided for @debtGraceDeadline.
  ///
  /// In vi, this message translates to:
  /// **'Hạn chót'**
  String get debtGraceDeadline;

  /// No description provided for @debtGraceDeadlineNote.
  ///
  /// In vi, this message translates to:
  /// **'{weekday} tuần sau'**
  String debtGraceDeadlineNote(String weekday);

  /// No description provided for @debtGraceLocked.
  ///
  /// In vi, this message translates to:
  /// **'Khoá'**
  String get debtGraceLocked;

  /// No description provided for @debtGracePrivilegesTitle.
  ///
  /// In vi, this message translates to:
  /// **'Quyền trong thời gian ân hạn'**
  String get debtGracePrivilegesTitle;

  /// No description provided for @debtGracePrivSessions.
  ///
  /// In vi, this message translates to:
  /// **'Đăng ký buổi giao lưu'**
  String get debtGracePrivSessions;

  /// No description provided for @debtGracePrivSessionsDesc.
  ///
  /// In vi, this message translates to:
  /// **'Tối đa 2 buổi/tuần. Phí buổi mới tính riêng, không nằm trong bảo lãnh.'**
  String get debtGracePrivSessionsDesc;

  /// No description provided for @debtGracePrivFeed.
  ///
  /// In vi, this message translates to:
  /// **'Bảng tin CLB'**
  String get debtGracePrivFeed;

  /// No description provided for @debtGracePrivFeedDesc.
  ///
  /// In vi, this message translates to:
  /// **'Đăng bài, bình luận, tìm kèo.'**
  String get debtGracePrivFeedDesc;

  /// No description provided for @debtGracePrivTournament.
  ///
  /// In vi, this message translates to:
  /// **'Đăng ký giải nội bộ tháng {month}'**
  String debtGracePrivTournament(int month);

  /// No description provided for @debtGracePrivTournamentDesc.
  ///
  /// In vi, this message translates to:
  /// **'Mở lại khi đã trả đủ {amount}.'**
  String debtGracePrivTournamentDesc(String amount);

  /// No description provided for @debtGraceCommitTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tôi, {name} ({role}), bảo lãnh khoản nợ {amount}'**
  String debtGraceCommitTitle(String name, String role, String amount);

  /// No description provided for @debtGraceCommitIf.
  ///
  /// In vi, this message translates to:
  /// **'Nếu đến '**
  String get debtGraceCommitIf;

  /// No description provided for @debtGraceCommitDeadline.
  ///
  /// In vi, this message translates to:
  /// **'23:59 ngày {date}'**
  String debtGraceCommitDeadline(String date);

  /// No description provided for @debtGraceCommitBody.
  ///
  /// In vi, this message translates to:
  /// **' {name} chưa trả đủ, tôi sẽ tự chuyển {amount} vào tài khoản CLB ({bank} '**
  String debtGraceCommitBody(String name, String amount, String bank);

  /// No description provided for @debtGraceCommitTail.
  ///
  /// In vi, this message translates to:
  /// **'). Khoản này sau đó ghi là {name} nợ tôi. App không tự trừ tiền của ai.'**
  String debtGraceCommitTail(String name);

  /// No description provided for @fundTotalSpent.
  ///
  /// In vi, this message translates to:
  /// **'tổng chi'**
  String get fundTotalSpent;

  /// No description provided for @approvalsVerified.
  ///
  /// In vi, this message translates to:
  /// **'Đã xác thực'**
  String get approvalsVerified;

  /// No description provided for @approvalsScanningFace.
  ///
  /// In vi, this message translates to:
  /// **'Đang quét khuôn mặt…'**
  String get approvalsScanningFace;

  /// No description provided for @approvalsFaceIdDevice.
  ///
  /// In vi, this message translates to:
  /// **'Face ID · iPhone 15 của {owner}'**
  String approvalsFaceIdDevice(String owner);

  /// No description provided for @approvalsUsePin.
  ///
  /// In vi, this message translates to:
  /// **'Dùng mã PIN'**
  String get approvalsUsePin;

  /// No description provided for @approvalsPinToast.
  ///
  /// In vi, this message translates to:
  /// **'Nhập mã PIN 6 số (giả lập)'**
  String get approvalsPinToast;

  /// No description provided for @approvalsReason.
  ///
  /// In vi, this message translates to:
  /// **'Lý do'**
  String get approvalsReason;

  /// No description provided for @approvalsNoteForCreator.
  ///
  /// In vi, this message translates to:
  /// **'Ghi chú cho người tạo'**
  String get approvalsNoteForCreator;

  /// No description provided for @approvalsNoteHint.
  ///
  /// In vi, this message translates to:
  /// **'Ví dụ: bổ sung ảnh hoá đơn rồi gửi lại'**
  String get approvalsNoteHint;

  /// No description provided for @approvalsConfirmReject.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận từ chối'**
  String get approvalsConfirmReject;

  /// No description provided for @fundTxRef.
  ///
  /// In vi, this message translates to:
  /// **'Mã tham chiếu'**
  String get fundTxRef;

  /// No description provided for @fundTxClubAccount.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản CLB'**
  String get fundTxClubAccount;

  /// No description provided for @fundTxRecordedBy.
  ///
  /// In vi, this message translates to:
  /// **'Ghi sổ bởi'**
  String get fundTxRecordedBy;

  /// No description provided for @fundTxReconSystem.
  ///
  /// In vi, this message translates to:
  /// **'Hệ thống đối soát'**
  String get fundTxReconSystem;

  /// No description provided for @fundTxReceipt.
  ///
  /// In vi, this message translates to:
  /// **'Biên lai'**
  String get fundTxReceipt;

  /// No description provided for @fundTxReceiptToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã tải biên lai về máy'**
  String get fundTxReceiptToast;

  /// No description provided for @fundTxReport.
  ///
  /// In vi, this message translates to:
  /// **'Báo sai lệch'**
  String get fundTxReport;

  /// No description provided for @fundTxReportToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã báo sai lệch cho Thủ quỹ {name}'**
  String fundTxReportToast(String name);

  /// No description provided for @expenseCreateNeedsTwo.
  ///
  /// In vi, this message translates to:
  /// **'Cần 2 người duyệt'**
  String get expenseCreateNeedsTwo;

  /// No description provided for @expenseCreateOneApprover.
  ///
  /// In vi, this message translates to:
  /// **'1 người duyệt · {name}'**
  String expenseCreateOneApprover(String name);

  /// No description provided for @expenseCreateAvailable.
  ///
  /// In vi, this message translates to:
  /// **'Khả dụng {amount}'**
  String expenseCreateAvailable(String amount);

  /// No description provided for @topupQrSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Mã VietQR nạp quỹ'**
  String get topupQrSemantics;

  /// No description provided for @approvalsDenySelf.
  ///
  /// In vi, this message translates to:
  /// **'Bạn là người tạo yêu cầu này, không thể tự duyệt.'**
  String get approvalsDenySelf;

  /// No description provided for @approvalsDenyRole.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ Thủ quỹ và Chủ nhiệm được duyệt chi.'**
  String get approvalsDenyRole;

  /// No description provided for @approvalsViewAsTreasurer.
  ///
  /// In vi, this message translates to:
  /// **'Đang xem với vai trò Thủ quỹ'**
  String get approvalsViewAsTreasurer;

  /// No description provided for @approvalsViewAsCreator.
  ///
  /// In vi, this message translates to:
  /// **'Đang xem với vai trò người tạo #{code}'**
  String approvalsViewAsCreator(String code);

  /// No description provided for @approvalsReauthTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xác thực lại để duyệt'**
  String get approvalsReauthTitle;

  /// No description provided for @approvalsRejectTitle.
  ///
  /// In vi, this message translates to:
  /// **'Từ chối yêu cầu'**
  String get approvalsRejectTitle;

  /// No description provided for @approvalsStepFull.
  ///
  /// In vi, this message translates to:
  /// **'Đủ {done}/{total} người duyệt'**
  String approvalsStepFull(int done, int total);

  /// No description provided for @approvalsApprovedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã duyệt #{code} · {step}'**
  String approvalsApprovedToast(String code, String step);

  /// No description provided for @approvalsRejectedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã từ chối #{code} · đã báo người tạo'**
  String approvalsRejectedToast(String code);

  /// No description provided for @approvalsTabApproved.
  ///
  /// In vi, this message translates to:
  /// **'Đã duyệt'**
  String get approvalsTabApproved;

  /// No description provided for @approvalsKicker.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ {club}'**
  String approvalsKicker(String club);

  /// No description provided for @approvalsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Trung tâm phê duyệt'**
  String get approvalsTitle;

  /// No description provided for @approvalsViewingAsDemo.
  ///
  /// In vi, this message translates to:
  /// **'Đang xem với vai trò (bản demo)'**
  String get approvalsViewingAsDemo;

  /// No description provided for @approvalsPolicyTitle.
  ///
  /// In vi, this message translates to:
  /// **'QUY CHẾ DUYỆT CHI'**
  String get approvalsPolicyTitle;

  /// No description provided for @approvalsPolicyBelow.
  ///
  /// In vi, this message translates to:
  /// **'Dưới {amount}'**
  String approvalsPolicyBelow(String amount);

  /// No description provided for @approvalsPolicyFrom.
  ///
  /// In vi, this message translates to:
  /// **'Từ {amount}'**
  String approvalsPolicyFrom(String amount);

  /// No description provided for @approvalsApproverCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} người duyệt'**
  String approvalsApproverCount(int count);

  /// No description provided for @approvalsRoleTreasurer.
  ///
  /// In vi, this message translates to:
  /// **'Thủ quỹ'**
  String get approvalsRoleTreasurer;

  /// No description provided for @approvalsRoleTreasurerChair.
  ///
  /// In vi, this message translates to:
  /// **'Thủ quỹ + Chủ nhiệm'**
  String get approvalsRoleTreasurerChair;

  /// No description provided for @approvalsNoSelfApprove.
  ///
  /// In vi, this message translates to:
  /// **'Người tạo yêu cầu không được tự duyệt.'**
  String get approvalsNoSelfApprove;

  /// No description provided for @approvalsEmptyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đã xử lý hết yêu cầu'**
  String get approvalsEmptyTitle;

  /// No description provided for @approvalsEmptyBody.
  ///
  /// In vi, this message translates to:
  /// **'Không còn khoản chi nào chờ bạn duyệt.'**
  String get approvalsEmptyBody;

  /// No description provided for @approvalsBackToFund.
  ///
  /// In vi, this message translates to:
  /// **'Về Quỹ CLB'**
  String get approvalsBackToFund;

  /// No description provided for @approvalsSwipeHint.
  ///
  /// In vi, this message translates to:
  /// **'Vuốt phải để duyệt · vuốt trái để từ chối'**
  String get approvalsSwipeHint;

  /// No description provided for @approvalsNextStepPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Bước tiếp theo: Thủ quỹ chuyển khoản '**
  String get approvalsNextStepPrefix;

  /// No description provided for @approvalsNextStepFrom.
  ///
  /// In vi, this message translates to:
  /// **' từ {bank} tới '**
  String approvalsNextStepFrom(String bank);

  /// No description provided for @approvalsNextStepSuffix.
  ///
  /// In vi, this message translates to:
  /// **', rồi đính kèm biên lai để ghi sổ.'**
  String get approvalsNextStepSuffix;

  /// No description provided for @approvalsAttachReceipt.
  ///
  /// In vi, this message translates to:
  /// **'Đính kèm biên lai'**
  String get approvalsAttachReceipt;

  /// No description provided for @approvalsAttachReceiptToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã đính kèm biên lai chuyển khoản (giả lập)'**
  String get approvalsAttachReceiptToast;

  /// No description provided for @approvalsViewRecord.
  ///
  /// In vi, this message translates to:
  /// **'Xem bản ghi'**
  String get approvalsViewRecord;

  /// No description provided for @approvalsDoneSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'#{code} · {name} duyệt {date} · có biên lai'**
  String approvalsDoneSubtitle(String code, String name, String date);

  /// No description provided for @approvalsCreatedSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'#{code} · {name} tạo · {date}'**
  String approvalsCreatedSubtitle(String code, String name, String date);

  /// No description provided for @approvalsStampApprove.
  ///
  /// In vi, this message translates to:
  /// **'DUYỆT'**
  String get approvalsStampApprove;

  /// No description provided for @approvalsStampReject.
  ///
  /// In vi, this message translates to:
  /// **'TỪ CHỐI'**
  String get approvalsStampReject;

  /// No description provided for @approvalsAvailableAfter.
  ///
  /// In vi, this message translates to:
  /// **'Khả dụng sau khi chi: '**
  String get approvalsAvailableAfter;

  /// No description provided for @approvalsShortfall.
  ///
  /// In vi, this message translates to:
  /// **'Thiếu {amount} so với khả dụng · chuyển khoản sau khi thu quỹ {month}'**
  String approvalsShortfall(String amount, String month);

  /// No description provided for @approvalsWaiting.
  ///
  /// In vi, this message translates to:
  /// **'Đang chờ'**
  String get approvalsWaiting;

  /// No description provided for @expenseCreateTitleRequired.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tiêu đề cho khoản chi'**
  String get expenseCreateTitleRequired;

  /// No description provided for @expenseCreateSentDual.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi · chờ {first} và {second} duyệt'**
  String expenseCreateSentDual(String first, String second);

  /// No description provided for @expenseCreateSentSingle.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi #{code} · chờ {name} duyệt'**
  String expenseCreateSentSingle(String code, String name);

  /// No description provided for @expenseCreateEnterAmount.
  ///
  /// In vi, this message translates to:
  /// **'Nhập số tiền'**
  String get expenseCreateEnterAmount;

  /// No description provided for @expenseCreateTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tạo yêu cầu chi'**
  String get expenseCreateTitle;

  /// No description provided for @expenseCreateSaveDraft.
  ///
  /// In vi, this message translates to:
  /// **'Lưu nháp'**
  String get expenseCreateSaveDraft;

  /// No description provided for @expenseCreateDraftSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu bản nháp'**
  String get expenseCreateDraftSaved;

  /// No description provided for @expenseCreateSending.
  ///
  /// In vi, this message translates to:
  /// **'Đang gửi…'**
  String get expenseCreateSending;

  /// No description provided for @expenseCreateSend.
  ///
  /// In vi, this message translates to:
  /// **'Gửi · {amount}'**
  String expenseCreateSend(String amount);

  /// No description provided for @expenseCreateAvailableBank.
  ///
  /// In vi, this message translates to:
  /// **'Khả dụng · {bank}'**
  String expenseCreateAvailableBank(String bank);

  /// No description provided for @expenseCreateHeld.
  ///
  /// In vi, this message translates to:
  /// **'Tạm giữ {amount}'**
  String expenseCreateHeld(String amount);

  /// No description provided for @expenseCreateAmountLabel.
  ///
  /// In vi, this message translates to:
  /// **'SỐ TIỀN CẦN CHI'**
  String get expenseCreateAmountLabel;

  /// No description provided for @expenseCreateDualPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Khoản từ {amount} trở lên phải được '**
  String expenseCreateDualPrefix(String amount);

  /// No description provided for @expenseCreateDualTreasurer.
  ///
  /// In vi, this message translates to:
  /// **'{name} (Thủ quỹ)'**
  String expenseCreateDualTreasurer(String name);

  /// No description provided for @expenseCreateDualAnd.
  ///
  /// In vi, this message translates to:
  /// **' và '**
  String get expenseCreateDualAnd;

  /// No description provided for @expenseCreateDualChair.
  ///
  /// In vi, this message translates to:
  /// **'{name} (Chủ nhiệm)'**
  String expenseCreateDualChair(String name);

  /// No description provided for @expenseCreateDualSuffix.
  ///
  /// In vi, this message translates to:
  /// **' cùng duyệt.'**
  String get expenseCreateDualSuffix;

  /// No description provided for @expenseCreateOverBalance.
  ///
  /// In vi, this message translates to:
  /// **'Vượt số dư khả dụng. Thủ quỹ chỉ chi được khi quỹ đủ tiền.'**
  String get expenseCreateOverBalance;

  /// No description provided for @expenseCreateCatCourt.
  ///
  /// In vi, this message translates to:
  /// **'Sân'**
  String get expenseCreateCatCourt;

  /// No description provided for @expenseCreateCatShuttle.
  ///
  /// In vi, this message translates to:
  /// **'Cầu'**
  String get expenseCreateCatShuttle;

  /// No description provided for @expenseCreateCatWater.
  ///
  /// In vi, this message translates to:
  /// **'Nước'**
  String get expenseCreateCatWater;

  /// No description provided for @expenseCreateCategory.
  ///
  /// In vi, this message translates to:
  /// **'Hạng mục'**
  String get expenseCreateCategory;

  /// No description provided for @expenseCreateCategoryHint.
  ///
  /// In vi, this message translates to:
  /// **'Khớp cơ cấu chi của quỹ'**
  String get expenseCreateCategoryHint;

  /// No description provided for @expenseCreateFieldTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tiêu đề'**
  String get expenseCreateFieldTitle;

  /// No description provided for @expenseCreateFieldTitleHint.
  ///
  /// In vi, this message translates to:
  /// **'hiển thị trong sổ quỹ'**
  String get expenseCreateFieldTitleHint;

  /// No description provided for @expenseCreateFieldNote.
  ///
  /// In vi, this message translates to:
  /// **'Lý do / ghi chú'**
  String get expenseCreateFieldNote;

  /// No description provided for @expenseCreateFieldSession.
  ///
  /// In vi, this message translates to:
  /// **'Gắn với buổi'**
  String get expenseCreateFieldSession;

  /// No description provided for @expenseCreateFieldSessionHint.
  ///
  /// In vi, this message translates to:
  /// **'không bắt buộc'**
  String get expenseCreateFieldSessionHint;

  /// No description provided for @expenseCreateNoSession.
  ///
  /// In vi, this message translates to:
  /// **'Không gắn'**
  String get expenseCreateNoSession;

  /// No description provided for @expenseCreateSessionChip.
  ///
  /// In vi, this message translates to:
  /// **'Giao lưu {weekday} · {date}'**
  String expenseCreateSessionChip(String weekday, String date);

  /// No description provided for @expenseCreatePayee.
  ///
  /// In vi, this message translates to:
  /// **'Người nhận tiền'**
  String get expenseCreatePayee;

  /// No description provided for @expenseCreatePayeeShop.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển cho bên bán'**
  String get expenseCreatePayeeShop;

  /// No description provided for @expenseCreatePayeeMe.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn ứng cho tôi'**
  String get expenseCreatePayeeMe;

  /// No description provided for @expenseCreatePayeeMeName.
  ///
  /// In vi, this message translates to:
  /// **'{name} (bạn)'**
  String expenseCreatePayeeMeName(String name);

  /// No description provided for @expenseCreateShopVerified.
  ///
  /// In vi, this message translates to:
  /// **' · đã xác minh tên'**
  String get expenseCreateShopVerified;

  /// No description provided for @expenseCreatePrepaid.
  ///
  /// In vi, this message translates to:
  /// **' · đã trả trước'**
  String get expenseCreatePrepaid;

  /// No description provided for @expenseCreateReceipt.
  ///
  /// In vi, this message translates to:
  /// **'Hoá đơn / chứng từ'**
  String get expenseCreateReceipt;

  /// No description provided for @expenseCreatePublicInClub.
  ///
  /// In vi, this message translates to:
  /// **'Công khai trong CLB'**
  String get expenseCreatePublicInClub;

  /// No description provided for @expenseCreatePickReceipt.
  ///
  /// In vi, this message translates to:
  /// **'Chụp hoặc chọn ảnh hoá đơn'**
  String get expenseCreatePickReceipt;

  /// No description provided for @expenseCreateAttached.
  ///
  /// In vi, this message translates to:
  /// **'Đã đính kèm'**
  String get expenseCreateAttached;

  /// No description provided for @expenseCreateUploading.
  ///
  /// In vi, this message translates to:
  /// **'Đang tải lên…'**
  String get expenseCreateUploading;

  /// No description provided for @expenseCreateRemovePhoto.
  ///
  /// In vi, this message translates to:
  /// **'Xoá ảnh'**
  String get expenseCreateRemovePhoto;

  /// No description provided for @expenseCreateFlow.
  ///
  /// In vi, this message translates to:
  /// **'LUỒNG DUYỆT'**
  String get expenseCreateFlow;

  /// No description provided for @expenseCreateYouSend.
  ///
  /// In vi, this message translates to:
  /// **'Bạn gửi'**
  String get expenseCreateYouSend;

  /// No description provided for @expenseCreateFlowNote.
  ///
  /// In vi, this message translates to:
  /// **'Bạn không thể tự duyệt yêu cầu do mình tạo. Sau khi được duyệt, Thủ quỹ chuyển khoản thật từ {bank} '**
  String expenseCreateFlowNote(String bank);

  /// No description provided for @expenseCreateFlowNoteSuffix.
  ///
  /// In vi, this message translates to:
  /// **' và đính kèm biên lai vào sổ.'**
  String get expenseCreateFlowNoteSuffix;

  /// No description provided for @topupCodeExpiredToast.
  ///
  /// In vi, this message translates to:
  /// **'Mã đã hết hạn, đang tạo mã mới'**
  String get topupCodeExpiredToast;

  /// No description provided for @topupPurposeMonthly.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ tháng {month}'**
  String topupPurposeMonthly(int month);

  /// No description provided for @topupPurposeTonightDate.
  ///
  /// In vi, this message translates to:
  /// **'Buổi tối nay {date}'**
  String topupPurposeTonightDate(String date);

  /// No description provided for @topupPurposeCustom.
  ///
  /// In vi, this message translates to:
  /// **'Khoản tuỳ chọn'**
  String get topupPurposeCustom;

  /// No description provided for @topupReceivedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã nhận {amount} vào quỹ CLB'**
  String topupReceivedToast(String amount);

  /// No description provided for @topupSafetyNote.
  ///
  /// In vi, this message translates to:
  /// **'Tiền chuyển thẳng vào tài khoản {bank} của CLB. SmashClub chỉ đọc biến động để ghi sổ, không giữ tiền hộ. Chuyển sai nội dung? '**
  String topupSafetyNote(String bank);

  /// No description provided for @topupReportTreasurerToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã nhắn Thủ quỹ {name} để đối soát thủ công'**
  String topupReportTreasurerToast(String name);

  /// No description provided for @topupReportTreasurer.
  ///
  /// In vi, this message translates to:
  /// **'Báo Thủ quỹ'**
  String get topupReportTreasurer;

  /// No description provided for @topupTitle.
  ///
  /// In vi, this message translates to:
  /// **'Nạp quỹ QR'**
  String get topupTitle;

  /// No description provided for @topupHistory.
  ///
  /// In vi, this message translates to:
  /// **'Lịch sử nạp'**
  String get topupHistory;

  /// No description provided for @topupSaveQr.
  ///
  /// In vi, this message translates to:
  /// **'Lưu ảnh QR'**
  String get topupSaveQr;

  /// No description provided for @topupSaveQrToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu ảnh mã QR vào thư viện'**
  String get topupSaveQrToast;

  /// No description provided for @topupWaitingBank.
  ///
  /// In vi, this message translates to:
  /// **'Đang chờ {bank} báo có…'**
  String topupWaitingBank(String bank);

  /// No description provided for @topupSimulate.
  ///
  /// In vi, this message translates to:
  /// **'Giả lập: ngân hàng báo có'**
  String get topupSimulate;

  /// No description provided for @topupPurposeTonight.
  ///
  /// In vi, this message translates to:
  /// **'Buổi tối nay'**
  String get topupPurposeTonight;

  /// No description provided for @topupEnterAmount.
  ///
  /// In vi, this message translates to:
  /// **'Nhập số tiền'**
  String get topupEnterAmount;

  /// No description provided for @topupWhichPurpose.
  ///
  /// In vi, this message translates to:
  /// **'Bạn nạp cho khoản nào?'**
  String get topupWhichPurpose;

  /// No description provided for @topupCustomHint.
  ///
  /// In vi, this message translates to:
  /// **'Nhập số tiền, ví dụ 200.000'**
  String get topupCustomHint;

  /// No description provided for @topupCustomHelper.
  ///
  /// In vi, this message translates to:
  /// **'Tối thiểu 10.000 ₫. Số tiền được tự định dạng.'**
  String get topupCustomHelper;

  /// No description provided for @topupWaitingTransfer.
  ///
  /// In vi, this message translates to:
  /// **'Chờ chuyển khoản'**
  String get topupWaitingTransfer;

  /// No description provided for @topupExpiresIn.
  ///
  /// In vi, this message translates to:
  /// **'Mã hết hạn sau'**
  String get topupExpiresIn;

  /// No description provided for @topupAmount.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền'**
  String get topupAmount;

  /// No description provided for @topupScanPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Mở app ngân hàng bất kỳ, chọn '**
  String get topupScanPrefix;

  /// No description provided for @topupScanQr.
  ///
  /// In vi, this message translates to:
  /// **'Quét mã QR'**
  String get topupScanQr;

  /// No description provided for @topupScanSuffix.
  ///
  /// In vi, this message translates to:
  /// **'. Thông tin bên dưới sẽ tự điền.'**
  String get topupScanSuffix;

  /// No description provided for @topupBankConfirmed.
  ///
  /// In vi, this message translates to:
  /// **'{bank} ĐÃ BÁO CÓ'**
  String topupBankConfirmed(String bank);

  /// No description provided for @topupReceivedPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Đã nhận '**
  String get topupReceivedPrefix;

  /// No description provided for @topupSuccessLine.
  ///
  /// In vi, this message translates to:
  /// **'{purpose} · {name} · khớp nội dung {code}'**
  String topupSuccessLine(String purpose, String name, String code);

  /// No description provided for @topupTime.
  ///
  /// In vi, this message translates to:
  /// **'Thời điểm'**
  String get topupTime;

  /// No description provided for @topupToAccount.
  ///
  /// In vi, this message translates to:
  /// **'Vào tài khoản'**
  String get topupToAccount;

  /// No description provided for @topupLedger.
  ///
  /// In vi, this message translates to:
  /// **'Ghi sổ quỹ'**
  String get topupLedger;

  /// No description provided for @topupAutoReconciled.
  ///
  /// In vi, this message translates to:
  /// **'Đã đối soát tự động'**
  String get topupAutoReconciled;

  /// No description provided for @topupCopy.
  ///
  /// In vi, this message translates to:
  /// **'Chép'**
  String get topupCopy;

  /// No description provided for @topupBank.
  ///
  /// In vi, this message translates to:
  /// **'Ngân hàng'**
  String get topupBank;

  /// No description provided for @topupRealAccount.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản thật của CLB'**
  String get topupRealAccount;

  /// No description provided for @topupAccountNo.
  ///
  /// In vi, this message translates to:
  /// **'Số tài khoản'**
  String get topupAccountNo;

  /// No description provided for @topupAccountNoCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép số tài khoản {masked}'**
  String topupAccountNoCopied(String masked);

  /// No description provided for @topupAccountHolder.
  ///
  /// In vi, this message translates to:
  /// **'Chủ tài khoản'**
  String get topupAccountHolder;

  /// No description provided for @topupAmountCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép số tiền'**
  String get topupAmountCopied;

  /// No description provided for @topupTransferNote.
  ///
  /// In vi, this message translates to:
  /// **'Nội dung chuyển khoản '**
  String get topupTransferNote;

  /// No description provided for @topupRequired.
  ///
  /// In vi, this message translates to:
  /// **'(bắt buộc)'**
  String get topupRequired;

  /// No description provided for @topupNoteCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép nội dung {code}'**
  String topupNoteCopied(String code);

  /// No description provided for @topupCodePrefix.
  ///
  /// In vi, this message translates to:
  /// **'Mã '**
  String get topupCodePrefix;

  /// No description provided for @topupCodeOnlyFor.
  ///
  /// In vi, this message translates to:
  /// **' chỉ dùng cho '**
  String get topupCodeOnlyFor;

  /// No description provided for @topupThisTopup.
  ///
  /// In vi, this message translates to:
  /// **'lần nạp này'**
  String get topupThisTopup;

  /// No description provided for @topupCodeExpiry.
  ///
  /// In vi, this message translates to:
  /// **' và hết hạn sau 15 phút. Giữ nguyên nội dung để hệ thống khớp biến động với khoản nạp của bạn.'**
  String get topupCodeExpiry;

  /// No description provided for @walletTitle.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ CLB'**
  String get walletTitle;

  /// No description provided for @walletExportStatement.
  ///
  /// In vi, this message translates to:
  /// **'Xuất sao kê tháng {month}'**
  String walletExportStatement(int month);

  /// No description provided for @walletExportStatementSub.
  ///
  /// In vi, this message translates to:
  /// **'PDF · đối soát {bank}'**
  String walletExportStatementSub(String bank);

  /// No description provided for @walletExportingToast.
  ///
  /// In vi, this message translates to:
  /// **'Đang xuất sao kê tháng {month} (PDF)'**
  String walletExportingToast(int month);

  /// No description provided for @walletUpgradePro.
  ///
  /// In vi, this message translates to:
  /// **'Nâng cấp CLB Pro'**
  String get walletUpgradePro;

  /// No description provided for @walletUpgradeProSub.
  ///
  /// In vi, this message translates to:
  /// **'VietQR tự đối soát · duyệt chi nhiều cấp'**
  String get walletUpgradeProSub;

  /// No description provided for @walletTotalBooked.
  ///
  /// In vi, this message translates to:
  /// **'TỔNG QUỸ ĐÃ GHI SỔ'**
  String get walletTotalBooked;

  /// No description provided for @walletToggleBalance.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn hoặc hiện số dư'**
  String get walletToggleBalance;

  /// No description provided for @walletShow.
  ///
  /// In vi, this message translates to:
  /// **'Hiện'**
  String get walletShow;

  /// No description provided for @walletHide.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn'**
  String get walletHide;

  /// No description provided for @walletReconciledAt.
  ///
  /// In vi, this message translates to:
  /// **'Đối soát với {bank} lúc {time} hôm nay'**
  String walletReconciledAt(String bank, String time);

  /// No description provided for @walletSplitSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Khả dụng {available}, tạm giữ {held}'**
  String walletSplitSemantics(String available, String held);

  /// No description provided for @walletAvailable.
  ///
  /// In vi, this message translates to:
  /// **'Khả dụng'**
  String get walletAvailable;

  /// No description provided for @walletHeldTonight.
  ///
  /// In vi, this message translates to:
  /// **'Tạm giữ · buổi tối nay'**
  String get walletHeldTonight;

  /// No description provided for @walletTopup.
  ///
  /// In vi, this message translates to:
  /// **'Nạp quỹ'**
  String get walletTopup;

  /// No description provided for @walletRequestExpense.
  ///
  /// In vi, this message translates to:
  /// **'Yêu cầu chi'**
  String get walletRequestExpense;

  /// No description provided for @walletApproveExpenses.
  ///
  /// In vi, this message translates to:
  /// **'Duyệt chi'**
  String get walletApproveExpenses;

  /// No description provided for @walletPendingCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} yêu cầu chi đang chờ duyệt'**
  String walletPendingCount(int count);

  /// No description provided for @walletNeedsTwo.
  ///
  /// In vi, this message translates to:
  /// **'(cần 2 người)'**
  String get walletNeedsTwo;

  /// No description provided for @walletCashflowTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thu chi 6 tháng'**
  String get walletCashflowTitle;

  /// No description provided for @walletIncome.
  ///
  /// In vi, this message translates to:
  /// **'Thu'**
  String get walletIncome;

  /// No description provided for @walletExpense.
  ///
  /// In vi, this message translates to:
  /// **'Chi'**
  String get walletExpense;

  /// No description provided for @walletMonthToDate.
  ///
  /// In vi, this message translates to:
  /// **'Tháng {month} (đến {date})'**
  String walletMonthToDate(int month, String date);

  /// No description provided for @walletMonthYear.
  ///
  /// In vi, this message translates to:
  /// **'Tháng {month}/{year}'**
  String walletMonthYear(String month, int year);

  /// No description provided for @walletIncomePrefix.
  ///
  /// In vi, this message translates to:
  /// **'Thu '**
  String get walletIncomePrefix;

  /// No description provided for @walletExpensePrefix.
  ///
  /// In vi, this message translates to:
  /// **' · Chi '**
  String get walletExpensePrefix;

  /// No description provided for @walletCashflowSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Biểu đồ thu chi 6 tháng'**
  String get walletCashflowSemantics;

  /// No description provided for @walletMixTitle.
  ///
  /// In vi, this message translates to:
  /// **'Cơ cấu chi tháng {month}'**
  String walletMixTitle(int month);

  /// No description provided for @walletCategoryCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} hạng mục'**
  String walletCategoryCount(int count);

  /// No description provided for @walletDebtTitle.
  ///
  /// In vi, this message translates to:
  /// **'Công nợ thành viên'**
  String get walletDebtTitle;

  /// No description provided for @walletRemindDuesToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi nhắc đóng quỹ {month} cho {count} thành viên'**
  String walletRemindDuesToast(String month, int count);

  /// No description provided for @walletRemindDues.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc đóng quỹ'**
  String get walletRemindDues;

  /// No description provided for @walletExtend.
  ///
  /// In vi, this message translates to:
  /// **'Gia hạn'**
  String get walletExtend;

  /// No description provided for @walletDuesPerPerson.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ tháng {month} · {amount}/người'**
  String walletDuesPerPerson(int month, String amount);

  /// No description provided for @walletLedger.
  ///
  /// In vi, this message translates to:
  /// **'Sổ giao dịch'**
  String get walletLedger;

  /// No description provided for @walletExport.
  ///
  /// In vi, this message translates to:
  /// **'Xuất sao kê'**
  String get walletExport;

  /// No description provided for @walletBankNoteTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tiền nằm ở tài khoản ngân hàng của CLB'**
  String get walletBankNoteTitle;

  /// No description provided for @walletBankHolderPrefix.
  ///
  /// In vi, this message translates to:
  /// **' · chủ TK '**
  String get walletBankHolderPrefix;

  /// No description provided for @walletBankNoteBody.
  ///
  /// In vi, this message translates to:
  /// **'. SmashClub chỉ ghi sổ và đối soát biến động, không giữ tiền hộ. Chi dưới 2.000.000 ₫ cần 1 người duyệt, từ 2.000.000 ₫ cần 2 người.'**
  String get walletBankNoteBody;

  /// No description provided for @matchTeamName.
  ///
  /// In vi, this message translates to:
  /// **'Đội {team}'**
  String matchTeamName(String team);

  /// No description provided for @matchTeamUpper.
  ///
  /// In vi, this message translates to:
  /// **'ĐỘI {team}'**
  String matchTeamUpper(String team);

  /// No description provided for @matchOptions.
  ///
  /// In vi, this message translates to:
  /// **'Tuỳ chọn trận'**
  String get matchOptions;

  /// No description provided for @matchLiveIntervalSwitch.
  ///
  /// In vi, this message translates to:
  /// **'Đội {team} chạm 11 · nghỉ 60 giây và đổi sân!'**
  String matchLiveIntervalSwitch(String team);

  /// No description provided for @matchLiveInterval.
  ///
  /// In vi, this message translates to:
  /// **'Đội {team} chạm 11 · nghỉ 60 giây'**
  String matchLiveInterval(String team);

  /// No description provided for @matchLiveBreakSwitch.
  ///
  /// In vi, this message translates to:
  /// **'Nghỉ & đổi sân'**
  String get matchLiveBreakSwitch;

  /// No description provided for @matchLiveBreakInGame.
  ///
  /// In vi, this message translates to:
  /// **'Nghỉ giữa game'**
  String get matchLiveBreakInGame;

  /// No description provided for @matchLiveGameWon.
  ///
  /// In vi, this message translates to:
  /// **'Đội {team} thắng game {game} · {a}–{b}. Đổi sân!'**
  String matchLiveGameWon(String team, int game, int a, int b);

  /// No description provided for @matchLiveBreakBetweenGames.
  ///
  /// In vi, this message translates to:
  /// **'Nghỉ giữa hai game'**
  String get matchLiveBreakBetweenGames;

  /// No description provided for @matchLiveMatchWon.
  ///
  /// In vi, this message translates to:
  /// **'Đội {team} thắng trận!'**
  String matchLiveMatchWon(String team);

  /// No description provided for @matchLiveUndone.
  ///
  /// In vi, this message translates to:
  /// **'Đã hoàn tác · {a}–{b}'**
  String matchLiveUndone(int a, int b);

  /// No description provided for @matchLiveServeFixed.
  ///
  /// In vi, this message translates to:
  /// **'Đã sửa quyền giao: Đội {team} · {name} giao'**
  String matchLiveServeFixed(String team, String name);

  /// No description provided for @matchLiveWakeOn.
  ///
  /// In vi, this message translates to:
  /// **'Màn hình sẽ luôn sáng trong lúc ghi điểm'**
  String get matchLiveWakeOn;

  /// No description provided for @matchLiveWakeOff.
  ///
  /// In vi, this message translates to:
  /// **'Đã tắt giữ màn hình sáng'**
  String get matchLiveWakeOff;

  /// No description provided for @matchLiveNotFinishedTitle.
  ///
  /// In vi, this message translates to:
  /// **'Trận chưa kết thúc'**
  String get matchLiveNotFinishedTitle;

  /// No description provided for @matchLiveNotFinishedBody.
  ///
  /// In vi, this message translates to:
  /// **'Đang game {game} · {a}–{b} (game {wonA}–{wonB}). Một đội cần thắng 2 game thì kết quả mới được ghi Elo.'**
  String matchLiveNotFinishedBody(int game, int a, int b, int wonA, int wonB);

  /// No description provided for @matchLiveKeepScoring.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục ghi điểm'**
  String get matchLiveKeepScoring;

  /// No description provided for @matchLiveSimulate.
  ///
  /// In vi, this message translates to:
  /// **'Mô phỏng nhanh đến hết trận'**
  String get matchLiveSimulate;

  /// No description provided for @matchLiveCancelMatch.
  ///
  /// In vi, this message translates to:
  /// **'Hủy trận (không tính Elo)'**
  String get matchLiveCancelMatch;

  /// No description provided for @matchLiveCancelled.
  ///
  /// In vi, this message translates to:
  /// **'Đã hủy trận · không tính Elo, sân 3 được trả lại'**
  String get matchLiveCancelled;

  /// No description provided for @matchLiveMatchOver.
  ///
  /// In vi, this message translates to:
  /// **'Hết trận · {wonA}–{wonB}'**
  String matchLiveMatchOver(int wonA, int wonB);

  /// No description provided for @matchLiveGameTo21.
  ///
  /// In vi, this message translates to:
  /// **'Game {game} · chạm 21'**
  String matchLiveGameTo21(int game);

  /// No description provided for @matchLiveServeDiagram.
  ///
  /// In vi, this message translates to:
  /// **'Sơ đồ giao cầu'**
  String get matchLiveServeDiagram;

  /// No description provided for @matchLiveFinished.
  ///
  /// In vi, this message translates to:
  /// **'Trận đã kết thúc'**
  String get matchLiveFinished;

  /// No description provided for @matchLiveServeBox.
  ///
  /// In vi, this message translates to:
  /// **'{team} giao · ô {box}'**
  String matchLiveServeBox(String team, String box);

  /// No description provided for @matchLiveBoxRight.
  ///
  /// In vi, this message translates to:
  /// **'phải (chẵn)'**
  String get matchLiveBoxRight;

  /// No description provided for @matchLiveBoxLeft.
  ///
  /// In vi, this message translates to:
  /// **'trái (lẻ)'**
  String get matchLiveBoxLeft;

  /// No description provided for @matchLiveUndo.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tác'**
  String get matchLiveUndo;

  /// No description provided for @matchLiveSwitchServe.
  ///
  /// In vi, this message translates to:
  /// **'Đổi giao cầu'**
  String get matchLiveSwitchServe;

  /// No description provided for @matchLiveBreak60.
  ///
  /// In vi, this message translates to:
  /// **'Nghỉ 60s'**
  String get matchLiveBreak60;

  /// No description provided for @matchLiveKeepScreenOn.
  ///
  /// In vi, this message translates to:
  /// **'Giữ màn hình sáng'**
  String get matchLiveKeepScreenOn;

  /// No description provided for @matchLiveWakeOnHint.
  ///
  /// In vi, this message translates to:
  /// **'Đang bật · màn hình không tự tắt'**
  String get matchLiveWakeOnHint;

  /// No description provided for @matchLiveWakeOffHint.
  ///
  /// In vi, this message translates to:
  /// **'Không tự tắt màn hình khi đang ghi điểm'**
  String get matchLiveWakeOffHint;

  /// No description provided for @matchLiveTimeline.
  ///
  /// In vi, this message translates to:
  /// **'Diễn biến game {game}'**
  String matchLiveTimeline(int game);

  /// No description provided for @matchLiveTimelineSuffix.
  ///
  /// In vi, this message translates to:
  /// **' điểm · mới nhất bên phải'**
  String get matchLiveTimelineSuffix;

  /// No description provided for @matchLiveNoPoints.
  ///
  /// In vi, this message translates to:
  /// **'Game mới · chưa có điểm'**
  String get matchLiveNoPoints;

  /// No description provided for @matchLiveEloPending.
  ///
  /// In vi, this message translates to:
  /// **'Elo đang chờ'**
  String get matchLiveEloPending;

  /// No description provided for @matchIfTeamAWins.
  ///
  /// In vi, this message translates to:
  /// **'Nếu A thắng'**
  String get matchIfTeamAWins;

  /// No description provided for @matchIfTeamBWins.
  ///
  /// In vi, this message translates to:
  /// **'Nếu B thắng'**
  String get matchIfTeamBWins;

  /// No description provided for @matchLiveEloNote.
  ///
  /// In vi, this message translates to:
  /// **'Elo được ghi khi đội trưởng hai bên xác nhận hoặc quét mã QR sau trận.'**
  String get matchLiveEloNote;

  /// No description provided for @matchLiveTitle.
  ///
  /// In vi, this message translates to:
  /// **'{court} · Trực tiếp'**
  String matchLiveTitle(String court);

  /// No description provided for @matchLiveLinkCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép link livescore cho khán giả'**
  String get matchLiveLinkCopied;

  /// No description provided for @matchLiveShareLivescore.
  ///
  /// In vi, this message translates to:
  /// **'Chia sẻ livescore'**
  String get matchLiveShareLivescore;

  /// No description provided for @matchLiveFinishAndElo.
  ///
  /// In vi, this message translates to:
  /// **'Kết thúc & xem Elo'**
  String get matchLiveFinishAndElo;

  /// No description provided for @matchLiveFinishMatch.
  ///
  /// In vi, this message translates to:
  /// **'Kết thúc trận'**
  String get matchLiveFinishMatch;

  /// No description provided for @matchLiveBadge.
  ///
  /// In vi, this message translates to:
  /// **'TRỰC TIẾP'**
  String get matchLiveBadge;

  /// No description provided for @matchLiveGamesWon.
  ///
  /// In vi, this message translates to:
  /// **'Số game thắng'**
  String get matchLiveGamesWon;

  /// No description provided for @matchLiveServing.
  ///
  /// In vi, this message translates to:
  /// **'GIAO'**
  String get matchLiveServing;

  /// No description provided for @matchLiveTeamWonMatch.
  ///
  /// In vi, this message translates to:
  /// **'Đội {team} thắng trận {wonA}–{wonB}'**
  String matchLiveTeamWonMatch(String team, int wonA, int wonB);

  /// No description provided for @matchLiveGoldenPoint.
  ///
  /// In vi, this message translates to:
  /// **'ĐIỂM VÀNG · AI CHẠM 30 THẮNG'**
  String get matchLiveGoldenPoint;

  /// No description provided for @matchLiveDeuce.
  ///
  /// In vi, this message translates to:
  /// **'DEUCE · phải hơn 2 điểm'**
  String get matchLiveDeuce;

  /// No description provided for @matchLiveMatchPoint.
  ///
  /// In vi, this message translates to:
  /// **'MATCH POINT · Đội {team}'**
  String matchLiveMatchPoint(String team);

  /// No description provided for @matchLiveGamePoint.
  ///
  /// In vi, this message translates to:
  /// **'GAME POINT · Đội {team}'**
  String matchLiveGamePoint(String team);

  /// No description provided for @matchLiveServerPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Giao: '**
  String get matchLiveServerPrefix;

  /// No description provided for @matchLiveReceiverPrefix.
  ///
  /// In vi, this message translates to:
  /// **'nhận: '**
  String get matchLiveReceiverPrefix;

  /// No description provided for @matchKindMd.
  ///
  /// In vi, this message translates to:
  /// **'Đôi nam'**
  String get matchKindMd;

  /// No description provided for @matchKindXd.
  ///
  /// In vi, this message translates to:
  /// **'Đôi nam nữ'**
  String get matchKindXd;

  /// No description provided for @matchKindWd.
  ///
  /// In vi, this message translates to:
  /// **'Đôi nữ'**
  String get matchKindWd;

  /// No description provided for @matchYou.
  ///
  /// In vi, this message translates to:
  /// **'Bạn'**
  String get matchYou;

  /// No description provided for @matchSetupNotEligible.
  ///
  /// In vi, this message translates to:
  /// **'{name} không phù hợp nội dung {kind}'**
  String matchSetupNotEligible(String name, String kind);

  /// No description provided for @matchSetupTeamFull.
  ///
  /// In vi, this message translates to:
  /// **'Đủ 4 người rồi — bỏ chọn một người trước'**
  String get matchSetupTeamFull;

  /// No description provided for @matchSetupNotEnough.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đủ 4 người phù hợp nội dung này'**
  String get matchSetupNotEnough;

  /// No description provided for @matchSetupBalanced.
  ///
  /// In vi, this message translates to:
  /// **'Đã ghép cân bằng nhất · chênh {diff} Elo TB'**
  String matchSetupBalanced(int diff);

  /// No description provided for @matchSetupDrawDone.
  ///
  /// In vi, this message translates to:
  /// **'Bốc thăm ngẫu nhiên xong'**
  String get matchSetupDrawDone;

  /// No description provided for @matchSetupFewWomen.
  ///
  /// In vi, this message translates to:
  /// **'Mới có 2 nữ check-in — cần 4 người cho đôi nữ'**
  String get matchSetupFewWomen;

  /// No description provided for @matchSetupFormatTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thể thức trận'**
  String get matchSetupFormatTitle;

  /// No description provided for @matchSetupFormatSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Luật tính điểm rally theo BWF'**
  String get matchSetupFormatSubtitle;

  /// No description provided for @matchSetupGameCount.
  ///
  /// In vi, this message translates to:
  /// **'Số game'**
  String get matchSetupGameCount;

  /// No description provided for @matchSetupGames.
  ///
  /// In vi, this message translates to:
  /// **'{count} game'**
  String matchSetupGames(int count);

  /// No description provided for @matchSetupBestOf3.
  ///
  /// In vi, this message translates to:
  /// **'Thắng 2/3 game'**
  String get matchSetupBestOf3;

  /// No description provided for @matchSetupPointsPerGame.
  ///
  /// In vi, this message translates to:
  /// **'Điểm mỗi game'**
  String get matchSetupPointsPerGame;

  /// No description provided for @matchSetupRulesNote.
  ///
  /// In vi, this message translates to:
  /// **'Từ 20–20 phải hơn 2 điểm; 29–29 thì ai chạm 30 thắng. Nghỉ 60 giây khi một đội chạm 11.'**
  String get matchSetupRulesNote;

  /// No description provided for @matchSetupFormatUpdated.
  ///
  /// In vi, this message translates to:
  /// **'Đã cập nhật thể thức'**
  String get matchSetupFormatUpdated;

  /// No description provided for @matchSetupPickFour.
  ///
  /// In vi, this message translates to:
  /// **'Chọn đủ 4 người trước khi bắt đầu'**
  String get matchSetupPickFour;

  /// No description provided for @matchSetupFormatSummary.
  ///
  /// In vi, this message translates to:
  /// **'{games} game · chạm {points}'**
  String matchSetupFormatSummary(int games, int points);

  /// No description provided for @matchSetupRandomDraw.
  ///
  /// In vi, this message translates to:
  /// **'Bốc thăm ngẫu nhiên'**
  String get matchSetupRandomDraw;

  /// No description provided for @matchSetupAutoHint.
  ///
  /// In vi, this message translates to:
  /// **'Chọn 4 người cân Elo nhất, ưu tiên người chờ lâu'**
  String get matchSetupAutoHint;

  /// No description provided for @matchSetupTitle.
  ///
  /// In vi, this message translates to:
  /// **'Ghép cặp & tạo trận'**
  String get matchSetupTitle;

  /// No description provided for @matchSetupDraftSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu nháp · trận xếp hàng chờ sân 3'**
  String get matchSetupDraftSaved;

  /// No description provided for @matchSetupStart.
  ///
  /// In vi, this message translates to:
  /// **'Bắt đầu trận & ghi điểm'**
  String get matchSetupStart;

  /// No description provided for @matchSetupCourtFree.
  ///
  /// In vi, this message translates to:
  /// **'{court} trống'**
  String matchSetupCourtFree(String court);

  /// No description provided for @matchSetupCheckedInSuffix.
  ///
  /// In vi, this message translates to:
  /// **' đã check-in'**
  String get matchSetupCheckedInSuffix;

  /// No description provided for @matchSetupNature.
  ///
  /// In vi, this message translates to:
  /// **'TÍNH CHẤT'**
  String get matchSetupNature;

  /// No description provided for @matchSetupRated.
  ///
  /// In vi, this message translates to:
  /// **'Xếp hạng'**
  String get matchSetupRated;

  /// No description provided for @matchSetupFriendly.
  ///
  /// In vi, this message translates to:
  /// **'Giao hữu'**
  String get matchSetupFriendly;

  /// No description provided for @matchSetupNoElo.
  ///
  /// In vi, this message translates to:
  /// **'Không tính Elo'**
  String get matchSetupNoElo;

  /// No description provided for @matchSetupFormat.
  ///
  /// In vi, this message translates to:
  /// **'THỂ THỨC'**
  String get matchSetupFormat;

  /// No description provided for @matchSetupChange.
  ///
  /// In vi, this message translates to:
  /// **'Đổi'**
  String get matchSetupChange;

  /// No description provided for @matchSetupDeuceNote.
  ///
  /// In vi, this message translates to:
  /// **'Deuce +2 · tối đa 30'**
  String get matchSetupDeuceNote;

  /// No description provided for @matchSetupLineup.
  ///
  /// In vi, this message translates to:
  /// **'{court} · ĐỘI HÌNH'**
  String matchSetupLineup(String court);

  /// No description provided for @matchSetupTapToSwap.
  ///
  /// In vi, this message translates to:
  /// **'Chạm người bên dưới để đổi'**
  String get matchSetupTapToSwap;

  /// No description provided for @matchSetupNeedMore.
  ///
  /// In vi, this message translates to:
  /// **'Cần thêm {count} người'**
  String matchSetupNeedMore(int count);

  /// No description provided for @matchSetupTotalPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Tổng '**
  String get matchSetupTotalPrefix;

  /// No description provided for @matchSetupAvgSep.
  ///
  /// In vi, this message translates to:
  /// **' · TB '**
  String get matchSetupAvgSep;

  /// No description provided for @matchSetupPickPlayer.
  ///
  /// In vi, this message translates to:
  /// **'Chọn người'**
  String get matchSetupPickPlayer;

  /// No description provided for @matchSetupForecastNeedFour.
  ///
  /// In vi, this message translates to:
  /// **'Chọn đủ 4 người để xem dự báo'**
  String get matchSetupForecastNeedFour;

  /// No description provided for @matchSetupForecastFriendly.
  ///
  /// In vi, this message translates to:
  /// **'Trận giao hữu — không tính Elo'**
  String get matchSetupForecastFriendly;

  /// No description provided for @matchSetupForecastTitle.
  ///
  /// In vi, this message translates to:
  /// **'Dự kiến biến động Elo'**
  String get matchSetupForecastTitle;

  /// No description provided for @matchSetupForecastFormula.
  ///
  /// In vi, this message translates to:
  /// **'Δ = 32 × (kết quả − khả năng thắng theo Elo TB đội). Cả hai người cùng đội nhận cùng mức.'**
  String get matchSetupForecastFormula;

  /// No description provided for @matchSetupWaited.
  ///
  /// In vi, this message translates to:
  /// **'chờ {count} lượt'**
  String matchSetupWaited(int count);

  /// No description provided for @matchSetupIneligible.
  ///
  /// In vi, this message translates to:
  /// **'không phù hợp'**
  String get matchSetupIneligible;

  /// No description provided for @matchSetupAutoPair.
  ///
  /// In vi, this message translates to:
  /// **'Ghép cặp tự động'**
  String get matchSetupAutoPair;

  /// No description provided for @matchSetupCheckedInPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Đã check-in '**
  String get matchSetupCheckedInPrefix;

  /// No description provided for @matchSetupEligibleCount.
  ///
  /// In vi, this message translates to:
  /// **'({count} phù hợp)'**
  String matchSetupEligibleCount(int count);

  /// No description provided for @matchSetupWinChance.
  ///
  /// In vi, this message translates to:
  /// **'khả năng thắng'**
  String get matchSetupWinChance;

  /// No description provided for @matchCourtSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Sân cầu lông nhìn từ trên xuống'**
  String get matchCourtSemantics;

  /// No description provided for @matchResultBadge.
  ///
  /// In vi, this message translates to:
  /// **'KẾT QUẢ'**
  String get matchResultBadge;

  /// No description provided for @matchResultTeamWon.
  ///
  /// In vi, this message translates to:
  /// **'Đội {team} thắng {won}–{lost}'**
  String matchResultTeamWon(String team, int won, int lost);

  /// No description provided for @matchResultTierUp.
  ///
  /// In vi, this message translates to:
  /// **'Bạn lên hạng {tier}!'**
  String matchResultTierUp(String tier);

  /// No description provided for @matchResultConfirmCode.
  ///
  /// In vi, this message translates to:
  /// **'Mã xác nhận'**
  String get matchResultConfirmCode;

  /// No description provided for @matchResultShowQr.
  ///
  /// In vi, this message translates to:
  /// **'Đưa mã QR cho đội trưởng đội B quét để xác nhận'**
  String get matchResultShowQr;

  /// No description provided for @matchResultViewLeaderboard.
  ///
  /// In vi, this message translates to:
  /// **'Xem BXH'**
  String get matchResultViewLeaderboard;

  /// No description provided for @matchResultYouSuffix.
  ///
  /// In vi, this message translates to:
  /// **' (bạn)'**
  String get matchResultYouSuffix;

  /// No description provided for @matchResultConfirmStatus.
  ///
  /// In vi, this message translates to:
  /// **'{confirmed} đã xác nhận · đang chờ {waiting} (đội B)'**
  String matchResultConfirmStatus(String confirmed, String waiting);

  /// No description provided for @matchSetupKicker.
  ///
  /// In vi, this message translates to:
  /// **'Buổi {day} · {date} · {court}'**
  String matchSetupKicker(String day, String date, String court);

  /// No description provided for @auditChainHint.
  ///
  /// In vi, this message translates to:
  /// **'Sửa bất kỳ bản ghi nào cũng làm hash không khớp với khối sau và bị phát hiện.'**
  String get auditChainHint;

  /// No description provided for @auditRehashing.
  ///
  /// In vi, this message translates to:
  /// **'Tính lại hash khối {block} và so với khối sau…'**
  String auditRehashing(String block);

  /// No description provided for @auditChainIntactToast.
  ///
  /// In vi, this message translates to:
  /// **'Chuỗi nhật ký toàn vẹn · {ok}/{total} khối khớp'**
  String auditChainIntactToast(int ok, int total);

  /// No description provided for @adminPrivacyNoteDevicePrefix.
  ///
  /// In vi, this message translates to:
  /// **'Nhật ký chỉ lưu thiết bị và IP đã che, '**
  String get adminPrivacyNoteDevicePrefix;

  /// No description provided for @adminPrivacyNoGps.
  ///
  /// In vi, this message translates to:
  /// **'không lưu vị trí GPS'**
  String get adminPrivacyNoGps;

  /// No description provided for @adminPrivacyNoteMembersSuffix.
  ///
  /// In vi, this message translates to:
  /// **'. Thành viên thường xem được bản rút gọn, không thấy IP.'**
  String get adminPrivacyNoteMembersSuffix;

  /// No description provided for @securityLogTitle.
  ///
  /// In vi, this message translates to:
  /// **'Nhật ký bảo mật'**
  String get securityLogTitle;

  /// No description provided for @auditRecordTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bản ghi #{id}'**
  String auditRecordTitle(String id);

  /// No description provided for @auditLinkCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép link bản ghi #{id}'**
  String auditLinkCopied(String id);

  /// No description provided for @auditDownloadPdf.
  ///
  /// In vi, this message translates to:
  /// **'Tải PDF'**
  String get auditDownloadPdf;

  /// No description provided for @auditPdfGenerating.
  ///
  /// In vi, this message translates to:
  /// **'Đang tạo PDF bản ghi #{id} có chữ ký của server'**
  String auditPdfGenerating(String id);

  /// No description provided for @auditVerify.
  ///
  /// In vi, this message translates to:
  /// **'Xác minh toàn vẹn'**
  String get auditVerify;

  /// No description provided for @auditVerifying.
  ///
  /// In vi, this message translates to:
  /// **'Đang kiểm tra…'**
  String get auditVerifying;

  /// No description provided for @auditVerified.
  ///
  /// In vi, this message translates to:
  /// **'Đã xác minh'**
  String get auditVerified;

  /// No description provided for @auditTypeLimitChange.
  ///
  /// In vi, this message translates to:
  /// **'Đổi hạn mức'**
  String get auditTypeLimitChange;

  /// No description provided for @auditImmutable.
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi · không thể sửa'**
  String get auditImmutable;

  /// No description provided for @auditAfter.
  ///
  /// In vi, this message translates to:
  /// **'SAU'**
  String get auditAfter;

  /// No description provided for @auditBefore.
  ///
  /// In vi, this message translates to:
  /// **'TRƯỚC'**
  String get auditBefore;

  /// No description provided for @auditAppliedAt.
  ///
  /// In vi, this message translates to:
  /// **'áp dụng ngay lúc {time}'**
  String auditAppliedAt(String time);

  /// No description provided for @auditLimitPerItem.
  ///
  /// In vi, this message translates to:
  /// **'hạn mức tự duyệt / khoản'**
  String get auditLimitPerItem;

  /// No description provided for @auditBeforeAfter.
  ///
  /// In vi, this message translates to:
  /// **'Trước và sau'**
  String get auditBeforeAfter;

  /// No description provided for @auditChangeDetails.
  ///
  /// In vi, this message translates to:
  /// **'Chi tiết thay đổi'**
  String get auditChangeDetails;

  /// No description provided for @auditAuthMethod.
  ///
  /// In vi, this message translates to:
  /// **'Phương thức xác thực'**
  String get auditAuthMethod;

  /// No description provided for @auditValid.
  ///
  /// In vi, this message translates to:
  /// **'Hợp lệ'**
  String get auditValid;

  /// No description provided for @auditDevice.
  ///
  /// In vi, this message translates to:
  /// **'Thiết bị'**
  String get auditDevice;

  /// No description provided for @auditTrusted.
  ///
  /// In vi, this message translates to:
  /// **'Tin cậy'**
  String get auditTrusted;

  /// No description provided for @auditIpAddress.
  ///
  /// In vi, this message translates to:
  /// **'Địa chỉ IP'**
  String get auditIpAddress;

  /// No description provided for @auditMasked.
  ///
  /// In vi, this message translates to:
  /// **'đã che'**
  String get auditMasked;

  /// No description provided for @auditNotChecked.
  ///
  /// In vi, this message translates to:
  /// **'Chưa kiểm tra'**
  String get auditNotChecked;

  /// No description provided for @auditChecking.
  ///
  /// In vi, this message translates to:
  /// **'Đang kiểm tra'**
  String get auditChecking;

  /// No description provided for @auditIntact.
  ///
  /// In vi, this message translates to:
  /// **'Toàn vẹn'**
  String get auditIntact;

  /// No description provided for @auditHashChain.
  ///
  /// In vi, this message translates to:
  /// **'CHUỖI HASH'**
  String get auditHashChain;

  /// No description provided for @auditLinkedToPrevious.
  ///
  /// In vi, this message translates to:
  /// **'Bản ghi nối với bản ghi trước'**
  String get auditLinkedToPrevious;

  /// No description provided for @auditRecordHash.
  ///
  /// In vi, this message translates to:
  /// **'Hash bản ghi'**
  String get auditRecordHash;

  /// No description provided for @auditHashCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép hash {hash}'**
  String auditHashCopied(String hash);

  /// No description provided for @auditPrevHash.
  ///
  /// In vi, this message translates to:
  /// **'Hash bản ghi trước'**
  String get auditPrevHash;

  /// No description provided for @auditAlgorithm.
  ///
  /// In vi, this message translates to:
  /// **'Thuật toán'**
  String get auditAlgorithm;

  /// No description provided for @auditBlocksMatch.
  ///
  /// In vi, this message translates to:
  /// **'{ok}/{total} khối khớp hash.'**
  String auditBlocksMatch(int ok, int total);

  /// No description provided for @auditNeverModified.
  ///
  /// In vi, this message translates to:
  /// **' Bản ghi #{id} chưa từng bị sửa.'**
  String auditNeverModified(String id);

  /// No description provided for @securityLogExportReady.
  ///
  /// In vi, this message translates to:
  /// **'Báo cáo kiểm toán 30 ngày đã sẵn sàng'**
  String get securityLogExportReady;

  /// No description provided for @securityLogFilterRole.
  ///
  /// In vi, this message translates to:
  /// **'Đổi quyền'**
  String get securityLogFilterRole;

  /// No description provided for @securityLogFilterSpend.
  ///
  /// In vi, this message translates to:
  /// **'Duyệt chi'**
  String get securityLogFilterSpend;

  /// No description provided for @securityLogFilterLogin.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập lạ'**
  String get securityLogFilterLogin;

  /// No description provided for @securityLogEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Không có sự kiện nào thuộc loại này'**
  String get securityLogEmpty;

  /// No description provided for @securityLogHashNote.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi bản ghi chứa hash của bản ghi trước, nên mọi chỉnh sửa đều làm đứt chuỗi và bị phát hiện ngay. Nhật ký chỉ lưu thiết bị và IP, '**
  String get securityLogHashNote;

  /// No description provided for @securityLogSearch.
  ///
  /// In vi, this message translates to:
  /// **'Tìm trong nhật ký'**
  String get securityLogSearch;

  /// No description provided for @securityLogAdvancedFilter.
  ///
  /// In vi, this message translates to:
  /// **'Lọc nâng cao'**
  String get securityLogAdvancedFilter;

  /// No description provided for @securityLogAdvancedFilterSoon.
  ///
  /// In vi, this message translates to:
  /// **'Lọc theo người thực hiện và khoảng ngày — bản sau'**
  String get securityLogAdvancedFilterSoon;

  /// No description provided for @securityLogExport.
  ///
  /// In vi, this message translates to:
  /// **'Xuất báo cáo kiểm toán (PDF)'**
  String get securityLogExport;

  /// No description provided for @securityLogExporting.
  ///
  /// In vi, this message translates to:
  /// **'Đang ký và xuất {count} bản ghi…'**
  String securityLogExporting(int count);

  /// No description provided for @securityLogExported.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi báo cáo tới email Ban quản trị'**
  String get securityLogExported;

  /// No description provided for @securityLogChainIntact.
  ///
  /// In vi, this message translates to:
  /// **'Chuỗi nhật ký toàn vẹn'**
  String get securityLogChainIntact;

  /// No description provided for @securityLogAppendOnly.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ ghi thêm · không ai sửa hay xoá được, kể cả Chủ nhiệm'**
  String get securityLogAppendOnly;

  /// No description provided for @securityLogStatEvents.
  ///
  /// In vi, this message translates to:
  /// **'sự kiện / 30 ngày'**
  String get securityLogStatEvents;

  /// No description provided for @securityLogStatHashOk.
  ///
  /// In vi, this message translates to:
  /// **'khối khớp hash'**
  String get securityLogStatHashOk;

  /// No description provided for @securityLogStatOddLogins.
  ///
  /// In vi, this message translates to:
  /// **'đăng nhập lạ'**
  String get securityLogStatOddLogins;

  /// No description provided for @securityLogLatestPrefix.
  ///
  /// In vi, this message translates to:
  /// **'mới nhất '**
  String get securityLogLatestPrefix;

  /// No description provided for @securityLogDayCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} sự kiện'**
  String securityLogDayCount(int count);

  /// No description provided for @securityLogOtpVerified.
  ///
  /// In vi, this message translates to:
  /// **'Đã xác thực OTP'**
  String get securityLogOtpVerified;

  /// No description provided for @securityLogNoRoleAction.
  ///
  /// In vi, this message translates to:
  /// **'Không có thao tác quyền'**
  String get securityLogNoRoleAction;

  /// No description provided for @stepUpTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xác thực lại để lưu'**
  String get stepUpTitle;

  /// No description provided for @stepUpSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Thay đổi quyền của {name} là thao tác nhạy cảm. Cần xác nhận đúng là bạn.'**
  String stepUpSubtitle(String name);

  /// No description provided for @stepUpStepOtp.
  ///
  /// In vi, this message translates to:
  /// **'Mã OTP'**
  String get stepUpStepOtp;

  /// No description provided for @stepUpStepLog.
  ///
  /// In vi, this message translates to:
  /// **'Ghi nhật ký'**
  String get stepUpStepLog;

  /// No description provided for @stepUpWillLog.
  ///
  /// In vi, this message translates to:
  /// **'SẼ GHI VÀO NHẬT KÝ'**
  String get stepUpWillLog;

  /// No description provided for @stepUpLater.
  ///
  /// In vi, this message translates to:
  /// **'Để sau'**
  String get stepUpLater;

  /// No description provided for @stepUpFaceOk.
  ///
  /// In vi, this message translates to:
  /// **'FaceID khớp'**
  String get stepUpFaceOk;

  /// No description provided for @stepUpFaceScanning.
  ///
  /// In vi, this message translates to:
  /// **'Đang quét khuôn mặt…'**
  String get stepUpFaceScanning;

  /// No description provided for @stepUpTrustedDevice.
  ///
  /// In vi, this message translates to:
  /// **'{device} · thiết bị tin cậy'**
  String stepUpTrustedDevice(String device);

  /// No description provided for @stepUpEnterOtp.
  ///
  /// In vi, this message translates to:
  /// **'Nhập mã 6 số đã gửi qua Zalo'**
  String get stepUpEnterOtp;

  /// No description provided for @stepUpFillDemo.
  ///
  /// In vi, this message translates to:
  /// **'Điền mã demo'**
  String get stepUpFillDemo;

  /// No description provided for @stepUpExpiresIn.
  ///
  /// In vi, this message translates to:
  /// **'Mã hết hạn sau '**
  String get stepUpExpiresIn;

  /// No description provided for @stepUpResent.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi lại mã OTP qua Zalo'**
  String get stepUpResent;

  /// No description provided for @stepUpResend.
  ///
  /// In vi, this message translates to:
  /// **'Gửi lại'**
  String get stepUpResend;

  /// No description provided for @adminRoleChairman.
  ///
  /// In vi, this message translates to:
  /// **'Chủ nhiệm'**
  String get adminRoleChairman;

  /// No description provided for @adminRoleTreasurer.
  ///
  /// In vi, this message translates to:
  /// **'Thủ quỹ'**
  String get adminRoleTreasurer;

  /// No description provided for @adminRoleReferee.
  ///
  /// In vi, this message translates to:
  /// **'Ban chuyên môn'**
  String get adminRoleReferee;

  /// No description provided for @memberAccessLockChairmanTransfer.
  ///
  /// In vi, this message translates to:
  /// **'Chủ nhiệm phải chuyển giao cho người khác trước khi đổi vai trò'**
  String get memberAccessLockChairmanTransfer;

  /// No description provided for @memberAccessLockSingleChairman.
  ///
  /// In vi, this message translates to:
  /// **'CLB chỉ có 1 Chủ nhiệm ({name}). Muốn đổi phải qua luồng chuyển giao.'**
  String memberAccessLockSingleChairman(String name);

  /// No description provided for @memberAccessLockCurrentChairman.
  ///
  /// In vi, this message translates to:
  /// **'Chủ nhiệm hiện tại · đổi qua luồng chuyển giao'**
  String get memberAccessLockCurrentChairman;

  /// No description provided for @memberAccessLockDebt.
  ///
  /// In vi, this message translates to:
  /// **'Đang nợ {amount} — tất toán trước khi nhận vai trò quản trị'**
  String memberAccessLockDebt(String amount);

  /// No description provided for @memberAccessOn.
  ///
  /// In vi, this message translates to:
  /// **'Bật'**
  String get memberAccessOn;

  /// No description provided for @memberAccessOff.
  ///
  /// In vi, this message translates to:
  /// **'Tắt'**
  String get memberAccessOff;

  /// No description provided for @memberAccessFieldRole.
  ///
  /// In vi, this message translates to:
  /// **'Vai trò'**
  String get memberAccessFieldRole;

  /// No description provided for @memberAccessFieldLimit.
  ///
  /// In vi, this message translates to:
  /// **'Hạn mức duyệt chi'**
  String get memberAccessFieldLimit;

  /// No description provided for @memberAccessNone.
  ///
  /// In vi, this message translates to:
  /// **'Không có'**
  String get memberAccessNone;

  /// No description provided for @memberAccessFieldScale.
  ///
  /// In vi, this message translates to:
  /// **'Quy mô giải'**
  String get memberAccessFieldScale;

  /// No description provided for @memberAccessFieldEloAdj.
  ///
  /// In vi, this message translates to:
  /// **'Chỉnh Elo sau trận'**
  String get memberAccessFieldEloAdj;

  /// No description provided for @memberAccessFieldDraw.
  ///
  /// In vi, this message translates to:
  /// **'Bốc thăm & xếp lịch'**
  String get memberAccessFieldDraw;

  /// No description provided for @memberAccessFieldReg.
  ///
  /// In vi, this message translates to:
  /// **'Đăng ký buổi'**
  String get memberAccessFieldReg;

  /// No description provided for @memberAccessFieldRanked.
  ///
  /// In vi, this message translates to:
  /// **'Trận xếp hạng'**
  String get memberAccessFieldRanked;

  /// No description provided for @memberAccessFieldFeed.
  ///
  /// In vi, this message translates to:
  /// **'Đăng bài & bình luận'**
  String get memberAccessFieldFeed;

  /// No description provided for @memberAccessNoChanges.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có thay đổi nào để lưu'**
  String get memberAccessNoChanges;

  /// No description provided for @memberAccessSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu · ghi nhật ký #{id}'**
  String memberAccessSaved(String id);

  /// No description provided for @memberAccessNotePrefix.
  ///
  /// In vi, this message translates to:
  /// **'Bấm Lưu sẽ yêu cầu '**
  String get memberAccessNotePrefix;

  /// No description provided for @memberAccessNoteAuth.
  ///
  /// In vi, this message translates to:
  /// **'FaceID + mã OTP'**
  String get memberAccessNoteAuth;

  /// No description provided for @memberAccessNoteMiddle.
  ///
  /// In vi, this message translates to:
  /// **'. Thay đổi được ghi vào '**
  String get memberAccessNoteMiddle;

  /// No description provided for @memberAccessNoteSuffix.
  ///
  /// In vi, this message translates to:
  /// **', nối hash với bản ghi trước; không ai sửa hay xoá được.'**
  String get memberAccessNoteSuffix;

  /// No description provided for @memberAccessKicker.
  ///
  /// In vi, this message translates to:
  /// **'CLB Smashers Q7 · Phân quyền'**
  String get memberAccessKicker;

  /// No description provided for @memberAccessTitle.
  ///
  /// In vi, this message translates to:
  /// **'Quyền của thành viên'**
  String get memberAccessTitle;

  /// No description provided for @memberAccessHelp.
  ///
  /// In vi, this message translates to:
  /// **'Trợ giúp'**
  String get memberAccessHelp;

  /// No description provided for @memberAccessHelpToast.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ Chủ nhiệm được gán vai trò. Người đang nợ không nhận vai trò quản trị.'**
  String get memberAccessHelpToast;

  /// No description provided for @memberAccessYouSuffix.
  ///
  /// In vi, this message translates to:
  /// **' (bạn)'**
  String get memberAccessYouSuffix;

  /// No description provided for @memberAccessRestrictedDebt.
  ///
  /// In vi, this message translates to:
  /// **'Bị hạn chế · nợ {amount}'**
  String memberAccessRestrictedDebt(String amount);

  /// No description provided for @memberAccessJustJoined.
  ///
  /// In vi, this message translates to:
  /// **'Vừa tham gia'**
  String get memberAccessJustJoined;

  /// No description provided for @memberAccessNoDebtChip.
  ///
  /// In vi, this message translates to:
  /// **'Không nợ'**
  String get memberAccessNoDebtChip;

  /// No description provided for @memberAccessRestrictedByDebt.
  ///
  /// In vi, this message translates to:
  /// **' · đang hạn chế do nợ'**
  String get memberAccessRestrictedByDebt;

  /// No description provided for @memberAccessPermNew.
  ///
  /// In vi, this message translates to:
  /// **'+ mới'**
  String get memberAccessPermNew;

  /// No description provided for @memberAccessPermRemoved.
  ///
  /// In vi, this message translates to:
  /// **'− bỏ'**
  String get memberAccessPermRemoved;

  /// No description provided for @memberAccessPickRole.
  ///
  /// In vi, this message translates to:
  /// **'Chọn vai trò'**
  String get memberAccessPickRole;

  /// No description provided for @memberAccessOneRole.
  ///
  /// In vi, this message translates to:
  /// **'1 vai trò / người'**
  String get memberAccessOneRole;

  /// No description provided for @memberAccessRolePerms.
  ///
  /// In vi, this message translates to:
  /// **'Quyền đi kèm vai trò'**
  String get memberAccessRolePerms;

  /// No description provided for @memberAccessPermCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} quyền'**
  String memberAccessPermCount(int count);

  /// No description provided for @memberAccessRoleLocked.
  ///
  /// In vi, this message translates to:
  /// **'{role}, bị khoá: {reason}'**
  String memberAccessRoleLocked(String role, String reason);

  /// No description provided for @memberAccessCurrent.
  ///
  /// In vi, this message translates to:
  /// **'Hiện tại'**
  String get memberAccessCurrent;

  /// No description provided for @memberAccessStartTransfer.
  ///
  /// In vi, this message translates to:
  /// **'Bắt đầu chuyển giao'**
  String get memberAccessStartTransfer;

  /// No description provided for @memberAccessTransferToast.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển giao Chủ nhiệm: người nhận phải đồng ý và cả hai cùng xác thực lại'**
  String get memberAccessTransferToast;

  /// No description provided for @memberAccessLimitWhyChairman.
  ///
  /// In vi, this message translates to:
  /// **'Chủ nhiệm không có hạn mức riêng: là người duyệt thứ hai cho mọi khoản từ {amount}.'**
  String memberAccessLimitWhyChairman(String amount);

  /// No description provided for @memberAccessLimitWhyDebt.
  ///
  /// In vi, this message translates to:
  /// **'Hạn mức chỉ dành cho Thủ quỹ. {name} đang nợ nên không thể nhận vai trò này.'**
  String memberAccessLimitWhyDebt(String name);

  /// No description provided for @memberAccessLimitWhyRole.
  ///
  /// In vi, this message translates to:
  /// **'Hạn mức duyệt chi chỉ áp dụng cho Thủ quỹ. Đổi vai trò ở tab Vai trò để cấp hạn mức.'**
  String get memberAccessLimitWhyRole;

  /// No description provided for @memberAccessNoDebtTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không có công nợ'**
  String get memberAccessNoDebtTitle;

  /// No description provided for @memberAccessDuesPaid.
  ///
  /// In vi, this message translates to:
  /// **'Đã đóng quỹ tháng 11 · {amount}'**
  String memberAccessDuesPaid(String amount);

  /// No description provided for @memberAccessFundDebt.
  ///
  /// In vi, this message translates to:
  /// **'CÔNG NỢ QUỸ'**
  String get memberAccessFundDebt;

  /// No description provided for @memberAccessRestrictedSince.
  ///
  /// In vi, this message translates to:
  /// **'Bị hạn chế quyền từ 13/11 · tự gỡ khi tất toán'**
  String get memberAccessRestrictedSince;

  /// No description provided for @memberAccessRemindVietQr.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc qua VietQR'**
  String get memberAccessRemindVietQr;

  /// No description provided for @memberAccessReminderSent.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi VietQR nhắc nợ {amount} cho {name} (nội dung {memo})'**
  String memberAccessReminderSent(String amount, String name, String memo);

  /// No description provided for @memberAccessGrace7.
  ///
  /// In vi, this message translates to:
  /// **'Gia hạn nợ 7 ngày'**
  String get memberAccessGrace7;

  /// No description provided for @memberAccessDebtRestrictions.
  ///
  /// In vi, this message translates to:
  /// **'Hạn chế khi đang nợ'**
  String get memberAccessDebtRestrictions;

  /// No description provided for @memberAccessTemporary.
  ///
  /// In vi, this message translates to:
  /// **'tạm thời'**
  String get memberAccessTemporary;

  /// No description provided for @memberAccessRegTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đăng ký buổi giao lưu'**
  String get memberAccessRegTitle;

  /// No description provided for @memberAccessRegSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Tắt: không giữ slot của người đã đóng quỹ'**
  String get memberAccessRegSubtitle;

  /// No description provided for @memberAccessRankedTitle.
  ///
  /// In vi, this message translates to:
  /// **'Trận xếp hạng Elo'**
  String get memberAccessRankedTitle;

  /// No description provided for @memberAccessRankedSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Vẫn được ghép khi có người mời'**
  String get memberAccessRankedSubtitle;

  /// No description provided for @memberAccessFeedSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Trên Bảng tin CLB'**
  String get memberAccessFeedSubtitle;

  /// No description provided for @memberAccessPeakTitle.
  ///
  /// In vi, this message translates to:
  /// **'Giữ sân giờ cao điểm'**
  String get memberAccessPeakTitle;

  /// No description provided for @memberAccessPeakSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Tự khoá khi nợ trên 300.000 ₫'**
  String get memberAccessPeakSubtitle;

  /// No description provided for @memberAccessLimitHeader.
  ///
  /// In vi, this message translates to:
  /// **'HẠN MỨC TỰ DUYỆT / KHOẢN'**
  String get memberAccessLimitHeader;

  /// No description provided for @memberAccessBefore.
  ///
  /// In vi, this message translates to:
  /// **'Trước: {value}'**
  String memberAccessBefore(String value);

  /// No description provided for @memberAccessActive.
  ///
  /// In vi, this message translates to:
  /// **'Đang áp dụng'**
  String get memberAccessActive;

  /// No description provided for @memberAccessMillionShort.
  ///
  /// In vi, this message translates to:
  /// **'{n}tr'**
  String memberAccessMillionShort(int n);

  /// No description provided for @memberAccessDualPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Khoản từ '**
  String get memberAccessDualPrefix;

  /// No description provided for @memberAccessDualMiddle.
  ///
  /// In vi, this message translates to:
  /// **' luôn cần '**
  String get memberAccessDualMiddle;

  /// No description provided for @memberAccessDualApprovers.
  ///
  /// In vi, this message translates to:
  /// **'2 người duyệt'**
  String get memberAccessDualApprovers;

  /// No description provided for @memberAccessDualSuffix.
  ///
  /// In vi, this message translates to:
  /// **' (Thủ quỹ + Chủ nhiệm). Người tạo yêu cầu không được tự duyệt.'**
  String get memberAccessDualSuffix;

  /// No description provided for @memberAccessPendingRequests.
  ///
  /// In vi, this message translates to:
  /// **'ÁP VÀO YÊU CẦU ĐANG CHỜ'**
  String get memberAccessPendingRequests;

  /// No description provided for @memberAccessNeedsDual.
  ///
  /// In vi, this message translates to:
  /// **'Cần 2 người duyệt: Thủ quỹ + Chủ nhiệm'**
  String get memberAccessNeedsDual;

  /// No description provided for @memberAccessSelfApprove.
  ///
  /// In vi, this message translates to:
  /// **'{name} tự duyệt được'**
  String memberAccessSelfApprove(String name);

  /// No description provided for @memberAccessOverLimit.
  ///
  /// In vi, this message translates to:
  /// **'Vượt hạn mức → chuyển Chủ nhiệm'**
  String get memberAccessOverLimit;

  /// No description provided for @memberAccessGotoRoleTab.
  ///
  /// In vi, this message translates to:
  /// **'Sang tab Vai trò'**
  String get memberAccessGotoRoleTab;

  /// No description provided for @memberAccessProAuthority.
  ///
  /// In vi, this message translates to:
  /// **'Thẩm quyền chuyên môn'**
  String get memberAccessProAuthority;

  /// No description provided for @memberAccessProWhyDebt.
  ///
  /// In vi, this message translates to:
  /// **'{name} đang nợ {amount} nên không thể nhận vai trò Ban chuyên môn.'**
  String memberAccessProWhyDebt(String name, String amount);

  /// No description provided for @memberAccessProWhyRole.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ Ban chuyên môn và Chủ nhiệm có quyền điều hành giải và chỉnh Elo.'**
  String get memberAccessProWhyRole;

  /// No description provided for @memberAccessMaxScale.
  ///
  /// In vi, this message translates to:
  /// **'QUY MÔ GIẢI TỐI ĐA ĐƯỢC ĐIỀU HÀNH'**
  String get memberAccessMaxScale;

  /// No description provided for @memberAccessScalePairs.
  ///
  /// In vi, this message translates to:
  /// **'tối đa {pairs} cặp · {players} VĐV'**
  String memberAccessScalePairs(int pairs, int players);

  /// No description provided for @memberAccessProPerms.
  ///
  /// In vi, this message translates to:
  /// **'Quyền chuyên môn'**
  String get memberAccessProPerms;

  /// No description provided for @memberAccessEloAdjSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Cần biên bản xác nhận của cả 2 đội · K = 32'**
  String get memberAccessEloAdjSubtitle;

  /// No description provided for @memberAccessDrawTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bốc thăm & xếp lịch giải'**
  String get memberAccessDrawTitle;

  /// No description provided for @memberAccessDrawSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Chia bảng cân bằng theo Elo'**
  String get memberAccessDrawSubtitle;

  /// No description provided for @memberAccessPairingTitle.
  ///
  /// In vi, this message translates to:
  /// **'Ghép cặp buổi giao lưu'**
  String get memberAccessPairingTitle;

  /// No description provided for @memberAccessPairingSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Luôn bật với Ban chuyên môn'**
  String get memberAccessPairingSubtitle;

  /// No description provided for @memberAccessUnsaved.
  ///
  /// In vi, this message translates to:
  /// **'Thay đổi chưa lưu'**
  String get memberAccessUnsaved;

  /// No description provided for @memberAccessItemCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} mục'**
  String memberAccessItemCount(int count);

  /// No description provided for @memberAccessNoChangesHint.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có thay đổi. Chọn vai trò, kéo hạn mức hoặc bật tắt quyền để bắt đầu.'**
  String get memberAccessNoChangesHint;

  /// No description provided for @memberAccessSaveSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Lưu thay đổi, {count} mục'**
  String memberAccessSaveSemantics(int count);

  /// No description provided for @memberAccessSaveChanges.
  ///
  /// In vi, this message translates to:
  /// **'Lưu thay đổi'**
  String get memberAccessSaveChanges;

  /// No description provided for @memberAccessTabRole.
  ///
  /// In vi, this message translates to:
  /// **'Vai trò'**
  String get memberAccessTabRole;

  /// No description provided for @memberAccessTabFinance.
  ///
  /// In vi, this message translates to:
  /// **'Tài chính'**
  String get memberAccessTabFinance;

  /// No description provided for @memberAccessTabPro.
  ///
  /// In vi, this message translates to:
  /// **'Chuyên môn'**
  String get memberAccessTabPro;

  /// No description provided for @scanCodeHint.
  ///
  /// In vi, this message translates to:
  /// **'Không có chữ O, I, số 0, 1'**
  String get scanCodeHint;

  /// No description provided for @scanNotSmashClub.
  ///
  /// In vi, this message translates to:
  /// **'QR không thuộc SmashClub'**
  String get scanNotSmashClub;

  /// No description provided for @scanCodeLength.
  ///
  /// In vi, this message translates to:
  /// **'{count}/6 ký tự'**
  String scanCodeLength(int count);

  /// No description provided for @scanCodeRejected.
  ///
  /// In vi, this message translates to:
  /// **'Không dùng O, I, 0, 1 trong mã'**
  String get scanCodeRejected;

  /// No description provided for @scanCodeFound.
  ///
  /// In vi, this message translates to:
  /// **'Đã tìm thấy'**
  String get scanCodeFound;

  /// No description provided for @scanCodeNotFound.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy mã {code}'**
  String scanCodeNotFound(String code);

  /// No description provided for @scanCodeInvalidToast.
  ///
  /// In vi, this message translates to:
  /// **'Mã {code} không tồn tại hoặc đã hết hạn'**
  String scanCodeInvalidToast(String code);

  /// No description provided for @scanCodeRetry.
  ///
  /// In vi, this message translates to:
  /// **'Thử lại · kiểm tra mã trên lời mời'**
  String get scanCodeRetry;

  /// No description provided for @scanTorchOnToast.
  ///
  /// In vi, this message translates to:
  /// **'Giả lập: đèn flash bật'**
  String get scanTorchOnToast;

  /// No description provided for @scanTorchOffToast.
  ///
  /// In vi, this message translates to:
  /// **'Giả lập: đèn flash tắt'**
  String get scanTorchOffToast;

  /// No description provided for @scanTitle.
  ///
  /// In vi, this message translates to:
  /// **'Quét mã QR'**
  String get scanTitle;

  /// No description provided for @scanSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Buổi giao lưu hoặc lời mời vào CLB'**
  String get scanSubtitle;

  /// No description provided for @scanTorch.
  ///
  /// In vi, this message translates to:
  /// **'Đèn flash'**
  String get scanTorch;

  /// No description provided for @scanSimHeader.
  ///
  /// In vi, this message translates to:
  /// **'GIẢ LẬP QUÉT (DEMO)'**
  String get scanSimHeader;

  /// No description provided for @scanSimSession.
  ///
  /// In vi, this message translates to:
  /// **'Quét QR buổi tối nay'**
  String get scanSimSession;

  /// No description provided for @scanSimClub.
  ///
  /// In vi, this message translates to:
  /// **'Quét QR CLB {club}'**
  String scanSimClub(String club);

  /// No description provided for @scanOrEnterCode.
  ///
  /// In vi, this message translates to:
  /// **'Hoặc nhập mã 6 ký tự'**
  String get scanOrEnterCode;

  /// No description provided for @scanPickFromGallery.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ảnh QR từ thư viện'**
  String get scanPickFromGallery;

  /// No description provided for @scanPickFromGalleryToast.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ảnh chụp màn hình có QR · bản sau sẽ đọc được QR từ ảnh'**
  String get scanPickFromGalleryToast;

  /// No description provided for @scanStatusOpening.
  ///
  /// In vi, this message translates to:
  /// **'Đang mở camera…'**
  String get scanStatusOpening;

  /// No description provided for @scanStatusSimulated.
  ///
  /// In vi, this message translates to:
  /// **'Camera sẽ có ở bản app thật · đang giả lập'**
  String get scanStatusSimulated;

  /// No description provided for @scanStatusDetecting.
  ///
  /// In vi, this message translates to:
  /// **'Đang nhận diện…'**
  String get scanStatusDetecting;

  /// No description provided for @scanStatusLocked.
  ///
  /// In vi, this message translates to:
  /// **'Đã nhận mã'**
  String get scanStatusLocked;

  /// No description provided for @scanSimulatedHint.
  ///
  /// In vi, this message translates to:
  /// **'Dùng nút giả lập hoặc nhập mã bên dưới'**
  String get scanSimulatedHint;

  /// No description provided for @scanResultSession.
  ///
  /// In vi, this message translates to:
  /// **'BUỔI GIAO LƯU · '**
  String get scanResultSession;

  /// No description provided for @scanResultClub.
  ///
  /// In vi, this message translates to:
  /// **'LỜI MỜI VÀO CLB · '**
  String get scanResultClub;

  /// No description provided for @inviteCodeFieldLabel.
  ///
  /// In vi, this message translates to:
  /// **'Mã mời 6 ký tự'**
  String get inviteCodeFieldLabel;

  /// No description provided for @notificationsCatMatch.
  ///
  /// In vi, this message translates to:
  /// **'Buổi & trận'**
  String get notificationsCatMatch;

  /// No description provided for @notificationsCatFund.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ'**
  String get notificationsCatFund;

  /// No description provided for @notificationsCatClub.
  ///
  /// In vi, this message translates to:
  /// **'CLB'**
  String get notificationsCatClub;

  /// No description provided for @notificationsGroupToday.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay'**
  String get notificationsGroupToday;

  /// No description provided for @notificationsGroupYesterday.
  ///
  /// In vi, this message translates to:
  /// **'Hôm qua'**
  String get notificationsGroupYesterday;

  /// No description provided for @notificationsGroupWeek.
  ///
  /// In vi, this message translates to:
  /// **'Tuần này'**
  String get notificationsGroupWeek;

  /// No description provided for @notificationsNoneUnread.
  ///
  /// In vi, this message translates to:
  /// **'Không còn thông báo chưa đọc'**
  String get notificationsNoneUnread;

  /// No description provided for @notificationsMarkedRead.
  ///
  /// In vi, this message translates to:
  /// **'Đã đánh dấu {count} thông báo là đã đọc'**
  String notificationsMarkedRead(int count);

  /// No description provided for @notificationsEmptyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không có thông báo nào'**
  String get notificationsEmptyTitle;

  /// No description provided for @notificationsEmptyMessage.
  ///
  /// In vi, this message translates to:
  /// **'Mục này đã trống. Thông báo mới sẽ hiện ở đây.'**
  String get notificationsEmptyMessage;

  /// No description provided for @notificationsAllSeen.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã xem hết thông báo 7 ngày qua'**
  String get notificationsAllSeen;

  /// No description provided for @notificationsKicker.
  ///
  /// In vi, this message translates to:
  /// **'Trung tâm'**
  String get notificationsKicker;

  /// No description provided for @notificationsAllRead.
  ///
  /// In vi, this message translates to:
  /// **'Đã đọc hết'**
  String get notificationsAllRead;

  /// No description provided for @notificationsMarkAllRead.
  ///
  /// In vi, this message translates to:
  /// **'Đánh dấu đã đọc'**
  String get notificationsMarkAllRead;

  /// No description provided for @notificationsInboxHeader.
  ///
  /// In vi, this message translates to:
  /// **'HỘP THƯ · CLB {club}'**
  String notificationsInboxHeader(String club);

  /// No description provided for @notificationsSummaryPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Bạn có '**
  String get notificationsSummaryPrefix;

  /// No description provided for @notificationsSummaryCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} thông báo mới'**
  String notificationsSummaryCount(int count);

  /// No description provided for @notificationsSummarySuffix.
  ///
  /// In vi, this message translates to:
  /// **' hôm nay'**
  String get notificationsSummarySuffix;

  /// No description provided for @notificationsSummaryAllRead.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã đọc hết thông báo 🎉'**
  String get notificationsSummaryAllRead;

  /// No description provided for @notificationsSwipeToDelete.
  ///
  /// In vi, this message translates to:
  /// **'Vuốt để xoá'**
  String get notificationsSwipeToDelete;

  /// No description provided for @notificationsDeleted.
  ///
  /// In vi, this message translates to:
  /// **'Đã xoá thông báo'**
  String get notificationsDeleted;

  /// No description provided for @notificationsTonightAt.
  ///
  /// In vi, this message translates to:
  /// **'TỐI NAY {time}'**
  String notificationsTonightAt(String time);

  /// No description provided for @notificationsRegisteredSuffix.
  ///
  /// In vi, this message translates to:
  /// **' đã đăng ký'**
  String get notificationsRegisteredSuffix;

  /// No description provided for @notificationsViewSession.
  ///
  /// In vi, this message translates to:
  /// **'Xem buổi'**
  String get notificationsViewSession;

  /// No description provided for @notificationsWonScore.
  ///
  /// In vi, this message translates to:
  /// **'THẮNG {score}'**
  String notificationsWonScore(String score);

  /// No description provided for @notificationsNewElo.
  ///
  /// In vi, this message translates to:
  /// **'Elo mới'**
  String get notificationsNewElo;

  /// No description provided for @notificationsDuesReminder.
  ///
  /// In vi, this message translates to:
  /// **'NHẮC ĐÓNG QUỸ'**
  String get notificationsDuesReminder;

  /// No description provided for @notificationsDaysLeftPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Còn '**
  String get notificationsDaysLeftPrefix;

  /// No description provided for @notificationsDays.
  ///
  /// In vi, this message translates to:
  /// **'{count} ngày'**
  String notificationsDays(int count);

  /// No description provided for @notificationsPayNow.
  ///
  /// In vi, this message translates to:
  /// **'Đóng ngay'**
  String get notificationsPayNow;

  /// No description provided for @notificationsJoinRejectedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã từ chối yêu cầu của {name}'**
  String notificationsJoinRejectedToast(String name);

  /// No description provided for @notificationsApproveIntoClub.
  ///
  /// In vi, this message translates to:
  /// **'Duyệt vào CLB'**
  String get notificationsApproveIntoClub;

  /// No description provided for @notificationsJoinApprovedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã duyệt {name} vào CLB {club}'**
  String notificationsJoinApprovedToast(String name, String club);

  /// No description provided for @notificationsJoinApproved.
  ///
  /// In vi, this message translates to:
  /// **'Đã duyệt · CLB có {count} thành viên'**
  String notificationsJoinApproved(int count);

  /// No description provided for @notificationsJoinRejected.
  ///
  /// In vi, this message translates to:
  /// **'Đã từ chối yêu cầu'**
  String get notificationsJoinRejected;

  /// No description provided for @notificationsUndo.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tác'**
  String get notificationsUndo;

  /// No description provided for @notificationsJoinRequest.
  ///
  /// In vi, this message translates to:
  /// **'YÊU CẦU GIA NHẬP'**
  String get notificationsJoinRequest;

  /// No description provided for @notificationsNoElo.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có Elo'**
  String get notificationsNoElo;

  /// No description provided for @notificationsInviteLinkOf.
  ///
  /// In vi, this message translates to:
  /// **'link mời của {name}'**
  String notificationsInviteLinkOf(String name);

  /// No description provided for @notificationsAccept.
  ///
  /// In vi, this message translates to:
  /// **'Chấp nhận'**
  String get notificationsAccept;

  /// No description provided for @notificationsWelcomeToast.
  ///
  /// In vi, this message translates to:
  /// **'Chào mừng bạn đến {club}!'**
  String notificationsWelcomeToast(String club);

  /// No description provided for @notificationsJoinedClub.
  ///
  /// In vi, this message translates to:
  /// **'Đã vào {club}'**
  String notificationsJoinedClub(String club);

  /// No description provided for @notificationsMyClubs.
  ///
  /// In vi, this message translates to:
  /// **'CLB của tôi'**
  String get notificationsMyClubs;

  /// No description provided for @notificationsInviteSkipped.
  ///
  /// In vi, this message translates to:
  /// **'Đã bỏ qua lời mời'**
  String get notificationsInviteSkipped;

  /// No description provided for @offlineReconnectedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã kết nối lại'**
  String get offlineReconnectedToast;

  /// No description provided for @offlinePendingTitle.
  ///
  /// In vi, this message translates to:
  /// **'{count} thay đổi chờ đồng bộ'**
  String offlinePendingTitle(int count);

  /// No description provided for @offlinePendingSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu an toàn trên máy, sẽ tự gửi lên khi có mạng.'**
  String get offlinePendingSubtitle;

  /// No description provided for @offlinePendingChip.
  ///
  /// In vi, this message translates to:
  /// **'Chờ'**
  String get offlinePendingChip;

  /// No description provided for @offlineRetryConnection.
  ///
  /// In vi, this message translates to:
  /// **'Thử lại kết nối'**
  String get offlineRetryConnection;

  /// No description provided for @offlineChecking.
  ///
  /// In vi, this message translates to:
  /// **'Đang kiểm tra mạng…'**
  String get offlineChecking;

  /// No description provided for @offlineConnected.
  ///
  /// In vi, this message translates to:
  /// **'Đã kết nối'**
  String get offlineConnected;

  /// No description provided for @offlineContinueScoring.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục ghi điểm offline'**
  String get offlineContinueScoring;

  /// No description provided for @offlineAutoSave.
  ///
  /// In vi, this message translates to:
  /// **'TỰ LƯU'**
  String get offlineAutoSave;

  /// No description provided for @offlineKicker.
  ///
  /// In vi, this message translates to:
  /// **'Hệ thống'**
  String get offlineKicker;

  /// No description provided for @offlineTitle.
  ///
  /// In vi, this message translates to:
  /// **'Mất kết nối'**
  String get offlineTitle;

  /// No description provided for @offlineChipConnected.
  ///
  /// In vi, this message translates to:
  /// **'ĐÃ KẾT NỐI'**
  String get offlineChipConnected;

  /// No description provided for @offlineChipDisconnected.
  ///
  /// In vi, this message translates to:
  /// **'MẤT KẾT NỐI MẠNG'**
  String get offlineChipDisconnected;

  /// No description provided for @offlineHeadingOnline.
  ///
  /// In vi, this message translates to:
  /// **'Đã có mạng trở lại'**
  String get offlineHeadingOnline;

  /// No description provided for @offlineHeadingOffline.
  ///
  /// In vi, this message translates to:
  /// **'Không có kết nối Internet'**
  String get offlineHeadingOffline;

  /// No description provided for @offlineBody.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra Wi-Fi hoặc 4G. Điểm số trận đang ghi vẫn được lưu trên máy và sẽ đồng bộ khi có mạng.'**
  String get offlineBody;

  /// No description provided for @offlineSynced.
  ///
  /// In vi, this message translates to:
  /// **'Đã đồng bộ {count} thay đổi'**
  String offlineSynced(int count);

  /// No description provided for @offlinePendingSuffix.
  ///
  /// In vi, this message translates to:
  /// **' thay đổi chờ đồng bộ'**
  String get offlinePendingSuffix;

  /// No description provided for @offlineOtherErrors.
  ///
  /// In vi, this message translates to:
  /// **'Lỗi khác'**
  String get offlineOtherErrors;

  /// No description provided for @offlineSupport.
  ///
  /// In vi, this message translates to:
  /// **'Hỗ trợ sự cố'**
  String get offlineSupport;

  /// No description provided for @offlineNotFoundTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy'**
  String get offlineNotFoundTitle;

  /// No description provided for @offlineNotFoundBody.
  ///
  /// In vi, this message translates to:
  /// **'Buổi hoặc CLB đã bị xoá, hoặc mã mời đã hết hạn.'**
  String get offlineNotFoundBody;

  /// No description provided for @offlineGoHome.
  ///
  /// In vi, this message translates to:
  /// **'Về Trang chủ'**
  String get offlineGoHome;

  /// No description provided for @offlineErrorTitle.
  ///
  /// In vi, this message translates to:
  /// **'Có lỗi xảy ra'**
  String get offlineErrorTitle;

  /// No description provided for @offlineErrorCode.
  ///
  /// In vi, this message translates to:
  /// **'Mã lỗi'**
  String get offlineErrorCode;

  /// No description provided for @offlineReportError.
  ///
  /// In vi, this message translates to:
  /// **'Báo lỗi'**
  String get offlineReportError;

  /// No description provided for @offlineReportedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi báo lỗi {code} cho đội SmashClub'**
  String offlineReportedToast(String code);

  /// No description provided for @offlineServerBusyToast.
  ///
  /// In vi, this message translates to:
  /// **'Máy chủ vẫn đang bận, thử lại sau ít phút'**
  String get offlineServerBusyToast;

  /// No description provided for @offlineSeeAllStates.
  ///
  /// In vi, this message translates to:
  /// **'Xem toàn bộ mẫu trạng thái'**
  String get offlineSeeAllStates;

  /// No description provided for @offlineBannerOnline.
  ///
  /// In vi, this message translates to:
  /// **'Đã kết nối lại'**
  String get offlineBannerOnline;

  /// No description provided for @offlineBannerOffline.
  ///
  /// In vi, this message translates to:
  /// **'Đang ngoại tuyến'**
  String get offlineBannerOffline;

  /// No description provided for @offlineBannerSyncing.
  ///
  /// In vi, this message translates to:
  /// **' · đang đồng bộ {count} thay đổi'**
  String offlineBannerSyncing(int count);

  /// No description provided for @offlineBannerWillSync.
  ///
  /// In vi, this message translates to:
  /// **' · dữ liệu sẽ đồng bộ khi có mạng'**
  String get offlineBannerWillSync;

  /// No description provided for @offlineCopyErrorCode.
  ///
  /// In vi, this message translates to:
  /// **'Sao chép mã lỗi {code}'**
  String offlineCopyErrorCode(String code);

  /// No description provided for @offlineErrorCodeCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép mã lỗi {code}'**
  String offlineErrorCodeCopied(String code);

  /// No description provided for @statesIntro.
  ///
  /// In vi, this message translates to:
  /// **'Bộ mẫu cho các trạng thái mất mạng, lỗi, chưa có dữ liệu và khung tải (skeleton) dùng chung trong SmashClub.'**
  String get statesIntro;

  /// No description provided for @statesOfflineDesc.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra Wi-Fi hoặc 4G. Điểm số trận đang ghi vẫn được lưu và sẽ đồng bộ khi có mạng.'**
  String get statesOfflineDesc;

  /// No description provided for @statesScoreOffline.
  ///
  /// In vi, this message translates to:
  /// **'Ghi điểm offline'**
  String get statesScoreOffline;

  /// No description provided for @statesNotFoundChip.
  ///
  /// In vi, this message translates to:
  /// **'LỖI 404 · KHÔNG TÌM THẤY'**
  String get statesNotFoundChip;

  /// No description provided for @statesNotFoundTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy nội dung'**
  String get statesNotFoundTitle;

  /// No description provided for @statesNotFoundDesc.
  ///
  /// In vi, this message translates to:
  /// **'Buổi hoặc CLB này đã bị xoá, hoặc mã mời đã hết hạn.'**
  String get statesNotFoundDesc;

  /// No description provided for @statesServerChip.
  ///
  /// In vi, this message translates to:
  /// **'LỖI 500 · MÁY CHỦ'**
  String get statesServerChip;

  /// No description provided for @statesServerDesc.
  ///
  /// In vi, this message translates to:
  /// **'SmashClub đang gặp sự cố, chúng tôi đã ghi nhận và đang xử lý.'**
  String get statesServerDesc;

  /// No description provided for @statesReportedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi báo lỗi {code}'**
  String statesReportedToast(String code);

  /// No description provided for @statesEmptyChip.
  ///
  /// In vi, this message translates to:
  /// **'CHƯA CÓ DỮ LIỆU'**
  String get statesEmptyChip;

  /// No description provided for @statesEmptyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Lịch đấu trống tuần này'**
  String get statesEmptyTitle;

  /// No description provided for @statesEmptyDesc.
  ///
  /// In vi, this message translates to:
  /// **'Bạn chưa có buổi giao lưu nào tuần này. Tạo buổi mới cho CLB hoặc tham gia kèo đang mở.'**
  String get statesEmptyDesc;

  /// No description provided for @statesCreateSession.
  ///
  /// In vi, this message translates to:
  /// **'Tạo buổi'**
  String get statesCreateSession;

  /// No description provided for @statesFindOpenGames.
  ///
  /// In vi, this message translates to:
  /// **'Tìm kèo mở'**
  String get statesFindOpenGames;

  /// No description provided for @statesKicker.
  ///
  /// In vi, this message translates to:
  /// **'Mẫu hiển thị'**
  String get statesKicker;

  /// No description provided for @statesTitle.
  ///
  /// In vi, this message translates to:
  /// **'Trạng thái lỗi & rỗng'**
  String get statesTitle;

  /// No description provided for @statesOfflineStripData.
  ///
  /// In vi, this message translates to:
  /// **' · dữ liệu lưu trên máy'**
  String get statesOfflineStripData;

  /// No description provided for @statesSkeletonHeader.
  ///
  /// In vi, this message translates to:
  /// **'SKELETON (SHIMMER)'**
  String get statesSkeletonHeader;

  /// No description provided for @statesReload.
  ///
  /// In vi, this message translates to:
  /// **'Tải lại'**
  String get statesReload;

  /// No description provided for @statesSkeletonHintPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Dùng class '**
  String get statesSkeletonHintPrefix;

  /// No description provided for @statesSkeletonHintSuffix.
  ///
  /// In vi, this message translates to:
  /// **' · tự thay bằng nội dung thật khi tải xong'**
  String get statesSkeletonHintSuffix;

  /// No description provided for @statesToday.
  ///
  /// In vi, this message translates to:
  /// **'HÔM NAY'**
  String get statesToday;

  /// No description provided for @statesSlotsLeft.
  ///
  /// In vi, this message translates to:
  /// **'Còn {count} slot'**
  String statesSlotsLeft(int count);

  /// No description provided for @statesCourt.
  ///
  /// In vi, this message translates to:
  /// **'Sân'**
  String get statesCourt;

  /// No description provided for @statesPerPerson.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi người'**
  String get statesPerPerson;

  /// No description provided for @statesRegistered.
  ///
  /// In vi, this message translates to:
  /// **'{registered}/{capacity} đã đăng ký'**
  String statesRegistered(int registered, int capacity);

  /// No description provided for @searchTypeVenue.
  ///
  /// In vi, this message translates to:
  /// **'Sân'**
  String get searchTypeVenue;

  /// No description provided for @searchTypeSession.
  ///
  /// In vi, this message translates to:
  /// **'Kèo mở'**
  String get searchTypeSession;

  /// No description provided for @searchTypePlayer.
  ///
  /// In vi, this message translates to:
  /// **'Người chơi'**
  String get searchTypePlayer;

  /// No description provided for @searchTypeClub.
  ///
  /// In vi, this message translates to:
  /// **'CLB'**
  String get searchTypeClub;

  /// No description provided for @searchGroupVenue.
  ///
  /// In vi, this message translates to:
  /// **'Sân cầu lông'**
  String get searchGroupVenue;

  /// No description provided for @searchGroupSession.
  ///
  /// In vi, this message translates to:
  /// **'Kèo giao lưu đang mở'**
  String get searchGroupSession;

  /// No description provided for @searchGroupClub.
  ///
  /// In vi, this message translates to:
  /// **'Câu lạc bộ'**
  String get searchGroupClub;

  /// No description provided for @searchLinkLeaderboard.
  ///
  /// In vi, this message translates to:
  /// **'BXH'**
  String get searchLinkLeaderboard;

  /// No description provided for @searchLinkFindClub.
  ///
  /// In vi, this message translates to:
  /// **'Tìm CLB'**
  String get searchLinkFindClub;

  /// No description provided for @searchHistoryCleared.
  ///
  /// In vi, this message translates to:
  /// **'Đã xoá lịch sử tìm kiếm'**
  String get searchHistoryCleared;

  /// No description provided for @searchNoResults.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy “{query}”'**
  String searchNoResults(String query);

  /// No description provided for @searchNoResultsHintPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Thử tên sân, tên thành viên, mã CLB (ví dụ '**
  String get searchNoResultsHintPrefix;

  /// No description provided for @searchNoResultsHintSuffix.
  ///
  /// In vi, this message translates to:
  /// **') hoặc quét mã QR.'**
  String get searchNoResultsHintSuffix;

  /// No description provided for @searchExploreVenues.
  ///
  /// In vi, this message translates to:
  /// **'Khám phá sân'**
  String get searchExploreVenues;

  /// No description provided for @searchScanQr.
  ///
  /// In vi, this message translates to:
  /// **'Quét QR'**
  String get searchScanQr;

  /// No description provided for @searchRecentHeader.
  ///
  /// In vi, this message translates to:
  /// **'TÌM KIẾM GẦN ĐÂY'**
  String get searchRecentHeader;

  /// No description provided for @searchRecentEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có tìm kiếm gần đây.'**
  String get searchRecentEmpty;

  /// No description provided for @searchHint.
  ///
  /// In vi, this message translates to:
  /// **'Sân, người chơi, CLB, kèo…'**
  String get searchHint;

  /// No description provided for @searchScanQrTooltip.
  ///
  /// In vi, this message translates to:
  /// **'Quét mã QR'**
  String get searchScanQrTooltip;

  /// No description provided for @searchCourtsBadge.
  ///
  /// In vi, this message translates to:
  /// **'{count} SÂN'**
  String searchCourtsBadge(int count);

  /// No description provided for @searchFreeTonight.
  ///
  /// In vi, this message translates to:
  /// **'Còn sân tối nay'**
  String get searchFreeTonight;

  /// No description provided for @searchPriceFrom.
  ///
  /// In vi, this message translates to:
  /// **'từ'**
  String get searchPriceFrom;

  /// No description provided for @searchPerHour.
  ///
  /// In vi, this message translates to:
  /// **'/giờ'**
  String get searchPerHour;

  /// No description provided for @searchSlotsLeft.
  ///
  /// In vi, this message translates to:
  /// **'Còn {count} slot'**
  String searchSlotsLeft(int count);

  /// No description provided for @searchYours.
  ///
  /// In vi, this message translates to:
  /// **'Của bạn'**
  String get searchYours;

  /// No description provided for @searchProfile.
  ///
  /// In vi, this message translates to:
  /// **'Hồ sơ'**
  String get searchProfile;

  /// No description provided for @searchEnterClub.
  ///
  /// In vi, this message translates to:
  /// **'Vào CLB'**
  String get searchEnterClub;

  /// No description provided for @searchView.
  ///
  /// In vi, this message translates to:
  /// **'Xem'**
  String get searchView;

  /// No description provided for @searchRemoveRecent.
  ///
  /// In vi, this message translates to:
  /// **'Xoá mục {label}'**
  String searchRemoveRecent(String label);

  /// No description provided for @exploreFilterTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bộ lọc sân'**
  String get exploreFilterTitle;

  /// No description provided for @exploreFilterSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Áp dụng cho bản đồ và danh sách'**
  String get exploreFilterSubtitle;

  /// No description provided for @exploreFilterRadius.
  ///
  /// In vi, this message translates to:
  /// **'Bán kính'**
  String get exploreFilterRadius;

  /// No description provided for @exploreFilterTimeSlot.
  ///
  /// In vi, this message translates to:
  /// **'Khung giờ'**
  String get exploreFilterTimeSlot;

  /// No description provided for @exploreSlotTonight.
  ///
  /// In vi, this message translates to:
  /// **'Tối nay'**
  String get exploreSlotTonight;

  /// No description provided for @exploreSlotTomorrowMorning.
  ///
  /// In vi, this message translates to:
  /// **'Sáng mai'**
  String get exploreSlotTomorrowMorning;

  /// No description provided for @exploreSlotWeekend.
  ///
  /// In vi, this message translates to:
  /// **'Cuối tuần'**
  String get exploreSlotWeekend;

  /// No description provided for @exploreFilterAmenities.
  ///
  /// In vi, this message translates to:
  /// **'Tiện ích'**
  String get exploreFilterAmenities;

  /// No description provided for @exploreAmenityParking.
  ///
  /// In vi, this message translates to:
  /// **'Đỗ ô tô'**
  String get exploreAmenityParking;

  /// No description provided for @exploreAmenityAircon.
  ///
  /// In vi, this message translates to:
  /// **'Máy lạnh'**
  String get exploreAmenityAircon;

  /// No description provided for @exploreAmenityStringing.
  ///
  /// In vi, this message translates to:
  /// **'Căng vợt'**
  String get exploreAmenityStringing;

  /// No description provided for @exploreAmenityHotShower.
  ///
  /// In vi, this message translates to:
  /// **'Tắm nóng lạnh'**
  String get exploreAmenityHotShower;

  /// No description provided for @exploreFilterClear.
  ///
  /// In vi, this message translates to:
  /// **'Xoá lọc'**
  String get exploreFilterClear;

  /// No description provided for @exploreFilterApplied.
  ///
  /// In vi, this message translates to:
  /// **'Đã áp dụng bộ lọc · {count} sân'**
  String exploreFilterApplied(int count);

  /// No description provided for @exploreSearchHint.
  ///
  /// In vi, this message translates to:
  /// **'Tìm sân, quận, CLB…'**
  String get exploreSearchHint;

  /// No description provided for @exploreFilterTooltip.
  ///
  /// In vi, this message translates to:
  /// **'Bộ lọc'**
  String get exploreFilterTooltip;

  /// No description provided for @exploreKicker.
  ///
  /// In vi, this message translates to:
  /// **'Khám phá · TP.HCM'**
  String get exploreKicker;

  /// No description provided for @exploreTitle.
  ///
  /// In vi, this message translates to:
  /// **'Sân & kèo quanh bạn'**
  String get exploreTitle;

  /// No description provided for @exploreSegVenues.
  ///
  /// In vi, this message translates to:
  /// **'Sân'**
  String get exploreSegVenues;

  /// No description provided for @exploreSegOpen.
  ///
  /// In vi, this message translates to:
  /// **'Kèo mở'**
  String get exploreSegOpen;

  /// No description provided for @exploreChipNearMe.
  ///
  /// In vi, this message translates to:
  /// **'Gần tôi'**
  String get exploreChipNearMe;

  /// No description provided for @exploreChipFreeTonight.
  ///
  /// In vi, this message translates to:
  /// **'Còn trống tối nay'**
  String get exploreChipFreeTonight;

  /// No description provided for @exploreChipUnder100k.
  ///
  /// In vi, this message translates to:
  /// **'Dưới 100.000 ₫'**
  String get exploreChipUnder100k;

  /// No description provided for @exploreChipRating45.
  ///
  /// In vi, this message translates to:
  /// **'Từ 4,5'**
  String get exploreChipRating45;

  /// No description provided for @exploreMapBadge.
  ///
  /// In vi, this message translates to:
  /// **'{count} sân · giá cao điểm'**
  String exploreMapBadge(int count);

  /// No description provided for @exploreNearest.
  ///
  /// In vi, this message translates to:
  /// **'Gần bạn nhất'**
  String get exploreNearest;

  /// No description provided for @exploreNearestHint.
  ///
  /// In vi, this message translates to:
  /// **'Kéo để xem · bấm pin để chọn'**
  String get exploreNearestHint;

  /// No description provided for @exploreFixedCourtPromoTitle.
  ///
  /// In vi, this message translates to:
  /// **'CLB giữ sân cố định: giảm 10%'**
  String get exploreFixedCourtPromoTitle;

  /// No description provided for @exploreFixedCourtPromoBody.
  ///
  /// In vi, this message translates to:
  /// **'Áp dụng khi CLB đặt cùng sân, cùng khung giờ hằng tuần. {club} đang hưởng ưu đãi này tại {venue}.'**
  String exploreFixedCourtPromoBody(String club, String venue);

  /// No description provided for @exploreLookingForPlayers.
  ///
  /// In vi, this message translates to:
  /// **'Kèo đang tìm người'**
  String get exploreLookingForPlayers;

  /// No description provided for @exploreSeeSessions.
  ///
  /// In vi, this message translates to:
  /// **'Xem {count} kèo'**
  String exploreSeeSessions(int count);

  /// No description provided for @exploreSlotsLeft.
  ///
  /// In vi, this message translates to:
  /// **'Còn {count} slot'**
  String exploreSlotsLeft(int count);

  /// No description provided for @exploreChipMatchMyElo.
  ///
  /// In vi, this message translates to:
  /// **'Hợp Elo của tôi'**
  String get exploreChipMatchMyElo;

  /// No description provided for @exploreChipMensDoubles.
  ///
  /// In vi, this message translates to:
  /// **'Đôi nam'**
  String get exploreChipMensDoubles;

  /// No description provided for @exploreChipMixedDoubles.
  ///
  /// In vi, this message translates to:
  /// **'Đôi nam nữ'**
  String get exploreChipMixedDoubles;

  /// No description provided for @exploreYourElo.
  ///
  /// In vi, this message translates to:
  /// **'Elo của bạn '**
  String get exploreYourElo;

  /// No description provided for @exploreYourEloNote.
  ///
  /// In vi, this message translates to:
  /// **' · {tier}. Chỉ hiện kèo có khoảng Elo chứa bạn.'**
  String exploreYourEloNote(String tier);

  /// No description provided for @exploreTonightChip.
  ///
  /// In vi, this message translates to:
  /// **'TỐI NAY'**
  String get exploreTonightChip;

  /// No description provided for @exploreEloShuttle.
  ///
  /// In vi, this message translates to:
  /// **'{range} · cầu {shuttle}'**
  String exploreEloShuttle(String range, String shuttle);

  /// No description provided for @explorePerPersonSettleAfter.
  ///
  /// In vi, this message translates to:
  /// **'mỗi người · tất toán sau buổi'**
  String get explorePerPersonSettleAfter;

  /// No description provided for @exploreHoldLastSlot.
  ///
  /// In vi, this message translates to:
  /// **'Xem & giữ slot cuối'**
  String get exploreHoldLastSlot;

  /// No description provided for @exploreNoMatchTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không thấy kèo hợp?'**
  String get exploreNoMatchTitle;

  /// No description provided for @exploreNoMatchBody.
  ///
  /// In vi, this message translates to:
  /// **'Tạo buổi mới và mở slot cho người ngoài CLB'**
  String get exploreNoMatchBody;

  /// No description provided for @venueOpenNow.
  ///
  /// In vi, this message translates to:
  /// **'Đang mở · {hours}'**
  String venueOpenNow(String hours);

  /// No description provided for @venueRatingReviews.
  ///
  /// In vi, this message translates to:
  /// **'{rating} · {count} đánh giá'**
  String venueRatingReviews(String rating, int count);

  /// No description provided for @venueCompetitionCourts.
  ///
  /// In vi, this message translates to:
  /// **'{count} sân thi đấu'**
  String venueCompetitionCourts(int count);

  /// No description provided for @venueViewPhotos.
  ///
  /// In vi, this message translates to:
  /// **'Xem ảnh'**
  String get venueViewPhotos;

  /// No description provided for @exploreMapLocated.
  ///
  /// In vi, this message translates to:
  /// **'Đã định vị: gần {place}'**
  String exploreMapLocated(String place);

  /// No description provided for @exploreMapZoomIn.
  ///
  /// In vi, this message translates to:
  /// **'Phóng to'**
  String get exploreMapZoomIn;

  /// No description provided for @exploreMapZoomInToast.
  ///
  /// In vi, this message translates to:
  /// **'Phóng to — bản đồ thật dùng Google Maps SDK'**
  String get exploreMapZoomInToast;

  /// No description provided for @exploreMapZoomOut.
  ///
  /// In vi, this message translates to:
  /// **'Thu nhỏ'**
  String get exploreMapZoomOut;

  /// No description provided for @venueFreeCells.
  ///
  /// In vi, this message translates to:
  /// **'{count} ô trống'**
  String venueFreeCells(int count);

  /// No description provided for @venueClubFixedHold.
  ///
  /// In vi, this message translates to:
  /// **'{club} · giữ cố định'**
  String venueClubFixedHold(String club);

  /// No description provided for @venueCourtSlotLabel.
  ///
  /// In vi, this message translates to:
  /// **'Sân {court} {time}'**
  String venueCourtSlotLabel(int court, String time);

  /// No description provided for @venueCourtN.
  ///
  /// In vi, this message translates to:
  /// **'Sân {court}'**
  String venueCourtN(int court);

  /// No description provided for @venueLegendFree.
  ///
  /// In vi, this message translates to:
  /// **'Trống'**
  String get venueLegendFree;

  /// No description provided for @venueLegendPeak.
  ///
  /// In vi, this message translates to:
  /// **'Cao điểm'**
  String get venueLegendPeak;

  /// No description provided for @venueLegendBooked.
  ///
  /// In vi, this message translates to:
  /// **'Đã đặt'**
  String get venueLegendBooked;

  /// No description provided for @venueLegendClubHeld.
  ///
  /// In vi, this message translates to:
  /// **'CLB giữ'**
  String get venueLegendClubHeld;

  /// No description provided for @venueLegendSelected.
  ///
  /// In vi, this message translates to:
  /// **'Đang chọn'**
  String get venueLegendSelected;

  /// No description provided for @exploreCardFreeTonight.
  ///
  /// In vi, this message translates to:
  /// **'Còn {count} sân tối nay'**
  String exploreCardFreeTonight(int count);

  /// No description provided for @exploreCardFullTonight.
  ///
  /// In vi, this message translates to:
  /// **'Hết sân tối nay'**
  String get exploreCardFullTonight;

  /// No description provided for @exploreCardAddressCourts.
  ///
  /// In vi, this message translates to:
  /// **'{address} · {count} sân'**
  String exploreCardAddressCourts(String address, int count);

  /// No description provided for @venuePriceNormal.
  ///
  /// In vi, this message translates to:
  /// **'GIỜ THƯỜNG'**
  String get venuePriceNormal;

  /// No description provided for @venuePricePeak.
  ///
  /// In vi, this message translates to:
  /// **'CAO ĐIỂM'**
  String get venuePricePeak;

  /// No description provided for @venuePricePeakHours.
  ///
  /// In vi, this message translates to:
  /// **'CAO ĐIỂM {hours}'**
  String venuePricePeakHours(String hours);

  /// No description provided for @venueMaxThreeHours.
  ///
  /// In vi, this message translates to:
  /// **'Tối đa 3 giờ cho một lần chọn'**
  String get venueMaxThreeHours;

  /// No description provided for @venueNoSlotSelected.
  ///
  /// In vi, this message translates to:
  /// **'Chưa chọn khung giờ'**
  String get venueNoSlotSelected;

  /// No description provided for @venueNoSlotHint.
  ///
  /// In vi, this message translates to:
  /// **'Chạm ô trống, chạm ô liền kề để kéo dài'**
  String get venueNoSlotHint;

  /// No description provided for @venueSelLabel.
  ///
  /// In vi, this message translates to:
  /// **'Sân {court} · {from} – {to}'**
  String venueSelLabel(int court, String from, String to);

  /// No description provided for @venueSelSub.
  ///
  /// In vi, this message translates to:
  /// **'{day} {date} · {hours} giờ'**
  String venueSelSub(String day, String date, String hours);

  /// No description provided for @venueSelPeak.
  ///
  /// In vi, this message translates to:
  /// **' · {minutes} phút cao điểm'**
  String venueSelPeak(int minutes);

  /// No description provided for @venuePhotosSoon.
  ///
  /// In vi, this message translates to:
  /// **'Thư viện ảnh của sân sẽ có ở bản sau'**
  String get venuePhotosSoon;

  /// No description provided for @venueMotorbikeMinutes.
  ///
  /// In vi, this message translates to:
  /// **' · ~{minutes} phút xe máy'**
  String venueMotorbikeMinutes(int minutes);

  /// No description provided for @venueDirections.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ đường'**
  String get venueDirections;

  /// No description provided for @venueDirectionsToast.
  ///
  /// In vi, this message translates to:
  /// **'Mở chỉ đường tới {place}'**
  String venueDirectionsToast(String place);

  /// No description provided for @venueCall.
  ///
  /// In vi, this message translates to:
  /// **'Gọi sân'**
  String get venueCall;

  /// No description provided for @venueCallToast.
  ///
  /// In vi, this message translates to:
  /// **'Gọi quản lý {venue}'**
  String venueCallToast(String venue);

  /// No description provided for @venueFixedDiscount.
  ///
  /// In vi, this message translates to:
  /// **'CLB giữ sân cố định giảm 10%.'**
  String get venueFixedDiscount;

  /// No description provided for @venueClubHolding.
  ///
  /// In vi, this message translates to:
  /// **' {club} đang giữ {courts}, {time} các tối {schedule}.'**
  String venueClubHolding(String club, String courts, String time, String schedule);

  /// No description provided for @venueFixedDiscountRule.
  ///
  /// In vi, this message translates to:
  /// **' Áp dụng khi CLB đặt cùng sân, cùng khung giờ hằng tuần.'**
  String get venueFixedDiscountRule;

  /// No description provided for @venuePickSlot.
  ///
  /// In vi, this message translates to:
  /// **'Chọn khung giờ'**
  String get venuePickSlot;

  /// No description provided for @venueCellIs30Min.
  ///
  /// In vi, this message translates to:
  /// **'mỗi ô 30 phút'**
  String get venueCellIs30Min;

  /// No description provided for @venueNoCourtFee.
  ///
  /// In vi, this message translates to:
  /// **'SmashClub không thu tiền sân. Bạn tạo buổi, CLB thanh toán trực tiếp cho sân và ghi sổ vào quỹ.'**
  String get venueNoCourtFee;

  /// No description provided for @venueSessionsHere.
  ///
  /// In vi, this message translates to:
  /// **'Kèo tại sân này'**
  String get venueSessionsHere;

  /// No description provided for @venueKicker.
  ///
  /// In vi, this message translates to:
  /// **'Chi tiết sân · {district}'**
  String venueKicker(String district);

  /// No description provided for @venueUnsave.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ lưu sân'**
  String get venueUnsave;

  /// No description provided for @venueSave.
  ///
  /// In vi, this message translates to:
  /// **'Lưu sân'**
  String get venueSave;

  /// No description provided for @venueSavedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu {venue}'**
  String venueSavedToast(String venue);

  /// No description provided for @venueUnsavedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã bỏ lưu'**
  String get venueUnsavedToast;

  /// No description provided for @venueLinkCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép liên kết sân'**
  String get venueLinkCopied;

  /// No description provided for @venueAmenities.
  ///
  /// In vi, this message translates to:
  /// **'Tiện ích'**
  String get venueAmenities;

  /// No description provided for @venueAmenitiesCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} tiện ích'**
  String venueAmenitiesCount(int count);

  /// No description provided for @venuePeopleSuffix.
  ///
  /// In vi, this message translates to:
  /// **' người'**
  String get venuePeopleSuffix;

  /// No description provided for @venuePerPerson.
  ///
  /// In vi, this message translates to:
  /// **'mỗi người'**
  String get venuePerPerson;

  /// No description provided for @venueReviews.
  ///
  /// In vi, this message translates to:
  /// **'Đánh giá'**
  String get venueReviews;

  /// No description provided for @venueReviewCheckinOnly.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ người đã check-in tại sân mới viết được đánh giá'**
  String get venueReviewCheckinOnly;

  /// No description provided for @venueWriteReview.
  ///
  /// In vi, this message translates to:
  /// **'Viết đánh giá'**
  String get venueWriteReview;

  /// No description provided for @venueReviewCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} lượt'**
  String venueReviewCount(int count);

  /// No description provided for @venueReviewerCheckins.
  ///
  /// In vi, this message translates to:
  /// **'Đã check-in {count} buổi tại đây'**
  String venueReviewerCheckins(int count);

  /// No description provided for @venueSeeAllReviews.
  ///
  /// In vi, this message translates to:
  /// **'Xem tất cả {count} đánh giá'**
  String venueSeeAllReviews(int count);

  /// No description provided for @venueReviewListSoon.
  ///
  /// In vi, this message translates to:
  /// **'Danh sách {count} đánh giá sẽ có ở bản sau'**
  String venueReviewListSoon(int count);

  /// No description provided for @venueEstimated.
  ///
  /// In vi, this message translates to:
  /// **'tạm tính'**
  String get venueEstimated;

  /// No description provided for @venueCreateSessionHere.
  ///
  /// In vi, this message translates to:
  /// **'Tạo buổi tại khung giờ này'**
  String get venueCreateSessionHere;

  /// No description provided for @homeGreetingEvening.
  ///
  /// In vi, this message translates to:
  /// **'Chào buổi tối, {name}'**
  String homeGreetingEvening(String name);

  /// No description provided for @homeScanQr.
  ///
  /// In vi, this message translates to:
  /// **'Quét QR'**
  String get homeScanQr;

  /// No description provided for @homeEloDeltaYesterday.
  ///
  /// In vi, this message translates to:
  /// **'{delta} hôm qua'**
  String homeEloDeltaYesterday(String delta);

  /// No description provided for @homeEloToNextPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Còn '**
  String get homeEloToNextPrefix;

  /// No description provided for @homeEloToNextSuffix.
  ///
  /// In vi, this message translates to:
  /// **' nữa lên {tier}'**
  String homeEloToNextSuffix(String tier);

  /// No description provided for @homeTonight.
  ///
  /// In vi, this message translates to:
  /// **'TỐI NAY'**
  String get homeTonight;

  /// No description provided for @homePerPersonFundCovers.
  ///
  /// In vi, this message translates to:
  /// **'mỗi người · quỹ bù {amount}'**
  String homePerPersonFundCovers(String amount);

  /// No description provided for @homeDetailsCheckin.
  ///
  /// In vi, this message translates to:
  /// **'Chi tiết & điểm danh'**
  String get homeDetailsCheckin;

  /// No description provided for @homeInviteLinkCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép link mời vào buổi'**
  String get homeInviteLinkCopied;

  /// No description provided for @homeClubFund.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ CLB {club}'**
  String homeClubFund(String club);

  /// No description provided for @homeFundAvailableHeld.
  ///
  /// In vi, this message translates to:
  /// **'Khả dụng {available} · tạm giữ {held}'**
  String homeFundAvailableHeld(String available, String held);

  /// No description provided for @homeTopUp.
  ///
  /// In vi, this message translates to:
  /// **'Nạp'**
  String get homeTopUp;

  /// No description provided for @homeQuickCreateSession.
  ///
  /// In vi, this message translates to:
  /// **'Tạo buổi'**
  String get homeQuickCreateSession;

  /// No description provided for @homeQuickScore.
  ///
  /// In vi, this message translates to:
  /// **'Ghi điểm'**
  String get homeQuickScore;

  /// No description provided for @homeQuickFindCourt.
  ///
  /// In vi, this message translates to:
  /// **'Tìm sân'**
  String get homeQuickFindCourt;

  /// No description provided for @homeQuickTopUpFund.
  ///
  /// In vi, this message translates to:
  /// **'Nạp quỹ'**
  String get homeQuickTopUpFund;

  /// No description provided for @homeQuickActions.
  ///
  /// In vi, this message translates to:
  /// **'Hành động nhanh'**
  String get homeQuickActions;

  /// No description provided for @homeFormMonth.
  ///
  /// In vi, this message translates to:
  /// **'Phong độ tháng {month}'**
  String homeFormMonth(int month);

  /// No description provided for @homeLeaderboardShort.
  ///
  /// In vi, this message translates to:
  /// **'BXH'**
  String get homeLeaderboardShort;

  /// No description provided for @homeWinRate.
  ///
  /// In vi, this message translates to:
  /// **'Tỷ lệ thắng'**
  String get homeWinRate;

  /// No description provided for @homeWinStreak.
  ///
  /// In vi, this message translates to:
  /// **'Chuỗi thắng'**
  String get homeWinStreak;

  /// No description provided for @homeMatches.
  ///
  /// In vi, this message translates to:
  /// **'Trận'**
  String get homeMatches;

  /// No description provided for @homeTodayElo.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay · {elo}'**
  String homeTodayElo(String elo);

  /// No description provided for @homeSwitchClubSoon.
  ///
  /// In vi, this message translates to:
  /// **'{club} — chuyển CLB ở bản sau'**
  String homeSwitchClubSoon(String club);

  /// No description provided for @homeChairman.
  ///
  /// In vi, this message translates to:
  /// **'Chủ nhiệm: {name}'**
  String homeChairman(String name);

  /// No description provided for @homePrimaryClub.
  ///
  /// In vi, this message translates to:
  /// **'CLB chính'**
  String get homePrimaryClub;

  /// No description provided for @homeWeekend.
  ///
  /// In vi, this message translates to:
  /// **'Cuối tuần'**
  String get homeWeekend;

  /// No description provided for @homeFund.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ'**
  String get homeFund;

  /// No description provided for @homeSchedule.
  ///
  /// In vi, this message translates to:
  /// **'Lịch'**
  String get homeSchedule;

  /// No description provided for @homeMemberCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} thành viên'**
  String homeMemberCount(int count);

  /// No description provided for @homeEnterClub.
  ///
  /// In vi, this message translates to:
  /// **'Vào CLB ›'**
  String get homeEnterClub;

  /// No description provided for @homeMyClubs.
  ///
  /// In vi, this message translates to:
  /// **'CLB của tôi'**
  String get homeMyClubs;

  /// No description provided for @homeAllCount.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả ({count})'**
  String homeAllCount(int count);

  /// No description provided for @homeJoinNewClub.
  ///
  /// In vi, this message translates to:
  /// **'Gia nhập\nCLB mới'**
  String get homeJoinNewClub;

  /// No description provided for @homeLastMatch.
  ///
  /// In vi, this message translates to:
  /// **'Trận gần nhất'**
  String get homeLastMatch;

  /// No description provided for @homeYesterdayAt.
  ///
  /// In vi, this message translates to:
  /// **'Hôm qua · {time}'**
  String homeYesterdayAt(String time);

  /// No description provided for @homeMensDoublesRanked.
  ///
  /// In vi, this message translates to:
  /// **'Đôi nam · Xếp hạng'**
  String get homeMensDoublesRanked;

  /// No description provided for @homeWin.
  ///
  /// In vi, this message translates to:
  /// **'THẮNG'**
  String get homeWin;

  /// No description provided for @homeCountdown.
  ///
  /// In vi, this message translates to:
  /// **'Còn {time}'**
  String homeCountdown(String time);

  /// No description provided for @homeLive.
  ///
  /// In vi, this message translates to:
  /// **'Đang diễn ra'**
  String get homeLive;

  /// No description provided for @homeEnded.
  ///
  /// In vi, this message translates to:
  /// **'Đã kết thúc'**
  String get homeEnded;

  /// No description provided for @sessionLoading.
  ///
  /// In vi, this message translates to:
  /// **'Đang tải…'**
  String get sessionLoading;

  /// No description provided for @sessionLoadErrorTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được dữ liệu'**
  String get sessionLoadErrorTitle;

  /// No description provided for @sessionLoadErrorBody.
  ///
  /// In vi, this message translates to:
  /// **'Đã có lỗi xảy ra. Thử lại sau ít phút.'**
  String get sessionLoadErrorBody;

  /// No description provided for @sessionRegisterPendingToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi yêu cầu · chờ Ban chuyên môn duyệt'**
  String get sessionRegisterPendingToast;

  /// No description provided for @sessionRegisteredToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã giữ slot #{slot} · hẹn gặp ở sân!'**
  String sessionRegisteredToast(int slot);

  /// No description provided for @sessionWaitlistedToast.
  ///
  /// In vi, this message translates to:
  /// **'Buổi đã đủ · bạn đang ở hàng chờ #{pos}'**
  String sessionWaitlistedToast(int pos);

  /// No description provided for @sessionCancelledFree.
  ///
  /// In vi, this message translates to:
  /// **'Đã hủy vé · không mất phí'**
  String get sessionCancelledFree;

  /// No description provided for @sessionCancelledLate.
  ///
  /// In vi, this message translates to:
  /// **'Đã hủy vé · quá hạn hủy miễn phí nên có thể mất phí'**
  String get sessionCancelledLate;

  /// No description provided for @sessionFullTitle.
  ///
  /// In vi, this message translates to:
  /// **'Buổi đã đủ người'**
  String get sessionFullTitle;

  /// No description provided for @sessionFullWaitlistHint.
  ///
  /// In vi, this message translates to:
  /// **'Vào hàng chờ để tự động lên slot khi có người hủy.'**
  String get sessionFullWaitlistHint;

  /// No description provided for @sessionDetailJoinWaitlist.
  ///
  /// In vi, this message translates to:
  /// **'Vào hàng chờ'**
  String get sessionDetailJoinWaitlist;

  /// No description provided for @sessionDetailRegister.
  ///
  /// In vi, this message translates to:
  /// **'Đăng ký'**
  String get sessionDetailRegister;

  /// No description provided for @sessionLeaveWaitlistTitle.
  ///
  /// In vi, this message translates to:
  /// **'Rời hàng chờ?'**
  String get sessionLeaveWaitlistTitle;

  /// No description provided for @sessionLeaveWaitlist.
  ///
  /// In vi, this message translates to:
  /// **'Rời hàng chờ'**
  String get sessionLeaveWaitlist;

  /// No description provided for @sessionCancelBodyFreePrefix.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang hủy trước {time} nên '**
  String sessionCancelBodyFreePrefix(String time);

  /// No description provided for @sessionCancelBodyLatePrefix.
  ///
  /// In vi, this message translates to:
  /// **'Đã quá hạn hủy miễn phí ({time}) nên '**
  String sessionCancelBodyLatePrefix(String time);

  /// No description provided for @sessionCancelBodyLate.
  ///
  /// In vi, this message translates to:
  /// **'có thể mất phí'**
  String get sessionCancelBodyLate;

  /// No description provided for @sessionCancelBodySuffix.
  ///
  /// In vi, this message translates to:
  /// **'. Slot sẽ mở lại cho người trong hàng chờ.'**
  String get sessionCancelBodySuffix;

  /// No description provided for @sessionCheckInDone.
  ///
  /// In vi, this message translates to:
  /// **'Check-in thành công'**
  String get sessionCheckInDone;

  /// No description provided for @sessionTimeToday.
  ///
  /// In vi, this message translates to:
  /// **'{time} hôm nay'**
  String sessionTimeToday(String time);

  /// No description provided for @sessionCountdownDays.
  ///
  /// In vi, this message translates to:
  /// **'Còn {days} ngày'**
  String sessionCountdownDays(int days);

  /// No description provided for @sessionStatusFull.
  ///
  /// In vi, this message translates to:
  /// **'ĐÃ ĐỦ NGƯỜI'**
  String get sessionStatusFull;

  /// No description provided for @sessionStatusClosed.
  ///
  /// In vi, this message translates to:
  /// **'ĐÃ ĐÓNG ĐĂNG KÝ'**
  String get sessionStatusClosed;

  /// No description provided for @sessionStatusCancelled.
  ///
  /// In vi, this message translates to:
  /// **'ĐÃ HỦY'**
  String get sessionStatusCancelled;

  /// No description provided for @sessionUnranked.
  ///
  /// In vi, this message translates to:
  /// **'Giao hữu'**
  String get sessionUnranked;

  /// No description provided for @sessionAudienceMembersOnly.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ thành viên'**
  String get sessionAudienceMembersOnly;

  /// No description provided for @sessionAudienceNoGuests.
  ///
  /// In vi, this message translates to:
  /// **'Không nhận khách'**
  String get sessionAudienceNoGuests;

  /// No description provided for @sessionGuestsAnyElo.
  ///
  /// In vi, this message translates to:
  /// **'Mọi trình độ'**
  String get sessionGuestsAnyElo;

  /// No description provided for @sessionCancelledReason.
  ///
  /// In vi, this message translates to:
  /// **'Lý do hủy: {reason}'**
  String sessionCancelledReason(String reason);

  /// No description provided for @sessionSlotsLeftChip.
  ///
  /// In vi, this message translates to:
  /// **'Còn {count} slot'**
  String sessionSlotsLeftChip(int count);

  /// No description provided for @sessionDetailInviteHint.
  ///
  /// In vi, this message translates to:
  /// **'Mã 6 ký tự · người chơi quét và tự giữ slot'**
  String get sessionDetailInviteHint;

  /// No description provided for @sessionRosterEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có ai đăng ký. Chia sẻ mã mời để mọi người giữ slot.'**
  String get sessionRosterEmpty;

  /// No description provided for @sessionWaitlistEmptyHint.
  ///
  /// In vi, this message translates to:
  /// **'Khi đủ {cap} slot, người đăng ký sau sẽ vào hàng chờ (tối đa {max}) và tự động lên theo thứ tự khi có người hủy.'**
  String sessionWaitlistEmptyHint(int cap, int max);

  /// No description provided for @sessionWaitlistOff.
  ///
  /// In vi, this message translates to:
  /// **'Buổi này không mở hàng chờ.'**
  String get sessionWaitlistOff;

  /// No description provided for @sessionNoExpenses.
  ///
  /// In vi, this message translates to:
  /// **'Chưa nhập chi phí cho buổi này.'**
  String get sessionNoExpenses;

  /// No description provided for @sessionFixedFeeNote.
  ///
  /// In vi, this message translates to:
  /// **'Phí cố định mỗi người'**
  String get sessionFixedFeeNote;

  /// No description provided for @sessionSplitSuffix.
  ///
  /// In vi, this message translates to:
  /// **' ({hours} tiếng) không mất phí.'**
  String sessionSplitSuffix(int hours);

  /// No description provided for @sessionNotRegistered.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đăng ký'**
  String get sessionNotRegistered;

  /// No description provided for @sessionWaitlistPos.
  ///
  /// In vi, this message translates to:
  /// **'Hàng chờ #{pos}'**
  String sessionWaitlistPos(int pos);

  /// No description provided for @sessionGuest.
  ///
  /// In vi, this message translates to:
  /// **'Khách'**
  String get sessionGuest;

  /// No description provided for @calendarFilterMyClubs.
  ///
  /// In vi, this message translates to:
  /// **'CLB của tôi'**
  String get calendarFilterMyClubs;

  /// No description provided for @calendarOnWaitlist.
  ///
  /// In vi, this message translates to:
  /// **'Đang ở hàng chờ'**
  String get calendarOnWaitlist;

  /// No description provided for @sessionInviteCostEstimate.
  ///
  /// In vi, this message translates to:
  /// **'ước tính, chốt sau buổi'**
  String get sessionInviteCostEstimate;

  /// No description provided for @sessionInviteActHeldLive.
  ///
  /// In vi, this message translates to:
  /// **'Giữ slot #{slot}'**
  String sessionInviteActHeldLive(int slot);

  /// No description provided for @sessionInviteActWaitlistedLive.
  ///
  /// In vi, this message translates to:
  /// **'Vào hàng chờ #{pos}'**
  String sessionInviteActWaitlistedLive(int pos);

  /// No description provided for @sessionJoinTakenSlot.
  ///
  /// In vi, this message translates to:
  /// **'Đã có người'**
  String get sessionJoinTakenSlot;

  /// No description provided for @sessionJoinExpiredGeneric.
  ///
  /// In vi, this message translates to:
  /// **'Mã đã hết hạn, bị huỷ hoặc buổi đã đóng đăng ký.'**
  String get sessionJoinExpiredGeneric;

  /// No description provided for @sessionJoinOrganiser.
  ///
  /// In vi, this message translates to:
  /// **'người tổ chức'**
  String get sessionJoinOrganiser;

  /// No description provided for @sessionJoinSlotsLeftCap.
  ///
  /// In vi, this message translates to:
  /// **'CÒN {left}/{cap} SLOT'**
  String sessionJoinSlotsLeftCap(int left, int cap);

  /// No description provided for @sessionJoinCondSlotsLeftCap.
  ///
  /// In vi, this message translates to:
  /// **'Còn {left}/{cap} slot'**
  String sessionJoinCondSlotsLeftCap(int left, int cap);

  /// No description provided for @sessionJoinFindClub.
  ///
  /// In vi, this message translates to:
  /// **'Tìm CLB và gửi yêu cầu tham gia'**
  String get sessionJoinFindClub;

  /// No description provided for @sessionJoinCondSignIn.
  ///
  /// In vi, this message translates to:
  /// **'Bạn chưa đăng nhập'**
  String get sessionJoinCondSignIn;

  /// No description provided for @sessionJoinCondSignInSub.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập để kiểm tra điều kiện và giữ slot'**
  String get sessionJoinCondSignInSub;

  /// No description provided for @sessionJoinSignInToHold.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập để giữ slot'**
  String get sessionJoinSignInToHold;

  /// No description provided for @sessionCreateHostMeta.
  ///
  /// In vi, this message translates to:
  /// **'{count} thành viên'**
  String sessionCreateHostMeta(int count);

  /// No description provided for @sessionCreatePickVenueTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chọn sân'**
  String get sessionCreatePickVenueTitle;

  /// No description provided for @sessionCreateNoVenues.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tìm thấy sân nào gần bạn.'**
  String get sessionCreateNoVenues;

  /// No description provided for @sessionCreateVenueRequired.
  ///
  /// In vi, this message translates to:
  /// **'Chọn sân cho buổi chơi'**
  String get sessionCreateVenueRequired;

  /// No description provided for @sessionCreateNoManagedClubs.
  ///
  /// In vi, this message translates to:
  /// **'Bạn chưa quản lý CLB nào'**
  String get sessionCreateNoManagedClubs;

  /// No description provided for @sessionCreateNoManagedClubsHint.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ Chủ nhiệm và Ban chuyên môn mới tạo được buổi. Lập CLB mới hoặc tìm kèo để chơi.'**
  String get sessionCreateNoManagedClubsHint;

  /// No description provided for @sessionCreateCreateClub.
  ///
  /// In vi, this message translates to:
  /// **'Lập CLB'**
  String get sessionCreateCreateClub;

  /// No description provided for @homeNoSessionTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có buổi nào sắp tới'**
  String get homeNoSessionTitle;

  /// No description provided for @homeNoSessionBody.
  ///
  /// In vi, this message translates to:
  /// **'Tìm kèo hợp trình độ gần bạn hoặc tạo buổi cho CLB.'**
  String get homeNoSessionBody;

  /// No description provided for @homeFindSession.
  ///
  /// In vi, this message translates to:
  /// **'Tìm kèo'**
  String get homeFindSession;

  /// No description provided for @homeCreateSession.
  ///
  /// In vi, this message translates to:
  /// **'Tạo buổi'**
  String get homeCreateSession;

  /// No description provided for @homeCourtsLower.
  ///
  /// In vi, this message translates to:
  /// **'sân {courts}'**
  String homeCourtsLower(String courts);

  /// No description provided for @homeNextSessionChip.
  ///
  /// In vi, this message translates to:
  /// **'BUỔI SẮP TỚI'**
  String get homeNextSessionChip;

  /// No description provided for @homePerPersonEstimate.
  ///
  /// In vi, this message translates to:
  /// **'mỗi người · ước tính'**
  String get homePerPersonEstimate;

  /// No description provided for @exploreNoVenuesTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có sân quanh đây'**
  String get exploreNoVenuesTitle;

  /// No description provided for @exploreNoVenuesBody.
  ///
  /// In vi, this message translates to:
  /// **'Thử mở rộng bán kính hoặc tìm theo tên sân.'**
  String get exploreNoVenuesBody;

  /// No description provided for @scanGenericSession.
  ///
  /// In vi, this message translates to:
  /// **'Buổi giao lưu'**
  String get scanGenericSession;

  /// No description provided for @scanGenericClub.
  ///
  /// In vi, this message translates to:
  /// **'Câu lạc bộ'**
  String get scanGenericClub;

  /// No description provided for @scanGenericSub.
  ///
  /// In vi, this message translates to:
  /// **'Mã {code}'**
  String scanGenericSub(String code);

  /// No description provided for @scanCodeChecking.
  ///
  /// In vi, this message translates to:
  /// **'Đang kiểm tra mã…'**
  String get scanCodeChecking;

  /// No description provided for @stepUpOtpTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xác thực lại'**
  String get stepUpOtpTitle;

  /// No description provided for @stepUpOtpSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Thao tác nhạy cảm — nhập mã OTP để xác nhận đúng là bạn.'**
  String get stepUpOtpSubtitle;

  /// No description provided for @stepUpOtpSentTo.
  ///
  /// In vi, this message translates to:
  /// **'Nhập mã 6 số đã gửi tới {phone}'**
  String stepUpOtpSentTo(String phone);

  /// No description provided for @stepUpSending.
  ///
  /// In vi, this message translates to:
  /// **'Đang gửi mã xác thực…'**
  String get stepUpSending;

  /// No description provided for @stepUpVerifying.
  ///
  /// In vi, this message translates to:
  /// **'Đang xác minh…'**
  String get stepUpVerifying;

  /// No description provided for @stepUpResendIn.
  ///
  /// In vi, this message translates to:
  /// **'Gửi lại sau {seconds}s'**
  String stepUpResendIn(int seconds);

  /// No description provided for @stepUpDemoCode.
  ///
  /// In vi, this message translates to:
  /// **'Mã demo: {code}'**
  String stepUpDemoCode(String code);

  /// No description provided for @clubLoading.
  ///
  /// In vi, this message translates to:
  /// **'Đang tải dữ liệu CLB'**
  String get clubLoading;

  /// No description provided for @clubLoadErrorTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được dữ liệu'**
  String get clubLoadErrorTitle;

  /// No description provided for @clubLoadErrorMessage.
  ///
  /// In vi, this message translates to:
  /// **'Đã có lỗi xảy ra. Kiểm tra kết nối rồi thử lại.'**
  String get clubLoadErrorMessage;

  /// No description provided for @clubNoAccessTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bạn chưa có quyền xem mục này'**
  String get clubNoAccessTitle;

  /// No description provided for @clubNoAccessMessage.
  ///
  /// In vi, this message translates to:
  /// **'Mục này dành cho vai trò được giao trong CLB. Nếu cần, hãy nhờ Chủ nhiệm cấp quyền.'**
  String get clubNoAccessMessage;

  /// No description provided for @clubsNoClubsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bạn chưa tham gia CLB nào'**
  String get clubsNoClubsTitle;

  /// No description provided for @clubsNoClubsMessage.
  ///
  /// In vi, this message translates to:
  /// **'Tạo CLB của riêng bạn hoặc nhập mã mời 6 ký tự từ bạn bè để bắt đầu.'**
  String get clubsNoClubsMessage;

  /// No description provided for @clubsEnterCode.
  ///
  /// In vi, this message translates to:
  /// **'Nhập mã mời'**
  String get clubsEnterCode;

  /// No description provided for @clubOverviewNoJoinRequests.
  ///
  /// In vi, this message translates to:
  /// **'Không có yêu cầu nào đang chờ'**
  String get clubOverviewNoJoinRequests;

  /// No description provided for @clubOverviewRequestsFrom.
  ///
  /// In vi, this message translates to:
  /// **'{name} · {count} yêu cầu đang chờ'**
  String clubOverviewRequestsFrom(String name, int count);

  /// No description provided for @clubOverviewSecurityLogSub.
  ///
  /// In vi, this message translates to:
  /// **'Thay đổi quyền, duyệt thành viên · không sửa được'**
  String get clubOverviewSecurityLogSub;

  /// No description provided for @membersSentToday.
  ///
  /// In vi, this message translates to:
  /// **'Gửi hôm nay {time}'**
  String membersSentToday(String time);

  /// No description provided for @membersSentOn.
  ///
  /// In vi, this message translates to:
  /// **'Gửi ngày {date}'**
  String membersSentOn(String date);

  /// No description provided for @membersViaInviteSuffix.
  ///
  /// In vi, this message translates to:
  /// **' · qua mã mời'**
  String get membersViaInviteSuffix;

  /// No description provided for @membersSetPrimary.
  ///
  /// In vi, this message translates to:
  /// **'Đặt làm CLB chính'**
  String get membersSetPrimary;

  /// No description provided for @membersSetPrimarySub.
  ///
  /// In vi, this message translates to:
  /// **'Hiện đầu tiên ở Trang chủ và lịch đấu'**
  String get membersSetPrimarySub;

  /// No description provided for @membersAlreadyPrimary.
  ///
  /// In vi, this message translates to:
  /// **'Đây đã là CLB chính của bạn'**
  String get membersAlreadyPrimary;

  /// No description provided for @membersLeaveClub.
  ///
  /// In vi, this message translates to:
  /// **'Rời CLB'**
  String get membersLeaveClub;

  /// No description provided for @membersLeaveClubSub.
  ///
  /// In vi, this message translates to:
  /// **'Bạn sẽ không còn nhận lịch buổi và thông báo'**
  String get membersLeaveClubSub;

  /// No description provided for @membersLeaveConfirmTitle.
  ///
  /// In vi, this message translates to:
  /// **'Rời {name}?'**
  String membersLeaveConfirmTitle(String name);

  /// No description provided for @membersLeaveConfirmBody.
  ///
  /// In vi, this message translates to:
  /// **'Bạn có thể xin vào lại sau. Chủ nhiệm cần chuyển giao vai trò trước khi rời CLB.'**
  String get membersLeaveConfirmBody;

  /// No description provided for @membersLeftToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã rời {name}'**
  String membersLeftToast(String name);

  /// No description provided for @clubJoinApproveModeShort.
  ///
  /// In vi, this message translates to:
  /// **'CLB ở chế độ Duyệt · chủ nhiệm sẽ xem lời nhắn của bạn'**
  String get clubJoinApproveModeShort;

  /// No description provided for @clubInviteViewRequests.
  ///
  /// In vi, this message translates to:
  /// **'Xem {count} yêu cầu ›'**
  String clubInviteViewRequests(int count);

  /// No description provided for @memberAccessLockedGeneric.
  ///
  /// In vi, this message translates to:
  /// **'Không chọn được vai trò này cho thành viên'**
  String get memberAccessLockedGeneric;

  /// No description provided for @memberAccessSavedLive.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu thay đổi quyền · ghi vào nhật ký bảo mật'**
  String get memberAccessSavedLive;

  /// No description provided for @memberAccessNoteAuthOtp.
  ///
  /// In vi, this message translates to:
  /// **'mã OTP gửi về điện thoại'**
  String get memberAccessNoteAuthOtp;

  /// No description provided for @memberAccessKickerClub.
  ///
  /// In vi, this message translates to:
  /// **'{club} · Phân quyền'**
  String memberAccessKickerClub(String club);

  /// No description provided for @memberAccessRemove.
  ///
  /// In vi, this message translates to:
  /// **'Mời khỏi CLB'**
  String get memberAccessRemove;

  /// No description provided for @memberAccessRemoveTitle.
  ///
  /// In vi, this message translates to:
  /// **'Mời {name} khỏi CLB?'**
  String memberAccessRemoveTitle(String name);

  /// No description provided for @memberAccessRemoveBody.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên sẽ mất quyền truy cập CLB ngay. Thao tác cần xác thực lại và được ghi vào nhật ký bảo mật.'**
  String get memberAccessRemoveBody;

  /// No description provided for @memberAccessRemoveReasonHint.
  ///
  /// In vi, this message translates to:
  /// **'Lý do (bắt buộc)'**
  String get memberAccessRemoveReasonHint;

  /// No description provided for @memberAccessRemoveBan.
  ///
  /// In vi, this message translates to:
  /// **'Chặn tham gia lại'**
  String get memberAccessRemoveBan;

  /// No description provided for @memberAccessRemoveBanSub.
  ///
  /// In vi, this message translates to:
  /// **'Người này không thể gửi yêu cầu hoặc dùng mã mời của CLB'**
  String get memberAccessRemoveBanSub;

  /// No description provided for @memberAccessRemovedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã mời {name} khỏi CLB'**
  String memberAccessRemovedToast(String name);

  /// No description provided for @memberAccessRestrictedTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đang bị hạn chế quyền'**
  String get memberAccessRestrictedTitle;

  /// No description provided for @memberAccessRestrictedSub.
  ///
  /// In vi, this message translates to:
  /// **'Chi tiết công nợ sẽ hiện khi sổ quỹ CLB ra mắt'**
  String get memberAccessRestrictedSub;

  /// No description provided for @auditActionRoleGrant.
  ///
  /// In vi, this message translates to:
  /// **'Cấp vai trò'**
  String get auditActionRoleGrant;

  /// No description provided for @auditActionRoleRevoke.
  ///
  /// In vi, this message translates to:
  /// **'Thu hồi vai trò'**
  String get auditActionRoleRevoke;

  /// No description provided for @auditActionScopeChange.
  ///
  /// In vi, this message translates to:
  /// **'Thẩm quyền'**
  String get auditActionScopeChange;

  /// No description provided for @auditActionMemberJoin.
  ///
  /// In vi, this message translates to:
  /// **'Vào CLB'**
  String get auditActionMemberJoin;

  /// No description provided for @auditActionMemberLeave.
  ///
  /// In vi, this message translates to:
  /// **'Rời CLB'**
  String get auditActionMemberLeave;

  /// No description provided for @auditActionMemberRemove.
  ///
  /// In vi, this message translates to:
  /// **'Mời khỏi CLB'**
  String get auditActionMemberRemove;

  /// No description provided for @auditActionMemberBan.
  ///
  /// In vi, this message translates to:
  /// **'Chặn thành viên'**
  String get auditActionMemberBan;

  /// No description provided for @auditActionRequestApprove.
  ///
  /// In vi, this message translates to:
  /// **'Duyệt yêu cầu'**
  String get auditActionRequestApprove;

  /// No description provided for @auditActionRequestReject.
  ///
  /// In vi, this message translates to:
  /// **'Từ chối yêu cầu'**
  String get auditActionRequestReject;

  /// No description provided for @auditActionInvitationSend.
  ///
  /// In vi, this message translates to:
  /// **'Gửi lời mời'**
  String get auditActionInvitationSend;

  /// No description provided for @auditActionClubCreate.
  ///
  /// In vi, this message translates to:
  /// **'Tạo CLB'**
  String get auditActionClubCreate;

  /// No description provided for @auditActionClubUpdate.
  ///
  /// In vi, this message translates to:
  /// **'Cập nhật CLB'**
  String get auditActionClubUpdate;

  /// No description provided for @auditActionInvite.
  ///
  /// In vi, this message translates to:
  /// **'Mã mời'**
  String get auditActionInvite;

  /// No description provided for @auditActionDenied.
  ///
  /// In vi, this message translates to:
  /// **'Bị từ chối'**
  String get auditActionDenied;

  /// No description provided for @auditActionOther.
  ///
  /// In vi, this message translates to:
  /// **'Thay đổi'**
  String get auditActionOther;

  /// No description provided for @auditEventTitle.
  ///
  /// In vi, this message translates to:
  /// **'{actor}: {action}'**
  String auditEventTitle(String actor, String action);

  /// No description provided for @auditSystem.
  ///
  /// In vi, this message translates to:
  /// **'Hệ thống'**
  String get auditSystem;

  /// No description provided for @auditYesterday.
  ///
  /// In vi, this message translates to:
  /// **'Hôm qua'**
  String get auditYesterday;

  /// No description provided for @auditLoadMore.
  ///
  /// In vi, this message translates to:
  /// **'Xem bản ghi cũ hơn'**
  String get auditLoadMore;

  /// No description provided for @auditStatLoaded.
  ///
  /// In vi, this message translates to:
  /// **'sự kiện đã tải'**
  String get auditStatLoaded;

  /// No description provided for @auditBlockPrev.
  ///
  /// In vi, this message translates to:
  /// **'Trước'**
  String get auditBlockPrev;

  /// No description provided for @auditBlockThis.
  ///
  /// In vi, this message translates to:
  /// **'Bản này'**
  String get auditBlockThis;

  /// No description provided for @auditBlockNext.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp'**
  String get auditBlockNext;

  /// No description provided for @auditBlockPending.
  ///
  /// In vi, this message translates to:
  /// **'đang chờ…'**
  String get auditBlockPending;

  /// No description provided for @auditChainBroken.
  ///
  /// In vi, this message translates to:
  /// **'Chuỗi bị đứt tại khối #{seq} — báo ngay cho Chủ nhiệm'**
  String auditChainBroken(int seq);

  /// No description provided for @auditTargetClub.
  ///
  /// In vi, this message translates to:
  /// **'CLB'**
  String get auditTargetClub;

  /// No description provided for @auditActor.
  ///
  /// In vi, this message translates to:
  /// **'Người thực hiện'**
  String get auditActor;

  /// No description provided for @auditTarget.
  ///
  /// In vi, this message translates to:
  /// **'Đối tượng'**
  String get auditTarget;

  /// No description provided for @auditReason.
  ///
  /// In vi, this message translates to:
  /// **'Lý do: {reason}'**
  String auditReason(String reason);

  /// No description provided for @auditNoDiff.
  ///
  /// In vi, this message translates to:
  /// **'Không có trường nào thay đổi'**
  String get auditNoDiff;

  /// No description provided for @auditAuthOtp.
  ///
  /// In vi, this message translates to:
  /// **'Mã OTP xác thực lại'**
  String get auditAuthOtp;

  /// No description provided for @auditAuthSession.
  ///
  /// In vi, this message translates to:
  /// **'Phiên đăng nhập'**
  String get auditAuthSession;

  /// No description provided for @fundLoading.
  ///
  /// In vi, this message translates to:
  /// **'Đang tải quỹ…'**
  String get fundLoading;

  /// No description provided for @fundLoadErrorTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tải được quỹ'**
  String get fundLoadErrorTitle;

  /// No description provided for @fundErrBankNotLinked.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ chưa liên kết tài khoản ngân hàng. Nhờ Chủ nhiệm liên kết trong tab Quỹ.'**
  String get fundErrBankNotLinked;

  /// No description provided for @fundErrPermission.
  ///
  /// In vi, this message translates to:
  /// **'Bạn chưa có quyền làm việc này. Nhờ Chủ nhiệm cấp quyền nếu cần.'**
  String get fundErrPermission;

  /// No description provided for @fundErrPaymentAmount.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền nạp không hợp lệ. Nhập trong khoảng cho phép rồi thử lại.'**
  String get fundErrPaymentAmount;

  /// No description provided for @fundErrChargeNotOpen.
  ///
  /// In vi, this message translates to:
  /// **'Khoản này đã được trả hoặc miễn. Tải lại để xem số mới.'**
  String get fundErrChargeNotOpen;

  /// No description provided for @fundErrIntentLimit.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang có quá nhiều mã nạp chưa dùng. Huỷ bớt hoặc đợi mã cũ hết hạn.'**
  String get fundErrIntentLimit;

  /// No description provided for @fundErrIntentNotPending.
  ///
  /// In vi, this message translates to:
  /// **'Mã nạp này không còn chờ chuyển khoản. Tạo mã mới để nạp.'**
  String get fundErrIntentNotPending;

  /// No description provided for @fundErrIntentPaid.
  ///
  /// In vi, this message translates to:
  /// **'Mã nạp này đã nhận tiền rồi.'**
  String get fundErrIntentPaid;

  /// No description provided for @fundErrTxnMatched.
  ///
  /// In vi, this message translates to:
  /// **'Khoản tiền này đã được gán. Tải lại hàng chờ.'**
  String get fundErrTxnMatched;

  /// No description provided for @fundErrAllocation.
  ///
  /// In vi, this message translates to:
  /// **'Tổng phân bổ vượt số tiền nhận được. Giảm bớt rồi thử lại.'**
  String get fundErrAllocation;

  /// No description provided for @fundErrExpenseAmount.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền chi không hợp lệ. Nhập số lớn hơn 0.'**
  String get fundErrExpenseAmount;

  /// No description provided for @fundErrApproversUnavailable.
  ///
  /// In vi, this message translates to:
  /// **'CLB chưa đủ người duyệt (Thủ quỹ, Chủ nhiệm). Nhờ Chủ nhiệm phân vai trò.'**
  String get fundErrApproversUnavailable;

  /// No description provided for @fundErrRestrictedDebt.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản đang bị hạn chế do còn nợ quỹ. Trả nợ qua VietQR để mở lại.'**
  String get fundErrRestrictedDebt;

  /// No description provided for @fundErrNotDraft.
  ///
  /// In vi, this message translates to:
  /// **'Phiếu đã gửi nên không sửa được nữa.'**
  String get fundErrNotDraft;

  /// No description provided for @fundErrNotPending.
  ///
  /// In vi, this message translates to:
  /// **'Phiếu không còn chờ duyệt. Tải lại để xem trạng thái mới.'**
  String get fundErrNotPending;

  /// No description provided for @fundErrApproverLimit.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền vượt hạn mức duyệt của bạn. Cần Chủ nhiệm duyệt.'**
  String get fundErrApproverLimit;

  /// No description provided for @fundErrChairmanRequired.
  ///
  /// In vi, this message translates to:
  /// **'Khoản chi này cần Chủ nhiệm duyệt.'**
  String get fundErrChairmanRequired;

  /// No description provided for @fundErrDuplicateApprover.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã duyệt một bước của phiếu này. Bước còn lại cần người khác.'**
  String get fundErrDuplicateApprover;

  /// No description provided for @fundErrAlreadyDecided.
  ///
  /// In vi, this message translates to:
  /// **'Phiếu đã được người khác xử lý. Tải lại danh sách.'**
  String get fundErrAlreadyDecided;

  /// No description provided for @fundErrNotApproved.
  ///
  /// In vi, this message translates to:
  /// **'Phiếu chưa được duyệt đủ nên chưa ghi chi được.'**
  String get fundErrNotApproved;

  /// No description provided for @fundErrNotRejected.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ sao chép được phiếu đã bị từ chối.'**
  String get fundErrNotRejected;

  /// No description provided for @fundErrRejectReason.
  ///
  /// In vi, this message translates to:
  /// **'Chọn lý do từ chối rồi thử lại.'**
  String get fundErrRejectReason;

  /// No description provided for @fundErrInsufficient.
  ///
  /// In vi, this message translates to:
  /// **'Số dư khả dụng không đủ để chi khoản này. Đợi thu thêm quỹ rồi ghi chi.'**
  String get fundErrInsufficient;

  /// No description provided for @fundErrReceiptRequired.
  ///
  /// In vi, this message translates to:
  /// **'Cần đính kèm biên lai chuyển khoản.'**
  String get fundErrReceiptRequired;

  /// No description provided for @fundErrPaidMismatch.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền đã chi khác số tiền được duyệt. Kiểm tra lại biên lai.'**
  String get fundErrPaidMismatch;

  /// No description provided for @fundErrRemindLimited.
  ///
  /// In vi, this message translates to:
  /// **'Vừa nhắc gần đây. Thử lại sau 24 giờ.'**
  String get fundErrRemindLimited;

  /// No description provided for @fundErrGraceActive.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên này đang trong thời gian ân hạn.'**
  String get fundErrGraceActive;

  /// No description provided for @fundErrGraceNotEligible.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên này chưa thuộc diện gia hạn (chưa bị hạn chế quyền).'**
  String get fundErrGraceNotEligible;

  /// No description provided for @fundErrGraceCommit.
  ///
  /// In vi, this message translates to:
  /// **'Tick ô cam kết bảo lãnh trước khi xác nhận.'**
  String get fundErrGraceCommit;

  /// No description provided for @fundErrGuarantorChairman.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ Chủ nhiệm được đứng ra bảo lãnh.'**
  String get fundErrGuarantorChairman;

  /// No description provided for @fundErrGraceNotActive.
  ///
  /// In vi, this message translates to:
  /// **'Ân hạn đã kết thúc hoặc đã huỷ.'**
  String get fundErrGraceNotActive;

  /// No description provided for @fundErrWaiverExceeds.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền miễn vượt số còn nợ.'**
  String get fundErrWaiverExceeds;

  /// No description provided for @fundErrWaiverSelf.
  ///
  /// In vi, this message translates to:
  /// **'Bạn không thể tự miễn khoản của chính mình.'**
  String get fundErrWaiverSelf;

  /// No description provided for @fundErrSelfConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Bạn không thể tự xác nhận khoản nộp của chính mình.'**
  String get fundErrSelfConfirm;

  /// No description provided for @fundErrRefundExceeds.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền hoàn vượt tiền trả trước của thành viên.'**
  String get fundErrRefundExceeds;

  /// No description provided for @fundErrEntryReversed.
  ///
  /// In vi, this message translates to:
  /// **'Bút toán này đã được đảo.'**
  String get fundErrEntryReversed;

  /// No description provided for @fundErrEntryNotReversible.
  ///
  /// In vi, this message translates to:
  /// **'Bút toán này không đảo được.'**
  String get fundErrEntryNotReversible;

  /// No description provided for @fundErrBankNotSupported.
  ///
  /// In vi, this message translates to:
  /// **'Ngân hàng này chưa hỗ trợ VietQR. Chọn ngân hàng khác trong danh sách.'**
  String get fundErrBankNotSupported;

  /// No description provided for @fundErrBankInUse.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản này đang liên kết với một CLB khác.'**
  String get fundErrBankInUse;

  /// No description provided for @fundErrOpeningSet.
  ///
  /// In vi, this message translates to:
  /// **'Số dư đầu kỳ đã được ghi. Muốn sửa thì đảo bút toán đó.'**
  String get fundErrOpeningSet;

  /// No description provided for @fundErrSessionNotFinished.
  ///
  /// In vi, this message translates to:
  /// **'Buổi chưa kết thúc nên chưa tất toán được.'**
  String get fundErrSessionNotFinished;

  /// No description provided for @fundErrSessionSettled.
  ///
  /// In vi, this message translates to:
  /// **'Buổi này đã tất toán.'**
  String get fundErrSessionSettled;

  /// No description provided for @fundErrSettleChairman.
  ///
  /// In vi, this message translates to:
  /// **'Chi phí buổi này cần Chủ nhiệm tất toán.'**
  String get fundErrSettleChairman;

  /// No description provided for @fundErrSettleChairmanAmount.
  ///
  /// In vi, this message translates to:
  /// **'Chi phí từ {amount} trở lên cần Chủ nhiệm tất toán.'**
  String fundErrSettleChairmanAmount(String amount);

  /// No description provided for @fundErrSessionNoExpenses.
  ///
  /// In vi, this message translates to:
  /// **'Buổi chưa có dòng chi phí nào. Thêm chi phí trước khi tất toán.'**
  String get fundErrSessionNoExpenses;

  /// No description provided for @fundErrCursor.
  ///
  /// In vi, this message translates to:
  /// **'Danh sách đã thay đổi. Tải lại để xem mới nhất.'**
  String get fundErrCursor;

  /// No description provided for @fundErrInProgress.
  ///
  /// In vi, this message translates to:
  /// **'Yêu cầu đang được xử lý, đợi vài giây rồi xem lại.'**
  String get fundErrInProgress;

  /// No description provided for @fundKindOpening.
  ///
  /// In vi, this message translates to:
  /// **'Số dư đầu kỳ'**
  String get fundKindOpening;

  /// No description provided for @fundKindTopup.
  ///
  /// In vi, this message translates to:
  /// **'Nạp quỹ'**
  String get fundKindTopup;

  /// No description provided for @fundKindDues.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ tháng'**
  String get fundKindDues;

  /// No description provided for @fundKindSession.
  ///
  /// In vi, this message translates to:
  /// **'Phí buổi'**
  String get fundKindSession;

  /// No description provided for @fundKindExpense.
  ///
  /// In vi, this message translates to:
  /// **'Chi quỹ'**
  String get fundKindExpense;

  /// No description provided for @fundKindRefund.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tiền'**
  String get fundKindRefund;

  /// No description provided for @fundKindWaiver.
  ///
  /// In vi, this message translates to:
  /// **'Miễn giảm'**
  String get fundKindWaiver;

  /// No description provided for @fundKindCreditApply.
  ///
  /// In vi, this message translates to:
  /// **'Trừ tiền trả trước'**
  String get fundKindCreditApply;

  /// No description provided for @fundKindGuarantee.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển bảo lãnh'**
  String get fundKindGuarantee;

  /// No description provided for @fundKindWriteOff.
  ///
  /// In vi, this message translates to:
  /// **'Xoá nợ'**
  String get fundKindWriteOff;

  /// No description provided for @fundKindReversal.
  ///
  /// In vi, this message translates to:
  /// **'Đảo bút toán'**
  String get fundKindReversal;

  /// No description provided for @fundKindAdjust.
  ///
  /// In vi, this message translates to:
  /// **'Điều chỉnh'**
  String get fundKindAdjust;

  /// No description provided for @fundAccBank.
  ///
  /// In vi, this message translates to:
  /// **'Tiền gửi ngân hàng'**
  String get fundAccBank;

  /// No description provided for @fundAccReceivable.
  ///
  /// In vi, this message translates to:
  /// **'Phải thu thành viên'**
  String get fundAccReceivable;

  /// No description provided for @fundAccCredit.
  ///
  /// In vi, this message translates to:
  /// **'Tiền trả trước'**
  String get fundAccCredit;

  /// No description provided for @fundAccIncomeDues.
  ///
  /// In vi, this message translates to:
  /// **'Thu quỹ tháng'**
  String get fundAccIncomeDues;

  /// No description provided for @fundAccIncomeSession.
  ///
  /// In vi, this message translates to:
  /// **'Thu phí buổi'**
  String get fundAccIncomeSession;

  /// No description provided for @fundAccIncomeOther.
  ///
  /// In vi, this message translates to:
  /// **'Thu khác'**
  String get fundAccIncomeOther;

  /// No description provided for @fundAccSubsidy.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ bù buổi'**
  String get fundAccSubsidy;

  /// No description provided for @fundAccExpense.
  ///
  /// In vi, this message translates to:
  /// **'Chi phí'**
  String get fundAccExpense;

  /// No description provided for @fundAccEquity.
  ///
  /// In vi, this message translates to:
  /// **'Vốn đầu kỳ'**
  String get fundAccEquity;

  /// No description provided for @fundAccOther.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản khác'**
  String get fundAccOther;

  /// No description provided for @fundRejectMissingReceipt.
  ///
  /// In vi, this message translates to:
  /// **'Thiếu hoá đơn / chứng từ'**
  String get fundRejectMissingReceipt;

  /// No description provided for @fundRejectAmountMismatch.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền không khớp hoá đơn'**
  String get fundRejectAmountMismatch;

  /// No description provided for @fundRejectNotAgreed.
  ///
  /// In vi, this message translates to:
  /// **'Chưa được Ban chủ nhiệm đồng ý'**
  String get fundRejectNotAgreed;

  /// No description provided for @fundExpensePaid.
  ///
  /// In vi, this message translates to:
  /// **'Đã chi'**
  String get fundExpensePaid;

  /// No description provided for @fundExpenseRejected.
  ///
  /// In vi, this message translates to:
  /// **'Từ chối'**
  String get fundExpenseRejected;

  /// No description provided for @fundExpenseCancelled.
  ///
  /// In vi, this message translates to:
  /// **'Đã huỷ'**
  String get fundExpenseCancelled;

  /// No description provided for @fundExpenseDraft.
  ///
  /// In vi, this message translates to:
  /// **'Nháp'**
  String get fundExpenseDraft;

  /// No description provided for @fundTimeToday.
  ///
  /// In vi, this message translates to:
  /// **'{time} hôm nay'**
  String fundTimeToday(String time);

  /// No description provided for @fundToday.
  ///
  /// In vi, this message translates to:
  /// **'Nay'**
  String get fundToday;

  /// No description provided for @fundYesterday.
  ///
  /// In vi, this message translates to:
  /// **'Hôm qua'**
  String get fundYesterday;

  /// No description provided for @fundOn.
  ///
  /// In vi, this message translates to:
  /// **'Bật'**
  String get fundOn;

  /// No description provided for @fundOff.
  ///
  /// In vi, this message translates to:
  /// **'Tắt'**
  String get fundOff;

  /// No description provided for @fundView.
  ///
  /// In vi, this message translates to:
  /// **'Xem'**
  String get fundView;

  /// No description provided for @fundCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép'**
  String get fundCopied;

  /// No description provided for @fundLoadMore.
  ///
  /// In vi, this message translates to:
  /// **'Xem thêm giao dịch'**
  String get fundLoadMore;

  /// No description provided for @fundHeldLabel.
  ///
  /// In vi, this message translates to:
  /// **'Đang tạm giữ'**
  String get fundHeldLabel;

  /// No description provided for @fundNotReconciledYet.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có biến động nào được đối soát'**
  String get fundNotReconciledYet;

  /// No description provided for @fundReconciledAtDate.
  ///
  /// In vi, this message translates to:
  /// **'Đối soát với {bank} lúc {time} ngày {date}'**
  String fundReconciledAtDate(String bank, String time, String date);

  /// No description provided for @fundReconcileDelayed.
  ///
  /// In vi, this message translates to:
  /// **'Đối soát đang chậm. Số dư có thể chưa gồm các khoản vừa chuyển.'**
  String get fundReconcileDelayed;

  /// No description provided for @fundMyExpenses.
  ///
  /// In vi, this message translates to:
  /// **'Phiếu chi'**
  String get fundMyExpenses;

  /// No description provided for @fundBankNotLinkedTitle.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ chưa liên kết tài khoản ngân hàng'**
  String get fundBankNotLinkedTitle;

  /// No description provided for @fundBankNotLinkedChair.
  ///
  /// In vi, this message translates to:
  /// **'Liên kết tài khoản ngân hàng thật của CLB để thành viên nạp quỹ bằng VietQR và app tự đối soát. Tiền vẫn nằm ở ngân hàng của CLB.'**
  String get fundBankNotLinkedChair;

  /// No description provided for @fundBankNotLinkedMember.
  ///
  /// In vi, this message translates to:
  /// **'Chủ nhiệm chưa liên kết tài khoản ngân hàng của CLB nên chưa nạp quỹ bằng VietQR được. Nhắn Chủ nhiệm để liên kết.'**
  String get fundBankNotLinkedMember;

  /// No description provided for @fundLinkBank.
  ///
  /// In vi, this message translates to:
  /// **'Liên kết tài khoản'**
  String get fundLinkBank;

  /// No description provided for @fundRelinkBank.
  ///
  /// In vi, this message translates to:
  /// **'Đổi tài khoản ngân hàng'**
  String get fundRelinkBank;

  /// No description provided for @fundPendingHint.
  ///
  /// In vi, this message translates to:
  /// **'Chạm để xem và duyệt trong Trung tâm phê duyệt'**
  String get fundPendingHint;

  /// No description provided for @fundUnmatchedCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} khoản tiền về chưa rõ người nộp'**
  String fundUnmatchedCount(int count);

  /// No description provided for @fundUnmatchedHint.
  ///
  /// In vi, this message translates to:
  /// **'Gán cho thành viên hoặc đánh dấu không thuộc quỹ'**
  String get fundUnmatchedHint;

  /// No description provided for @fundMyDebt.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang nợ quỹ'**
  String get fundMyDebt;

  /// No description provided for @fundMyDebtSub.
  ///
  /// In vi, this message translates to:
  /// **'{count} khoản chưa trả · chạm để xem'**
  String fundMyDebtSub(int count);

  /// No description provided for @fundMyCredit.
  ///
  /// In vi, this message translates to:
  /// **'Tiền trả trước của bạn'**
  String get fundMyCredit;

  /// No description provided for @fundMyCreditSub.
  ///
  /// In vi, this message translates to:
  /// **'Tự trừ vào khoản phải đóng tiếp theo'**
  String get fundMyCreditSub;

  /// No description provided for @fundCreditLine.
  ///
  /// In vi, this message translates to:
  /// **'Tiền trả trước: {amount}'**
  String fundCreditLine(String amount);

  /// No description provided for @fundNoDebtors.
  ///
  /// In vi, this message translates to:
  /// **'Không ai nợ quỹ. Tuyệt vời!'**
  String get fundNoDebtors;

  /// No description provided for @fundMoreDebtors.
  ///
  /// In vi, this message translates to:
  /// **'Và {count} thành viên khác'**
  String fundMoreDebtors(int count);

  /// No description provided for @fundDebtSub.
  ///
  /// In vi, this message translates to:
  /// **'{count} khoản · hạn sớm nhất {date}'**
  String fundDebtSub(int count, String date);

  /// No description provided for @fundGraceChip.
  ///
  /// In vi, this message translates to:
  /// **'Ân hạn'**
  String get fundGraceChip;

  /// No description provided for @fundGraceUntilShort.
  ///
  /// In vi, this message translates to:
  /// **'Ân hạn tới {date}'**
  String fundGraceUntilShort(String date);

  /// No description provided for @fundRemindSent.
  ///
  /// In vi, this message translates to:
  /// **'Đã nhắc {sent} thành viên · bỏ qua {skipped}'**
  String fundRemindSent(int sent, int skipped);

  /// No description provided for @fundLedgerEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có giao dịch nào'**
  String get fundLedgerEmpty;

  /// No description provided for @fundLedgerEmptyBody.
  ///
  /// In vi, this message translates to:
  /// **'Khoản nạp, khoản chi và tất toán buổi sẽ hiện ở đây.'**
  String get fundLedgerEmptyBody;

  /// No description provided for @fundBankNoteBody.
  ///
  /// In vi, this message translates to:
  /// **'. SmashClub chỉ ghi sổ và đối soát biến động, không giữ tiền hộ. Mọi khoản chi đều có phiếu được duyệt và biên lai.'**
  String get fundBankNoteBody;

  /// No description provided for @fundPolicyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Quy chế quỹ'**
  String get fundPolicyTitle;

  /// No description provided for @fundPolicyEditHint.
  ///
  /// In vi, this message translates to:
  /// **'Chạm vào một dòng để sửa. Lưu cần xác thực lại.'**
  String get fundPolicyEditHint;

  /// No description provided for @fundPolicyViewHint.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ tháng, ngưỡng duyệt 2 cấp, hạn chế khi nợ'**
  String get fundPolicyViewHint;

  /// No description provided for @fundPolicyMonthlyDues.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ tháng mỗi người'**
  String get fundPolicyMonthlyDues;

  /// No description provided for @fundPolicyDueDay.
  ///
  /// In vi, this message translates to:
  /// **'Hạn đóng (ngày trong tháng)'**
  String get fundPolicyDueDay;

  /// No description provided for @fundPolicyDualThreshold.
  ///
  /// In vi, this message translates to:
  /// **'Ngưỡng cần 2 người duyệt'**
  String get fundPolicyDualThreshold;

  /// No description provided for @fundPolicyGraceDays.
  ///
  /// In vi, this message translates to:
  /// **'Số ngày ân hạn'**
  String get fundPolicyGraceDays;

  /// No description provided for @fundPolicyRestrictOver.
  ///
  /// In vi, this message translates to:
  /// **'Hạn chế quyền khi nợ trên'**
  String get fundPolicyRestrictOver;

  /// No description provided for @fundPolicyRestrictMonths.
  ///
  /// In vi, this message translates to:
  /// **'Hạn chế khi quá hạn (tháng)'**
  String get fundPolicyRestrictMonths;

  /// No description provided for @fundPolicyPendingTtl.
  ///
  /// In vi, this message translates to:
  /// **'Phiếu chờ duyệt tự huỷ sau (ngày)'**
  String get fundPolicyPendingTtl;

  /// No description provided for @fundPolicyCancelFree.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ buổi miễn phí trước (giờ)'**
  String get fundPolicyCancelFree;

  /// No description provided for @fundPolicyNoSelfApprove.
  ///
  /// In vi, this message translates to:
  /// **'Người tạo không được tự duyệt'**
  String get fundPolicyNoSelfApprove;

  /// No description provided for @fundPolicySave.
  ///
  /// In vi, this message translates to:
  /// **'Lưu quy chế'**
  String get fundPolicySave;

  /// No description provided for @fundPolicySaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu quy chế quỹ'**
  String get fundPolicySaved;

  /// No description provided for @fundHoldsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Khoản đang tạm giữ'**
  String get fundHoldsTitle;

  /// No description provided for @fundHoldsSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Tiền vẫn ở tài khoản CLB, chỉ chưa được dùng cho việc khác.'**
  String get fundHoldsSubtitle;

  /// No description provided for @fundHoldsEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Không có khoản tạm giữ'**
  String get fundHoldsEmpty;

  /// No description provided for @fundHoldsEmptyBody.
  ///
  /// In vi, this message translates to:
  /// **'Toàn bộ số dư đang khả dụng.'**
  String get fundHoldsEmptyBody;

  /// No description provided for @fundMyChargesTitle.
  ///
  /// In vi, this message translates to:
  /// **'Khoản bạn cần đóng'**
  String get fundMyChargesTitle;

  /// No description provided for @fundNoDebt.
  ///
  /// In vi, this message translates to:
  /// **'Bạn không nợ khoản nào'**
  String get fundNoDebt;

  /// No description provided for @fundNoDebtBody.
  ///
  /// In vi, this message translates to:
  /// **'Các khoản quỹ tháng và phí buổi mới sẽ hiện ở đây.'**
  String get fundNoDebtBody;

  /// No description provided for @fundPayNow.
  ///
  /// In vi, this message translates to:
  /// **'Trả qua VietQR · {amount}'**
  String fundPayNow(String amount);

  /// No description provided for @fundChargeDue.
  ///
  /// In vi, this message translates to:
  /// **'Hạn {date}'**
  String fundChargeDue(String date);

  /// No description provided for @fundGraceUntil.
  ///
  /// In vi, this message translates to:
  /// **'Đang ân hạn tới {time} {date} · {name} bảo lãnh'**
  String fundGraceUntil(String time, String date, String name);

  /// No description provided for @fundLinkBankTitle.
  ///
  /// In vi, this message translates to:
  /// **'Liên kết tài khoản CLB'**
  String get fundLinkBankTitle;

  /// No description provided for @fundLinkBankSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản ngân hàng thật đứng tên CLB. App chỉ đọc biến động để ghi sổ.'**
  String get fundLinkBankSubtitle;

  /// No description provided for @fundLinkBankNoHint.
  ///
  /// In vi, this message translates to:
  /// **'Ví dụ 108822468012'**
  String get fundLinkBankNoHint;

  /// No description provided for @fundLinkBankHolderHint.
  ///
  /// In vi, this message translates to:
  /// **'đúng như trên ngân hàng'**
  String get fundLinkBankHolderHint;

  /// No description provided for @fundLinkBankPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Tiền tố nội dung chuyển khoản'**
  String get fundLinkBankPrefix;

  /// No description provided for @fundLinkBankNote.
  ///
  /// In vi, this message translates to:
  /// **'Sau khi lưu, bạn nhận một mã bí mật để cài webhook biến động số dư. Mã chỉ hiện một lần.'**
  String get fundLinkBankNote;

  /// No description provided for @fundLinkBankSave.
  ///
  /// In vi, this message translates to:
  /// **'Lưu và liên kết'**
  String get fundLinkBankSave;

  /// No description provided for @fundLinkBankStepUp.
  ///
  /// In vi, this message translates to:
  /// **'Đổi tài khoản nhận tiền của quỹ cần xác thực lại.'**
  String get fundLinkBankStepUp;

  /// No description provided for @fundLinkBankDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã liên kết {bank}'**
  String fundLinkBankDone(String bank);

  /// No description provided for @fundWebhookTitle.
  ///
  /// In vi, this message translates to:
  /// **'Mã bí mật webhook'**
  String get fundWebhookTitle;

  /// No description provided for @fundWebhookSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ hiện một lần. Chép vào cấu hình biến động số dư (Casso, SePay…) rồi lưu lại an toàn.'**
  String get fundWebhookSubtitle;

  /// No description provided for @fundWebhookUrl.
  ///
  /// In vi, this message translates to:
  /// **'Địa chỉ webhook'**
  String get fundWebhookUrl;

  /// No description provided for @fundWebhookSecret.
  ///
  /// In vi, this message translates to:
  /// **'Mã bí mật'**
  String get fundWebhookSecret;

  /// No description provided for @fundWebhookSaved.
  ///
  /// In vi, this message translates to:
  /// **'Tôi đã lưu mã'**
  String get fundWebhookSaved;

  /// No description provided for @fundOpeningTitle.
  ///
  /// In vi, this message translates to:
  /// **'Ghi số dư đầu kỳ'**
  String get fundOpeningTitle;

  /// No description provided for @fundOpeningSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền đang có trong tài khoản CLB khi bắt đầu dùng app. Chỉ ghi một lần.'**
  String get fundOpeningSubtitle;

  /// No description provided for @fundOpeningSave.
  ///
  /// In vi, this message translates to:
  /// **'Ghi số dư đầu kỳ'**
  String get fundOpeningSave;

  /// No description provided for @fundOpeningDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi số dư đầu kỳ {amount}'**
  String fundOpeningDone(String amount);

  /// No description provided for @fundUnmatchedTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tiền về chưa khớp'**
  String get fundUnmatchedTitle;

  /// No description provided for @fundUnmatchedSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Biến động không có mã nạp hợp lệ. Gán đúng người hoặc đánh dấu không thuộc quỹ.'**
  String get fundUnmatchedSubtitle;

  /// No description provided for @fundUnmatchedEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Đã khớp hết'**
  String get fundUnmatchedEmpty;

  /// No description provided for @fundUnmatchedEmptyBody.
  ///
  /// In vi, this message translates to:
  /// **'Không còn khoản tiền nào chờ đối soát.'**
  String get fundUnmatchedEmptyBody;

  /// No description provided for @fundUnmatchedNoContent.
  ///
  /// In vi, this message translates to:
  /// **'(không có nội dung)'**
  String get fundUnmatchedNoContent;

  /// No description provided for @fundAssign.
  ///
  /// In vi, this message translates to:
  /// **'Gán người'**
  String get fundAssign;

  /// No description provided for @fundAssignTitle.
  ///
  /// In vi, this message translates to:
  /// **'Gán khoản {amount}'**
  String fundAssignTitle(String amount);

  /// No description provided for @fundAssignNote.
  ///
  /// In vi, this message translates to:
  /// **'Gán thủ công · {content}'**
  String fundAssignNote(String content);

  /// No description provided for @fundAssignedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã gán khoản {amount} và ghi sổ'**
  String fundAssignedToast(String amount);

  /// No description provided for @fundAssignSuggested.
  ///
  /// In vi, this message translates to:
  /// **'Có mã nạp {amount} · {content}'**
  String fundAssignSuggested(String amount, String content);

  /// No description provided for @fundAssignMatch.
  ///
  /// In vi, this message translates to:
  /// **'Gợi ý'**
  String get fundAssignMatch;

  /// No description provided for @fundAssignIncomeOther.
  ///
  /// In vi, this message translates to:
  /// **'Thu khác của CLB'**
  String get fundAssignIncomeOther;

  /// No description provided for @fundAssignIncomeOtherSub.
  ///
  /// In vi, this message translates to:
  /// **'Tài trợ, tiền bán đồ… không thuộc thành viên nào'**
  String get fundAssignIncomeOtherSub;

  /// No description provided for @fundIgnore.
  ///
  /// In vi, this message translates to:
  /// **'Không thuộc quỹ'**
  String get fundIgnore;

  /// No description provided for @fundIgnoreTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đánh dấu không thuộc quỹ'**
  String get fundIgnoreTitle;

  /// No description provided for @fundIgnoreHint.
  ///
  /// In vi, this message translates to:
  /// **'Ví dụ: tiền cá nhân chuyển nhầm vào tài khoản CLB'**
  String get fundIgnoreHint;

  /// No description provided for @fundIgnoredToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã đánh dấu khoản không thuộc quỹ'**
  String get fundIgnoredToast;

  /// No description provided for @fundWaiveTitle.
  ///
  /// In vi, this message translates to:
  /// **'Miễn / giảm khoản'**
  String get fundWaiveTitle;

  /// No description provided for @fundWaiveAmount.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền miễn'**
  String get fundWaiveAmount;

  /// No description provided for @fundWaiveOutstanding.
  ///
  /// In vi, this message translates to:
  /// **'còn nợ {amount}'**
  String fundWaiveOutstanding(String amount);

  /// No description provided for @fundWaiveFull.
  ///
  /// In vi, this message translates to:
  /// **'Miễn toàn bộ'**
  String get fundWaiveFull;

  /// No description provided for @fundWaiveHalf.
  ///
  /// In vi, this message translates to:
  /// **'Giảm một nửa'**
  String get fundWaiveHalf;

  /// No description provided for @fundWaiveHint.
  ///
  /// In vi, this message translates to:
  /// **'Ví dụ: chấn thương, nghỉ cả tháng'**
  String get fundWaiveHint;

  /// No description provided for @fundWaiveConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận miễn giảm'**
  String get fundWaiveConfirm;

  /// No description provided for @fundWaived.
  ///
  /// In vi, this message translates to:
  /// **'Đã miễn giảm {title}'**
  String fundWaived(String title);

  /// No description provided for @fundMarkPaid.
  ///
  /// In vi, this message translates to:
  /// **'Ghi đã chi'**
  String get fundMarkPaid;

  /// No description provided for @fundMarkPaidTitle.
  ///
  /// In vi, this message translates to:
  /// **'Ghi nhận đã chi'**
  String get fundMarkPaidTitle;

  /// No description provided for @fundMarkPaidTo.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển {amount} từ tài khoản CLB cho {name} · {bank}, rồi đính kèm biên lai.'**
  String fundMarkPaidTo(String amount, String name, String bank);

  /// No description provided for @fundMarkPaidReimburse.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn ứng cho {name} từ tài khoản CLB, rồi đính kèm biên lai.'**
  String fundMarkPaidReimburse(String name);

  /// No description provided for @fundMarkPaidNote.
  ///
  /// In vi, this message translates to:
  /// **'Bạn tự chuyển khoản bằng app ngân hàng. App chỉ ghi sổ khoản chi này.'**
  String get fundMarkPaidNote;

  /// No description provided for @fundMarkPaidConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận đã chi'**
  String get fundMarkPaidConfirm;

  /// No description provided for @fundMarkPaidDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi chi #{code} kèm biên lai'**
  String fundMarkPaidDone(String code);

  /// No description provided for @fundReceiptAttached.
  ///
  /// In vi, this message translates to:
  /// **'Đã đính kèm biên lai'**
  String get fundReceiptAttached;

  /// No description provided for @fundTxMatched.
  ///
  /// In vi, this message translates to:
  /// **'Đã khớp'**
  String get fundTxMatched;

  /// No description provided for @fundTxReversed.
  ///
  /// In vi, this message translates to:
  /// **'Đã đảo'**
  String get fundTxReversed;

  /// No description provided for @fundTxHasReceipt.
  ///
  /// In vi, this message translates to:
  /// **'Có biên lai'**
  String get fundTxHasReceipt;

  /// No description provided for @fundTxMember.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên'**
  String get fundTxMember;

  /// No description provided for @fundTxNoReceipt.
  ///
  /// In vi, this message translates to:
  /// **'Không có'**
  String get fundTxNoReceipt;

  /// No description provided for @fundTxReceiptCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} ảnh'**
  String fundTxReceiptCount(int count);

  /// No description provided for @fundTxPostings.
  ///
  /// In vi, this message translates to:
  /// **'BÚT TOÁN'**
  String get fundTxPostings;

  /// No description provided for @fundTxReverse.
  ///
  /// In vi, this message translates to:
  /// **'Đảo bút toán'**
  String get fundTxReverse;

  /// No description provided for @fundTxReverseTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đảo bút toán này?'**
  String get fundTxReverseTitle;

  /// No description provided for @fundTxReverseBody.
  ///
  /// In vi, this message translates to:
  /// **'Sổ không sửa hay xoá. Đảo sẽ ghi một bút toán ngược lại và giữ lịch sử.'**
  String get fundTxReverseBody;

  /// No description provided for @fundTxReverseHint.
  ///
  /// In vi, this message translates to:
  /// **'Ví dụ: ghi nhầm người nộp'**
  String get fundTxReverseHint;

  /// No description provided for @fundTxReversedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã đảo bút toán'**
  String get fundTxReversedToast;

  /// No description provided for @fundTopupAllDebts.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả {count} khoản'**
  String fundTopupAllDebts(int count);

  /// No description provided for @fundTopupPrepayDues.
  ///
  /// In vi, this message translates to:
  /// **'Trả trước quỹ tháng'**
  String get fundTopupPrepayDues;

  /// No description provided for @fundTopupRange.
  ///
  /// In vi, this message translates to:
  /// **'Từ {min} đến {max}'**
  String fundTopupRange(String min, String max);

  /// No description provided for @fundTopupDebtTotal.
  ///
  /// In vi, this message translates to:
  /// **'Đang nợ {amount}'**
  String fundTopupDebtTotal(String amount);

  /// No description provided for @fundTopupCreate.
  ///
  /// In vi, this message translates to:
  /// **'Tạo mã QR · {amount}'**
  String fundTopupCreate(String amount);

  /// No description provided for @fundTopupNewCode.
  ///
  /// In vi, this message translates to:
  /// **'Tạo mã mới'**
  String get fundTopupNewCode;

  /// No description provided for @fundTopupCancel.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ mã nạp'**
  String get fundTopupCancel;

  /// No description provided for @fundTopupCancelled.
  ///
  /// In vi, this message translates to:
  /// **'Đã huỷ mã nạp'**
  String get fundTopupCancelled;

  /// No description provided for @fundTopupExpired.
  ///
  /// In vi, this message translates to:
  /// **'Mã đã hết hạn. Tạo mã mới để nạp.'**
  String get fundTopupExpired;

  /// No description provided for @fundTopupExpiredChip.
  ///
  /// In vi, this message translates to:
  /// **'Hết hạn'**
  String get fundTopupExpiredChip;

  /// No description provided for @fundTopupPickTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chọn khoản rồi tạo mã QR'**
  String get fundTopupPickTitle;

  /// No description provided for @fundTopupPickBody.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi mã chỉ dùng cho một lần nạp và hết hạn sau 15 phút.'**
  String get fundTopupPickBody;

  /// No description provided for @fundTopupNoQr.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tạo được ảnh QR. Chuyển khoản theo thông tin bên dưới, nhớ ghi đúng nội dung.'**
  String get fundTopupNoQr;

  /// No description provided for @fundTopupMismatchTitle.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền nhận được chưa khớp'**
  String get fundTopupMismatchTitle;

  /// No description provided for @fundTopupMismatchBody.
  ///
  /// In vi, this message translates to:
  /// **'Ngân hàng báo có {paid}, khác số tiền {amount} của mã này. Thủ quỹ sẽ đối soát và báo lại bạn.'**
  String fundTopupMismatchBody(String paid, String amount);

  /// No description provided for @fundExpensePayeeRequired.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tên, ngân hàng và số tài khoản người nhận'**
  String get fundExpensePayeeRequired;

  /// No description provided for @fundExpensePayeeName.
  ///
  /// In vi, this message translates to:
  /// **'Tên người nhận'**
  String get fundExpensePayeeName;

  /// No description provided for @fundExpensePayeeNameHint.
  ///
  /// In vi, this message translates to:
  /// **'Ví dụ VNB Sports Q7'**
  String get fundExpensePayeeNameHint;

  /// No description provided for @fundExpenseReimburseNote.
  ///
  /// In vi, this message translates to:
  /// **'Thủ quỹ chuyển hoàn ứng cho bạn sau khi phiếu được duyệt'**
  String get fundExpenseReimburseNote;

  /// No description provided for @fundExpenseDraftSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu nháp #{code}'**
  String fundExpenseDraftSaved(String code);

  /// No description provided for @fundExpenseSentTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi #{code}'**
  String fundExpenseSentTitle(String code);

  /// No description provided for @fundExpenseSentSub.
  ///
  /// In vi, this message translates to:
  /// **'{amount} · cần {count} người duyệt'**
  String fundExpenseSentSub(String amount, int count);

  /// No description provided for @fundExpenseFlowUnknown.
  ///
  /// In vi, this message translates to:
  /// **'Người duyệt sẽ được báo qua thông báo.'**
  String get fundExpenseFlowUnknown;

  /// No description provided for @fundExpenseOpenApprovals.
  ///
  /// In vi, this message translates to:
  /// **'Xem trung tâm phê duyệt'**
  String get fundExpenseOpenApprovals;

  /// No description provided for @fundExpenseCancel.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ phiếu'**
  String get fundExpenseCancel;

  /// No description provided for @fundExpenseCancelledToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã huỷ #{code}'**
  String fundExpenseCancelledToast(String code);

  /// No description provided for @fundExpenseSubmit.
  ///
  /// In vi, this message translates to:
  /// **'Gửi duyệt'**
  String get fundExpenseSubmit;

  /// No description provided for @fundExpenseSubmitted.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi #{code} để duyệt'**
  String fundExpenseSubmitted(String code);

  /// No description provided for @fundExpenseCopy.
  ///
  /// In vi, this message translates to:
  /// **'Sao chép thành nháp mới'**
  String get fundExpenseCopy;

  /// No description provided for @fundExpenseCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã tạo nháp #{code} · sửa rồi gửi lại'**
  String fundExpenseCopied(String code);

  /// No description provided for @fundApprovedStep.
  ///
  /// In vi, this message translates to:
  /// **'Đã duyệt #{code} · bước {done}/{total}'**
  String fundApprovedStep(String code, int done, int total);

  /// No description provided for @fundApproveNotYours.
  ///
  /// In vi, this message translates to:
  /// **'Bạn không phải người duyệt của phiếu này.'**
  String get fundApproveNotYours;

  /// No description provided for @fundApprovedEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có phiếu nào chờ chi'**
  String get fundApprovedEmpty;

  /// No description provided for @fundHistoryEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có lịch sử phiếu chi'**
  String get fundHistoryEmpty;

  /// No description provided for @fundListEmptyBody.
  ///
  /// In vi, this message translates to:
  /// **'Phiếu chi của CLB hiện ở đây, công khai cho mọi thành viên.'**
  String get fundListEmptyBody;

  /// No description provided for @fundTabHistory.
  ///
  /// In vi, this message translates to:
  /// **'Lịch sử'**
  String get fundTabHistory;

  /// No description provided for @fundOtherPending.
  ///
  /// In vi, this message translates to:
  /// **'{count} PHIẾU KHÁC ĐANG CHỜ'**
  String fundOtherPending(int count);

  /// No description provided for @fundStepApproved.
  ///
  /// In vi, this message translates to:
  /// **'Bước {step}/{total} · đã duyệt {when}'**
  String fundStepApproved(int step, int total, String when);

  /// No description provided for @fundStepWaiting.
  ///
  /// In vi, this message translates to:
  /// **'Bước {step}/{total} · chờ duyệt'**
  String fundStepWaiting(int step, int total);

  /// No description provided for @fundReimburseTo.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn ứng cho {name}'**
  String fundReimburseTo(String name);

  /// No description provided for @fundNoInvoice.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có hoá đơn'**
  String get fundNoInvoice;

  /// No description provided for @fundInvoiceCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} ảnh hoá đơn'**
  String fundInvoiceCount(int count);

  /// No description provided for @fundShortfall.
  ///
  /// In vi, this message translates to:
  /// **'Thiếu {amount} so với khả dụng · chỉ chi được khi quỹ đủ tiền'**
  String fundShortfall(String amount);

  /// No description provided for @fundPaidAt.
  ///
  /// In vi, this message translates to:
  /// **'Chi lúc {when}'**
  String fundPaidAt(String when);

  /// No description provided for @fundDetailStale.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tải được chi tiết mới nhất.'**
  String get fundDetailStale;

  /// No description provided for @fundGraceTitle.
  ///
  /// In vi, this message translates to:
  /// **'Gia hạn nợ {days} ngày'**
  String fundGraceTitle(int days);

  /// No description provided for @fundGraceChipDays.
  ///
  /// In vi, this message translates to:
  /// **'ÂN HẠN {days} NGÀY'**
  String fundGraceChipDays(int days);

  /// No description provided for @fundGraceRemainingFull.
  ///
  /// In vi, this message translates to:
  /// **'còn {days} ngày'**
  String fundGraceRemainingFull(int days);

  /// No description provided for @fundGraceActing.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang thao tác'**
  String get fundGraceActing;

  /// No description provided for @fundGraceStepUp.
  ///
  /// In vi, this message translates to:
  /// **'Bảo lãnh {amount} cho {name} cần xác thực lại.'**
  String fundGraceStepUp(String amount, String name);

  /// No description provided for @fundGraceCancel.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ ân hạn'**
  String get fundGraceCancel;

  /// No description provided for @fundGraceCancelled.
  ///
  /// In vi, this message translates to:
  /// **'Đã huỷ ân hạn của {name}'**
  String fundGraceCancelled(String name);

  /// No description provided for @fundGraceNoDebtBody.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên này không còn khoản nợ nào.'**
  String get fundGraceNoDebtBody;

  /// No description provided for @fundGraceNoPermission.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ Chủ nhiệm và Thủ quỹ xem được công nợ của thành viên.'**
  String get fundGraceNoPermission;

  /// No description provided for @fundSettleTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tất toán buổi'**
  String get fundSettleTitle;

  /// No description provided for @fundSettle.
  ///
  /// In vi, this message translates to:
  /// **'Tất toán'**
  String get fundSettle;

  /// No description provided for @fundSettleBody.
  ///
  /// In vi, this message translates to:
  /// **'Chia chi phí cho người tham gia, ghi khoản phải thu và trừ tiền trả trước nếu có. Không hoàn tác được, chỉ đảo bút toán.'**
  String get fundSettleBody;

  /// No description provided for @fundSettled.
  ///
  /// In vi, this message translates to:
  /// **'Đã tất toán'**
  String get fundSettled;

  /// No description provided for @fundSettledBody.
  ///
  /// In vi, this message translates to:
  /// **'Chi phí buổi đã ghi vào sổ quỹ. Khoản của từng người hiện trong tab Quỹ.'**
  String get fundSettledBody;

  /// No description provided for @fundSettlePerHead.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi người ({count} người)'**
  String fundSettlePerHead(int count);

  /// No description provided for @fundSettleConfirmTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tất toán buổi này?'**
  String get fundSettleConfirmTitle;

  /// No description provided for @fundSettleConfirmBody.
  ///
  /// In vi, this message translates to:
  /// **'Số liệu theo danh sách check-in hiện tại.'**
  String get fundSettleConfirmBody;

  /// No description provided for @fundSettleConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận tất toán'**
  String get fundSettleConfirm;

  /// No description provided for @fundSettleStepUp.
  ///
  /// In vi, this message translates to:
  /// **'Tất toán ghi tiền vào sổ quỹ nên cần xác thực lại.'**
  String get fundSettleStepUp;

  /// No description provided for @fundSettleDoneTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đã tất toán buổi'**
  String get fundSettleDoneTitle;

  /// No description provided for @fundSettleDoneBody.
  ///
  /// In vi, this message translates to:
  /// **'{count} người · {amount}/người'**
  String fundSettleDoneBody(int count, String amount);

  /// No description provided for @fundSettleCollected.
  ///
  /// In vi, this message translates to:
  /// **'Thu từ thành viên'**
  String get fundSettleCollected;

  /// No description provided for @fundSettleCharges.
  ///
  /// In vi, this message translates to:
  /// **'Khoản phải thu đã tạo'**
  String get fundSettleCharges;

  /// No description provided for @fundSettlePaidFromCredit.
  ///
  /// In vi, this message translates to:
  /// **'Trả bằng tiền trả trước'**
  String get fundSettlePaidFromCredit;

  /// No description provided for @loginEmailLabel.
  ///
  /// In vi, this message translates to:
  /// **'EMAIL'**
  String get loginEmailLabel;

  /// No description provided for @loginEmailSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Địa chỉ email'**
  String get loginEmailSemantics;

  /// No description provided for @loginEmailHint.
  ///
  /// In vi, this message translates to:
  /// **'ten@gmail.com'**
  String get loginEmailHint;

  /// No description provided for @loginEmailHelper.
  ///
  /// In vi, this message translates to:
  /// **'Mã 6 số sẽ gửi tới email này, không cần nhập mật khẩu'**
  String get loginEmailHelper;

  /// No description provided for @loginEmailInvalid.
  ///
  /// In vi, this message translates to:
  /// **'Email chưa đúng. Kiểm tra lại, ví dụ ten@gmail.com.'**
  String get loginEmailInvalid;

  /// No description provided for @loginGetEmailCode.
  ///
  /// In vi, this message translates to:
  /// **'Nhận mã qua email'**
  String get loginGetEmailCode;

  /// No description provided for @loginGmailHint.
  ///
  /// In vi, this message translates to:
  /// **'Dùng Gmail? Vào nhanh hơn, không cần chờ mã:'**
  String get loginGmailHint;

  /// No description provided for @loginUsePhone.
  ///
  /// In vi, this message translates to:
  /// **'Dùng số điện thoại'**
  String get loginUsePhone;

  /// No description provided for @loginUseEmail.
  ///
  /// In vi, this message translates to:
  /// **'Dùng email'**
  String get loginUseEmail;

  /// No description provided for @loginRetryIn.
  ///
  /// In vi, this message translates to:
  /// **'Thử lại sau {time}'**
  String loginRetryIn(String time);

  /// No description provided for @authErrEmailDisposable.
  ///
  /// In vi, this message translates to:
  /// **'Không dùng được email tạm thời. Hãy dùng email bạn dùng hằng ngày.'**
  String get authErrEmailDisposable;

  /// No description provided for @authErrEmailLocked.
  ///
  /// In vi, this message translates to:
  /// **'Email này đang tạm khoá vì nhập sai mã nhiều lần. Thử lại sau {time}.'**
  String authErrEmailLocked(String time);

  /// No description provided for @authErrEmailLockedNoTime.
  ///
  /// In vi, this message translates to:
  /// **'Email này đang tạm khoá vì nhập sai mã nhiều lần. Thử lại sau 30 phút.'**
  String get authErrEmailLockedNoTime;

  /// No description provided for @authErrEmailUndeliverable.
  ///
  /// In vi, this message translates to:
  /// **'Không gửi được thư tới email này. Kiểm tra lại địa chỉ hoặc đăng nhập bằng Google / Facebook.'**
  String get authErrEmailUndeliverable;

  /// No description provided for @authErrRateLimited.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã xin mã quá nhiều lần. Thử lại sau {time}.'**
  String authErrRateLimited(String time);

  /// No description provided for @authErrRateLimitedNoTime.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã xin mã quá nhiều lần. Thử lại sau ít phút.'**
  String get authErrRateLimitedNoTime;

  /// No description provided for @authErrResendTooSoon.
  ///
  /// In vi, this message translates to:
  /// **'Chờ {seconds} giây nữa rồi gửi lại mã.'**
  String authErrResendTooSoon(int seconds);

  /// No description provided for @authErrCaptchaRequired.
  ///
  /// In vi, this message translates to:
  /// **'Cần xác minh thêm bạn không phải máy. Bước này sắp có trên app, tạm thời hãy đăng nhập bằng Google hoặc Facebook.'**
  String get authErrCaptchaRequired;

  /// No description provided for @authErrAttestation.
  ///
  /// In vi, this message translates to:
  /// **'Không xác minh được ứng dụng. Cập nhật SmashClub từ cửa hàng chính thức rồi thử lại.'**
  String get authErrAttestation;

  /// No description provided for @authErrMethodDisabled.
  ///
  /// In vi, this message translates to:
  /// **'Cách đăng nhập này đang tạm tắt. Hãy dùng Google hoặc Facebook.'**
  String get authErrMethodDisabled;

  /// No description provided for @authErrStepUpChannel.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản chưa có email hay số điện thoại để nhận mã xác thực. Thêm phương thức đăng nhập rồi thử lại.'**
  String get authErrStepUpChannel;

  /// No description provided for @authErrLastIdentity.
  ///
  /// In vi, this message translates to:
  /// **'Không gỡ được cách đăng nhập cuối cùng. Thêm một cách khác trước rồi gỡ.'**
  String get authErrLastIdentity;

  /// No description provided for @authErrIdentityInUse.
  ///
  /// In vi, this message translates to:
  /// **'Cách đăng nhập này đã gắn với một tài khoản SmashClub khác. Đăng nhập tài khoản đó và gỡ trước.'**
  String get authErrIdentityInUse;

  /// No description provided for @otpEmailChip.
  ///
  /// In vi, this message translates to:
  /// **'Mã 6 số qua email'**
  String get otpEmailChip;

  /// No description provided for @otpChangeEmail.
  ///
  /// In vi, this message translates to:
  /// **'Đổi email'**
  String get otpChangeEmail;

  /// No description provided for @otpExpiresIn.
  ///
  /// In vi, this message translates to:
  /// **'Mã hết hạn sau '**
  String get otpExpiresIn;

  /// No description provided for @otpExpired.
  ///
  /// In vi, this message translates to:
  /// **'Mã đã hết hạn. Bấm Gửi lại để nhận mã mới.'**
  String get otpExpired;

  /// No description provided for @otpOpenMail.
  ///
  /// In vi, this message translates to:
  /// **'Mở hộp thư'**
  String get otpOpenMail;

  /// No description provided for @otpSpamHint.
  ///
  /// In vi, this message translates to:
  /// **'Chưa thấy thư? Kiểm tra mục Spam / Quảng cáo.'**
  String get otpSpamHint;

  /// No description provided for @otpResentEmail.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi lại mã qua email'**
  String get otpResentEmail;

  /// No description provided for @otpEmailQueued.
  ///
  /// In vi, this message translates to:
  /// **'Đang gửi thư…'**
  String get otpEmailQueued;

  /// No description provided for @otpEmailSent.
  ///
  /// In vi, this message translates to:
  /// **'Thư đã gửi, thường tới trong vài giây'**
  String get otpEmailSent;

  /// No description provided for @otpDeliveryFailedTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không gửi được email'**
  String get otpDeliveryFailedTitle;

  /// No description provided for @otpDeliveryFailedBody.
  ///
  /// In vi, this message translates to:
  /// **'Chưa gửi được mã tới {email}. Thử gửi lại sau ít phút, hoặc đăng nhập bằng Google / Facebook.'**
  String otpDeliveryFailedBody(String email);

  /// No description provided for @otpEmailSecurityBody.
  ///
  /// In vi, this message translates to:
  /// **'Mã có hiệu lực trong 5 phút. SmashClub không bao giờ hỏi mã này, kể cả Ban quản trị CLB.'**
  String get otpEmailSecurityBody;

  /// No description provided for @settingsSignInMethods.
  ///
  /// In vi, this message translates to:
  /// **'Phương thức đăng nhập'**
  String get settingsSignInMethods;

  /// No description provided for @settingsSignInMethodsSub.
  ///
  /// In vi, this message translates to:
  /// **'Email, Google, Facebook'**
  String get settingsSignInMethodsSub;

  /// No description provided for @signInMethodsKicker.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản'**
  String get signInMethodsKicker;

  /// No description provided for @signInMethodsInUse.
  ///
  /// In vi, this message translates to:
  /// **'Đang dùng'**
  String get signInMethodsInUse;

  /// No description provided for @signInMethodsAddSection.
  ///
  /// In vi, this message translates to:
  /// **'Thêm cách đăng nhập'**
  String get signInMethodsAddSection;

  /// No description provided for @signInMethodsLinkedOn.
  ///
  /// In vi, this message translates to:
  /// **'Liên kết {date}'**
  String signInMethodsLinkedOn(String date);

  /// No description provided for @signInMethodsRemove.
  ///
  /// In vi, this message translates to:
  /// **'Gỡ'**
  String get signInMethodsRemove;

  /// No description provided for @signInMethodsLink.
  ///
  /// In vi, this message translates to:
  /// **'Liên kết'**
  String get signInMethodsLink;

  /// No description provided for @signInMethodsHint.
  ///
  /// In vi, this message translates to:
  /// **'Giữ ít nhất 2 cách đăng nhập để không mất tài khoản khi đổi máy hoặc mất email.'**
  String get signInMethodsHint;

  /// No description provided for @signInMethodsLoadErrorTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được danh sách'**
  String get signInMethodsLoadErrorTitle;

  /// No description provided for @signInMethodsLoadErrorBody.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra kết nối mạng rồi thử lại.'**
  String get signInMethodsLoadErrorBody;

  /// No description provided for @signInMethodsEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có cách đăng nhập nào'**
  String get signInMethodsEmpty;

  /// No description provided for @signInMethodsSignedOutTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bạn chưa đăng nhập'**
  String get signInMethodsSignedOutTitle;

  /// No description provided for @signInMethodsSignedOutBody.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập để xem và thêm cách đăng nhập cho tài khoản.'**
  String get signInMethodsSignedOutBody;

  /// No description provided for @signInMethodsProviderEmail.
  ///
  /// In vi, this message translates to:
  /// **'Email'**
  String get signInMethodsProviderEmail;

  /// No description provided for @signInMethodsProviderPhone.
  ///
  /// In vi, this message translates to:
  /// **'Số điện thoại'**
  String get signInMethodsProviderPhone;

  /// No description provided for @signInMethodsLinkedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã liên kết {provider}'**
  String signInMethodsLinkedToast(String provider);

  /// No description provided for @signInMethodsUnlinkedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã gỡ {provider}'**
  String signInMethodsUnlinkedToast(String provider);

  /// No description provided for @signInMethodsUnlinkTitle.
  ///
  /// In vi, this message translates to:
  /// **'Gỡ {provider}?'**
  String signInMethodsUnlinkTitle(String provider);

  /// No description provided for @signInMethodsUnlinkBody.
  ///
  /// In vi, this message translates to:
  /// **'Bạn sẽ không đăng nhập bằng {provider} được nữa. Cần xác thực lại để gỡ.'**
  String signInMethodsUnlinkBody(String provider);

  /// No description provided for @signInMethodsUnlinkConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Gỡ liên kết'**
  String get signInMethodsUnlinkConfirm;

  /// No description provided for @signInMethodsUnlinkStepUp.
  ///
  /// In vi, this message translates to:
  /// **'Gỡ cách đăng nhập là thao tác nhạy cảm, nhập mã để xác nhận đúng là bạn.'**
  String get signInMethodsUnlinkStepUp;

  /// No description provided for @linkEmailTitle.
  ///
  /// In vi, this message translates to:
  /// **'Liên kết email'**
  String get linkEmailTitle;

  /// No description provided for @linkEmailSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Nhập email, mã 6 số sẽ gửi tới đó để xác nhận email là của bạn.'**
  String get linkEmailSubtitle;

  /// No description provided for @linkPhoneTitle.
  ///
  /// In vi, this message translates to:
  /// **'Liên kết số điện thoại'**
  String get linkPhoneTitle;

  /// No description provided for @linkPhoneSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Nhập số di động, mã 6 số sẽ gửi qua SMS.'**
  String get linkPhoneSubtitle;

  /// No description provided for @linkSendCode.
  ///
  /// In vi, this message translates to:
  /// **'Gửi mã'**
  String get linkSendCode;

  /// No description provided for @linkCodeSentTo.
  ///
  /// In vi, this message translates to:
  /// **'Nhập mã 6 số đã gửi tới {masked}'**
  String linkCodeSentTo(String masked);

  /// No description provided for @linkCodeLabel.
  ///
  /// In vi, this message translates to:
  /// **'MÃ XÁC THỰC'**
  String get linkCodeLabel;

  /// No description provided for @stepUpOtpSentToEmail.
  ///
  /// In vi, this message translates to:
  /// **'Mã đã gửi tới {email}'**
  String stepUpOtpSentToEmail(String email);

  /// No description provided for @stepUpAddMethod.
  ///
  /// In vi, this message translates to:
  /// **'Thêm phương thức đăng nhập'**
  String get stepUpAddMethod;

  /// No description provided for @signInMethodsGoLogin.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập'**
  String get signInMethodsGoLogin;

  /// No description provided for @bioKindFace.
  ///
  /// In vi, this message translates to:
  /// **'Face ID / khuôn mặt'**
  String get bioKindFace;

  /// No description provided for @bioKindFingerprint.
  ///
  /// In vi, this message translates to:
  /// **'vân tay'**
  String get bioKindFingerprint;

  /// No description provided for @bioKindGeneric.
  ///
  /// In vi, this message translates to:
  /// **'sinh trắc học'**
  String get bioKindGeneric;

  /// No description provided for @bioUnlockWith.
  ///
  /// In vi, this message translates to:
  /// **'Mở khoá bằng {method}'**
  String bioUnlockWith(String method);

  /// No description provided for @bioPromptReason.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận để mở khoá SmashClub'**
  String get bioPromptReason;

  /// No description provided for @bioPromptEnableReason.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận để bật mở khoá nhanh cho SmashClub'**
  String get bioPromptEnableReason;

  /// No description provided for @bioPromptTitle.
  ///
  /// In vi, this message translates to:
  /// **'Mở khoá SmashClub'**
  String get bioPromptTitle;

  /// No description provided for @bioLockKicker.
  ///
  /// In vi, this message translates to:
  /// **'PHIÊN ĐANG KHOÁ'**
  String get bioLockKicker;

  /// No description provided for @bioLockTitle.
  ///
  /// In vi, this message translates to:
  /// **'Mở khoá để tiếp tục'**
  String get bioLockTitle;

  /// No description provided for @bioLockBody.
  ///
  /// In vi, this message translates to:
  /// **'Phiên của {name} được khoá trên máy này. Mở khoá bằng {method} hoặc đăng nhập lại.'**
  String bioLockBody(String name, String method);

  /// No description provided for @bioLockBodyNoBio.
  ///
  /// In vi, this message translates to:
  /// **'Phiên của {name} được khoá trên máy này. Sinh trắc học hiện không dùng được, hãy đăng nhập bằng Email OTP.'**
  String bioLockBodyNoBio(String name);

  /// No description provided for @bioUseEmailOtp.
  ///
  /// In vi, this message translates to:
  /// **'Dùng Email OTP'**
  String get bioUseEmailOtp;

  /// No description provided for @bioOtherMethods.
  ///
  /// In vi, this message translates to:
  /// **'Cách đăng nhập khác'**
  String get bioOtherMethods;

  /// No description provided for @bioFailed.
  ///
  /// In vi, this message translates to:
  /// **'Chưa nhận ra. Thử lại hoặc dùng Email OTP.'**
  String get bioFailed;

  /// No description provided for @bioTempLockout.
  ///
  /// In vi, this message translates to:
  /// **'Thử sai quá nhiều lần. Đợi một lát rồi thử lại, hoặc dùng Email OTP.'**
  String get bioTempLockout;

  /// No description provided for @bioPermLockout.
  ///
  /// In vi, this message translates to:
  /// **'Sinh trắc học đang bị khoá trên máy. Mở khoá máy bằng mật mã để bật lại, tạm thời hãy dùng Email OTP.'**
  String get bioPermLockout;

  /// No description provided for @bioUnavailable.
  ///
  /// In vi, this message translates to:
  /// **'Sinh trắc học hiện không dùng được trên máy. Hãy đăng nhập bằng Email OTP.'**
  String get bioUnavailable;

  /// No description provided for @bioSessionExpired.
  ///
  /// In vi, this message translates to:
  /// **'Phiên đã hết hạn, đăng nhập lại'**
  String get bioSessionExpired;

  /// No description provided for @bioNetwork.
  ///
  /// In vi, this message translates to:
  /// **'Không kết nối được máy chủ. Kiểm tra mạng rồi thử lại.'**
  String get bioNetwork;

  /// No description provided for @bioError.
  ///
  /// In vi, this message translates to:
  /// **'Không mở được sinh trắc học. Thử lại hoặc dùng Email OTP.'**
  String get bioError;

  /// No description provided for @settingsSecurity.
  ///
  /// In vi, this message translates to:
  /// **'Bảo mật'**
  String get settingsSecurity;

  /// No description provided for @bioToggleSub.
  ///
  /// In vi, this message translates to:
  /// **'Mở app không cần nhập mã. Dữ liệu sinh trắc học không rời khỏi máy.'**
  String get bioToggleSub;

  /// No description provided for @bioUnsupported.
  ///
  /// In vi, this message translates to:
  /// **'Thiết bị này không hỗ trợ mở khoá bằng sinh trắc học.'**
  String get bioUnsupported;

  /// No description provided for @bioNotEnrolled.
  ///
  /// In vi, this message translates to:
  /// **'Chưa cài vân tay hay khuôn mặt. Vào Cài đặt của máy để thêm, rồi quay lại đây.'**
  String get bioNotEnrolled;

  /// No description provided for @bioWeakOnly.
  ///
  /// In vi, this message translates to:
  /// **'Cảm biến của máy chưa đủ an toàn để mở khoá phiên (cần sinh trắc học loại mạnh).'**
  String get bioWeakOnly;

  /// No description provided for @bioEnabledToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã bật mở khoá bằng {method}'**
  String bioEnabledToast(String method);

  /// No description provided for @bioDisabledToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã tắt mở khoá bằng {method}'**
  String bioDisabledToast(String method);

  /// No description provided for @bioEnableFailed.
  ///
  /// In vi, this message translates to:
  /// **'Chưa bật được mở khoá nhanh. Thử lại sau.'**
  String get bioEnableFailed;

  /// No description provided for @registerTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tạo tài khoản'**
  String get registerTitle;

  /// No description provided for @registerSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận email, đặt mật khẩu là vào sân.'**
  String get registerSubtitle;

  /// No description provided for @registerHeroTagline.
  ///
  /// In vi, this message translates to:
  /// **'Tham gia cộng đồng cầu lông quanh bạn'**
  String get registerHeroTagline;

  /// No description provided for @registerChip.
  ///
  /// In vi, this message translates to:
  /// **'TÀI KHOẢN MỚI'**
  String get registerChip;

  /// No description provided for @registerStepVerify.
  ///
  /// In vi, this message translates to:
  /// **'Email'**
  String get registerStepVerify;

  /// No description provided for @registerStepProfile.
  ///
  /// In vi, this message translates to:
  /// **'Hồ sơ'**
  String get registerStepProfile;

  /// No description provided for @registerStepPassword.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu'**
  String get registerStepPassword;

  /// No description provided for @registerStepsSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Bước {step} trên {total}: {label}'**
  String registerStepsSemantics(int step, int total, String label);

  /// No description provided for @registerSubmit.
  ///
  /// In vi, this message translates to:
  /// **'Tạo tài khoản'**
  String get registerSubmit;

  /// No description provided for @registerAgreePrefix.
  ///
  /// In vi, this message translates to:
  /// **'Tôi đồng ý với '**
  String get registerAgreePrefix;

  /// No description provided for @registerAgreeRequired.
  ///
  /// In vi, this message translates to:
  /// **'Hãy đồng ý Điều khoản sử dụng và Chính sách quyền riêng tư để tạo tài khoản.'**
  String get registerAgreeRequired;

  /// No description provided for @registerHaveAccount.
  ///
  /// In vi, this message translates to:
  /// **'Đã có tài khoản?'**
  String get registerHaveAccount;

  /// No description provided for @registerGoLogin.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập'**
  String get registerGoLogin;

  /// No description provided for @registerWith.
  ///
  /// In vi, this message translates to:
  /// **'Đăng ký với {provider}'**
  String registerWith(String provider);

  /// No description provided for @loginNoAccount.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có tài khoản?'**
  String get loginNoAccount;

  /// No description provided for @loginGoRegister.
  ///
  /// In vi, this message translates to:
  /// **'Tạo tài khoản'**
  String get loginGoRegister;

  /// No description provided for @splashCreateAccount.
  ///
  /// In vi, this message translates to:
  /// **'Tạo tài khoản'**
  String get splashCreateAccount;

  /// No description provided for @splashHaveAccount.
  ///
  /// In vi, this message translates to:
  /// **'Tôi đã có tài khoản'**
  String get splashHaveAccount;

  /// No description provided for @splashOrContinue.
  ///
  /// In vi, this message translates to:
  /// **'hoặc tiếp tục với'**
  String get splashOrContinue;

  /// No description provided for @otpRegisterKicker.
  ///
  /// In vi, this message translates to:
  /// **'Bước 1/3 · Tạo tài khoản'**
  String get otpRegisterKicker;

  /// No description provided for @otpRegisterTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận email'**
  String get otpRegisterTitle;

  /// No description provided for @authExistingAccountSignedIn.
  ///
  /// In vi, this message translates to:
  /// **'Email này đã có tài khoản, bạn đã được đăng nhập.'**
  String get authExistingAccountSignedIn;

  /// No description provided for @authNewAccountCreated.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có tài khoản với email này, SmashClub đã tạo mới cho bạn.'**
  String get authNewAccountCreated;

  /// No description provided for @loginPasswordLabel.
  ///
  /// In vi, this message translates to:
  /// **'MẬT KHẨU'**
  String get loginPasswordLabel;

  /// No description provided for @loginPasswordHint.
  ///
  /// In vi, this message translates to:
  /// **'Nhập mật khẩu'**
  String get loginPasswordHint;

  /// No description provided for @loginForgotPassword.
  ///
  /// In vi, this message translates to:
  /// **'Quên mật khẩu?'**
  String get loginForgotPassword;

  /// No description provided for @loginSubmit.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập'**
  String get loginSubmit;

  /// No description provided for @loginUseEmailCode.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập bằng mã email'**
  String get loginUseEmailCode;

  /// No description provided for @loginUsePassword.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập bằng mật khẩu'**
  String get loginUsePassword;

  /// No description provided for @passwordShow.
  ///
  /// In vi, this message translates to:
  /// **'Hiện mật khẩu'**
  String get passwordShow;

  /// No description provided for @passwordHide.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn mật khẩu'**
  String get passwordHide;

  /// No description provided for @passwordNewLabel.
  ///
  /// In vi, this message translates to:
  /// **'MẬT KHẨU MỚI'**
  String get passwordNewLabel;

  /// No description provided for @passwordConfirmLabel.
  ///
  /// In vi, this message translates to:
  /// **'NHẬP LẠI MẬT KHẨU'**
  String get passwordConfirmLabel;

  /// No description provided for @passwordCurrentLabel.
  ///
  /// In vi, this message translates to:
  /// **'MẬT KHẨU HIỆN TẠI'**
  String get passwordCurrentLabel;

  /// No description provided for @passwordNewHint.
  ///
  /// In vi, this message translates to:
  /// **'Ít nhất 8 ký tự'**
  String get passwordNewHint;

  /// No description provided for @passwordConfirmHint.
  ///
  /// In vi, this message translates to:
  /// **'Nhập lại mật khẩu'**
  String get passwordConfirmHint;

  /// No description provided for @passwordCurrentHint.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu đang dùng'**
  String get passwordCurrentHint;

  /// No description provided for @passwordRuleLength.
  ///
  /// In vi, this message translates to:
  /// **'Ít nhất 8 ký tự'**
  String get passwordRuleLength;

  /// No description provided for @passwordRuleMatch.
  ///
  /// In vi, this message translates to:
  /// **'Hai lần nhập khớp nhau'**
  String get passwordRuleMatch;

  /// No description provided for @passwordRuleMet.
  ///
  /// In vi, this message translates to:
  /// **'Đạt: {rule}'**
  String passwordRuleMet(String rule);

  /// No description provided for @passwordRuleUnmet.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đạt: {rule}'**
  String passwordRuleUnmet(String rule);

  /// No description provided for @passwordStrengthLabel.
  ///
  /// In vi, this message translates to:
  /// **'Độ mạnh: '**
  String get passwordStrengthLabel;

  /// No description provided for @passwordStrengthWeak.
  ///
  /// In vi, this message translates to:
  /// **'Yếu'**
  String get passwordStrengthWeak;

  /// No description provided for @passwordStrengthFair.
  ///
  /// In vi, this message translates to:
  /// **'Khá'**
  String get passwordStrengthFair;

  /// No description provided for @passwordStrengthStrong.
  ///
  /// In vi, this message translates to:
  /// **'Mạnh'**
  String get passwordStrengthStrong;

  /// No description provided for @passwordStrengthTip.
  ///
  /// In vi, this message translates to:
  /// **'Thêm chữ hoa, số hoặc ký tự đặc biệt để mật khẩu mạnh hơn.'**
  String get passwordStrengthTip;

  /// No description provided for @setPasswordTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đặt mật khẩu'**
  String get setPasswordTitle;

  /// No description provided for @setPasswordHeading.
  ///
  /// In vi, this message translates to:
  /// **'Tạo mật khẩu'**
  String get setPasswordHeading;

  /// No description provided for @setPasswordBody.
  ///
  /// In vi, this message translates to:
  /// **'Lần sau bạn đăng nhập bằng {email} và mật khẩu này.'**
  String setPasswordBody(String email);

  /// No description provided for @setPasswordBodyNoEmail.
  ///
  /// In vi, this message translates to:
  /// **'Lần sau bạn đăng nhập bằng email và mật khẩu này.'**
  String get setPasswordBodyNoEmail;

  /// No description provided for @setPasswordSubmit.
  ///
  /// In vi, this message translates to:
  /// **'Lưu mật khẩu'**
  String get setPasswordSubmit;

  /// No description provided for @setPasswordSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu mật khẩu'**
  String get setPasswordSaved;

  /// No description provided for @setPasswordNote.
  ///
  /// In vi, this message translates to:
  /// **'SmashClub chỉ lưu bản mã hoá của mật khẩu. Quên thì đặt lại bằng mã gửi qua email.'**
  String get setPasswordNote;

  /// No description provided for @forgotKicker.
  ///
  /// In vi, this message translates to:
  /// **'Quên mật khẩu'**
  String get forgotKicker;

  /// No description provided for @forgotTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đặt lại mật khẩu'**
  String get forgotTitle;

  /// No description provided for @forgotHeading.
  ///
  /// In vi, this message translates to:
  /// **'Nhận mã đặt lại'**
  String get forgotHeading;

  /// No description provided for @forgotBody.
  ///
  /// In vi, this message translates to:
  /// **'Nhập email đã đăng ký. SmashClub gửi mã 6 số để bạn đặt mật khẩu mới.'**
  String get forgotBody;

  /// No description provided for @forgotSendCode.
  ///
  /// In vi, this message translates to:
  /// **'Gửi mã'**
  String get forgotSendCode;

  /// No description provided for @forgotCodeLabel.
  ///
  /// In vi, this message translates to:
  /// **'MÃ 6 SỐ'**
  String get forgotCodeLabel;

  /// No description provided for @forgotCodeSentTo.
  ///
  /// In vi, this message translates to:
  /// **'Nếu {email} có tài khoản, mã 6 số đã được gửi tới đó.'**
  String forgotCodeSentTo(String email);

  /// No description provided for @forgotSubmit.
  ///
  /// In vi, this message translates to:
  /// **'Đặt lại mật khẩu'**
  String get forgotSubmit;

  /// No description provided for @forgotDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã đặt lại mật khẩu'**
  String get forgotDone;

  /// No description provided for @forgotSessionsNote.
  ///
  /// In vi, this message translates to:
  /// **'Đặt lại xong, mọi thiết bị khác đang đăng nhập sẽ bị đăng xuất.'**
  String get forgotSessionsNote;

  /// No description provided for @signInMethodsPasswordSection.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu'**
  String get signInMethodsPasswordSection;

  /// No description provided for @signInMethodsPasswordTitle.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu'**
  String get signInMethodsPasswordTitle;

  /// No description provided for @signInMethodsPasswordOn.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập bằng email và mật khẩu'**
  String get signInMethodsPasswordOn;

  /// No description provided for @signInMethodsPasswordOff.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đặt · đang đăng nhập bằng mã email'**
  String get signInMethodsPasswordOff;

  /// No description provided for @signInMethodsSetPassword.
  ///
  /// In vi, this message translates to:
  /// **'Đặt mật khẩu'**
  String get signInMethodsSetPassword;

  /// No description provided for @signInMethodsChangePassword.
  ///
  /// In vi, this message translates to:
  /// **'Đổi mật khẩu'**
  String get signInMethodsChangePassword;

  /// No description provided for @changePasswordSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Đổi xong, các thiết bị khác đang đăng nhập sẽ bị đăng xuất.'**
  String get changePasswordSubtitle;

  /// No description provided for @setPasswordSheetSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Thêm mật khẩu để lần sau đăng nhập nhanh bằng email.'**
  String get setPasswordSheetSubtitle;

  /// No description provided for @changePasswordDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã đổi mật khẩu'**
  String get changePasswordDone;

  /// No description provided for @passwordStepUp.
  ///
  /// In vi, this message translates to:
  /// **'Đổi mật khẩu là thao tác nhạy cảm, nhập mã để xác nhận đúng là bạn.'**
  String get passwordStepUp;

  /// No description provided for @authErrInvalidCredentials.
  ///
  /// In vi, this message translates to:
  /// **'Email hoặc mật khẩu không đúng.'**
  String get authErrInvalidCredentials;

  /// No description provided for @authErrPasswordLocked.
  ///
  /// In vi, this message translates to:
  /// **'Sai mật khẩu quá nhiều lần. Thử lại sau {time} hoặc đăng nhập bằng mã email.'**
  String authErrPasswordLocked(String time);

  /// No description provided for @authErrPasswordLockedNoTime.
  ///
  /// In vi, this message translates to:
  /// **'Sai mật khẩu quá nhiều lần. Thử lại sau 15 phút hoặc đăng nhập bằng mã email.'**
  String get authErrPasswordLockedNoTime;

  /// No description provided for @authErrTooManyTries.
  ///
  /// In vi, this message translates to:
  /// **'Bạn thử quá nhiều lần. Thử lại sau {time}.'**
  String authErrTooManyTries(String time);

  /// No description provided for @authErrTooManyTriesNoTime.
  ///
  /// In vi, this message translates to:
  /// **'Bạn thử quá nhiều lần. Thử lại sau ít phút.'**
  String get authErrTooManyTriesNoTime;

  /// No description provided for @authErrInvalidPassword.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu hiện tại không đúng.'**
  String get authErrInvalidPassword;

  /// No description provided for @authErrPasswordTooShort.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu cần ít nhất 8 ký tự.'**
  String get authErrPasswordTooShort;

  /// No description provided for @authErrPasswordTooLong.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu tối đa 128 ký tự.'**
  String get authErrPasswordTooLong;

  /// No description provided for @authErrPasswordCommon.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu này quá phổ biến, hãy chọn mật khẩu khác.'**
  String get authErrPasswordCommon;

  /// No description provided for @authErrPasswordContainsEmail.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu không được chứa phần tên email.'**
  String get authErrPasswordContainsEmail;

  /// No description provided for @authErrPasswordWeak.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu chưa đủ an toàn, hãy chọn mật khẩu khác.'**
  String get authErrPasswordWeak;

  /// No description provided for @authErrPasswordMismatch.
  ///
  /// In vi, this message translates to:
  /// **'Hai lần nhập mật khẩu chưa khớp.'**
  String get authErrPasswordMismatch;

  /// No description provided for @authErrEmailRequired.
  ///
  /// In vi, this message translates to:
  /// **'Thêm email vào tài khoản trước khi đặt mật khẩu: mục \"Thêm cách đăng nhập\" → Email.'**
  String get authErrEmailRequired;

  /// No description provided for @notifLiveGroupOlder.
  ///
  /// In vi, this message translates to:
  /// **'Cũ hơn'**
  String get notifLiveGroupOlder;

  /// No description provided for @notifStateApproved.
  ///
  /// In vi, this message translates to:
  /// **'Đã duyệt'**
  String get notifStateApproved;

  /// No description provided for @notifStateRejected.
  ///
  /// In vi, this message translates to:
  /// **'Đã từ chối'**
  String get notifStateRejected;

  /// No description provided for @notifStateAccepted.
  ///
  /// In vi, this message translates to:
  /// **'Đã chấp nhận'**
  String get notifStateAccepted;

  /// No description provided for @notifStateDeclined.
  ///
  /// In vi, this message translates to:
  /// **'Đã bỏ qua'**
  String get notifStateDeclined;

  /// No description provided for @notifStateConfirmed.
  ///
  /// In vi, this message translates to:
  /// **'Đã xác nhận'**
  String get notifStateConfirmed;

  /// No description provided for @notifStateHandled.
  ///
  /// In vi, this message translates to:
  /// **'Đã xử lý'**
  String get notifStateHandled;

  /// No description provided for @notifHandledBy.
  ///
  /// In vi, this message translates to:
  /// **'bởi {name}'**
  String notifHandledBy(String name);

  /// No description provided for @notifUndo.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tác'**
  String get notifUndo;

  /// No description provided for @notifOpen.
  ///
  /// In vi, this message translates to:
  /// **'Xem'**
  String get notifOpen;

  /// No description provided for @notifNoPermission.
  ///
  /// In vi, this message translates to:
  /// **'Bạn không còn quyền xử lý'**
  String get notifNoPermission;

  /// No description provided for @notifActionExpired.
  ///
  /// In vi, this message translates to:
  /// **'Yêu cầu đã hết hạn'**
  String get notifActionExpired;

  /// No description provided for @notifLoadMore.
  ///
  /// In vi, this message translates to:
  /// **'Tải thêm'**
  String get notifLoadMore;

  /// No description provided for @notifLoadErrorTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được thông báo'**
  String get notifLoadErrorTitle;

  /// No description provided for @notifQuietTitle.
  ///
  /// In vi, this message translates to:
  /// **'Giờ yên lặng'**
  String get notifQuietTitle;

  /// No description provided for @notifQuietSub.
  ///
  /// In vi, this message translates to:
  /// **'Tin thường được hoãn tới hết giờ yên lặng, tin khẩn vẫn đến ngay.'**
  String get notifQuietSub;

  /// No description provided for @notifQuietEnable.
  ///
  /// In vi, this message translates to:
  /// **'Bật giờ yên lặng'**
  String get notifQuietEnable;

  /// No description provided for @notifQuietFrom.
  ///
  /// In vi, this message translates to:
  /// **'Từ'**
  String get notifQuietFrom;

  /// No description provided for @notifQuietTo.
  ///
  /// In vi, this message translates to:
  /// **'Đến'**
  String get notifQuietTo;

  /// No description provided for @notifQuietSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu giờ yên lặng'**
  String get notifQuietSaved;

  /// No description provided for @notifSettingsTooltip.
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt thông báo'**
  String get notifSettingsTooltip;

  /// No description provided for @notifUnreadBadge.
  ///
  /// In vi, this message translates to:
  /// **'{count} thông báo chưa đọc'**
  String notifUnreadBadge(int count);

  /// No description provided for @matchLiveOffline.
  ///
  /// In vi, this message translates to:
  /// **'Đang offline · {count} điểm chờ đồng bộ'**
  String matchLiveOffline(int count);

  /// No description provided for @matchLiveSyncing.
  ///
  /// In vi, this message translates to:
  /// **'Đang đồng bộ {count} sự kiện…'**
  String matchLiveSyncing(int count);

  /// No description provided for @matchLiveReadOnly.
  ///
  /// In vi, this message translates to:
  /// **'Chế độ xem · người khác đang giữ quyền ghi điểm'**
  String get matchLiveReadOnly;

  /// No description provided for @matchLiveResynced.
  ///
  /// In vi, this message translates to:
  /// **'Đã lấy lại tỉ số từ máy chủ: {message}'**
  String matchLiveResynced(String message);

  /// No description provided for @matchLiveVoided.
  ///
  /// In vi, this message translates to:
  /// **'Đã hủy trận · không tính Elo'**
  String get matchLiveVoided;

  /// No description provided for @matchLiveDefaultCourt.
  ///
  /// In vi, this message translates to:
  /// **'Sân'**
  String get matchLiveDefaultCourt;

  /// No description provided for @matchLiveVoidReason.
  ///
  /// In vi, this message translates to:
  /// **'Hủy khi đang ghi điểm'**
  String get matchLiveVoidReason;

  /// No description provided for @matchResultConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận kết quả'**
  String get matchResultConfirm;

  /// No description provided for @matchResultConfirmedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã xác nhận kết quả cho đội {team}'**
  String matchResultConfirmedToast(String team);

  /// No description provided for @matchResultTeamConfirmed.
  ///
  /// In vi, this message translates to:
  /// **'{name} đã xác nhận (đội {team})'**
  String matchResultTeamConfirmed(String name, String team);

  /// No description provided for @matchResultTeamWaiting.
  ///
  /// In vi, this message translates to:
  /// **'đang chờ đội {team}'**
  String matchResultTeamWaiting(String team);

  /// No description provided for @matchResultBothConfirmed.
  ///
  /// In vi, this message translates to:
  /// **'Hai đội đã xác nhận · kết quả được ghi nhận'**
  String get matchResultBothConfirmed;

  /// No description provided for @matchResultEloExpected.
  ///
  /// In vi, this message translates to:
  /// **'Elo dự kiến · tính khi hai đội xác nhận'**
  String get matchResultEloExpected;

  /// No description provided for @matchResultEloApplied.
  ///
  /// In vi, this message translates to:
  /// **'Elo đã cập nhật'**
  String get matchResultEloApplied;

  /// No description provided for @matchResultFriendly.
  ///
  /// In vi, this message translates to:
  /// **'Trận giao hữu · không tính Elo'**
  String get matchResultFriendly;

  /// No description provided for @matchResultQrTitle.
  ///
  /// In vi, this message translates to:
  /// **'Mã xác nhận kết quả'**
  String get matchResultQrTitle;

  /// No description provided for @matchResultQrHint.
  ///
  /// In vi, this message translates to:
  /// **'Đại diện đội kia quét mã bằng app của mình · hết hạn sau 5 phút'**
  String get matchResultQrHint;

  /// No description provided for @leaderboardEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có thành viên nào đủ 5 trận xếp hạng để lên bảng.'**
  String get leaderboardEmpty;

  /// No description provided for @leaderboardProvisional.
  ///
  /// In vi, this message translates to:
  /// **'Elo tạm · còn {count} trận xếp hạng để lên BXH'**
  String leaderboardProvisional(int count);

  /// No description provided for @leaderboardMonthLabel.
  ///
  /// In vi, this message translates to:
  /// **'Tháng {month}'**
  String leaderboardMonthLabel(String month);

  /// No description provided for @leaderboardSeasonLabel.
  ///
  /// In vi, this message translates to:
  /// **'Mùa {name}'**
  String leaderboardSeasonLabel(String name);

  /// No description provided for @leaderboardHeroMetaLive.
  ///
  /// In vi, this message translates to:
  /// **'{count} người trên bảng · cập nhật {time}'**
  String leaderboardHeroMetaLive(int count, String time);

  /// No description provided for @leaderboardTopTier.
  ///
  /// In vi, this message translates to:
  /// **'Đã ở hạng cao nhất'**
  String get leaderboardTopTier;

  /// No description provided for @homeEloDeltaToday.
  ///
  /// In vi, this message translates to:
  /// **'{delta} hôm nay'**
  String homeEloDeltaToday(String delta);

  /// No description provided for @homeEloDeltaOn.
  ///
  /// In vi, this message translates to:
  /// **'{delta} · {date}'**
  String homeEloDeltaOn(String delta, String date);

  /// No description provided for @homeProvisional.
  ///
  /// In vi, this message translates to:
  /// **'Tạm · còn {count} trận'**
  String homeProvisional(int count);

  /// No description provided for @homeFormEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chơi trận xếp hạng đầu tiên để có thống kê.'**
  String get homeFormEmpty;

  /// No description provided for @homeScoreNoSession.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có buổi nào để ghi điểm'**
  String get homeScoreNoSession;

  /// No description provided for @homeVenue.
  ///
  /// In vi, this message translates to:
  /// **'Sân'**
  String get homeVenue;

  /// No description provided for @homeLoss.
  ///
  /// In vi, this message translates to:
  /// **'THUA'**
  String get homeLoss;

  /// No description provided for @homeTodayAt.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay · {time}'**
  String homeTodayAt(String time);

  /// No description provided for @homeMatchKind.
  ///
  /// In vi, this message translates to:
  /// **'{event} · {kind}'**
  String homeMatchKind(String event, String kind);

  /// No description provided for @matchKindMs.
  ///
  /// In vi, this message translates to:
  /// **'Đơn nam'**
  String get matchKindMs;

  /// No description provided for @matchKindWs.
  ///
  /// In vi, this message translates to:
  /// **'Đơn nữ'**
  String get matchKindWs;

  /// No description provided for @profileStatMatchesMonth.
  ///
  /// In vi, this message translates to:
  /// **'Trận T{month}'**
  String profileStatMatchesMonth(int month);

  /// No description provided for @profileMonthStatsOf.
  ///
  /// In vi, this message translates to:
  /// **'Thống kê tháng {month}'**
  String profileMonthStatsOf(int month);

  /// No description provided for @profileBestDelta.
  ///
  /// In vi, this message translates to:
  /// **'cao nhất {delta} ({date})'**
  String profileBestDelta(String delta, String date);

  /// No description provided for @profilePartnerRecord.
  ///
  /// In vi, this message translates to:
  /// **'thắng {wins}/{matches} trận'**
  String profilePartnerRecord(int wins, int matches);

  /// No description provided for @profileVenueSessions.
  ///
  /// In vi, this message translates to:
  /// **'{count} buổi'**
  String profileVenueSessions(int count);

  /// No description provided for @profileStatsEmptyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có thống kê'**
  String get profileStatsEmptyTitle;

  /// No description provided for @profileStatsEmptyBody.
  ///
  /// In vi, this message translates to:
  /// **'Chơi trận xếp hạng đầu tiên để có thống kê.'**
  String get profileStatsEmptyBody;

  /// No description provided for @profileNoClubTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bạn chưa vào CLB nào'**
  String get profileNoClubTitle;

  /// No description provided for @profileNoClubBody.
  ///
  /// In vi, this message translates to:
  /// **'Tìm CLB gần bạn hoặc quét mã QR mời.'**
  String get profileNoClubBody;

  /// No description provided for @profileFindClub.
  ///
  /// In vi, this message translates to:
  /// **'Tìm CLB'**
  String get profileFindClub;

  /// No description provided for @profileScanQr.
  ///
  /// In vi, this message translates to:
  /// **'Quét QR'**
  String get profileScanQr;

  /// No description provided for @profileProvisional.
  ///
  /// In vi, this message translates to:
  /// **'Tạm · còn {count} trận'**
  String profileProvisional(int count);

  /// No description provided for @profileJoinRequestsCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} yêu cầu tham gia đang chờ'**
  String profileJoinRequestsCount(int count);

  /// No description provided for @profileNoJoinRequests.
  ///
  /// In vi, this message translates to:
  /// **'Không có yêu cầu đang chờ'**
  String get profileNoJoinRequests;

  /// No description provided for @profilePeakElo.
  ///
  /// In vi, this message translates to:
  /// **'Elo cao nhất mùa: {elo}'**
  String profilePeakElo(String elo);

  /// No description provided for @profileEloNoChange.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đổi'**
  String get profileEloNoChange;

  /// No description provided for @profileEloChartSemanticsFlat.
  ///
  /// In vi, this message translates to:
  /// **'Biểu đồ Elo 30 ngày: {elo}'**
  String profileEloChartSemanticsFlat(String elo);

  /// No description provided for @profileNoPartner.
  ///
  /// In vi, this message translates to:
  /// **'Cần 3 trận chung'**
  String get profileNoPartner;

  /// No description provided for @profileNoVenue.
  ///
  /// In vi, this message translates to:
  /// **'Chưa điểm danh buổi nào'**
  String get profileNoVenue;

  /// No description provided for @playerEloHidden.
  ///
  /// In vi, this message translates to:
  /// **'Elo được ẩn'**
  String get playerEloHidden;

  /// No description provided for @playerStatMatchesYear.
  ///
  /// In vi, this message translates to:
  /// **'Trận {year}'**
  String playerStatMatchesYear(int year);

  /// No description provided for @playerMatchWinOf.
  ///
  /// In vi, this message translates to:
  /// **'Thắng {score} · {event}'**
  String playerMatchWinOf(String score, String event);

  /// No description provided for @playerMatchLossOf.
  ///
  /// In vi, this message translates to:
  /// **'Thua {score} · {event}'**
  String playerMatchLossOf(String score, String event);

  /// No description provided for @playerMatchWith.
  ///
  /// In vi, this message translates to:
  /// **'Cùng {partner} vs {opponents}'**
  String playerMatchWith(String partner, String opponents);

  /// No description provided for @playerMatchVs.
  ///
  /// In vi, this message translates to:
  /// **'vs {opponents}'**
  String playerMatchVs(String opponents);

  /// No description provided for @playerH2hNever.
  ///
  /// In vi, this message translates to:
  /// **'Chưa chạm trán'**
  String get playerH2hNever;

  /// No description provided for @playerH2hLastWon.
  ///
  /// In vi, this message translates to:
  /// **'Gần nhất {date}: bạn thắng {score}'**
  String playerH2hLastWon(String date, String score);

  /// No description provided for @playerH2hLastLost.
  ///
  /// In vi, this message translates to:
  /// **'Gần nhất {date}: bạn thua {score}'**
  String playerH2hLastLost(String date, String score);

  /// No description provided for @playerInviteNoSession.
  ///
  /// In vi, this message translates to:
  /// **'Bạn chưa có buổi sắp tới để mời'**
  String get playerInviteNoSession;

  /// No description provided for @playerNoMatches.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có trận nào được xác nhận'**
  String get playerNoMatches;

  /// No description provided for @playerNotFoundTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy người chơi'**
  String get playerNotFoundTitle;

  /// No description provided for @matchEntryTitle.
  ///
  /// In vi, this message translates to:
  /// **'Nhập kết quả đã đấu'**
  String get matchEntryTitle;

  /// No description provided for @matchEntrySubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Nhập điểm từng game. Hai đội vẫn phải xác nhận kết quả.'**
  String get matchEntrySubtitle;

  /// No description provided for @matchEntryGame.
  ///
  /// In vi, this message translates to:
  /// **'Game {no}'**
  String matchEntryGame(int no);

  /// No description provided for @matchEntryAddGame.
  ///
  /// In vi, this message translates to:
  /// **'Thêm game'**
  String get matchEntryAddGame;

  /// No description provided for @matchEntryRemoveGame.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ game cuối'**
  String get matchEntryRemoveGame;

  /// No description provided for @matchEntrySave.
  ///
  /// In vi, this message translates to:
  /// **'Lưu kết quả'**
  String get matchEntrySave;

  /// No description provided for @matchEntryBadScore.
  ///
  /// In vi, this message translates to:
  /// **'Game {no}: tỉ số không hợp lệ (ví dụ đúng: 21–18, 22–20, 30–29)'**
  String matchEntryBadScore(int no);

  /// No description provided for @matchEntryExtraGame.
  ///
  /// In vi, this message translates to:
  /// **'Game {no} thừa: trận đã có đội thắng'**
  String matchEntryExtraGame(int no);

  /// No description provided for @matchEntryUnfinished.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đội nào thắng đủ số game'**
  String get matchEntryUnfinished;

  /// No description provided for @matchEntryOption.
  ///
  /// In vi, this message translates to:
  /// **'Nhập kết quả đã đấu'**
  String get matchEntryOption;

  /// No description provided for @matchEntryOptionSub.
  ///
  /// In vi, this message translates to:
  /// **'Trận đã đánh xong, không ghi điểm trực tiếp'**
  String get matchEntryOptionSub;

  /// No description provided for @matchEntryPickFour.
  ///
  /// In vi, this message translates to:
  /// **'Chọn đủ người chơi cho hai đội trước khi nhập kết quả'**
  String get matchEntryPickFour;

  /// No description provided for @matchEntrySaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu kết quả, chờ hai đội xác nhận'**
  String get matchEntrySaved;

  /// No description provided for @matchEntryScoreA.
  ///
  /// In vi, this message translates to:
  /// **'Đội A'**
  String get matchEntryScoreA;

  /// No description provided for @matchEntryScoreB.
  ///
  /// In vi, this message translates to:
  /// **'Đội B'**
  String get matchEntryScoreB;

  /// No description provided for @matchDispute.
  ///
  /// In vi, this message translates to:
  /// **'Khiếu nại'**
  String get matchDispute;

  /// No description provided for @matchDisputeTitle.
  ///
  /// In vi, this message translates to:
  /// **'Khiếu nại kết quả'**
  String get matchDisputeTitle;

  /// No description provided for @matchDisputeSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Ban chuyên môn sẽ xem lại toàn bộ nhật ký ghi điểm và xử lý.'**
  String get matchDisputeSubtitle;

  /// No description provided for @matchDisputeHint.
  ///
  /// In vi, this message translates to:
  /// **'Ví dụ: game 2 thực tế 19–21'**
  String get matchDisputeHint;

  /// No description provided for @matchDisputeSend.
  ///
  /// In vi, this message translates to:
  /// **'Gửi khiếu nại'**
  String get matchDisputeSend;

  /// No description provided for @matchDisputeSent.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi khiếu nại, chờ Ban chuyên môn xử lý'**
  String get matchDisputeSent;

  /// No description provided for @matchDisputedBanner.
  ///
  /// In vi, this message translates to:
  /// **'Đội {team} khiếu nại: {note}'**
  String matchDisputedBanner(String team, String note);

  /// No description provided for @matchDisputedWaiting.
  ///
  /// In vi, this message translates to:
  /// **'Đang chờ Ban chuyên môn xử lý khiếu nại'**
  String get matchDisputedWaiting;

  /// No description provided for @matchResolveKeep.
  ///
  /// In vi, this message translates to:
  /// **'Giữ kết quả'**
  String get matchResolveKeep;

  /// No description provided for @matchResolveEdit.
  ///
  /// In vi, this message translates to:
  /// **'Sửa điểm'**
  String get matchResolveEdit;

  /// No description provided for @matchResolveVoid.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ trận'**
  String get matchResolveVoid;

  /// No description provided for @matchResolveNoteTitle.
  ///
  /// In vi, this message translates to:
  /// **'Biên bản xử lý'**
  String get matchResolveNoteTitle;

  /// No description provided for @matchResolveNoteHint.
  ///
  /// In vi, this message translates to:
  /// **'Ghi lý do quyết định (bắt buộc)'**
  String get matchResolveNoteHint;

  /// No description provided for @matchResolveKeepConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Giữ nguyên kết quả'**
  String get matchResolveKeepConfirm;

  /// No description provided for @matchResolveVoidConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ trận, không tính Elo'**
  String get matchResolveVoidConfirm;

  /// No description provided for @matchResolvedKeep.
  ///
  /// In vi, this message translates to:
  /// **'Đã giữ kết quả, Elo đã được tính'**
  String get matchResolvedKeep;

  /// No description provided for @matchResolvedEdit.
  ///
  /// In vi, this message translates to:
  /// **'Đã sửa điểm, Elo đã được tính'**
  String get matchResolvedEdit;

  /// No description provided for @matchResolvedVoid.
  ///
  /// In vi, this message translates to:
  /// **'Đã huỷ trận, không tính Elo'**
  String get matchResolvedVoid;

  /// No description provided for @matchVoidConfirmed.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ kết quả'**
  String get matchVoidConfirmed;

  /// No description provided for @matchVoidTitle.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ kết quả trận đã xác nhận'**
  String get matchVoidTitle;

  /// No description provided for @matchVoidSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Elo của cả bốn người được đảo lại. Cần xác thực lại bằng mã.'**
  String get matchVoidSubtitle;

  /// No description provided for @matchVoidHint.
  ///
  /// In vi, this message translates to:
  /// **'Lý do huỷ (bắt buộc)'**
  String get matchVoidHint;

  /// No description provided for @matchVoidDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã huỷ kết quả và đảo Elo'**
  String get matchVoidDone;

  /// No description provided for @matchVoidedBanner.
  ///
  /// In vi, this message translates to:
  /// **'Trận đã huỷ: {reason}'**
  String matchVoidedBanner(String reason);

  /// No description provided for @matchVoidedNoReason.
  ///
  /// In vi, this message translates to:
  /// **'Trận đã huỷ, không tính Elo'**
  String get matchVoidedNoReason;

  /// No description provided for @matchNoteTooShort.
  ///
  /// In vi, this message translates to:
  /// **'Cần ít nhất 3 ký tự'**
  String get matchNoteTooShort;

  /// No description provided for @sessionMatchesTitle.
  ///
  /// In vi, this message translates to:
  /// **'Trận trong buổi'**
  String get sessionMatchesTitle;

  /// No description provided for @sessionMatchesEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có trận nào'**
  String get sessionMatchesEmpty;

  /// No description provided for @sessionMatchesLoadError.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tải được danh sách trận'**
  String get sessionMatchesLoadError;

  /// No description provided for @matchStatusScheduled.
  ///
  /// In vi, this message translates to:
  /// **'Chờ bắt đầu'**
  String get matchStatusScheduled;

  /// No description provided for @matchStatusLive.
  ///
  /// In vi, this message translates to:
  /// **'Đang đấu'**
  String get matchStatusLive;

  /// No description provided for @matchStatusPaused.
  ///
  /// In vi, this message translates to:
  /// **'Tạm nghỉ'**
  String get matchStatusPaused;

  /// No description provided for @matchStatusFinished.
  ///
  /// In vi, this message translates to:
  /// **'Chờ xác nhận'**
  String get matchStatusFinished;

  /// No description provided for @matchStatusConfirmed.
  ///
  /// In vi, this message translates to:
  /// **'Đã xác nhận'**
  String get matchStatusConfirmed;

  /// No description provided for @matchStatusDisputed.
  ///
  /// In vi, this message translates to:
  /// **'Khiếu nại'**
  String get matchStatusDisputed;

  /// No description provided for @matchStatusVoided.
  ///
  /// In vi, this message translates to:
  /// **'Đã huỷ'**
  String get matchStatusVoided;

  /// No description provided for @matchLockTake.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển khoá ghi điểm về máy này'**
  String get matchLockTake;

  /// No description provided for @matchLockTakeSub.
  ///
  /// In vi, this message translates to:
  /// **'Máy đang giữ khoá sẽ chuyển sang chế độ xem'**
  String get matchLockTakeSub;

  /// No description provided for @matchLockConfirmTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển khoá ghi điểm về máy này?'**
  String get matchLockConfirmTitle;

  /// No description provided for @matchLockConfirmBody.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi lúc chỉ một máy được ghi điểm. Máy đang ghi sẽ chuyển sang chế độ xem; tỉ số trên máy chủ được giữ nguyên, điểm chưa gửi từ máy này sẽ bị bỏ.'**
  String get matchLockConfirmBody;

  /// No description provided for @matchLockConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển về máy này'**
  String get matchLockConfirm;

  /// No description provided for @matchLockTaken.
  ///
  /// In vi, this message translates to:
  /// **'Máy này đang giữ khoá ghi điểm'**
  String get matchLockTaken;

  /// No description provided for @matchLockShort.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển khoá về máy này'**
  String get matchLockShort;

  /// No description provided for @matchOptionsVoidSub.
  ///
  /// In vi, this message translates to:
  /// **'Dừng trận ở tỉ số hiện tại, không tính Elo'**
  String get matchOptionsVoidSub;

  /// No description provided for @matchVoidLiveTitle.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ trận này?'**
  String get matchVoidLiveTitle;

  /// No description provided for @matchVoidLiveBody.
  ///
  /// In vi, this message translates to:
  /// **'Trận dừng ở tỉ số hiện tại và không tính Elo. Không thể hoàn tác.'**
  String get matchVoidLiveBody;

  /// No description provided for @matchOptionsNone.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang xem trận này · không có thao tác nào'**
  String get matchOptionsNone;

  /// No description provided for @matchSetupQueue.
  ///
  /// In vi, this message translates to:
  /// **'Lưu đội hình chờ'**
  String get matchSetupQueue;

  /// No description provided for @matchSetupQueued.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu đội hình chờ · trận nằm trong \"Trận trong buổi\"'**
  String get matchSetupQueued;

  /// No description provided for @notifKindSecurity.
  ///
  /// In vi, this message translates to:
  /// **'Bảo mật tài khoản'**
  String get notifKindSecurity;

  /// No description provided for @notifKindJoinRequest.
  ///
  /// In vi, this message translates to:
  /// **'Yêu cầu gia nhập'**
  String get notifKindJoinRequest;

  /// No description provided for @notifKindJoinResult.
  ///
  /// In vi, this message translates to:
  /// **'Kết quả gia nhập'**
  String get notifKindJoinResult;

  /// No description provided for @notifKindClubInvite.
  ///
  /// In vi, this message translates to:
  /// **'Lời mời vào CLB'**
  String get notifKindClubInvite;

  /// No description provided for @notifKindMembers.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên CLB'**
  String get notifKindMembers;

  /// No description provided for @notifKindRole.
  ///
  /// In vi, this message translates to:
  /// **'Vai trò mới'**
  String get notifKindRole;

  /// No description provided for @notifKindSessionNew.
  ///
  /// In vi, this message translates to:
  /// **'Buổi giao lưu mới'**
  String get notifKindSessionNew;

  /// No description provided for @notifKindLastSlot.
  ///
  /// In vi, this message translates to:
  /// **'Sắp hết slot'**
  String get notifKindLastSlot;

  /// No description provided for @notifKindSessionChanged.
  ///
  /// In vi, this message translates to:
  /// **'Buổi đổi lịch'**
  String get notifKindSessionChanged;

  /// No description provided for @notifKindSessionCancelled.
  ///
  /// In vi, this message translates to:
  /// **'Buổi bị huỷ'**
  String get notifKindSessionCancelled;

  /// No description provided for @notifKindReminder.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc lịch chơi'**
  String get notifKindReminder;

  /// No description provided for @notifKindGuestPending.
  ///
  /// In vi, this message translates to:
  /// **'Khách chờ duyệt'**
  String get notifKindGuestPending;

  /// No description provided for @notifKindGuestApproved.
  ///
  /// In vi, this message translates to:
  /// **'Đã được duyệt'**
  String get notifKindGuestApproved;

  /// No description provided for @notifKindGuestRejected.
  ///
  /// In vi, this message translates to:
  /// **'Không được duyệt'**
  String get notifKindGuestRejected;

  /// No description provided for @notifKindWaitlist.
  ///
  /// In vi, this message translates to:
  /// **'Lên slot từ hàng chờ'**
  String get notifKindWaitlist;

  /// No description provided for @notifKindInviteCode.
  ///
  /// In vi, this message translates to:
  /// **'Mã mời buổi'**
  String get notifKindInviteCode;

  /// No description provided for @notifKindPairing.
  ///
  /// In vi, this message translates to:
  /// **'Ghép cặp'**
  String get notifKindPairing;

  /// No description provided for @notifKindConfirmScore.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận tỉ số'**
  String get notifKindConfirmScore;

  /// No description provided for @notifKindDispute.
  ///
  /// In vi, this message translates to:
  /// **'Khiếu nại kết quả'**
  String get notifKindDispute;

  /// No description provided for @notifKindVoided.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ kết quả trận'**
  String get notifKindVoided;

  /// No description provided for @notifKindElo.
  ///
  /// In vi, this message translates to:
  /// **'Elo'**
  String get notifKindElo;

  /// No description provided for @notifKindTier.
  ///
  /// In vi, this message translates to:
  /// **'Hạng'**
  String get notifKindTier;

  /// No description provided for @notifKindDues.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ tháng'**
  String get notifKindDues;

  /// No description provided for @notifKindDebt.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc đóng quỹ'**
  String get notifKindDebt;

  /// No description provided for @notifKindSessionFee.
  ///
  /// In vi, this message translates to:
  /// **'Phí buổi'**
  String get notifKindSessionFee;

  /// No description provided for @notifKindTopup.
  ///
  /// In vi, this message translates to:
  /// **'Nạp quỹ'**
  String get notifKindTopup;

  /// No description provided for @notifKindUnmatched.
  ///
  /// In vi, this message translates to:
  /// **'Tiền về chưa khớp'**
  String get notifKindUnmatched;

  /// No description provided for @notifKindExpense.
  ///
  /// In vi, this message translates to:
  /// **'Phiếu chi'**
  String get notifKindExpense;

  /// No description provided for @notifKindRestricted.
  ///
  /// In vi, this message translates to:
  /// **'Hạn chế do nợ quỹ'**
  String get notifKindRestricted;

  /// No description provided for @notifKindGrace.
  ///
  /// In vi, this message translates to:
  /// **'Gia hạn nợ'**
  String get notifKindGrace;

  /// No description provided for @notifKindWaiver.
  ///
  /// In vi, this message translates to:
  /// **'Miễn / giảm'**
  String get notifKindWaiver;

  /// No description provided for @notifKindRefund.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tiền'**
  String get notifKindRefund;

  /// No description provided for @notifCatSession.
  ///
  /// In vi, this message translates to:
  /// **'Buổi chơi'**
  String get notifCatSession;

  /// No description provided for @notifCatMatch.
  ///
  /// In vi, this message translates to:
  /// **'Trận đấu'**
  String get notifCatMatch;

  /// No description provided for @notifCatFund.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ CLB'**
  String get notifCatFund;

  /// No description provided for @notifCatClub.
  ///
  /// In vi, this message translates to:
  /// **'CLB'**
  String get notifCatClub;

  /// No description provided for @notifCatSocial.
  ///
  /// In vi, this message translates to:
  /// **'Cộng đồng'**
  String get notifCatSocial;

  /// No description provided for @notifCatSystem.
  ///
  /// In vi, this message translates to:
  /// **'Hệ thống'**
  String get notifCatSystem;

  /// No description provided for @fundLedgerTopupTitle.
  ///
  /// In vi, this message translates to:
  /// **'{kind} · {memo}'**
  String fundLedgerTopupTitle(String kind, String memo);

  /// No description provided for @sessionOptionsInvite.
  ///
  /// In vi, this message translates to:
  /// **'Mã mời & chia sẻ'**
  String get sessionOptionsInvite;

  /// No description provided for @sessionOptionsEditSoon.
  ///
  /// In vi, this message translates to:
  /// **'Sửa giờ, sân, số slot · sắp ra mắt'**
  String get sessionOptionsEditSoon;

  /// No description provided for @sessionOptionsCancelSession.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ buổi'**
  String get sessionOptionsCancelSession;

  /// No description provided for @sessionOptionsCancelSessionSub.
  ///
  /// In vi, this message translates to:
  /// **'Báo cho mọi người đã đăng ký'**
  String get sessionOptionsCancelSessionSub;

  /// No description provided for @sessionOptionsCancelSessionBody.
  ///
  /// In vi, this message translates to:
  /// **'Mọi người đã đăng ký và hàng chờ sẽ nhận thông báo kèm lý do. Không hoàn tác được.'**
  String get sessionOptionsCancelSessionBody;

  /// No description provided for @sessionOptionsCancelReasonHint.
  ///
  /// In vi, this message translates to:
  /// **'Lý do huỷ (vd: sân báo bảo trì)'**
  String get sessionOptionsCancelReasonHint;

  /// No description provided for @sessionOptionsCancelledToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã huỷ buổi và báo cho người đã đăng ký'**
  String get sessionOptionsCancelledToast;

  /// No description provided for @exploreYourEloLive.
  ///
  /// In vi, this message translates to:
  /// **' · {tier}.'**
  String exploreYourEloLive(String tier);

  /// No description provided for @searchLiveNoVenue.
  ///
  /// In vi, this message translates to:
  /// **'Không có sân nào khớp tên hoặc địa chỉ này.'**
  String get searchLiveNoVenue;

  /// No description provided for @searchLiveSoonTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tìm người chơi, CLB, buổi chơi'**
  String get searchLiveSoonTitle;

  /// No description provided for @searchLiveSoonBody.
  ///
  /// In vi, this message translates to:
  /// **'Sắp ra mắt. Hiện bạn tìm được sân theo tên hoặc địa chỉ; CLB thì xem danh bạ CLB hoặc quét mã QR mời.'**
  String get searchLiveSoonBody;

  /// No description provided for @clubComingSoonChip.
  ///
  /// In vi, this message translates to:
  /// **'Sắp ra mắt'**
  String get clubComingSoonChip;

  /// No description provided for @feedComingSoonTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bảng tin CLB sắp ra mắt'**
  String get feedComingSoonTitle;

  /// No description provided for @feedComingSoonBody.
  ///
  /// In vi, this message translates to:
  /// **'Đăng bài, bình luận và thả cảm xúc trong CLB sẽ có ở bản cập nhật tới. Lịch chơi, quỹ, xếp hạng và thành viên đã dùng được ngay.'**
  String get feedComingSoonBody;

  /// No description provided for @feedComingSoonCta.
  ///
  /// In vi, this message translates to:
  /// **'Về tổng quan CLB'**
  String get feedComingSoonCta;

  /// No description provided for @postComingSoonTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bài viết chưa mở'**
  String get postComingSoonTitle;

  /// No description provided for @postComingSoonBody.
  ///
  /// In vi, this message translates to:
  /// **'Bài viết và bình luận sẽ có khi Bảng tin CLB ra mắt ở bản cập nhật tới.'**
  String get postComingSoonBody;

  /// No description provided for @clubOverviewPinnedComingSoon.
  ///
  /// In vi, this message translates to:
  /// **'Thông báo ghim của CLB sẽ hiện ở đây khi Bảng tin ra mắt.'**
  String get clubOverviewPinnedComingSoon;

  /// No description provided for @clubDiscoverComingSoonTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tìm CLB quanh bạn sắp ra mắt'**
  String get clubDiscoverComingSoonTitle;

  /// No description provided for @clubDiscoverComingSoonBody.
  ///
  /// In vi, this message translates to:
  /// **'Danh sách CLB theo khu vực và trình độ đang được hoàn thiện. Bạn vẫn vào được CLB bằng mã mời 6 ký tự ở trên, hoặc tự lập CLB mới.'**
  String get clubDiscoverComingSoonBody;

  /// No description provided for @paywallComingSoonTitle.
  ///
  /// In vi, this message translates to:
  /// **'CLB Pro sắp ra mắt'**
  String get paywallComingSoonTitle;

  /// No description provided for @paywallComingSoonBody.
  ///
  /// In vi, this message translates to:
  /// **'Thanh toán gói Pro chưa mở trong bản này. CLB vẫn dùng gói Miễn phí và bạn không bị trừ tiền.'**
  String get paywallComingSoonBody;

  /// No description provided for @paywallComingSoonLimit.
  ///
  /// In vi, this message translates to:
  /// **'Gói Miễn phí: {count}/{limit} thành viên'**
  String paywallComingSoonLimit(int count, int limit);

  /// No description provided for @paywallComingSoonCta.
  ///
  /// In vi, this message translates to:
  /// **'Về CLB'**
  String get paywallComingSoonCta;

  /// No description provided for @clubOverviewNextSession.
  ///
  /// In vi, this message translates to:
  /// **'Buổi sắp tới'**
  String get clubOverviewNextSession;

  /// No description provided for @clubOverviewNoUpcoming.
  ///
  /// In vi, this message translates to:
  /// **'CLB chưa có buổi nào trong 2 tuần tới'**
  String get clubOverviewNoUpcoming;

  /// No description provided for @clubOverviewTopElo.
  ///
  /// In vi, this message translates to:
  /// **'Top Elo CLB'**
  String get clubOverviewTopElo;

  /// No description provided for @clubOverviewTopEloLink.
  ///
  /// In vi, this message translates to:
  /// **'BXH'**
  String get clubOverviewTopEloLink;

  /// No description provided for @clubOverviewTopEloEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có trận xếp hạng nào trong tháng này'**
  String get clubOverviewTopEloEmpty;

  /// No description provided for @clubOverviewYourRankName.
  ///
  /// In vi, this message translates to:
  /// **' · {name} '**
  String clubOverviewYourRankName(String name);

  /// No description provided for @auditActionExpenseApprove.
  ///
  /// In vi, this message translates to:
  /// **'Duyệt chi'**
  String get auditActionExpenseApprove;

  /// No description provided for @auditActionExpenseReject.
  ///
  /// In vi, this message translates to:
  /// **'Từ chối khoản chi'**
  String get auditActionExpenseReject;

  /// No description provided for @auditActionExpensePay.
  ///
  /// In vi, this message translates to:
  /// **'Chi quỹ'**
  String get auditActionExpensePay;

  /// No description provided for @auditActionExpenseCancel.
  ///
  /// In vi, this message translates to:
  /// **'Hủy khoản chi'**
  String get auditActionExpenseCancel;

  /// No description provided for @auditActionChargeCreate.
  ///
  /// In vi, this message translates to:
  /// **'Tạo khoản thu'**
  String get auditActionChargeCreate;

  /// No description provided for @auditActionChargeWaive.
  ///
  /// In vi, this message translates to:
  /// **'Miễn khoản thu'**
  String get auditActionChargeWaive;

  /// No description provided for @auditActionGraceGrant.
  ///
  /// In vi, this message translates to:
  /// **'Gia hạn nợ'**
  String get auditActionGraceGrant;

  /// No description provided for @auditActionGraceCancel.
  ///
  /// In vi, this message translates to:
  /// **'Hủy gia hạn nợ'**
  String get auditActionGraceCancel;

  /// No description provided for @auditActionGraceExpire.
  ///
  /// In vi, this message translates to:
  /// **'Hết hạn gia hạn nợ'**
  String get auditActionGraceExpire;

  /// No description provided for @auditActionRefund.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tiền'**
  String get auditActionRefund;

  /// No description provided for @auditActionEntryReverse.
  ///
  /// In vi, this message translates to:
  /// **'Đảo bút toán'**
  String get auditActionEntryReverse;

  /// No description provided for @auditActionOpeningBalance.
  ///
  /// In vi, this message translates to:
  /// **'Số dư đầu kỳ'**
  String get auditActionOpeningBalance;

  /// No description provided for @auditActionFundAccount.
  ///
  /// In vi, this message translates to:
  /// **'Đổi tài khoản quỹ'**
  String get auditActionFundAccount;

  /// No description provided for @auditActionFundPolicy.
  ///
  /// In vi, this message translates to:
  /// **'Đổi quy định quỹ'**
  String get auditActionFundPolicy;

  /// No description provided for @auditActionPaymentConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận khoản nạp'**
  String get auditActionPaymentConfirm;

  /// No description provided for @auditActionPaymentReceipt.
  ///
  /// In vi, this message translates to:
  /// **'Ghi nhận khoản nạp'**
  String get auditActionPaymentReceipt;

  /// No description provided for @auditActionPaymentIgnore.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ qua giao dịch'**
  String get auditActionPaymentIgnore;

  /// No description provided for @auditActionSessionCreate.
  ///
  /// In vi, this message translates to:
  /// **'Tạo buổi chơi'**
  String get auditActionSessionCreate;

  /// No description provided for @auditActionSessionUpdate.
  ///
  /// In vi, this message translates to:
  /// **'Sửa buổi chơi'**
  String get auditActionSessionUpdate;

  /// No description provided for @auditActionSessionCancel.
  ///
  /// In vi, this message translates to:
  /// **'Hủy buổi chơi'**
  String get auditActionSessionCancel;

  /// No description provided for @auditActionSessionExpenses.
  ///
  /// In vi, this message translates to:
  /// **'Cập nhật chi phí buổi'**
  String get auditActionSessionExpenses;

  /// No description provided for @auditActionSessionSettle.
  ///
  /// In vi, this message translates to:
  /// **'Chốt chi phí buổi'**
  String get auditActionSessionSettle;

  /// No description provided for @auditActionRosterAdd.
  ///
  /// In vi, this message translates to:
  /// **'Thêm vào buổi'**
  String get auditActionRosterAdd;

  /// No description provided for @auditActionRosterRemove.
  ///
  /// In vi, this message translates to:
  /// **'Gỡ khỏi buổi'**
  String get auditActionRosterRemove;

  /// No description provided for @auditActionRosterMark.
  ///
  /// In vi, this message translates to:
  /// **'Điểm danh'**
  String get auditActionRosterMark;

  /// No description provided for @auditActionGuestApprove.
  ///
  /// In vi, this message translates to:
  /// **'Duyệt khách'**
  String get auditActionGuestApprove;

  /// No description provided for @auditActionGuestReject.
  ///
  /// In vi, this message translates to:
  /// **'Từ chối khách'**
  String get auditActionGuestReject;

  /// No description provided for @auditActionMatchVoid.
  ///
  /// In vi, this message translates to:
  /// **'Hủy trận'**
  String get auditActionMatchVoid;

  /// No description provided for @auditActionMatchResolve.
  ///
  /// In vi, this message translates to:
  /// **'Xử lý khiếu nại trận'**
  String get auditActionMatchResolve;

  /// No description provided for @auditActionMatchAutoConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Tự xác nhận trận'**
  String get auditActionMatchAutoConfirm;

  /// No description provided for @auditActionRatingAdjust.
  ///
  /// In vi, this message translates to:
  /// **'Chỉnh Elo'**
  String get auditActionRatingAdjust;

  /// No description provided for @auditActionInviteCreate.
  ///
  /// In vi, this message translates to:
  /// **'Tạo mã mời'**
  String get auditActionInviteCreate;

  /// No description provided for @auditActionInviteRegenerate.
  ///
  /// In vi, this message translates to:
  /// **'Đổi mã mời'**
  String get auditActionInviteRegenerate;

  /// No description provided for @auditActionInviteSettings.
  ///
  /// In vi, this message translates to:
  /// **'Đổi cài đặt mã mời'**
  String get auditActionInviteSettings;

  /// No description provided for @auditActionInviteRevoke.
  ///
  /// In vi, this message translates to:
  /// **'Thu hồi mã mời'**
  String get auditActionInviteRevoke;

  /// No description provided for @auditTargetExpense.
  ///
  /// In vi, this message translates to:
  /// **'Khoản chi'**
  String get auditTargetExpense;

  /// No description provided for @auditTargetFund.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ CLB'**
  String get auditTargetFund;

  /// No description provided for @auditTargetCharge.
  ///
  /// In vi, this message translates to:
  /// **'Khoản thu'**
  String get auditTargetCharge;

  /// No description provided for @auditTargetGrace.
  ///
  /// In vi, this message translates to:
  /// **'Kỳ gia hạn nợ'**
  String get auditTargetGrace;

  /// No description provided for @auditTargetEntry.
  ///
  /// In vi, this message translates to:
  /// **'Bút toán'**
  String get auditTargetEntry;

  /// No description provided for @auditTargetBankTxn.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch ngân hàng'**
  String get auditTargetBankTxn;

  /// No description provided for @auditTargetSession.
  ///
  /// In vi, this message translates to:
  /// **'Buổi chơi'**
  String get auditTargetSession;

  /// No description provided for @auditTargetRegistration.
  ///
  /// In vi, this message translates to:
  /// **'Đăng ký buổi'**
  String get auditTargetRegistration;

  /// No description provided for @auditTargetMatch.
  ///
  /// In vi, this message translates to:
  /// **'Trận đấu'**
  String get auditTargetMatch;

  /// No description provided for @auditTargetPlayer.
  ///
  /// In vi, this message translates to:
  /// **'Người chơi'**
  String get auditTargetPlayer;

  /// No description provided for @auditTargetJoinRequest.
  ///
  /// In vi, this message translates to:
  /// **'Yêu cầu vào CLB'**
  String get auditTargetJoinRequest;

  /// No description provided for @auditTargetInvitation.
  ///
  /// In vi, this message translates to:
  /// **'Lời mời vào CLB'**
  String get auditTargetInvitation;

  /// No description provided for @auditStatusDraft.
  ///
  /// In vi, this message translates to:
  /// **'Nháp'**
  String get auditStatusDraft;

  /// No description provided for @auditStatusPending.
  ///
  /// In vi, this message translates to:
  /// **'Chờ duyệt'**
  String get auditStatusPending;

  /// No description provided for @auditStatusApproved.
  ///
  /// In vi, this message translates to:
  /// **'Đã duyệt'**
  String get auditStatusApproved;

  /// No description provided for @auditStatusRejected.
  ///
  /// In vi, this message translates to:
  /// **'Đã từ chối'**
  String get auditStatusRejected;

  /// No description provided for @auditStatusPaid.
  ///
  /// In vi, this message translates to:
  /// **'Đã chi'**
  String get auditStatusPaid;

  /// No description provided for @auditStatusCancelled.
  ///
  /// In vi, this message translates to:
  /// **'Đã hủy'**
  String get auditStatusCancelled;

  /// No description provided for @auditStatusActive.
  ///
  /// In vi, this message translates to:
  /// **'Đang hoạt động'**
  String get auditStatusActive;

  /// No description provided for @auditStatusLeft.
  ///
  /// In vi, this message translates to:
  /// **'Đã rời CLB'**
  String get auditStatusLeft;

  /// No description provided for @auditStatusRemoved.
  ///
  /// In vi, this message translates to:
  /// **'Đã mời khỏi CLB'**
  String get auditStatusRemoved;

  /// No description provided for @auditStatusBanned.
  ///
  /// In vi, this message translates to:
  /// **'Bị chặn'**
  String get auditStatusBanned;

  /// No description provided for @auditStatusOpen.
  ///
  /// In vi, this message translates to:
  /// **'Đang mở'**
  String get auditStatusOpen;

  /// No description provided for @auditStatusFinished.
  ///
  /// In vi, this message translates to:
  /// **'Đã kết thúc'**
  String get auditStatusFinished;

  /// No description provided for @auditStatusSettled.
  ///
  /// In vi, this message translates to:
  /// **'Đã tất toán'**
  String get auditStatusSettled;

  /// No description provided for @auditStatusConfirmed.
  ///
  /// In vi, this message translates to:
  /// **'Đã xác nhận'**
  String get auditStatusConfirmed;

  /// No description provided for @auditStatusVoid.
  ///
  /// In vi, this message translates to:
  /// **'Đã hủy trận'**
  String get auditStatusVoid;

  /// No description provided for @auditStatusUnmatched.
  ///
  /// In vi, this message translates to:
  /// **'Chưa khớp'**
  String get auditStatusUnmatched;

  /// No description provided for @auditStatusIgnored.
  ///
  /// In vi, this message translates to:
  /// **'Đã bỏ qua'**
  String get auditStatusIgnored;

  /// No description provided for @auditStatusManual.
  ///
  /// In vi, this message translates to:
  /// **'Khớp thủ công'**
  String get auditStatusManual;

  /// No description provided for @auditStatusExpired.
  ///
  /// In vi, this message translates to:
  /// **'Hết hạn'**
  String get auditStatusExpired;

  /// No description provided for @auditStatusWaived.
  ///
  /// In vi, this message translates to:
  /// **'Đã miễn'**
  String get auditStatusWaived;

  /// No description provided for @auditFieldStatus.
  ///
  /// In vi, this message translates to:
  /// **'Trạng thái'**
  String get auditFieldStatus;

  /// No description provided for @auditFieldAmount.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền'**
  String get auditFieldAmount;

  /// No description provided for @auditFieldApprovals.
  ///
  /// In vi, this message translates to:
  /// **'Lượt đã duyệt'**
  String get auditFieldApprovals;

  /// No description provided for @auditFieldStep.
  ///
  /// In vi, this message translates to:
  /// **'Bước duyệt'**
  String get auditFieldStep;

  /// No description provided for @auditFieldRole.
  ///
  /// In vi, this message translates to:
  /// **'Vai trò'**
  String get auditFieldRole;

  /// No description provided for @auditFieldApprovalLimit.
  ///
  /// In vi, this message translates to:
  /// **'Hạn mức duyệt'**
  String get auditFieldApprovalLimit;

  /// No description provided for @auditFieldNote.
  ///
  /// In vi, this message translates to:
  /// **'Ghi chú'**
  String get auditFieldNote;

  /// No description provided for @auditFieldTotal.
  ///
  /// In vi, this message translates to:
  /// **'Tổng chi phí'**
  String get auditFieldTotal;

  /// No description provided for @auditFieldPerHead.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi người'**
  String get auditFieldPerHead;

  /// No description provided for @auditFieldRejectReason.
  ///
  /// In vi, this message translates to:
  /// **'Lý do từ chối'**
  String get auditFieldRejectReason;

  /// No description provided for @auditFieldCode.
  ///
  /// In vi, this message translates to:
  /// **'Mã'**
  String get auditFieldCode;

  /// No description provided for @auditFieldTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tiêu đề'**
  String get auditFieldTitle;

  /// No description provided for @auditFieldRating.
  ///
  /// In vi, this message translates to:
  /// **'Elo'**
  String get auditFieldRating;

  /// No description provided for @auditFieldDelta.
  ///
  /// In vi, this message translates to:
  /// **'Thay đổi Elo'**
  String get auditFieldDelta;

  /// No description provided for @auditFieldStanding.
  ///
  /// In vi, this message translates to:
  /// **'Tình trạng'**
  String get auditFieldStanding;

  /// No description provided for @memberAccessNoDebtLive.
  ///
  /// In vi, this message translates to:
  /// **'Không có khoản nợ quỹ quá hạn'**
  String get memberAccessNoDebtLive;

  /// No description provided for @profileEditAvatarSoon.
  ///
  /// In vi, this message translates to:
  /// **'Đổi ảnh đại diện sắp có ở bản cập nhật tới'**
  String get profileEditAvatarSoon;

  /// No description provided for @profileEditAvatarSoonSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Đổi ảnh đại diện, sắp có'**
  String get profileEditAvatarSoonSemantics;

  /// No description provided for @profileEditAvatarUpdated.
  ///
  /// In vi, this message translates to:
  /// **'Đã cập nhật ảnh đại diện'**
  String get profileEditAvatarUpdated;

  /// No description provided for @profileEditAvatarFailed.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đổi được ảnh đại diện. Thử lại sau nhé'**
  String get profileEditAvatarFailed;

  /// No description provided for @profileEditBirthdayHint.
  ///
  /// In vi, this message translates to:
  /// **'dd/mm/yyyy'**
  String get profileEditBirthdayHint;

  /// No description provided for @profileEditBirthdayInvalid.
  ///
  /// In vi, this message translates to:
  /// **'Nhập ngày theo dạng dd/mm/yyyy'**
  String get profileEditBirthdayInvalid;

  /// No description provided for @profileEditSelfRating.
  ///
  /// In vi, this message translates to:
  /// **'Trình độ tự đánh giá'**
  String get profileEditSelfRating;

  /// No description provided for @profileEditSelfRatingNote.
  ///
  /// In vi, this message translates to:
  /// **'Đổi được tới trận xếp hạng đầu tiên của mùa'**
  String get profileEditSelfRatingNote;

  /// No description provided for @profileEditNoChanges.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có thay đổi nào'**
  String get profileEditNoChanges;

  /// No description provided for @profileEditFixErrors.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra lại các ô báo đỏ'**
  String get profileEditFixErrors;

  /// No description provided for @profileEditFieldInvalid.
  ///
  /// In vi, this message translates to:
  /// **'Giá trị không hợp lệ'**
  String get profileEditFieldInvalid;

  /// No description provided for @profileEditPhoneMissing.
  ///
  /// In vi, this message translates to:
  /// **'Chưa thêm số điện thoại'**
  String get profileEditPhoneMissing;

  /// No description provided for @profileEditEmailMissing.
  ///
  /// In vi, this message translates to:
  /// **'Chưa thêm email'**
  String get profileEditEmailMissing;

  /// No description provided for @profileEditAddContact.
  ///
  /// In vi, this message translates to:
  /// **'Thêm'**
  String get profileEditAddContact;

  /// No description provided for @profileEditUnverified.
  ///
  /// In vi, this message translates to:
  /// **'Chưa xác thực'**
  String get profileEditUnverified;

  /// No description provided for @profileEditShowPhoneOnLive.
  ///
  /// In vi, this message translates to:
  /// **'Đang bật: thành viên các CLB của bạn thấy số của bạn.'**
  String get profileEditShowPhoneOnLive;

  /// No description provided for @profileEditShowPhoneOffLive.
  ///
  /// In vi, this message translates to:
  /// **'Đang tắt: chỉ ban quản trị CLB thấy số của bạn.'**
  String get profileEditShowPhoneOffLive;

  /// No description provided for @profileEditNoElo.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có Elo'**
  String get profileEditNoElo;

  /// No description provided for @settingsInviteMembers.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên CLB chung'**
  String get settingsInviteMembers;

  /// No description provided for @settingsInviteNobody.
  ///
  /// In vi, this message translates to:
  /// **'Không ai'**
  String get settingsInviteNobody;

  /// No description provided for @settingsInviteSub.
  ///
  /// In vi, this message translates to:
  /// **'Mã QR và mã mời công khai vẫn dùng được'**
  String get settingsInviteSub;

  /// No description provided for @settingsQuietHours.
  ///
  /// In vi, this message translates to:
  /// **'Giờ yên lặng'**
  String get settingsQuietHours;

  /// No description provided for @settingsQuietHoursRange.
  ///
  /// In vi, this message translates to:
  /// **'{start} – {end} · không gửi thông báo đẩy'**
  String settingsQuietHoursRange(String start, String end);

  /// No description provided for @settingsQuietHoursOff.
  ///
  /// In vi, this message translates to:
  /// **'Đang tắt'**
  String get settingsQuietHoursOff;

  /// No description provided for @settingsQuietStart.
  ///
  /// In vi, this message translates to:
  /// **'Bắt đầu giờ yên lặng'**
  String get settingsQuietStart;

  /// No description provided for @settingsQuietEnd.
  ///
  /// In vi, this message translates to:
  /// **'Kết thúc giờ yên lặng'**
  String get settingsQuietEnd;

  /// No description provided for @settingsQuietOnToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã bật giờ yên lặng'**
  String get settingsQuietOnToast;

  /// No description provided for @settingsQuietOffToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã tắt giờ yên lặng'**
  String get settingsQuietOffToast;

  /// No description provided for @settingsSaveFailed.
  ///
  /// In vi, this message translates to:
  /// **'Chưa lưu được: {message}'**
  String settingsSaveFailed(String message);

  /// No description provided for @settingsBlockListSoonToast.
  ///
  /// In vi, this message translates to:
  /// **'Danh sách chặn sắp có ở bản cập nhật tới'**
  String get settingsBlockListSoonToast;

  /// No description provided for @settingsLogoutSubtitleLive.
  ///
  /// In vi, this message translates to:
  /// **'Bạn sẽ cần đăng nhập lại trên máy này.'**
  String get settingsLogoutSubtitleLive;

  /// No description provided for @settingsNoContact.
  ///
  /// In vi, this message translates to:
  /// **'Chưa thêm SĐT hoặc email'**
  String get settingsNoContact;

  /// No description provided for @playerSafetySoonToast.
  ///
  /// In vi, this message translates to:
  /// **'Chặn và báo cáo sắp có ở bản cập nhật tới. Cần gấp, hãy báo ban quản trị CLB.'**
  String get playerSafetySoonToast;

  /// No description provided for @stepUpCodeFieldLabel.
  ///
  /// In vi, this message translates to:
  /// **'Mã xác thực 6 số'**
  String get stepUpCodeFieldLabel;

  /// No description provided for @walletBalanceSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Tổng quỹ đã ghi sổ: {amount}'**
  String walletBalanceSemantics(String amount);

  /// No description provided for @walletBalanceHiddenSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Tổng quỹ đã ghi sổ: đang ẩn'**
  String get walletBalanceHiddenSemantics;

  /// No description provided for @joinClubOnboardingDiscover.
  ///
  /// In vi, this message translates to:
  /// **'Tìm CLB gần bạn'**
  String get joinClubOnboardingDiscover;

  /// No description provided for @joinClubOnboardingDiscoverSub.
  ///
  /// In vi, this message translates to:
  /// **'Xem các CLB đang nhận thành viên'**
  String get joinClubOnboardingDiscoverSub;

  /// No description provided for @bookingSlotSemantics.
  ///
  /// In vi, this message translates to:
  /// **'{court}, {time}: {status}'**
  String bookingSlotSemantics(String court, String time, String status);

  /// No description provided for @bookingLegendMine.
  ///
  /// In vi, this message translates to:
  /// **'Của tôi'**
  String get bookingLegendMine;

  /// No description provided for @bookingLegendPast.
  ///
  /// In vi, this message translates to:
  /// **'Đã qua'**
  String get bookingLegendPast;

  /// No description provided for @bookingHoldInfo.
  ///
  /// In vi, this message translates to:
  /// **'Giữ chỗ {minutes} phút để xác nhận — chưa thu tiền sân.'**
  String bookingHoldInfo(int minutes);

  /// No description provided for @bookingForSession.
  ///
  /// In vi, this message translates to:
  /// **'Tạo buổi'**
  String get bookingForSession;

  /// No description provided for @bookingHold.
  ///
  /// In vi, this message translates to:
  /// **'Giữ chỗ'**
  String get bookingHold;

  /// No description provided for @bookingHoldTitle.
  ///
  /// In vi, this message translates to:
  /// **'Giữ chỗ sân'**
  String get bookingHoldTitle;

  /// No description provided for @bookingHoldSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Sân được giữ 10 phút. Trả tiền trực tiếp tại sân.'**
  String get bookingHoldSubtitle;

  /// No description provided for @bookingQuoteUpdated.
  ///
  /// In vi, this message translates to:
  /// **'Giá vừa cập nhật theo bảng giá mới của sân.'**
  String get bookingQuoteUpdated;

  /// No description provided for @bookingFor.
  ///
  /// In vi, this message translates to:
  /// **'Đặt cho'**
  String get bookingFor;

  /// No description provided for @bookingForMe.
  ///
  /// In vi, this message translates to:
  /// **'Cho tôi'**
  String get bookingForMe;

  /// No description provided for @bookingForMeHint.
  ///
  /// In vi, this message translates to:
  /// **'Đơn cá nhân, bạn xác nhận ở bước sau.'**
  String get bookingForMeHint;

  /// No description provided for @bookingForClubHint.
  ///
  /// In vi, this message translates to:
  /// **'Đặt nhân danh CLB để tạo buổi tại khung giờ này.'**
  String get bookingForClubHint;

  /// No description provided for @bookingHoldSubmit.
  ///
  /// In vi, this message translates to:
  /// **'Giữ chỗ 10 phút'**
  String get bookingHoldSubmit;

  /// No description provided for @bookingConfirmedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã xác nhận đặt sân'**
  String get bookingConfirmedToast;

  /// No description provided for @bookingCancelHoldTitle.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ giữ chỗ?'**
  String get bookingCancelHoldTitle;

  /// No description provided for @bookingCancelTitle.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ đặt sân?'**
  String get bookingCancelTitle;

  /// No description provided for @bookingCancelBody.
  ///
  /// In vi, this message translates to:
  /// **'Khung giờ sẽ được trả lại cho người khác đặt. Bạn không thể hoàn tác.'**
  String get bookingCancelBody;

  /// No description provided for @bookingCancelYes.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ đơn'**
  String get bookingCancelYes;

  /// No description provided for @bookingCancelledToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã huỷ đơn đặt sân'**
  String get bookingCancelledToast;

  /// No description provided for @bookingDetailTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đơn đặt sân'**
  String get bookingDetailTitle;

  /// No description provided for @bookingHoldLeft.
  ///
  /// In vi, this message translates to:
  /// **'Thời gian giữ chỗ còn lại'**
  String get bookingHoldLeft;

  /// No description provided for @bookingPriceTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chi tiết giá'**
  String get bookingPriceTitle;

  /// No description provided for @bookingTotal.
  ///
  /// In vi, this message translates to:
  /// **'Tổng cộng'**
  String get bookingTotal;

  /// No description provided for @bookingLinkedSession.
  ///
  /// In vi, this message translates to:
  /// **'Xem buổi chơi gắn với đơn này'**
  String get bookingLinkedSession;

  /// No description provided for @bookingExpiredTitle.
  ///
  /// In vi, this message translates to:
  /// **'Hết thời gian giữ chỗ'**
  String get bookingExpiredTitle;

  /// No description provided for @bookingExpiredBody.
  ///
  /// In vi, this message translates to:
  /// **'Khung giờ đã được trả lại. Chọn lại nếu sân vẫn còn trống.'**
  String get bookingExpiredBody;

  /// No description provided for @bookingPickAgain.
  ///
  /// In vi, this message translates to:
  /// **'Chọn lại khung giờ'**
  String get bookingPickAgain;

  /// No description provided for @bookingCancelHold.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ giữ chỗ'**
  String get bookingCancelHold;

  /// No description provided for @bookingCreateSessionHere.
  ///
  /// In vi, this message translates to:
  /// **'Tạo buổi ngay'**
  String get bookingCreateSessionHere;

  /// No description provided for @bookingConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận'**
  String get bookingConfirm;

  /// No description provided for @bookingCancel.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ đặt sân'**
  String get bookingCancel;

  /// No description provided for @bookingStatusHeld.
  ///
  /// In vi, this message translates to:
  /// **'Đang giữ'**
  String get bookingStatusHeld;

  /// No description provided for @bookingStatusConfirmed.
  ///
  /// In vi, this message translates to:
  /// **'Đã xác nhận'**
  String get bookingStatusConfirmed;

  /// No description provided for @bookingStatusCancelled.
  ///
  /// In vi, this message translates to:
  /// **'Đã huỷ'**
  String get bookingStatusCancelled;

  /// No description provided for @bookingStatusExpired.
  ///
  /// In vi, this message translates to:
  /// **'Hết hạn'**
  String get bookingStatusExpired;

  /// No description provided for @bookingSessionTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tạo buổi từ sân đã giữ'**
  String get bookingSessionTitle;

  /// No description provided for @bookingSessionHoldLeft.
  ///
  /// In vi, this message translates to:
  /// **'Còn {time} để tạo buổi trước khi hết giữ chỗ'**
  String bookingSessionHoldLeft(String time);

  /// No description provided for @bookingSessionTitleHint.
  ///
  /// In vi, this message translates to:
  /// **'Tên buổi, ví dụ: Cầu tối thứ 3'**
  String get bookingSessionTitleHint;

  /// No description provided for @bookingSessionSlots.
  ///
  /// In vi, this message translates to:
  /// **'Số chỗ'**
  String get bookingSessionSlots;

  /// No description provided for @bookingSessionGuests.
  ///
  /// In vi, this message translates to:
  /// **'Nhận khách ngoài CLB'**
  String get bookingSessionGuests;

  /// No description provided for @bookingSessionGuestsHint.
  ///
  /// In vi, this message translates to:
  /// **'Khách cần được duyệt trước khi vào buổi.'**
  String get bookingSessionGuestsHint;

  /// No description provided for @bookingSessionCourtFee.
  ///
  /// In vi, this message translates to:
  /// **'Tiền sân'**
  String get bookingSessionCourtFee;

  /// No description provided for @bookingSessionCourtFeeHint.
  ///
  /// In vi, this message translates to:
  /// **'Điền sẵn theo đơn đặt sân: {amount}'**
  String bookingSessionCourtFeeHint(String amount);

  /// No description provided for @bookingSessionSubmit.
  ///
  /// In vi, this message translates to:
  /// **'Tạo buổi'**
  String get bookingSessionSubmit;

  /// No description provided for @bookingSessionCreated.
  ///
  /// In vi, this message translates to:
  /// **'Đã tạo buổi tại sân đã giữ'**
  String get bookingSessionCreated;

  /// No description provided for @bookingMineTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đơn đặt sân'**
  String get bookingMineTitle;

  /// No description provided for @bookingTabUpcoming.
  ///
  /// In vi, this message translates to:
  /// **'Sắp tới'**
  String get bookingTabUpcoming;

  /// No description provided for @bookingTabHeld.
  ///
  /// In vi, this message translates to:
  /// **'Đang giữ'**
  String get bookingTabHeld;

  /// No description provided for @bookingTabPast.
  ///
  /// In vi, this message translates to:
  /// **'Đã qua'**
  String get bookingTabPast;

  /// No description provided for @bookingMineEmptyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có đơn nào'**
  String get bookingMineEmptyTitle;

  /// No description provided for @bookingMineEmptyBody.
  ///
  /// In vi, this message translates to:
  /// **'Chọn khung giờ trống ở sân đối tác để giữ chỗ và xác nhận ngay trong app.'**
  String get bookingMineEmptyBody;

  /// No description provided for @bookingFindCourt.
  ///
  /// In vi, this message translates to:
  /// **'Tìm sân'**
  String get bookingFindCourt;

  /// No description provided for @bookingFixedHoldChip.
  ///
  /// In vi, this message translates to:
  /// **'Giữ cố định'**
  String get bookingFixedHoldChip;

  /// No description provided for @bookingHoldUntil.
  ///
  /// In vi, this message translates to:
  /// **'Giữ đến {time}'**
  String bookingHoldUntil(String time);

  /// No description provided for @bookingSavedTitle.
  ///
  /// In vi, this message translates to:
  /// **'Sân đã lưu'**
  String get bookingSavedTitle;

  /// No description provided for @bookingSavedEmptyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa lưu sân nào'**
  String get bookingSavedEmptyTitle;

  /// No description provided for @bookingSavedEmptyBody.
  ///
  /// In vi, this message translates to:
  /// **'Bấm biểu tượng dấu trang ở trang chi tiết sân để lưu lại.'**
  String get bookingSavedEmptyBody;

  /// No description provided for @bookingPartnerChip.
  ///
  /// In vi, this message translates to:
  /// **'Đặt trong app'**
  String get bookingPartnerChip;

  /// No description provided for @bookingClubHoldBadge.
  ///
  /// In vi, this message translates to:
  /// **'{club} giữ {courts} · {days} {time}.'**
  String bookingClubHoldBadge(String club, String courts, String days, String time);

  /// No description provided for @bookingEloMismatch.
  ///
  /// In vi, this message translates to:
  /// **'Ngoài Elo của bạn'**
  String get bookingEloMismatch;

  /// No description provided for @bookingNotPartnerTitle.
  ///
  /// In vi, this message translates to:
  /// **'Sân chưa nhận đặt trong app'**
  String get bookingNotPartnerTitle;

  /// No description provided for @bookingNotPartnerBody.
  ///
  /// In vi, this message translates to:
  /// **'Gọi trực tiếp cho sân để đặt'**
  String get bookingNotPartnerBody;

  /// No description provided for @bookingReviewAnonymous.
  ///
  /// In vi, this message translates to:
  /// **'Người chơi'**
  String get bookingReviewAnonymous;

  /// No description provided for @bookingReviewBodyHint.
  ///
  /// In vi, this message translates to:
  /// **'Thảm, ánh sáng, chỗ gửi xe… (không bắt buộc)'**
  String get bookingReviewBodyHint;

  /// No description provided for @bookingReviewDelete.
  ///
  /// In vi, this message translates to:
  /// **'Xoá đánh giá'**
  String get bookingReviewDelete;

  /// No description provided for @bookingReviewDeleted.
  ///
  /// In vi, this message translates to:
  /// **'Đã xoá đánh giá'**
  String get bookingReviewDeleted;

  /// No description provided for @bookingReviewEdit.
  ///
  /// In vi, this message translates to:
  /// **'Sửa đánh giá'**
  String get bookingReviewEdit;

  /// No description provided for @bookingReviewMore.
  ///
  /// In vi, this message translates to:
  /// **'Xem thêm'**
  String get bookingReviewMore;

  /// No description provided for @bookingReviewNoneInApp.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có đánh giá nào trong app.'**
  String get bookingReviewNoneInApp;

  /// No description provided for @bookingReviewPickStars.
  ///
  /// In vi, this message translates to:
  /// **'Chọn số sao trước đã'**
  String get bookingReviewPickStars;

  /// No description provided for @bookingReviewSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu đánh giá'**
  String get bookingReviewSaved;

  /// No description provided for @bookingReviewStarsN.
  ///
  /// In vi, this message translates to:
  /// **'{n} sao'**
  String bookingReviewStarsN(int n);

  /// No description provided for @bookingReviewSubmit.
  ///
  /// In vi, this message translates to:
  /// **'Gửi đánh giá'**
  String get bookingReviewSubmit;

  /// No description provided for @courtHoldsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Giữ sân cố định'**
  String get courtHoldsTitle;

  /// No description provided for @courtHoldNew.
  ///
  /// In vi, this message translates to:
  /// **'Giữ sân mới'**
  String get courtHoldNew;

  /// No description provided for @courtHoldIntro.
  ///
  /// In vi, this message translates to:
  /// **'CLB giữ cùng sân, cùng khung giờ mỗi tuần được giảm 10% giá thuê. Lịch được tạo trước 8 tuần và tự gia hạn.'**
  String get courtHoldIntro;

  /// No description provided for @courtHoldsEmptyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa giữ sân cố định'**
  String get courtHoldsEmptyTitle;

  /// No description provided for @courtHoldsEmptyBody.
  ///
  /// In vi, this message translates to:
  /// **'Giữ sân hằng tuần ở sân đối tác để có giá ưu đãi và tạo buổi nhanh hơn.'**
  String get courtHoldsEmptyBody;

  /// No description provided for @courtHoldsEnded.
  ///
  /// In vi, this message translates to:
  /// **'Đã kết thúc'**
  String get courtHoldsEnded;

  /// No description provided for @courtHoldEndTitle.
  ///
  /// In vi, this message translates to:
  /// **'Kết thúc giữ sân?'**
  String get courtHoldEndTitle;

  /// No description provided for @courtHoldEndBody.
  ///
  /// In vi, this message translates to:
  /// **'{n, plural, =0{Không còn lượt nào sắp tới.} other{{n} lượt sắp tới chưa gắn buổi sẽ được huỷ và trả sân.}}'**
  String courtHoldEndBody(int n);

  /// No description provided for @courtHoldEndYes.
  ///
  /// In vi, this message translates to:
  /// **'Kết thúc từ hôm nay'**
  String get courtHoldEndYes;

  /// No description provided for @courtHoldEndedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã kết thúc giữ sân'**
  String get courtHoldEndedToast;

  /// No description provided for @courtHoldEnd.
  ///
  /// In vi, this message translates to:
  /// **'Kết thúc giữ sân'**
  String get courtHoldEnd;

  /// No description provided for @courtHoldWhen.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi {day} · {time}'**
  String courtHoldWhen(String day, String time);

  /// No description provided for @courtHoldRange.
  ///
  /// In vi, this message translates to:
  /// **'Từ {from} đến {to}'**
  String courtHoldRange(String from, String to);

  /// No description provided for @courtHoldPerSession.
  ///
  /// In vi, this message translates to:
  /// **'/buổi'**
  String get courtHoldPerSession;

  /// No description provided for @courtHoldUpcoming.
  ///
  /// In vi, this message translates to:
  /// **'{n} lượt đã đặt trước'**
  String courtHoldUpcoming(int n);

  /// No description provided for @courtHoldNext.
  ///
  /// In vi, this message translates to:
  /// **'lượt tới {date}'**
  String courtHoldNext(String date);

  /// No description provided for @courtHoldPickCourt.
  ///
  /// In vi, this message translates to:
  /// **'Chọn sân và ít nhất một sân con'**
  String get courtHoldPickCourt;

  /// No description provided for @courtHoldBadTime.
  ///
  /// In vi, this message translates to:
  /// **'Giờ kết thúc phải sau giờ bắt đầu'**
  String get courtHoldBadTime;

  /// No description provided for @courtHoldCreatedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã giữ sân: tạo {created} lượt{skipped, plural, =0{} other{, bỏ qua {skipped} tuần trùng}}'**
  String courtHoldCreatedToast(int created, int skipped);

  /// No description provided for @courtHoldConflictTitle.
  ///
  /// In vi, this message translates to:
  /// **'Một số tuần đã có người đặt'**
  String get courtHoldConflictTitle;

  /// No description provided for @courtHoldConflictBody.
  ///
  /// In vi, this message translates to:
  /// **'{n} lượt trùng với đơn đã có. Bạn có thể bỏ qua các tuần này và giữ những tuần còn lại.'**
  String courtHoldConflictBody(int n);

  /// No description provided for @courtHoldSkipConflicts.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ qua các tuần trùng'**
  String get courtHoldSkipConflicts;

  /// No description provided for @courtHoldSubmit.
  ///
  /// In vi, this message translates to:
  /// **'Giữ sân'**
  String get courtHoldSubmit;

  /// No description provided for @courtHoldVenue.
  ///
  /// In vi, this message translates to:
  /// **'Sân đối tác'**
  String get courtHoldVenue;

  /// No description provided for @courtHoldNoPartner.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có sân đối tác nào gần bạn.'**
  String get courtHoldNoPartner;

  /// No description provided for @courtHoldCourts.
  ///
  /// In vi, this message translates to:
  /// **'Sân con'**
  String get courtHoldCourts;

  /// No description provided for @courtHoldSchedule.
  ///
  /// In vi, this message translates to:
  /// **'Lịch hằng tuần'**
  String get courtHoldSchedule;

  /// No description provided for @courtHoldFrom.
  ///
  /// In vi, this message translates to:
  /// **'Từ'**
  String get courtHoldFrom;

  /// No description provided for @courtHoldTo.
  ///
  /// In vi, this message translates to:
  /// **'Đến'**
  String get courtHoldTo;

  /// No description provided for @courtHoldValidity.
  ///
  /// In vi, this message translates to:
  /// **'Thời hạn'**
  String get courtHoldValidity;

  /// No description provided for @courtHoldStartDate.
  ///
  /// In vi, this message translates to:
  /// **'Ngày bắt đầu'**
  String get courtHoldStartDate;

  /// No description provided for @courtHoldWeeks.
  ///
  /// In vi, this message translates to:
  /// **'{n} tuần'**
  String courtHoldWeeks(int n);

  /// No description provided for @courtHoldRules.
  ///
  /// In vi, this message translates to:
  /// **'Tối thiểu 4 tuần. Kết thúc bất cứ lúc nào: các lượt chưa gắn buổi sẽ được trả sân.'**
  String get courtHoldRules;

  /// No description provided for @profileCourtHoldsSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Sân, khung giờ CLB giữ mỗi tuần'**
  String get profileCourtHoldsSubtitle;

  /// No description provided for @profileMyBookingsSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Giữ chỗ, sắp tới, đã qua'**
  String get profileMyBookingsSubtitle;

  /// No description provided for @profileSavedVenuesSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Sân bạn đã đánh dấu'**
  String get profileSavedVenuesSubtitle;

  /// No description provided for @feedTypeMoment.
  ///
  /// In vi, this message translates to:
  /// **'Khoảnh khắc'**
  String get feedTypeMoment;

  /// No description provided for @feedTypeAnnouncement.
  ///
  /// In vi, this message translates to:
  /// **'Thông báo'**
  String get feedTypeAnnouncement;

  /// No description provided for @feedTypeFindPartner.
  ///
  /// In vi, this message translates to:
  /// **'Tìm kèo'**
  String get feedTypeFindPartner;

  /// No description provided for @feedTypeQa.
  ///
  /// In vi, this message translates to:
  /// **'Hỏi đáp'**
  String get feedTypeQa;

  /// No description provided for @feedHintMoment.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh pha cầu đẹp, khoảnh khắc trên sân. Gắn trận để mọi người xem Elo.'**
  String get feedHintMoment;

  /// No description provided for @feedHintAnnouncement.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ Chủ nhiệm và Ban chuyên môn đăng được. Có thể ghim lên đầu Bảng tin.'**
  String get feedHintAnnouncement;

  /// No description provided for @feedHintFindPartner.
  ///
  /// In vi, this message translates to:
  /// **'Thiếu mấy người, mấy giờ, khoảng Elo nào? Thành viên CLB sẽ thấy ngay.'**
  String get feedHintFindPartner;

  /// No description provided for @feedHintQa.
  ///
  /// In vi, this message translates to:
  /// **'Hỏi về vợt, cước, giày, kỹ thuật.'**
  String get feedHintQa;

  /// No description provided for @feedPlaceholderMoment.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay trên sân có gì vui?'**
  String get feedPlaceholderMoment;

  /// No description provided for @feedPlaceholderAnnouncement.
  ///
  /// In vi, this message translates to:
  /// **'Nội dung thông báo cho CLB…'**
  String get feedPlaceholderAnnouncement;

  /// No description provided for @feedPlaceholderFindPartner.
  ///
  /// In vi, this message translates to:
  /// **'Thiếu mấy người, mấy giờ, khoảng Elo nào?'**
  String get feedPlaceholderFindPartner;

  /// No description provided for @feedPlaceholderQa.
  ///
  /// In vi, this message translates to:
  /// **'Bạn muốn hỏi gì?'**
  String get feedPlaceholderQa;

  /// No description provided for @feedReactLike.
  ///
  /// In vi, this message translates to:
  /// **'Thích'**
  String get feedReactLike;

  /// No description provided for @feedReactFire.
  ///
  /// In vi, this message translates to:
  /// **'Cháy'**
  String get feedReactFire;

  /// No description provided for @feedReactShuttle.
  ///
  /// In vi, this message translates to:
  /// **'Đỉnh'**
  String get feedReactShuttle;

  /// No description provided for @feedReactHaha.
  ///
  /// In vi, this message translates to:
  /// **'Haha'**
  String get feedReactHaha;

  /// No description provided for @feedTimeMinutes.
  ///
  /// In vi, this message translates to:
  /// **'{n} phút trước'**
  String feedTimeMinutes(int n);

  /// No description provided for @feedTimeHours.
  ///
  /// In vi, this message translates to:
  /// **'{n} giờ trước'**
  String feedTimeHours(int n);

  /// No description provided for @feedTimeYesterday.
  ///
  /// In vi, this message translates to:
  /// **'Hôm qua {time}'**
  String feedTimeYesterday(String time);

  /// No description provided for @feedEdited.
  ///
  /// In vi, this message translates to:
  /// **'đã chỉnh sửa'**
  String get feedEdited;

  /// No description provided for @feedHiddenLabel.
  ///
  /// In vi, this message translates to:
  /// **'Đã bị ẩn'**
  String get feedHiddenLabel;

  /// No description provided for @feedHiddenReason.
  ///
  /// In vi, this message translates to:
  /// **'Đã bị ẩn · {reason}'**
  String feedHiddenReason(String reason);

  /// No description provided for @feedProcessingVideo.
  ///
  /// In vi, this message translates to:
  /// **'Đang xử lý video'**
  String get feedProcessingVideo;

  /// No description provided for @feedProcessingPhotos.
  ///
  /// In vi, this message translates to:
  /// **'Đang xử lý ảnh · chỉ bạn thấy bài này'**
  String get feedProcessingPhotos;

  /// No description provided for @feedMediaFailedLabel.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh hoặc video chưa đăng được · chỉ bạn thấy bài này'**
  String get feedMediaFailedLabel;

  /// No description provided for @feedPublicChip.
  ///
  /// In vi, this message translates to:
  /// **'Công khai'**
  String get feedPublicChip;

  /// No description provided for @feedMatchDisputed.
  ///
  /// In vi, this message translates to:
  /// **'Kết quả đang khiếu nại'**
  String get feedMatchDisputed;

  /// No description provided for @feedMatchVoid.
  ///
  /// In vi, this message translates to:
  /// **'Trận đã huỷ'**
  String get feedMatchVoid;

  /// No description provided for @feedMatchLose.
  ///
  /// In vi, this message translates to:
  /// **'THUA'**
  String get feedMatchLose;

  /// No description provided for @feedMatchRanked.
  ///
  /// In vi, this message translates to:
  /// **'Xếp hạng'**
  String get feedMatchRanked;

  /// No description provided for @feedViewLeaderboardShort.
  ///
  /// In vi, this message translates to:
  /// **'Xem BXH ›'**
  String get feedViewLeaderboardShort;

  /// No description provided for @feedMatchKind.
  ///
  /// In vi, this message translates to:
  /// **'{kind} · {mode}'**
  String feedMatchKind(String kind, String mode);

  /// No description provided for @feedStoriesTitle.
  ///
  /// In vi, this message translates to:
  /// **'Story 24h'**
  String get feedStoriesTitle;

  /// No description provided for @feedLoadMore.
  ///
  /// In vi, this message translates to:
  /// **'Xem bài cũ hơn'**
  String get feedLoadMore;

  /// No description provided for @feedSignInTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập để xem Bảng tin'**
  String get feedSignInTitle;

  /// No description provided for @feedSignInBody.
  ///
  /// In vi, this message translates to:
  /// **'Bảng tin chỉ dành cho thành viên CLB. Đăng nhập để xem bài, bình luận và thả cảm xúc.'**
  String get feedSignInBody;

  /// No description provided for @feedSignInCta.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập'**
  String get feedSignInCta;

  /// No description provided for @feedForbiddenTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bảng tin chỉ dành cho thành viên'**
  String get feedForbiddenTitle;

  /// No description provided for @feedEmptyAll.
  ///
  /// In vi, this message translates to:
  /// **'Bảng tin CLB chưa có bài nào'**
  String get feedEmptyAll;

  /// No description provided for @feedMenuTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tuỳ chọn bài viết'**
  String get feedMenuTitle;

  /// No description provided for @feedMenuEdit.
  ///
  /// In vi, this message translates to:
  /// **'Sửa bài'**
  String get feedMenuEdit;

  /// No description provided for @feedMenuDelete.
  ///
  /// In vi, this message translates to:
  /// **'Xoá bài'**
  String get feedMenuDelete;

  /// No description provided for @feedMenuPin.
  ///
  /// In vi, this message translates to:
  /// **'Ghim lên đầu Bảng tin'**
  String get feedMenuPin;

  /// No description provided for @feedMenuUnpin.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ ghim'**
  String get feedMenuUnpin;

  /// No description provided for @feedMenuHide.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn bài vi phạm'**
  String get feedMenuHide;

  /// No description provided for @feedMenuUnhide.
  ///
  /// In vi, this message translates to:
  /// **'Hiện lại bài'**
  String get feedMenuUnhide;

  /// No description provided for @feedMenuReport.
  ///
  /// In vi, this message translates to:
  /// **'Báo cáo'**
  String get feedMenuReport;

  /// No description provided for @feedPinnedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã ghim bài lên đầu Bảng tin'**
  String get feedPinnedToast;

  /// No description provided for @feedUnpinnedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã bỏ ghim'**
  String get feedUnpinnedToast;

  /// No description provided for @feedDeletedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã xoá bài'**
  String get feedDeletedToast;

  /// No description provided for @feedHiddenToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã ẩn bài. Tác giả sẽ nhận thông báo.'**
  String get feedHiddenToast;

  /// No description provided for @feedUnhiddenToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã hiện lại bài'**
  String get feedUnhiddenToast;

  /// No description provided for @feedEditedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu thay đổi'**
  String get feedEditedToast;

  /// No description provided for @feedReportedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi báo cáo. Cảm ơn bạn!'**
  String get feedReportedToast;

  /// No description provided for @feedDeleteTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xoá bài này?'**
  String get feedDeleteTitle;

  /// No description provided for @feedDeleteBody.
  ///
  /// In vi, this message translates to:
  /// **'Bình luận và cảm xúc của bài cũng ẩn theo. Không hoàn tác được.'**
  String get feedDeleteBody;

  /// No description provided for @feedEditTitle.
  ///
  /// In vi, this message translates to:
  /// **'Sửa bài viết'**
  String get feedEditTitle;

  /// No description provided for @feedEditNote.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ sửa được nội dung. Muốn đổi ảnh, hãy xoá bài và đăng lại.'**
  String get feedEditNote;

  /// No description provided for @feedHideTitle.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn bài vi phạm'**
  String get feedHideTitle;

  /// No description provided for @feedHideSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Tác giả sẽ nhận thông báo kèm lý do.'**
  String get feedHideSubtitle;

  /// No description provided for @feedHideSubmit.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn bài'**
  String get feedHideSubmit;

  /// No description provided for @feedHideCommentTitle.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn bình luận vi phạm'**
  String get feedHideCommentTitle;

  /// No description provided for @feedReasonSpam.
  ///
  /// In vi, this message translates to:
  /// **'Spam / quảng cáo'**
  String get feedReasonSpam;

  /// No description provided for @feedReasonHarassment.
  ///
  /// In vi, this message translates to:
  /// **'Quấy rối, xúc phạm'**
  String get feedReasonHarassment;

  /// No description provided for @feedReasonSensitive.
  ///
  /// In vi, this message translates to:
  /// **'Nội dung nhạy cảm'**
  String get feedReasonSensitive;

  /// No description provided for @feedReasonViolence.
  ///
  /// In vi, this message translates to:
  /// **'Bạo lực'**
  String get feedReasonViolence;

  /// No description provided for @feedReasonMisinformation.
  ///
  /// In vi, this message translates to:
  /// **'Thông tin sai'**
  String get feedReasonMisinformation;

  /// No description provided for @feedReasonOther.
  ///
  /// In vi, this message translates to:
  /// **'Khác'**
  String get feedReasonOther;

  /// No description provided for @feedReasonAuto.
  ///
  /// In vi, this message translates to:
  /// **'Hệ thống tự phát hiện'**
  String get feedReasonAuto;

  /// No description provided for @feedReportTitle.
  ///
  /// In vi, this message translates to:
  /// **'Báo cáo bài viết'**
  String get feedReportTitle;

  /// No description provided for @feedReportCommentTitle.
  ///
  /// In vi, this message translates to:
  /// **'Báo cáo bình luận'**
  String get feedReportCommentTitle;

  /// No description provided for @feedReportSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Tác giả không biết ai đã báo cáo.'**
  String get feedReportSubtitle;

  /// No description provided for @feedReportNoteHint.
  ///
  /// In vi, this message translates to:
  /// **'Ghi chú thêm (không bắt buộc)'**
  String get feedReportNoteHint;

  /// No description provided for @feedReportSubmit.
  ///
  /// In vi, this message translates to:
  /// **'Gửi báo cáo'**
  String get feedReportSubmit;

  /// No description provided for @feedErrPostEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Viết vài dòng hoặc thêm ảnh trước khi đăng nhé'**
  String get feedErrPostEmpty;

  /// No description provided for @feedErrBodyTooLong.
  ///
  /// In vi, this message translates to:
  /// **'Nội dung tối đa 1.000 ký tự'**
  String get feedErrBodyTooLong;

  /// No description provided for @feedErrMediaTooMany.
  ///
  /// In vi, this message translates to:
  /// **'Tối đa 10 ảnh mỗi bài'**
  String get feedErrMediaTooMany;

  /// No description provided for @feedErrMediaMixed.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi bài chỉ có ảnh hoặc 1 video, không trộn hai loại'**
  String get feedErrMediaMixed;

  /// No description provided for @feedErrTypeForbidden.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ Chủ nhiệm và Ban chuyên môn đăng được Thông báo'**
  String get feedErrTypeForbidden;

  /// No description provided for @feedErrMatchTag.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ gắn được trận đã xác nhận mà bạn tham gia'**
  String get feedErrMatchTag;

  /// No description provided for @feedErrTagInvalid.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ gắn được tối đa 10 thành viên cùng CLB'**
  String get feedErrTagInvalid;

  /// No description provided for @feedErrContentBlocked.
  ///
  /// In vi, this message translates to:
  /// **'Nội dung vi phạm quy tắc cộng đồng. Hãy sửa lại rồi đăng.'**
  String get feedErrContentBlocked;

  /// No description provided for @feedErrRateLimited.
  ///
  /// In vi, this message translates to:
  /// **'Bạn thao tác hơi nhanh. Thử lại sau ít phút.'**
  String get feedErrRateLimited;

  /// No description provided for @feedErrMediaNotReady.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh chưa xử lý xong, thử lại sau giây lát'**
  String get feedErrMediaNotReady;

  /// No description provided for @feedErrMediaFailed.
  ///
  /// In vi, this message translates to:
  /// **'Có ảnh không xử lý được. Hãy bỏ ảnh đó rồi đăng lại.'**
  String get feedErrMediaFailed;

  /// No description provided for @feedErrMediaTooLarge.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh tối đa 10 MB'**
  String get feedErrMediaTooLarge;

  /// No description provided for @feedErrMediaType.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ nhận ảnh JPEG, PNG, HEIC hoặc WebP'**
  String get feedErrMediaType;

  /// No description provided for @feedErrUploadExpired.
  ///
  /// In vi, this message translates to:
  /// **'Liên kết tải lên đã hết hạn, hãy thử lại'**
  String get feedErrUploadExpired;

  /// No description provided for @feedErrPinLimit.
  ///
  /// In vi, this message translates to:
  /// **'Đã có 3 bài ghim. Bỏ ghim bài cũ nhất trước nhé.'**
  String get feedErrPinLimit;

  /// No description provided for @feedErrPostHidden.
  ///
  /// In vi, this message translates to:
  /// **'Bài đang bị ẩn nên không ghim được'**
  String get feedErrPostHidden;

  /// No description provided for @feedErrReportDuplicate.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã báo cáo nội dung này rồi'**
  String get feedErrReportDuplicate;

  /// No description provided for @feedErrReportSelf.
  ///
  /// In vi, this message translates to:
  /// **'Không thể báo cáo nội dung của chính bạn'**
  String get feedErrReportSelf;

  /// No description provided for @feedErrCommentsDisabled.
  ///
  /// In vi, this message translates to:
  /// **'Bài này đã tắt bình luận'**
  String get feedErrCommentsDisabled;

  /// No description provided for @feedErrCommentInvalid.
  ///
  /// In vi, this message translates to:
  /// **'Bình luận từ 1 đến 500 ký tự'**
  String get feedErrCommentInvalid;

  /// No description provided for @feedErrRestricted.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang bị hạn chế đăng bài và bình luận do còn nợ quỹ CLB'**
  String get feedErrRestricted;

  /// No description provided for @feedErrForbidden.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ thành viên CLB xem được Bảng tin này'**
  String get feedErrForbidden;

  /// No description provided for @feedErrNotFound.
  ///
  /// In vi, this message translates to:
  /// **'Bài viết không còn nữa'**
  String get feedErrNotFound;

  /// No description provided for @feedErrReasonRequired.
  ///
  /// In vi, this message translates to:
  /// **'Chọn lý do trước nhé'**
  String get feedErrReasonRequired;

  /// No description provided for @feedErrPermission.
  ///
  /// In vi, this message translates to:
  /// **'Bạn không có quyền làm việc này'**
  String get feedErrPermission;

  /// No description provided for @feedPhotoCount.
  ///
  /// In vi, this message translates to:
  /// **'{n}/{max} ảnh'**
  String feedPhotoCount(int n, int max);

  /// No description provided for @feedPickPhotos.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ảnh'**
  String get feedPickPhotos;

  /// No description provided for @feedVideoSoon.
  ///
  /// In vi, this message translates to:
  /// **'Video · Sắp có'**
  String get feedVideoSoon;

  /// No description provided for @feedVideoComingSoonToast.
  ///
  /// In vi, this message translates to:
  /// **'Đăng video sẽ có ở bản cập nhật tới'**
  String get feedVideoComingSoonToast;

  /// No description provided for @feedAddPhotosTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thêm ảnh trên sân'**
  String get feedAddPhotosTitle;

  /// No description provided for @feedPhotoLimits.
  ///
  /// In vi, this message translates to:
  /// **'JPEG, PNG, HEIC, WebP · tối đa 10 ảnh, mỗi ảnh 10 MB'**
  String get feedPhotoLimits;

  /// No description provided for @feedPhotoTooBig.
  ///
  /// In vi, this message translates to:
  /// **'{name} lớn hơn 10 MB nên không thêm được'**
  String feedPhotoTooBig(String name);

  /// No description provided for @feedPhotoBadType.
  ///
  /// In vi, this message translates to:
  /// **'{name} không phải ảnh JPEG, PNG, HEIC hoặc WebP'**
  String feedPhotoBadType(String name);

  /// No description provided for @feedPhotoMaxReached.
  ///
  /// In vi, this message translates to:
  /// **'Tối đa 10 ảnh mỗi bài'**
  String get feedPhotoMaxReached;

  /// No description provided for @feedPhotoUploading.
  ///
  /// In vi, this message translates to:
  /// **'Đang tải {done}/{total} ảnh…'**
  String feedPhotoUploading(int done, int total);

  /// No description provided for @feedPhotoRemove.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ ảnh'**
  String get feedPhotoRemove;

  /// No description provided for @feedPhotoAdd.
  ///
  /// In vi, this message translates to:
  /// **'Thêm ảnh'**
  String get feedPhotoAdd;

  /// No description provided for @feedPhotoFailed.
  ///
  /// In vi, this message translates to:
  /// **'Lỗi · chạm để thử lại'**
  String get feedPhotoFailed;

  /// No description provided for @feedWaitUploads.
  ///
  /// In vi, this message translates to:
  /// **'Chờ ảnh tải xong'**
  String get feedWaitUploads;

  /// No description provided for @feedPosting.
  ///
  /// In vi, this message translates to:
  /// **'Đang đăng…'**
  String get feedPosting;

  /// No description provided for @feedCommentDeleted.
  ///
  /// In vi, this message translates to:
  /// **'Bình luận đã bị xoá'**
  String get feedCommentDeleted;

  /// No description provided for @feedCommentHidden.
  ///
  /// In vi, this message translates to:
  /// **'Bình luận đã bị ẩn'**
  String get feedCommentHidden;

  /// No description provided for @feedCommentEdited.
  ///
  /// In vi, this message translates to:
  /// **'đã sửa'**
  String get feedCommentEdited;

  /// No description provided for @feedMoreReplies.
  ///
  /// In vi, this message translates to:
  /// **'Xem thêm {n} trả lời'**
  String feedMoreReplies(int n);

  /// No description provided for @feedNoComments.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có bình luận. Hãy là người đầu tiên!'**
  String get feedNoComments;

  /// No description provided for @feedCommentsOff.
  ///
  /// In vi, this message translates to:
  /// **'Bài này đã tắt bình luận'**
  String get feedCommentsOff;

  /// No description provided for @feedCommentMenuTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tuỳ chọn bình luận'**
  String get feedCommentMenuTitle;

  /// No description provided for @feedCommentEdit.
  ///
  /// In vi, this message translates to:
  /// **'Sửa bình luận'**
  String get feedCommentEdit;

  /// No description provided for @feedCommentDelete.
  ///
  /// In vi, this message translates to:
  /// **'Xoá bình luận'**
  String get feedCommentDelete;

  /// No description provided for @feedCommentHide.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn bình luận'**
  String get feedCommentHide;

  /// No description provided for @feedCommentDeletedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã xoá bình luận'**
  String get feedCommentDeletedToast;

  /// No description provided for @feedCommentHiddenToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã ẩn bình luận'**
  String get feedCommentHiddenToast;

  /// No description provided for @feedCommentEditTitle.
  ///
  /// In vi, this message translates to:
  /// **'Sửa bình luận'**
  String get feedCommentEditTitle;

  /// No description provided for @feedLoadMoreComments.
  ///
  /// In vi, this message translates to:
  /// **'Xem thêm bình luận'**
  String get feedLoadMoreComments;

  /// No description provided for @feedReportsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Báo cáo nội dung'**
  String get feedReportsTitle;

  /// No description provided for @feedReportsEmptyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không có báo cáo nào'**
  String get feedReportsEmptyTitle;

  /// No description provided for @feedReportsEmptyBody.
  ///
  /// In vi, this message translates to:
  /// **'Khi thành viên báo cáo bài hoặc bình luận, bạn sẽ xử lý ở đây.'**
  String get feedReportsEmptyBody;

  /// No description provided for @feedReportsKeep.
  ///
  /// In vi, this message translates to:
  /// **'Giữ nguyên'**
  String get feedReportsKeep;

  /// No description provided for @feedReportsHide.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn'**
  String get feedReportsHide;

  /// No description provided for @feedReportsCount.
  ///
  /// In vi, this message translates to:
  /// **'{n} người báo cáo'**
  String feedReportsCount(int n);

  /// No description provided for @feedReportsAutoHidden.
  ///
  /// In vi, this message translates to:
  /// **'Đã tự ẩn tạm'**
  String get feedReportsAutoHidden;

  /// No description provided for @feedReportsResolvedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã xử lý báo cáo'**
  String get feedReportsResolvedToast;

  /// No description provided for @feedReportsEntry.
  ///
  /// In vi, this message translates to:
  /// **'Báo cáo chờ xử lý'**
  String get feedReportsEntry;

  /// No description provided for @feedReportTargetPost.
  ///
  /// In vi, this message translates to:
  /// **'Bài viết'**
  String get feedReportTargetPost;

  /// No description provided for @feedReportTargetComment.
  ///
  /// In vi, this message translates to:
  /// **'Bình luận'**
  String get feedReportTargetComment;

  /// No description provided for @feedReportTargetUser.
  ///
  /// In vi, this message translates to:
  /// **'Người dùng'**
  String get feedReportTargetUser;

  /// No description provided for @feedReportOpenPost.
  ///
  /// In vi, this message translates to:
  /// **'Xem bài'**
  String get feedReportOpenPost;

  /// No description provided for @feedNoMatches.
  ///
  /// In vi, this message translates to:
  /// **'Bạn chưa có trận đã xác nhận nào để gắn'**
  String get feedNoMatches;

  /// No description provided for @feedTagMax.
  ///
  /// In vi, this message translates to:
  /// **'Gắn tối đa 10 người'**
  String get feedTagMax;

  /// No description provided for @feedNoVenues.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tìm thấy sân nào'**
  String get feedNoVenues;

  /// No description provided for @feedHashtagSuggestions.
  ///
  /// In vi, this message translates to:
  /// **'#PhaCauCuaNgay,#GiaoLuu,#KeoToiNay'**
  String get feedHashtagSuggestions;

  /// No description provided for @feedDraftRestored.
  ///
  /// In vi, this message translates to:
  /// **'Đã mở lại bản nháp'**
  String get feedDraftRestored;

  /// No description provided for @feedSessionSlots.
  ///
  /// In vi, this message translates to:
  /// **'{taken}/{total}'**
  String feedSessionSlots(String taken, int total);

  /// No description provided for @feedReactionsA11y.
  ///
  /// In vi, this message translates to:
  /// **'{n} lượt thích'**
  String feedReactionsA11y(int n);

  /// No description provided for @feedPostedToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã đăng lên Bảng tin {club}'**
  String feedPostedToast(String club);

  /// No description provided for @feedPostedProcessingToast.
  ///
  /// In vi, this message translates to:
  /// **'Đã đăng · ảnh đang xử lý, chỉ bạn thấy bài cho tới khi xong'**
  String get feedPostedProcessingToast;

  /// No description provided for @clubOverviewNoPinned.
  ///
  /// In vi, this message translates to:
  /// **'CLB chưa ghim thông báo nào. Bài ghim trên Bảng tin sẽ hiện ở đây.'**
  String get clubOverviewNoPinned;

  /// No description provided for @postCommentSend.
  ///
  /// In vi, this message translates to:
  /// **'Gửi bình luận'**
  String get postCommentSend;

  /// No description provided for @feedReportsTabOpen.
  ///
  /// In vi, this message translates to:
  /// **'Chờ xử lý'**
  String get feedReportsTabOpen;

  /// No description provided for @feedReportsTabAll.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả'**
  String get feedReportsTabAll;

  /// No description provided for @feedReportStatusOpen.
  ///
  /// In vi, this message translates to:
  /// **'Chờ xử lý'**
  String get feedReportStatusOpen;

  /// No description provided for @feedReportStatusReviewed.
  ///
  /// In vi, this message translates to:
  /// **'Đã xem'**
  String get feedReportStatusReviewed;

  /// No description provided for @feedReportStatusActioned.
  ///
  /// In vi, this message translates to:
  /// **'Đã ẩn'**
  String get feedReportStatusActioned;

  /// No description provided for @feedReportStatusDismissed.
  ///
  /// In vi, this message translates to:
  /// **'Giữ nguyên'**
  String get feedReportStatusDismissed;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'vi':
      return AppLocalizationsVi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
