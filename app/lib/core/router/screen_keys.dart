import 'package:flutter/material.dart';

/// 라우터가 어떤 화면에 도달했는지 테스트에서 식별하기 위한 키. 실제 화면의
/// 루트 위젯이 이 키를 갖는다(자리 표시 화면이었을 때와 동일한 키를 유지).
class ScreenKeys {
  static const splash = Key('screen_splash');
  static const login = Key('screen_login');
  static const invite = Key('screen_invite');
  static const shopSelect = Key('screen_shop_select');
  static const home = Key('screen_home');
  static const settings = Key('screen_settings');
  static const settingsMembers = Key('screen_settings_members');
  static const settingsShop = Key('screen_settings_shop');
  static const settingsSchedule = Key('screen_settings_schedule');
  static const settingsMenus = Key('screen_settings_menus');
  static const settingsAccount = Key('screen_settings_account');
  static const settingsAccountWithdraw = Key(
    'screen_settings_account_withdraw',
  );
  static const registerCustomer = Key('screen_register_customer');
  static const customerEdit = Key('screen_customer_edit');
  static const petForm = Key('screen_pet_form');
  static const petDetail = Key('screen_pet_detail');
  static const registerVisit = Key('screen_register_visit');
  static const visitDraft = Key('screen_visit_draft');
  static const visitEdit = Key('screen_visit_edit');
  static const visitDetail = Key('screen_visit_detail');
  static const visitSeries = Key('screen_visit_series');
  static const visitRecord = Key('screen_visit_record');
  static const photoViewer = Key('screen_photo_viewer');
  static const reportPreview = Key('screen_report_preview');
  static const reportSettings = Key('screen_report_settings');
  static const trainingSettings = Key('screen_training_settings');
  static const trainingOptions = Key('screen_training_options');
  static const recordFields = Key('screen_record_fields');
  static const formSettings = Key('screen_form_settings');
  static const receivedIntake = Key('screen_received_intake');
  static const intakeAnswer = Key('screen_intake_answer');
  static const intakeRegister = Key('screen_intake_register');
  static const intakeQuestions = Key('screen_intake_questions');
  static const formTextEdit = Key('screen_form_text_edit');
  static const notificationSettings = Key('screen_notification_settings');
  static const revisitMessage = Key('screen_revisit_message');
  static const day = Key('screen_day');
  static const salesVisits = Key('screen_sales_visits');
  static const revisits = Key('screen_revisits');
  static const wrapUp = Key('screen_wrap_up');
  static const search = Key('screen_search');
  static const consentSign = Key('screen_consent_sign');
  static const consentSignatures = Key('screen_consent_signatures');
  static const sentForms = Key('screen_sent_forms');
}
