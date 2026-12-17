import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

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
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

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
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'FlatDesk Ops'**
  String get appName;

  /// No description provided for @tagline.
  ///
  /// In en, this message translates to:
  /// **'Run the platform: organizations, plans and support.'**
  String get tagline;

  /// No description provided for @signInTitle.
  ///
  /// In en, this message translates to:
  /// **'Operator sign in'**
  String get signInTitle;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @invalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email'**
  String get invalidEmail;

  /// No description provided for @required.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get required;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @notOperatorTitle.
  ///
  /// In en, this message translates to:
  /// **'This site is for platform operators'**
  String get notOperatorTitle;

  /// No description provided for @notOperatorBody.
  ///
  /// In en, this message translates to:
  /// **'Your account is not an operator account. Owners sign in on the FlatDesk admin website, residents on the resident app.'**
  String get notOperatorBody;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @navDashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get navDashboard;

  /// No description provided for @navOrganizations.
  ///
  /// In en, this message translates to:
  /// **'Organizations'**
  String get navOrganizations;

  /// No description provided for @navUsers.
  ///
  /// In en, this message translates to:
  /// **'Users & support'**
  String get navUsers;

  /// No description provided for @navAnnouncements.
  ///
  /// In en, this message translates to:
  /// **'Announcements'**
  String get navAnnouncements;

  /// No description provided for @navPlans.
  ///
  /// In en, this message translates to:
  /// **'Plans'**
  String get navPlans;

  /// No description provided for @navJobs.
  ///
  /// In en, this message translates to:
  /// **'Failed jobs'**
  String get navJobs;

  /// No description provided for @kpiOrganizations.
  ///
  /// In en, this message translates to:
  /// **'Organizations'**
  String get kpiOrganizations;

  /// No description provided for @kpiFlats.
  ///
  /// In en, this message translates to:
  /// **'Flats'**
  String get kpiFlats;

  /// No description provided for @kpiTenants.
  ///
  /// In en, this message translates to:
  /// **'Active tenants'**
  String get kpiTenants;

  /// No description provided for @kpiCollected.
  ///
  /// In en, this message translates to:
  /// **'Recorded this month'**
  String get kpiCollected;

  /// No description provided for @collectedCaption.
  ///
  /// In en, this message translates to:
  /// **'Rent and bill payments, all organizations'**
  String get collectedCaption;

  /// No description provided for @suspendedCount.
  ///
  /// In en, this message translates to:
  /// **'{n} suspended'**
  String suspendedCount(int n);

  /// No description provided for @residentLogins.
  ///
  /// In en, this message translates to:
  /// **'{n} resident logins'**
  String residentLogins(int n);

  /// No description provided for @newOrganizations.
  ///
  /// In en, this message translates to:
  /// **'New organizations per month'**
  String get newOrganizations;

  /// No description provided for @expiringSoon.
  ///
  /// In en, this message translates to:
  /// **'Plans ending in the next 7 days'**
  String get expiringSoon;

  /// No description provided for @noneExpiring.
  ///
  /// In en, this message translates to:
  /// **'None in the next 7 days.'**
  String get noneExpiring;

  /// No description provided for @endsOn.
  ///
  /// In en, this message translates to:
  /// **'Ends {date}'**
  String endsOn(String date);

  /// No description provided for @startsOn.
  ///
  /// In en, this message translates to:
  /// **'Starts {date}'**
  String startsOn(String date);

  /// No description provided for @allJobsOk.
  ///
  /// In en, this message translates to:
  /// **'No failed jobs'**
  String get allJobsOk;

  /// No description provided for @failedJobsCaption.
  ///
  /// In en, this message translates to:
  /// **'Open to retry'**
  String get failedJobsCaption;

  /// No description provided for @searchOrganizations.
  ///
  /// In en, this message translates to:
  /// **'Name, owner email or phone'**
  String get searchOrganizations;

  /// No description provided for @allPlans.
  ///
  /// In en, this message translates to:
  /// **'All plans'**
  String get allPlans;

  /// No description provided for @allStatuses.
  ///
  /// In en, this message translates to:
  /// **'All statuses'**
  String get allStatuses;

  /// No description provided for @active.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get active;

  /// No description provided for @suspended.
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get suspended;

  /// No description provided for @noOrganizations.
  ///
  /// In en, this message translates to:
  /// **'No organizations match.'**
  String get noOrganizations;

  /// No description provided for @organization.
  ///
  /// In en, this message translates to:
  /// **'Organization'**
  String get organization;

  /// No description provided for @owner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get owner;

  /// No description provided for @staff.
  ///
  /// In en, this message translates to:
  /// **'Staff'**
  String get staff;

  /// No description provided for @plan.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get plan;

  /// No description provided for @validTill.
  ///
  /// In en, this message translates to:
  /// **'Valid till'**
  String get validTill;

  /// No description provided for @lastActivity.
  ///
  /// In en, this message translates to:
  /// **'Last activity'**
  String get lastActivity;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @allOrganizations.
  ///
  /// In en, this message translates to:
  /// **'All organizations'**
  String get allOrganizations;

  /// No description provided for @suspend.
  ///
  /// In en, this message translates to:
  /// **'Suspend'**
  String get suspend;

  /// No description provided for @reactivate.
  ///
  /// In en, this message translates to:
  /// **'Reactivate'**
  String get reactivate;

  /// No description provided for @suspendBody.
  ///
  /// In en, this message translates to:
  /// **'Everyone in {name} loses access at once (owners see \"suspended\"). Why?'**
  String suspendBody(String name);

  /// No description provided for @reactivateBody.
  ///
  /// In en, this message translates to:
  /// **'{name} gets its access back. Why?'**
  String reactivateBody(String name);

  /// No description provided for @changePlan.
  ///
  /// In en, this message translates to:
  /// **'Change plan'**
  String get changePlan;

  /// No description provided for @pickValidTill.
  ///
  /// In en, this message translates to:
  /// **'Pick the end date'**
  String get pickValidTill;

  /// No description provided for @validTillDate.
  ///
  /// In en, this message translates to:
  /// **'Valid till {date}'**
  String validTillDate(String date);

  /// No description provided for @noEndDate.
  ///
  /// In en, this message translates to:
  /// **'No end date'**
  String get noEndDate;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @since.
  ///
  /// In en, this message translates to:
  /// **'Since {date}'**
  String since(String date);

  /// No description provided for @reasonWas.
  ///
  /// In en, this message translates to:
  /// **'Reason: {reason}'**
  String reasonWas(String reason);

  /// No description provided for @propertiesCount.
  ///
  /// In en, this message translates to:
  /// **'{n} properties'**
  String propertiesCount(int n);

  /// No description provided for @messagesThisMonth.
  ///
  /// In en, this message translates to:
  /// **'SMS / WhatsApp this month'**
  String get messagesThisMonth;

  /// No description provided for @ownerAndStaff.
  ///
  /// In en, this message translates to:
  /// **'Owner and staff'**
  String get ownerAndStaff;

  /// No description provided for @disabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get disabled;

  /// No description provided for @recentActivity.
  ///
  /// In en, this message translates to:
  /// **'Recent activity (who · what · when)'**
  String get recentActivity;

  /// No description provided for @noActivity.
  ///
  /// In en, this message translates to:
  /// **'No activity yet.'**
  String get noActivity;

  /// No description provided for @when.
  ///
  /// In en, this message translates to:
  /// **'When'**
  String get when;

  /// No description provided for @who.
  ///
  /// In en, this message translates to:
  /// **'Who'**
  String get who;

  /// No description provided for @what.
  ///
  /// In en, this message translates to:
  /// **'What'**
  String get what;

  /// No description provided for @operatorAction.
  ///
  /// In en, this message translates to:
  /// **'Operator: {op}'**
  String operatorAction(String op);

  /// No description provided for @entityAction.
  ///
  /// In en, this message translates to:
  /// **'{entity} {action}'**
  String entityAction(String entity, String action);

  /// No description provided for @usersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Find any account by mobile number, or owners and staff by name or email.'**
  String get usersSubtitle;

  /// No description provided for @searchUsers.
  ///
  /// In en, this message translates to:
  /// **'Mobile number, name or email'**
  String get searchUsers;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @noUsers.
  ///
  /// In en, this message translates to:
  /// **'No accounts match.'**
  String get noUsers;

  /// No description provided for @resident.
  ///
  /// In en, this message translates to:
  /// **'Resident'**
  String get resident;

  /// No description provided for @guard.
  ///
  /// In en, this message translates to:
  /// **'Guard'**
  String get guard;

  /// No description provided for @operator.
  ///
  /// In en, this message translates to:
  /// **'Operator'**
  String get operator;

  /// No description provided for @removed.
  ///
  /// In en, this message translates to:
  /// **'Removed'**
  String get removed;

  /// No description provided for @userDates.
  ///
  /// In en, this message translates to:
  /// **'Created {created} · last sign-in {last}'**
  String userDates(String created, String last);

  /// No description provided for @disableLogin.
  ///
  /// In en, this message translates to:
  /// **'Disable login'**
  String get disableLogin;

  /// No description provided for @enableLogin.
  ///
  /// In en, this message translates to:
  /// **'Enable login'**
  String get enableLogin;

  /// No description provided for @removeAccount.
  ///
  /// In en, this message translates to:
  /// **'Remove account'**
  String get removeAccount;

  /// No description provided for @disableBody.
  ///
  /// In en, this message translates to:
  /// **'{who} can\'t use the app from now on, until you enable the login again. Why?'**
  String disableBody(String who);

  /// No description provided for @enableBody.
  ///
  /// In en, this message translates to:
  /// **'{who} can sign in again. Why?'**
  String enableBody(String who);

  /// No description provided for @removeBody.
  ///
  /// In en, this message translates to:
  /// **'This resident account ({who}) is closed: its flats are unlinked and the number is free for a new invite. Their bills and payments stay with the owner. Why?'**
  String removeBody(String who);

  /// No description provided for @reason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get reason;

  /// No description provided for @reasonHint.
  ///
  /// In en, this message translates to:
  /// **'Kept in the audit log'**
  String get reasonHint;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @announcementsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A banner at the top of the owners\' admin website.'**
  String get announcementsSubtitle;

  /// No description provided for @newAnnouncement.
  ///
  /// In en, this message translates to:
  /// **'New announcement'**
  String get newAnnouncement;

  /// No description provided for @editAnnouncement.
  ///
  /// In en, this message translates to:
  /// **'Edit announcement'**
  String get editAnnouncement;

  /// No description provided for @message.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get message;

  /// No description provided for @audience.
  ///
  /// In en, this message translates to:
  /// **'Who sees it'**
  String get audience;

  /// No description provided for @allOwners.
  ///
  /// In en, this message translates to:
  /// **'All owners'**
  String get allOwners;

  /// No description provided for @planOwners.
  ///
  /// In en, this message translates to:
  /// **'Owners on {plan}'**
  String planOwners(String plan);

  /// No description provided for @noAnnouncements.
  ///
  /// In en, this message translates to:
  /// **'No announcements yet.'**
  String get noAnnouncements;

  /// No description provided for @ended.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get ended;

  /// No description provided for @scheduled.
  ///
  /// In en, this message translates to:
  /// **'Scheduled'**
  String get scheduled;

  /// No description provided for @live.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get live;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @planName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get planName;

  /// No description provided for @pricePerFlat.
  ///
  /// In en, this message translates to:
  /// **'Price per flat (₹ / month)'**
  String get pricePerFlat;

  /// No description provided for @maxFlatsBlank.
  ///
  /// In en, this message translates to:
  /// **'Max flats (blank = unlimited)'**
  String get maxFlatsBlank;

  /// No description provided for @monthlyMessages.
  ///
  /// In en, this message translates to:
  /// **'Messages per month'**
  String get monthlyMessages;

  /// No description provided for @features.
  ///
  /// In en, this message translates to:
  /// **'Features (comma separated)'**
  String get features;

  /// No description provided for @invalidNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a number'**
  String get invalidNumber;

  /// No description provided for @unlimited.
  ///
  /// In en, this message translates to:
  /// **'unlimited'**
  String get unlimited;

  /// No description provided for @planCaption.
  ///
  /// In en, this message translates to:
  /// **'{price} per flat · max {max} flats · {messages} messages / month'**
  String planCaption(String price, String max, int messages);

  /// No description provided for @queue.
  ///
  /// In en, this message translates to:
  /// **'Queue'**
  String get queue;

  /// No description provided for @type.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get type;

  /// No description provided for @error.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get error;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @navOwnerInvites.
  ///
  /// In en, this message translates to:
  /// **'Owner invites'**
  String get navOwnerInvites;

  /// No description provided for @ownerInvitesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Anyone can set up an organization on the owner website (FREE plan). An invite starts them on the plan you choose.'**
  String get ownerInvitesSubtitle;

  /// No description provided for @newOwnerInvite.
  ///
  /// In en, this message translates to:
  /// **'Invite an owner'**
  String get newOwnerInvite;

  /// No description provided for @noOwnerInvites.
  ///
  /// In en, this message translates to:
  /// **'No invites yet.'**
  String get noOwnerInvites;

  /// No description provided for @ownerName.
  ///
  /// In en, this message translates to:
  /// **'Owner\'s name'**
  String get ownerName;

  /// No description provided for @mobile.
  ///
  /// In en, this message translates to:
  /// **'Mobile number'**
  String get mobile;

  /// No description provided for @emailOrMobile.
  ///
  /// In en, this message translates to:
  /// **'Add an email or a mobile number'**
  String get emailOrMobile;

  /// No description provided for @invalidMobile.
  ///
  /// In en, this message translates to:
  /// **'Enter a 10-digit Indian mobile number'**
  String get invalidMobile;

  /// No description provided for @sendInvite.
  ///
  /// In en, this message translates to:
  /// **'Send invite'**
  String get sendInvite;

  /// No description provided for @inviteEmailSent.
  ///
  /// In en, this message translates to:
  /// **'Invite saved and emailed.'**
  String get inviteEmailSent;

  /// No description provided for @inviteEmailFailed.
  ///
  /// In en, this message translates to:
  /// **'Invite saved, but the email failed: copy the message and send it yourself.'**
  String get inviteEmailFailed;

  /// No description provided for @invitePending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get invitePending;

  /// No description provided for @inviteAccepted.
  ///
  /// In en, this message translates to:
  /// **'Joined'**
  String get inviteAccepted;

  /// No description provided for @inviteRevoked.
  ///
  /// In en, this message translates to:
  /// **'Revoked'**
  String get inviteRevoked;

  /// No description provided for @emailSent.
  ///
  /// In en, this message translates to:
  /// **'email sent'**
  String get emailSent;

  /// No description provided for @invitedOn.
  ///
  /// In en, this message translates to:
  /// **'invited {date}'**
  String invitedOn(String date);

  /// No description provided for @copyMessage.
  ///
  /// In en, this message translates to:
  /// **'Copy message'**
  String get copyMessage;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copied;

  /// No description provided for @resendEmail.
  ///
  /// In en, this message translates to:
  /// **'Resend email'**
  String get resendEmail;

  /// No description provided for @revokeInvite.
  ///
  /// In en, this message translates to:
  /// **'Revoke invite'**
  String get revokeInvite;

  /// No description provided for @revokeInviteBody.
  ///
  /// In en, this message translates to:
  /// **'{name} will no longer be able to set up an organization with this invite. Why?'**
  String revokeInviteBody(String name);

  /// No description provided for @ownerInviteMessage.
  ///
  /// In en, this message translates to:
  /// **'Hello {name}, you are invited to FlatDesk to manage your flats. Open {url} and sign in with {contact} (Google or mobile OTP), then finish the set-up.'**
  String ownerInviteMessage(String name, String url, String contact);

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @allApplications.
  ///
  /// In en, this message translates to:
  /// **'All applications'**
  String get allApplications;

  /// No description provided for @approvePolice.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get approvePolice;

  /// No description provided for @approveUpload.
  ///
  /// In en, this message translates to:
  /// **'Approve & upload certificate'**
  String get approveUpload;

  /// No description provided for @certificate.
  ///
  /// In en, this message translates to:
  /// **'Certificate'**
  String get certificate;

  /// No description provided for @cityTown.
  ///
  /// In en, this message translates to:
  /// **'Village / town / city'**
  String get cityTown;

  /// No description provided for @colony.
  ///
  /// In en, this message translates to:
  /// **'Colony / locality / area'**
  String get colony;

  /// No description provided for @country.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get country;

  /// No description provided for @dateOfBirth.
  ///
  /// In en, this message translates to:
  /// **'Date of birth'**
  String get dateOfBirth;

  /// No description provided for @dateOfLeaving.
  ///
  /// In en, this message translates to:
  /// **'Date of leaving'**
  String get dateOfLeaving;

  /// No description provided for @dateOfOccupancy.
  ///
  /// In en, this message translates to:
  /// **'Date of occupancy'**
  String get dateOfOccupancy;

  /// No description provided for @district.
  ///
  /// In en, this message translates to:
  /// **'District'**
  String get district;

  /// No description provided for @familyMembers.
  ///
  /// In en, this message translates to:
  /// **'Family members'**
  String get familyMembers;

  /// No description provided for @firstName.
  ///
  /// In en, this message translates to:
  /// **'First name'**
  String get firstName;

  /// No description provided for @flat.
  ///
  /// In en, this message translates to:
  /// **'Flat'**
  String get flat;

  /// No description provided for @fullNumberOnScan.
  ///
  /// In en, this message translates to:
  /// **'(full number: see the ID scan)'**
  String get fullNumberOnScan;

  /// No description provided for @gender.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get gender;

  /// No description provided for @houseNo.
  ///
  /// In en, this message translates to:
  /// **'House no.'**
  String get houseNo;

  /// No description provided for @idDocument.
  ///
  /// In en, this message translates to:
  /// **'Identity document'**
  String get idDocument;

  /// No description provided for @idScan.
  ///
  /// In en, this message translates to:
  /// **'ID scan'**
  String get idScan;

  /// No description provided for @lastName.
  ///
  /// In en, this message translates to:
  /// **'Last name'**
  String get lastName;

  /// No description provided for @middleName.
  ///
  /// In en, this message translates to:
  /// **'Middle name'**
  String get middleName;

  /// No description provided for @navPolice.
  ///
  /// In en, this message translates to:
  /// **'Police verification'**
  String get navPolice;

  /// No description provided for @noPolice.
  ///
  /// In en, this message translates to:
  /// **'No applications here.'**
  String get noPolice;

  /// No description provided for @none.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get none;

  /// No description provided for @occupation.
  ///
  /// In en, this message translates to:
  /// **'Occupation'**
  String get occupation;

  /// No description provided for @ownerInformation.
  ///
  /// In en, this message translates to:
  /// **'Owner information'**
  String get ownerInformation;

  /// No description provided for @permanentAddress.
  ///
  /// In en, this message translates to:
  /// **'Permanent address'**
  String get permanentAddress;

  /// No description provided for @personalInformation.
  ///
  /// In en, this message translates to:
  /// **'Tenant: personal information'**
  String get personalInformation;

  /// No description provided for @pincode.
  ///
  /// In en, this message translates to:
  /// **'Pincode'**
  String get pincode;

  /// No description provided for @policeOpsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Submit each application on the state police portal, then approve it with the certificate or reject it with a reason.'**
  String get policeOpsSubtitle;

  /// No description provided for @policeStation.
  ///
  /// In en, this message translates to:
  /// **'Police station'**
  String get policeStation;

  /// No description provided for @presentAddress.
  ///
  /// In en, this message translates to:
  /// **'Present address (rented flat)'**
  String get presentAddress;

  /// No description provided for @previousAddress.
  ///
  /// In en, this message translates to:
  /// **'Previous address'**
  String get previousAddress;

  /// No description provided for @purpose.
  ///
  /// In en, this message translates to:
  /// **'Purpose of tenancy'**
  String get purpose;

  /// No description provided for @rejectPolice.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get rejectPolice;

  /// No description provided for @rejectPoliceBody.
  ///
  /// In en, this message translates to:
  /// **'The tenant sees this reason and can fix the application and submit it again.'**
  String get rejectPoliceBody;

  /// No description provided for @relationType.
  ///
  /// In en, this message translates to:
  /// **'Relative'**
  String get relationType;

  /// No description provided for @rentedPremises.
  ///
  /// In en, this message translates to:
  /// **'Rented premises'**
  String get rentedPremises;

  /// No description provided for @stateName.
  ///
  /// In en, this message translates to:
  /// **'State'**
  String get stateName;

  /// No description provided for @streetName.
  ///
  /// In en, this message translates to:
  /// **'Street name'**
  String get streetName;

  /// No description provided for @submitted.
  ///
  /// In en, this message translates to:
  /// **'Submitted'**
  String get submitted;

  /// No description provided for @tehsil.
  ///
  /// In en, this message translates to:
  /// **'Tehsil / block / mandal'**
  String get tehsil;

  /// No description provided for @tenantPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get tenantPhoto;

  /// No description provided for @approvePoliceBody.
  ///
  /// In en, this message translates to:
  /// **'Upload \"{file}\" as the police verification certificate and mark the application verified? The tenant and the owner can then download it.'**
  String approvePoliceBody(String file);

  /// No description provided for @policeStatus.
  ///
  /// In en, this message translates to:
  /// **'{s, select, SUBMITTED{Submitted} APPROVED{Verified} REJECTED{Rejected} other{{s}}}'**
  String policeStatus(String s);

  /// No description provided for @relation.
  ///
  /// In en, this message translates to:
  /// **'{r, select, S_O{S/o} D_O{D/o} W_O{W/o} C_O{C/o} other{{r}}}'**
  String relation(String r);

  /// No description provided for @submittedOn.
  ///
  /// In en, this message translates to:
  /// **'submitted {date}'**
  String submittedOn(String date);

  /// No description provided for @agr.
  ///
  /// In en, this message translates to:
  /// **'{k, select, name{Full name (as on Aadhaar)} mobile{Mobile number linked to Aadhaar} email{Email} dateOfBirth{Date of birth} occupation{Occupation} address{Permanent address} aadhaarLast4{Aadhaar: last 4 digits} panLast4{PAN: last 4 characters} aadhaarKey{Aadhaar card} panKey{PAN card} photoKey{Passport-size photo} addressProofKey{Permanent address proof} ownershipKey{Ownership proof} electricityKey{Electricity bill} proofType{Type of ownership proof} SALE_DEED{Sale deed} INDEX_II{Index II} TAX_RECEIPT{Property tax receipt} startDate{Start date} endDate{End date} months{Period in months} rent{Monthly rent} deposit{Deposit} purpose{Purpose} RESIDENTIAL{Residential} COMMERCIAL{Commercial} lockInMonths{Lock-in (months)} noticeMonths{Notice period (months)} maintenance{Maintenance} INCLUDED{Included in the rent} TENANT{Paid by the tenant} NONE{Not applicable} maintenanceAmount{Maintenance per month} WAITING_TENANT{Waiting for tenant} SUBMITTED{Submitted} IN_PROCESS{In process} REGISTERED{Registered} REJECTED{Rejected} CANCELLED{Cancelled} terms{Terms} owner{Owner} tenantPart{Tenant} witness1{Witness 1 (owner)} witness2{Witness 2 (tenant)} property{Property} flat{Flat} area{Area (sq ft)} required{Required} badMobile{Enter a 10-digit Indian mobile number} badEmail{Enter a valid email} badLast4{Enter only the last 4 characters} needFile{Upload this document} upload{Upload} replace{Replace} uploaded{Uploaded} fileRule{PDF up to 10 MB, or JPG / PNG up to 5 MB} imageRule{JPG or PNG up to 5 MB} idHelp{Only the last 4 characters are saved. The full number is read from the document you upload.} other{{k}}}'**
  String agr(String k);

  /// No description provided for @navAgreements.
  ///
  /// In en, this message translates to:
  /// **'Rent agreements'**
  String get navAgreements;

  /// No description provided for @agreementsOpsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Register each agreement on the state portal, then upload the registered copy or reject it and say who must fix it.'**
  String get agreementsOpsSubtitle;

  /// No description provided for @noAgreements.
  ///
  /// In en, this message translates to:
  /// **'No rent agreements here.'**
  String get noAgreements;

  /// No description provided for @allAgreements.
  ///
  /// In en, this message translates to:
  /// **'All rent agreements'**
  String get allAgreements;

  /// No description provided for @markInProcess.
  ///
  /// In en, this message translates to:
  /// **'Mark in process'**
  String get markInProcess;

  /// No description provided for @registerAgreement.
  ///
  /// In en, this message translates to:
  /// **'Register & upload agreement'**
  String get registerAgreement;

  /// No description provided for @registerAgreementBody.
  ///
  /// In en, this message translates to:
  /// **'Upload \"{file}\" as the registered agreement? The owner and the tenant can then download it.'**
  String registerAgreementBody(String file);

  /// No description provided for @rejectAgreement.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get rejectAgreement;

  /// No description provided for @rejectAgreementBody.
  ///
  /// In en, this message translates to:
  /// **'The owner and the tenant see this reason. The person you pick can fix their part and submit again.'**
  String get rejectAgreementBody;

  /// No description provided for @whoFixes.
  ///
  /// In en, this message translates to:
  /// **'Who must fix it?'**
  String get whoFixes;

  /// No description provided for @fixOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get fixOwner;

  /// No description provided for @fixTenant.
  ///
  /// In en, this message translates to:
  /// **'Tenant'**
  String get fixTenant;

  /// No description provided for @waitingForFix.
  ///
  /// In en, this message translates to:
  /// **'Waiting for: {who}'**
  String waitingForFix(String who);

  /// No description provided for @registeredAgreement.
  ///
  /// In en, this message translates to:
  /// **'Registered agreement'**
  String get registeredAgreement;

  /// No description provided for @ownerLogin.
  ///
  /// In en, this message translates to:
  /// **'Owner login'**
  String get ownerLogin;

  /// No description provided for @tenantContact.
  ///
  /// In en, this message translates to:
  /// **'Tenant contact'**
  String get tenantContact;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
