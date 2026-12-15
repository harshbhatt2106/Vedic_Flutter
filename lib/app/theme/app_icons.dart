import 'package:flutter/material.dart';

/// Single source of truth for every icon in the app, so the whole UI uses
/// one consistent icon family (Material's rounded/outlined set) instead of a
/// scattershot mix. [x] is the resting/unselected state, [xFill] the
/// selected/active state — swapping weight on selection reads as a
/// deliberate micro-interaction rather than just a colour change.
class AppIcons {
  AppIcons._();

  static const dashboard = Icons.grid_view_rounded;
  static const dashboardFill = Icons.grid_view_rounded;
  static const profileReviews = Icons.fact_check_outlined;
  static const profileReviewsFill = Icons.fact_check_rounded;
  static const members = Icons.groups_outlined;
  static const membersFill = Icons.groups_rounded;
  static const reports = Icons.flag_outlined;
  static const reportsFill = Icons.flag_rounded;
  static const activityLog = Icons.history_rounded;
  static const activityLogFill = Icons.history_rounded;
  static const mentors = Icons.support_agent_outlined;
  static const mentorsFill = Icons.support_agent_rounded;
  static const mentorRequests = Icons.person_add_alt_outlined;
  static const mentorRequestsFill = Icons.person_add_rounded;
  static const masterData = Icons.account_tree_outlined;
  static const masterDataFill = Icons.account_tree_rounded;
  static const subscriptionPlans = Icons.workspace_premium_outlined;
  static const subscriptionPlansFill = Icons.workspace_premium_rounded;
  static const paymentHistory = Icons.receipt_long_outlined;
  static const paymentHistoryFill = Icons.receipt_long_rounded;
  static const advertisements = Icons.campaign_outlined;
  static const advertisementsFill = Icons.campaign_rounded;
  static const privacyPolicy = Icons.shield_outlined;
  static const privacyPolicyFill = Icons.shield_rounded;
  static const successStories = Icons.favorite_border_rounded;
  static const successStoriesFill = Icons.favorite_rounded;
  static const support = Icons.headset_mic_outlined;
  static const supportFill = Icons.headset_mic_rounded;
  static const settings = Icons.settings_outlined;
  static const settingsFill = Icons.settings_rounded;
  static const myProfile = Icons.person_outline_rounded;
  static const myProfileFill = Icons.person_rounded;
  static const signOut = Icons.logout_rounded;
  static const underConstruction = Icons.construction_rounded;
  static const search = Icons.search_rounded;
  static const verified = Icons.verified_outlined;
  static const taskDone = Icons.task_alt_rounded;
  static const chevronRight = Icons.chevron_right_rounded;
  static const chevronLeft = Icons.chevron_left_rounded;
  static const refresh = Icons.refresh_rounded;
  static const offline = Icons.cloud_off_rounded;
  static const removePerson = Icons.person_remove_outlined;
  static const filter = Icons.filter_alt_off_outlined;
  static const close = Icons.close_rounded;
  static const phone = Icons.phone_outlined;
  static const calendar = Icons.calendar_today_outlined;
  static const pause = Icons.pause_circle_outline_rounded;
  static const play = Icons.play_circle_outline_rounded;
  static const delete = Icons.delete_outline_rounded;
  static const copy = Icons.copy_outlined;
  static const eye = Icons.visibility_outlined;
  static const eyeOff = Icons.visibility_off_outlined;
  static const warning = Icons.priority_high_rounded;
  static const dot = Icons.circle;
  static const dateRange = Icons.event_outlined;
  static const emptyInbox = Icons.inbox_outlined;
  static const brokenImage = Icons.broken_image_outlined;
  static const noImage = Icons.image_not_supported_outlined;
  static const shield = Icons.verified_user_outlined;
}
