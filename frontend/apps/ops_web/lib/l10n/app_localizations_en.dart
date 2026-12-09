// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'FlatDesk Ops';

  @override
  String get tagline => 'Run the platform: organizations, plans and support.';

  @override
  String get signInTitle => 'Operator sign in';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get invalidEmail => 'Enter a valid email';

  @override
  String get required => 'Required';

  @override
  String get signOut => 'Sign out';

  @override
  String get notOperatorTitle => 'This site is for platform operators';

  @override
  String get notOperatorBody =>
      'Your account is not an operator account. Owners sign in on the FlatDesk admin website, residents on the resident app.';

  @override
  String get tryAgain => 'Try again';

  @override
  String get navDashboard => 'Dashboard';

  @override
  String get navOrganizations => 'Organizations';

  @override
  String get navUsers => 'Users & support';

  @override
  String get navAnnouncements => 'Announcements';

  @override
  String get navPlans => 'Plans';

  @override
  String get navJobs => 'Failed jobs';

  @override
  String get kpiOrganizations => 'Organizations';

  @override
  String get kpiFlats => 'Flats';

  @override
  String get kpiTenants => 'Active tenants';

  @override
  String get kpiCollected => 'Recorded this month';

  @override
  String get collectedCaption => 'Rent and bill payments, all organizations';

  @override
  String suspendedCount(int n) {
    return '$n suspended';
  }

  @override
  String residentLogins(int n) {
    return '$n resident logins';
  }

  @override
  String get newOrganizations => 'New organizations per month';

  @override
  String get expiringSoon => 'Plans ending in the next 7 days';

  @override
  String get noneExpiring => 'None in the next 7 days.';

  @override
  String endsOn(String date) {
    return 'Ends $date';
  }

  @override
  String startsOn(String date) {
    return 'Starts $date';
  }

  @override
  String get allJobsOk => 'No failed jobs';

  @override
  String get failedJobsCaption => 'Open to retry';

  @override
  String get searchOrganizations => 'Name, owner email or phone';

  @override
  String get allPlans => 'All plans';

  @override
  String get allStatuses => 'All statuses';

  @override
  String get active => 'Active';

  @override
  String get suspended => 'Suspended';

  @override
  String get noOrganizations => 'No organizations match.';

  @override
  String get organization => 'Organization';

  @override
  String get owner => 'Owner';

  @override
  String get staff => 'Staff';

  @override
  String get plan => 'Plan';

  @override
  String get validTill => 'Valid till';

  @override
  String get lastActivity => 'Last activity';

  @override
  String get status => 'Status';

  @override
  String get allOrganizations => 'All organizations';

  @override
  String get suspend => 'Suspend';

  @override
  String get reactivate => 'Reactivate';

  @override
  String suspendBody(String name) {
    return 'Everyone in $name loses access at once (owners see \"suspended\"). Why?';
  }

  @override
  String reactivateBody(String name) {
    return '$name gets its access back. Why?';
  }

  @override
  String get changePlan => 'Change plan';

  @override
  String get pickValidTill => 'Pick the end date';

  @override
  String validTillDate(String date) {
    return 'Valid till $date';
  }

  @override
  String get noEndDate => 'No end date';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String since(String date) {
    return 'Since $date';
  }

  @override
  String reasonWas(String reason) {
    return 'Reason: $reason';
  }

  @override
  String propertiesCount(int n) {
    return '$n properties';
  }

  @override
  String get messagesThisMonth => 'SMS / WhatsApp this month';

  @override
  String get ownerAndStaff => 'Owner and staff';

  @override
  String get disabled => 'Disabled';

  @override
  String get recentActivity => 'Recent activity (who · what · when)';

  @override
  String get noActivity => 'No activity yet.';

  @override
  String get when => 'When';

  @override
  String get who => 'Who';

  @override
  String get what => 'What';

  @override
  String operatorAction(String op) {
    return 'Operator: $op';
  }

  @override
  String entityAction(String entity, String action) {
    return '$entity $action';
  }

  @override
  String get usersSubtitle =>
      'Find any account by mobile number, or owners and staff by name or email.';

  @override
  String get searchUsers => 'Mobile number, name or email';

  @override
  String get search => 'Search';

  @override
  String get noUsers => 'No accounts match.';

  @override
  String get resident => 'Resident';

  @override
  String get guard => 'Guard';

  @override
  String get operator => 'Operator';

  @override
  String get removed => 'Removed';

  @override
  String userDates(String created, String last) {
    return 'Created $created · last sign-in $last';
  }

  @override
  String get disableLogin => 'Disable login';

  @override
  String get enableLogin => 'Enable login';

  @override
  String get removeAccount => 'Remove account';

  @override
  String disableBody(String who) {
    return '$who can\'t use the app from now on, until you enable the login again. Why?';
  }

  @override
  String enableBody(String who) {
    return '$who can sign in again. Why?';
  }

  @override
  String removeBody(String who) {
    return 'This resident account ($who) is closed: its flats are unlinked and the number is free for a new invite. Their bills and payments stay with the owner. Why?';
  }

  @override
  String get reason => 'Reason';

  @override
  String get reasonHint => 'Kept in the audit log';

  @override
  String get done => 'Done';

  @override
  String get announcementsSubtitle =>
      'A banner at the top of the owners\' admin website.';

  @override
  String get newAnnouncement => 'New announcement';

  @override
  String get editAnnouncement => 'Edit announcement';

  @override
  String get message => 'Message';

  @override
  String get audience => 'Who sees it';

  @override
  String get allOwners => 'All owners';

  @override
  String planOwners(String plan) {
    return 'Owners on $plan';
  }

  @override
  String get noAnnouncements => 'No announcements yet.';

  @override
  String get ended => 'Ended';

  @override
  String get scheduled => 'Scheduled';

  @override
  String get live => 'Live';

  @override
  String get edit => 'Edit';

  @override
  String get delete => 'Delete';

  @override
  String get planName => 'Name';

  @override
  String get pricePerFlat => 'Price per flat (₹ / month)';

  @override
  String get maxFlatsBlank => 'Max flats (blank = unlimited)';

  @override
  String get monthlyMessages => 'Messages per month';

  @override
  String get features => 'Features (comma separated)';

  @override
  String get invalidNumber => 'Enter a number';

  @override
  String get unlimited => 'unlimited';

  @override
  String planCaption(String price, String max, int messages) {
    return '$price per flat · max $max flats · $messages messages / month';
  }

  @override
  String get queue => 'Queue';

  @override
  String get type => 'Type';

  @override
  String get error => 'Error';

  @override
  String get retry => 'Retry';

  @override
  String get navOwnerInvites => 'Owner invites';

  @override
  String get ownerInvitesSubtitle =>
      'Only people you invite can set up an organization on the owner website.';

  @override
  String get newOwnerInvite => 'Invite an owner';

  @override
  String get noOwnerInvites => 'No invites yet.';

  @override
  String get ownerName => 'Owner\'s name';

  @override
  String get mobile => 'Mobile number';

  @override
  String get emailOrMobile => 'Add an email or a mobile number';

  @override
  String get invalidMobile => 'Enter a 10-digit Indian mobile number';

  @override
  String get sendInvite => 'Send invite';

  @override
  String get inviteEmailSent => 'Invite saved and emailed.';

  @override
  String get inviteEmailFailed =>
      'Invite saved, but the email failed: copy the message and send it yourself.';

  @override
  String get invitePending => 'Pending';

  @override
  String get inviteAccepted => 'Joined';

  @override
  String get inviteRevoked => 'Revoked';

  @override
  String get emailSent => 'email sent';

  @override
  String invitedOn(String date) {
    return 'invited $date';
  }

  @override
  String get copyMessage => 'Copy message';

  @override
  String get copied => 'Copied';

  @override
  String get resendEmail => 'Resend email';

  @override
  String get revokeInvite => 'Revoke invite';

  @override
  String revokeInviteBody(String name) {
    return '$name will no longer be able to set up an organization with this invite. Why?';
  }

  @override
  String ownerInviteMessage(String name, String url, String contact) {
    return 'Hello $name, you are invited to FlatDesk to manage your flats. Open $url and sign in with $contact (Google, email or mobile OTP), then finish the set-up.';
  }
}
