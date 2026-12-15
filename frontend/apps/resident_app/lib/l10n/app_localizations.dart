import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_mr.dart';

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
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('hi'),
    Locale('mr'),
  ];

  /// No description provided for @tagline.
  ///
  /// In en, this message translates to:
  /// **'Bills, payments, complaints and notices for your flat — in one place.'**
  String get tagline;

  /// No description provided for @genericError.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get genericError;

  /// No description provided for @offline.
  ///
  /// In en, this message translates to:
  /// **'No internet connection. Check it and try again.'**
  String get offline;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @required.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get required;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @submit.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get submit;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get seeAll;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @signInTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInTitle;

  /// No description provided for @signInHint.
  ///
  /// In en, this message translates to:
  /// **'Use your full name exactly as your owner saved it and your mobile number.'**
  String get signInHint;

  /// No description provided for @continueWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get continueWithGoogle;

  /// No description provided for @or.
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get or;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @invalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email'**
  String get invalidEmail;

  /// No description provided for @sendCode.
  ///
  /// In en, this message translates to:
  /// **'Send sign-in code'**
  String get sendCode;

  /// No description provided for @codeSentTo.
  ///
  /// In en, this message translates to:
  /// **'We sent a 6-digit code to {email}'**
  String codeSentTo(String email);

  /// No description provided for @code.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get code;

  /// No description provided for @verify.
  ///
  /// In en, this message translates to:
  /// **'Verify and sign in'**
  String get verify;

  /// No description provided for @useAnotherEmail.
  ///
  /// In en, this message translates to:
  /// **'Use another email'**
  String get useAnotherEmail;

  /// No description provided for @noInviteTitle.
  ///
  /// In en, this message translates to:
  /// **'No invite found'**
  String get noInviteTitle;

  /// No description provided for @noInviteBody.
  ///
  /// In en, this message translates to:
  /// **'Your owner has not given you access to a flat yet, or it was removed ({who}). Ask your owner to invite you again.'**
  String noInviteBody(String who);

  /// No description provided for @notResidentTitle.
  ///
  /// In en, this message translates to:
  /// **'This app is for residents'**
  String get notResidentTitle;

  /// No description provided for @notResidentBody.
  ///
  /// In en, this message translates to:
  /// **'You are signed in as an owner. Owners use the admin website.'**
  String get notResidentBody;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navBills.
  ///
  /// In en, this message translates to:
  /// **'Bills'**
  String get navBills;

  /// No description provided for @navComplaints.
  ///
  /// In en, this message translates to:
  /// **'Complaints'**
  String get navComplaints;

  /// No description provided for @navNotices.
  ///
  /// In en, this message translates to:
  /// **'Notices'**
  String get navNotices;

  /// No description provided for @navMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get navMore;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @yourFlats.
  ///
  /// In en, this message translates to:
  /// **'Your flats'**
  String get yourFlats;

  /// No description provided for @primaryTenant.
  ///
  /// In en, this message translates to:
  /// **'Main tenant'**
  String get primaryTenant;

  /// No description provided for @familyMember.
  ///
  /// In en, this message translates to:
  /// **'Family member'**
  String get familyMember;

  /// No description provided for @hello.
  ///
  /// In en, this message translates to:
  /// **'Hello, {name}'**
  String hello(String name);

  /// No description provided for @totalDue.
  ///
  /// In en, this message translates to:
  /// **'Total due'**
  String get totalDue;

  /// No description provided for @nextDue.
  ///
  /// In en, this message translates to:
  /// **'Next due date: {date}'**
  String nextDue(String date);

  /// No description provided for @allPaid.
  ///
  /// In en, this message translates to:
  /// **'No dues. You are all paid up!'**
  String get allPaid;

  /// No description provided for @payNow.
  ///
  /// In en, this message translates to:
  /// **'Pay now'**
  String get payNow;

  /// No description provided for @latestNotices.
  ///
  /// In en, this message translates to:
  /// **'Latest notices'**
  String get latestNotices;

  /// No description provided for @openComplaints.
  ///
  /// In en, this message translates to:
  /// **'Open complaints'**
  String get openComplaints;

  /// No description provided for @noNotices.
  ///
  /// In en, this message translates to:
  /// **'No notices yet'**
  String get noNotices;

  /// No description provided for @noOpenComplaints.
  ///
  /// In en, this message translates to:
  /// **'No open complaints'**
  String get noOpenComplaints;

  /// No description provided for @tabUnpaid.
  ///
  /// In en, this message translates to:
  /// **'Unpaid'**
  String get tabUnpaid;

  /// No description provided for @tabOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get tabOverdue;

  /// No description provided for @tabPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get tabPaid;

  /// No description provided for @noBills.
  ///
  /// In en, this message translates to:
  /// **'No bills here'**
  String get noBills;

  /// No description provided for @billNo.
  ///
  /// In en, this message translates to:
  /// **'Bill {no}'**
  String billNo(String no);

  /// No description provided for @dueOn.
  ///
  /// In en, this message translates to:
  /// **'Due {date}'**
  String dueOn(String date);

  /// No description provided for @issuedOn.
  ///
  /// In en, this message translates to:
  /// **'Issued {date}'**
  String issuedOn(String date);

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @paid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get paid;

  /// No description provided for @balance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get balance;

  /// No description provided for @lateFee.
  ///
  /// In en, this message translates to:
  /// **'Late fee'**
  String get lateFee;

  /// No description provided for @discount.
  ///
  /// In en, this message translates to:
  /// **'Discount'**
  String get discount;

  /// No description provided for @downloadPdf.
  ///
  /// In en, this message translates to:
  /// **'Download PDF'**
  String get downloadPdf;

  /// No description provided for @payAmount.
  ///
  /// In en, this message translates to:
  /// **'Pay {amount}'**
  String payAmount(String amount);

  /// No description provided for @amountToPay.
  ///
  /// In en, this message translates to:
  /// **'Amount to pay (₹)'**
  String get amountToPay;

  /// No description provided for @partialHint.
  ///
  /// In en, this message translates to:
  /// **'You can pay part of the bill now and the rest later.'**
  String get partialHint;

  /// No description provided for @amountTooHigh.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount up to {max}'**
  String amountTooHigh(String max);

  /// No description provided for @paymentDone.
  ///
  /// In en, this message translates to:
  /// **'Payment received'**
  String get paymentDone;

  /// No description provided for @receiptNo.
  ///
  /// In en, this message translates to:
  /// **'Receipt {no}'**
  String receiptNo(String no);

  /// No description provided for @downloadReceipt.
  ///
  /// In en, this message translates to:
  /// **'Download receipt'**
  String get downloadReceipt;

  /// No description provided for @payOffline.
  ///
  /// In en, this message translates to:
  /// **'Online payment is not available yet. Pay by UPI to {upi} and your owner will record it.'**
  String payOffline(String upi);

  /// No description provided for @payOfflineNoUpi.
  ///
  /// In en, this message translates to:
  /// **'Online payment is not available yet. Please pay your owner directly.'**
  String get payOfflineNoUpi;

  /// No description provided for @paymentHistory.
  ///
  /// In en, this message translates to:
  /// **'Payment history'**
  String get paymentHistory;

  /// No description provided for @noPayments.
  ///
  /// In en, this message translates to:
  /// **'No payments yet'**
  String get noPayments;

  /// No description provided for @deposit.
  ///
  /// In en, this message translates to:
  /// **'Security deposit'**
  String get deposit;

  /// No description provided for @depositLine.
  ///
  /// In en, this message translates to:
  /// **'Received {received} of {amount} · Refunded {refunded}'**
  String depositLine(String received, String amount, String refunded);

  /// No description provided for @invoiceStatus.
  ///
  /// In en, this message translates to:
  /// **'{status, select, UNPAID{Unpaid} PARTIAL{Part paid} PAID{Paid} OVERDUE{Overdue} CANCELLED{Cancelled} other{{status}}}'**
  String invoiceStatus(String status);

  /// No description provided for @noComplaints.
  ///
  /// In en, this message translates to:
  /// **'No complaints yet'**
  String get noComplaints;

  /// No description provided for @newComplaint.
  ///
  /// In en, this message translates to:
  /// **'New complaint'**
  String get newComplaint;

  /// No description provided for @category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// No description provided for @complaintCategory.
  ///
  /// In en, this message translates to:
  /// **'{c, select, PLUMBING{Plumbing} ELECTRICAL{Electrical} CARPENTRY{Carpentry} CLEANING{Cleaning} SECURITY{Security} LIFT{Lift} PAINTING{Painting} APPLIANCE{Appliance} OTHER{Other} other{{c}}}'**
  String complaintCategory(String c);

  /// No description provided for @complaintStatus.
  ///
  /// In en, this message translates to:
  /// **'{status, select, OPEN{Open} IN_PROGRESS{In progress} RESOLVED{Resolved} CLOSED{Closed} REOPENED{Reopened} other{{status}}}'**
  String complaintStatus(String status);

  /// No description provided for @title.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get title;

  /// No description provided for @describeProblem.
  ///
  /// In en, this message translates to:
  /// **'Describe the problem'**
  String get describeProblem;

  /// No description provided for @preferredVisit.
  ///
  /// In en, this message translates to:
  /// **'Preferred visit time (e.g. Sat 10–12)'**
  String get preferredVisit;

  /// No description provided for @addPhotos.
  ///
  /// In en, this message translates to:
  /// **'Add photos ({count}/5)'**
  String addPhotos(int count);

  /// No description provided for @conversation.
  ///
  /// In en, this message translates to:
  /// **'Conversation'**
  String get conversation;

  /// No description provided for @writeMessage.
  ///
  /// In en, this message translates to:
  /// **'Write a message'**
  String get writeMessage;

  /// No description provided for @noMessages.
  ///
  /// In en, this message translates to:
  /// **'No messages yet. Your owner will reply here.'**
  String get noMessages;

  /// No description provided for @isItFixed.
  ///
  /// In en, this message translates to:
  /// **'Is the problem fixed?'**
  String get isItFixed;

  /// No description provided for @yesFixed.
  ///
  /// In en, this message translates to:
  /// **'Yes, it is fixed'**
  String get yesFixed;

  /// No description provided for @notFixed.
  ///
  /// In en, this message translates to:
  /// **'No, reopen it'**
  String get notFixed;

  /// No description provided for @rateService.
  ///
  /// In en, this message translates to:
  /// **'Rate the service'**
  String get rateService;

  /// No description provided for @feedback.
  ///
  /// In en, this message translates to:
  /// **'Feedback (optional)'**
  String get feedback;

  /// No description provided for @youRated.
  ///
  /// In en, this message translates to:
  /// **'You rated {rating}/5'**
  String youRated(int rating);

  /// No description provided for @raisedOn.
  ///
  /// In en, this message translates to:
  /// **'Raised {date}'**
  String raisedOn(String date);

  /// No description provided for @you.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get you;

  /// No description provided for @owner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get owner;

  /// No description provided for @noticesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No notices yet'**
  String get noticesEmpty;

  /// No description provided for @newBadge.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get newBadge;

  /// No description provided for @noNotifications.
  ///
  /// In en, this message translates to:
  /// **'You are all caught up'**
  String get noNotifications;

  /// No description provided for @markAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get markAllRead;

  /// No description provided for @myFlats.
  ///
  /// In en, this message translates to:
  /// **'My flats'**
  String get myFlats;

  /// No description provided for @family.
  ///
  /// In en, this message translates to:
  /// **'Family members'**
  String get family;

  /// No description provided for @addFamily.
  ///
  /// In en, this message translates to:
  /// **'Add family member'**
  String get addFamily;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @relation.
  ///
  /// In en, this message translates to:
  /// **'Relation (e.g. Spouse)'**
  String get relation;

  /// No description provided for @mobile.
  ///
  /// In en, this message translates to:
  /// **'Mobile number (10 digits)'**
  String get mobile;

  /// No description provided for @invalidMobile.
  ///
  /// In en, this message translates to:
  /// **'Enter a 10-digit mobile number'**
  String get invalidMobile;

  /// No description provided for @emailOrPhone.
  ///
  /// In en, this message translates to:
  /// **'Add an email or a mobile number'**
  String get emailOrPhone;

  /// No description provided for @familyInvited.
  ///
  /// In en, this message translates to:
  /// **'Added. Give them the details below so they can sign in.'**
  String get familyInvited;

  /// No description provided for @familyEmpty.
  ///
  /// In en, this message translates to:
  /// **'No family members added'**
  String get familyEmpty;

  /// No description provided for @familyOnlyPrimary.
  ///
  /// In en, this message translates to:
  /// **'Only the main tenant can add family members.'**
  String get familyOnlyPrimary;

  /// No description provided for @invitePending.
  ///
  /// In en, this message translates to:
  /// **'Invite pending'**
  String get invitePending;

  /// No description provided for @joined.
  ///
  /// In en, this message translates to:
  /// **'Joined'**
  String get joined;

  /// No description provided for @lease.
  ///
  /// In en, this message translates to:
  /// **'My lease'**
  String get lease;

  /// No description provided for @leaseStart.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get leaseStart;

  /// No description provided for @leaseEnd.
  ///
  /// In en, this message translates to:
  /// **'End date'**
  String get leaseEnd;

  /// No description provided for @noEndDate.
  ///
  /// In en, this message translates to:
  /// **'Open-ended'**
  String get noEndDate;

  /// No description provided for @monthlyRent.
  ///
  /// In en, this message translates to:
  /// **'Monthly rent'**
  String get monthlyRent;

  /// No description provided for @noLease.
  ///
  /// In en, this message translates to:
  /// **'No active lease'**
  String get noLease;

  /// No description provided for @requestRenewal.
  ///
  /// In en, this message translates to:
  /// **'Request renewal'**
  String get requestRenewal;

  /// No description provided for @giveNotice.
  ///
  /// In en, this message translates to:
  /// **'Give notice to vacate'**
  String get giveNotice;

  /// No description provided for @newEndDate.
  ///
  /// In en, this message translates to:
  /// **'New end date'**
  String get newEndDate;

  /// No description provided for @moveOutDate.
  ///
  /// In en, this message translates to:
  /// **'Move-out date'**
  String get moveOutDate;

  /// No description provided for @pickDate.
  ///
  /// In en, this message translates to:
  /// **'Pick a date'**
  String get pickDate;

  /// No description provided for @noteOptional.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get noteOptional;

  /// No description provided for @requestSent.
  ///
  /// In en, this message translates to:
  /// **'Request sent to your owner'**
  String get requestSent;

  /// No description provided for @yourRequests.
  ///
  /// In en, this message translates to:
  /// **'Your requests'**
  String get yourRequests;

  /// No description provided for @leaseRequest.
  ///
  /// In en, this message translates to:
  /// **'{type, select, RENEW{Renewal} VACATE{Notice to vacate} other{{type}}} for {date}: {status, select, PENDING{waiting} APPROVED{approved} REJECTED{rejected} other{{status}}}'**
  String leaseRequest(String type, String date, String status);

  /// No description provided for @documents.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get documents;

  /// No description provided for @uploadDocument.
  ///
  /// In en, this message translates to:
  /// **'Upload document'**
  String get uploadDocument;

  /// No description provided for @docType.
  ///
  /// In en, this message translates to:
  /// **'{t, select, PASSPORT{Passport} AADHAAR{Aadhaar card} PAN{PAN card} SIGNATURE{Signature} AGREEMENT{Agreement} ID_PROOF{ID proof} POLICE_VERIFICATION{Police verification} PHOTO{Photo} OTHER{Other} other{{t}}}'**
  String docType(String t);

  /// No description provided for @docStatus.
  ///
  /// In en, this message translates to:
  /// **'{s, select, PENDING{Waiting for review} APPROVED{Approved} REJECTED{Rejected} other{{s}}}'**
  String docStatus(String s);

  /// No description provided for @noDocuments.
  ///
  /// In en, this message translates to:
  /// **'No documents yet'**
  String get noDocuments;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccount;

  /// No description provided for @deleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Your access ends now and your personal details are removed after 30 days. This cannot be undone.'**
  String get deleteConfirm;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @myProfile.
  ///
  /// In en, this message translates to:
  /// **'My profile & KYC'**
  String get myProfile;

  /// No description provided for @kycIntro.
  ///
  /// In en, this message translates to:
  /// **'Please fill in your details and upload Aadhaar, PAN, a photo and your signature. Your owner will check them.'**
  String get kycIntro;

  /// No description provided for @yourDetails.
  ///
  /// In en, this message translates to:
  /// **'Your details'**
  String get yourDetails;

  /// No description provided for @kycDocuments.
  ///
  /// In en, this message translates to:
  /// **'KYC documents'**
  String get kycDocuments;

  /// No description provided for @phone.
  ///
  /// In en, this message translates to:
  /// **'Mobile number (10 digits)'**
  String get phone;

  /// No description provided for @phoneInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a 10-digit mobile number'**
  String get phoneInvalid;

  /// No description provided for @permanentAddress.
  ///
  /// In en, this message translates to:
  /// **'Permanent address'**
  String get permanentAddress;

  /// No description provided for @occupation.
  ///
  /// In en, this message translates to:
  /// **'Occupation'**
  String get occupation;

  /// No description provided for @membersCount.
  ///
  /// In en, this message translates to:
  /// **'People living in the flat'**
  String get membersCount;

  /// No description provided for @emergencyName.
  ///
  /// In en, this message translates to:
  /// **'Emergency contact name'**
  String get emergencyName;

  /// No description provided for @emergencyPhone.
  ///
  /// In en, this message translates to:
  /// **'Emergency contact mobile'**
  String get emergencyPhone;

  /// No description provided for @saveDetails.
  ///
  /// In en, this message translates to:
  /// **'Save details'**
  String get saveDetails;

  /// No description provided for @notUploaded.
  ///
  /// In en, this message translates to:
  /// **'Not uploaded yet'**
  String get notUploaded;

  /// No description provided for @upload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get upload;

  /// No description provided for @replace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get replace;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @last4.
  ///
  /// In en, this message translates to:
  /// **'Last 4 characters'**
  String get last4;

  /// No description provided for @last4Hint.
  ///
  /// In en, this message translates to:
  /// **'Type only the last 4 characters of the number. We never store the full number.'**
  String get last4Hint;

  /// No description provided for @completeProfile.
  ///
  /// In en, this message translates to:
  /// **'Complete your profile'**
  String get completeProfile;

  /// No description provided for @completeProfileBody.
  ///
  /// In en, this message translates to:
  /// **'Add your details and KYC documents (Aadhaar, PAN, photo, signature).'**
  String get completeProfileBody;

  /// No description provided for @autofillAadhaar.
  ///
  /// In en, this message translates to:
  /// **'Fill from Aadhaar (scan QR)'**
  String get autofillAadhaar;

  /// No description provided for @autofillHint.
  ///
  /// In en, this message translates to:
  /// **'Upload a clear photo of the Aadhaar side with the QR code. Your name, date of birth, gender and address fill in automatically, and the photo is saved as your Aadhaar document.'**
  String get autofillHint;

  /// No description provided for @aadhaarFilled.
  ///
  /// In en, this message translates to:
  /// **'Details filled from your Aadhaar. Please check and save.'**
  String get aadhaarFilled;

  /// No description provided for @dateOfBirth.
  ///
  /// In en, this message translates to:
  /// **'Date of birth'**
  String get dateOfBirth;

  /// No description provided for @gender.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get gender;

  /// No description provided for @genderName.
  ///
  /// In en, this message translates to:
  /// **'{g, select, M{Male} F{Female} T{Transgender} other{{g}}}'**
  String genderName(String g);

  /// No description provided for @policeVerification.
  ///
  /// In en, this message translates to:
  /// **'Police verification'**
  String get policeVerification;

  /// No description provided for @policeStation.
  ///
  /// In en, this message translates to:
  /// **'Police station'**
  String get policeStation;

  /// No description provided for @optionalDocuments.
  ///
  /// In en, this message translates to:
  /// **'Other documents (optional)'**
  String get optionalDocuments;

  /// No description provided for @dashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboard;

  /// No description provided for @rentPaid.
  ///
  /// In en, this message translates to:
  /// **'Rent paid'**
  String get rentPaid;

  /// No description provided for @totalPaid.
  ///
  /// In en, this message translates to:
  /// **'Total paid'**
  String get totalPaid;

  /// No description provided for @thisYear.
  ///
  /// In en, this message translates to:
  /// **'This year'**
  String get thisYear;

  /// No description provided for @depositGiven.
  ///
  /// In en, this message translates to:
  /// **'Deposit given'**
  String get depositGiven;

  /// No description provided for @noDeposit.
  ///
  /// In en, this message translates to:
  /// **'No deposit'**
  String get noDeposit;

  /// No description provided for @ofAmount.
  ///
  /// In en, this message translates to:
  /// **'of {amount} agreed'**
  String ofAmount(String amount);

  /// No description provided for @paymentsLast12.
  ///
  /// In en, this message translates to:
  /// **'Rent paid · last 12 months'**
  String get paymentsLast12;

  /// No description provided for @leaseAndDeposit.
  ///
  /// In en, this message translates to:
  /// **'Lease & deposit'**
  String get leaseAndDeposit;

  /// No description provided for @depositAgreed.
  ///
  /// In en, this message translates to:
  /// **'Deposit agreed'**
  String get depositAgreed;

  /// No description provided for @depositRefunded.
  ///
  /// In en, this message translates to:
  /// **'Deposit refunded'**
  String get depositRefunded;

  /// No description provided for @depositHeld.
  ///
  /// In en, this message translates to:
  /// **'Held by owner'**
  String get depositHeld;

  /// No description provided for @noPaymentsYet.
  ///
  /// In en, this message translates to:
  /// **'No payments yet'**
  String get noPaymentsYet;

  /// No description provided for @highestMonth.
  ///
  /// In en, this message translates to:
  /// **'Highest month'**
  String get highestMonth;

  /// No description provided for @allPaidCheck.
  ///
  /// In en, this message translates to:
  /// **'All paid ✓'**
  String get allPaidCheck;

  /// No description provided for @overdueSince.
  ///
  /// In en, this message translates to:
  /// **'{amount} overdue since {date}'**
  String overdueSince(String amount, String date);

  /// No description provided for @dueBy.
  ///
  /// In en, this message translates to:
  /// **'Due by {date}'**
  String dueBy(String date);

  /// No description provided for @nextRent.
  ///
  /// In en, this message translates to:
  /// **'Next rent {amount} on {date}'**
  String nextRent(String amount, String date);

  /// No description provided for @rentLine.
  ///
  /// In en, this message translates to:
  /// **'Rent {amount} · due on the {day}'**
  String rentLine(String amount, String day);

  /// No description provided for @lastReceipt.
  ///
  /// In en, this message translates to:
  /// **'Last receipt {no}'**
  String lastReceipt(String no);

  /// No description provided for @minPart.
  ///
  /// In en, this message translates to:
  /// **'Pay at least {min}, or the full amount'**
  String minPart(String min);

  /// No description provided for @payByUpi.
  ///
  /// In en, this message translates to:
  /// **'Pay by UPI'**
  String get payByUpi;

  /// No description provided for @openUpiApp.
  ///
  /// In en, this message translates to:
  /// **'Open UPI app'**
  String get openUpiApp;

  /// No description provided for @upiPendingNote.
  ///
  /// In en, this message translates to:
  /// **'After paying, upload the screenshot here. Your bill shows as paid once the owner approves it.'**
  String get upiPendingNote;

  /// No description provided for @receiptLabel.
  ///
  /// In en, this message translates to:
  /// **'Receipt no.'**
  String get receiptLabel;

  /// No description provided for @amountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get amountLabel;

  /// No description provided for @methodLabel.
  ///
  /// In en, this message translates to:
  /// **'Method'**
  String get methodLabel;

  /// No description provided for @referenceLabel.
  ///
  /// In en, this message translates to:
  /// **'Reference'**
  String get referenceLabel;

  /// No description provided for @newBalance.
  ///
  /// In en, this message translates to:
  /// **'New balance'**
  String get newBalance;

  /// No description provided for @useAnotherNumber.
  ///
  /// In en, this message translates to:
  /// **'Use another number'**
  String get useAnotherNumber;

  /// No description provided for @resendCode.
  ///
  /// In en, this message translates to:
  /// **'Send the code again'**
  String get resendCode;

  /// No description provided for @searchNoMatch.
  ///
  /// In en, this message translates to:
  /// **'Nothing found for \"{q}\"'**
  String searchNoMatch(String q);

  /// No description provided for @myAccount.
  ///
  /// In en, this message translates to:
  /// **'My account'**
  String get myAccount;

  /// No description provided for @navPayments.
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get navPayments;

  /// No description provided for @myLease.
  ///
  /// In en, this message translates to:
  /// **'My lease'**
  String get myLease;

  /// No description provided for @profileSettings.
  ///
  /// In en, this message translates to:
  /// **'Profile & settings'**
  String get profileSettings;

  /// No description provided for @yourOwner.
  ///
  /// In en, this message translates to:
  /// **'Your owner'**
  String get yourOwner;

  /// No description provided for @raiseComplaint.
  ///
  /// In en, this message translates to:
  /// **'Raise complaint'**
  String get raiseComplaint;

  /// No description provided for @residentRole.
  ///
  /// In en, this message translates to:
  /// **'Resident'**
  String get residentRole;

  /// No description provided for @searchResident.
  ///
  /// In en, this message translates to:
  /// **'Search bills, receipts or notices'**
  String get searchResident;

  /// No description provided for @goodMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning, {name}'**
  String goodMorning(String name);

  /// No description provided for @goodAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon, {name}'**
  String goodAfternoon(String name);

  /// No description provided for @goodEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening, {name}'**
  String goodEvening(String name);

  /// No description provided for @amountOverdue.
  ///
  /// In en, this message translates to:
  /// **'{amount} overdue'**
  String amountOverdue(String amount);

  /// No description provided for @amountBy.
  ///
  /// In en, this message translates to:
  /// **'{amount} by {date}'**
  String amountBy(String amount, String date);

  /// No description provided for @plusMaintenance.
  ///
  /// In en, this message translates to:
  /// **'+ {amount} maintenance'**
  String plusMaintenance(String amount);

  /// No description provided for @securityDeposit.
  ///
  /// In en, this message translates to:
  /// **'Security deposit'**
  String get securityDeposit;

  /// No description provided for @heldSince.
  ///
  /// In en, this message translates to:
  /// **'Held since {date}'**
  String heldSince(String date);

  /// No description provided for @paidThisYear.
  ///
  /// In en, this message translates to:
  /// **'Paid this year'**
  String get paidThisYear;

  /// No description provided for @billsPaid.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No bills paid yet} =1{1 bill paid} other{{count} bills paid}}'**
  String billsPaid(int count);

  /// No description provided for @paidOnTime.
  ///
  /// In en, this message translates to:
  /// **'Paid on time'**
  String get paidOnTime;

  /// No description provided for @partOrLate.
  ///
  /// In en, this message translates to:
  /// **'Part / late'**
  String get partOrLate;

  /// No description provided for @unpaidBills.
  ///
  /// In en, this message translates to:
  /// **'Unpaid bills'**
  String get unpaidBills;

  /// No description provided for @allBills.
  ///
  /// In en, this message translates to:
  /// **'All bills'**
  String get allBills;

  /// No description provided for @balanceDueOn.
  ///
  /// In en, this message translates to:
  /// **'Balance · due {date}'**
  String balanceDueOn(String date);

  /// No description provided for @graceTill.
  ///
  /// In en, this message translates to:
  /// **'Grace till {date}'**
  String graceTill(String date);

  /// No description provided for @myComplaints.
  ///
  /// In en, this message translates to:
  /// **'My complaints'**
  String get myComplaints;

  /// No description provided for @active.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get active;

  /// No description provided for @daysLeft.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day left} other{{count} days left}}'**
  String daysLeft(int count);

  /// No description provided for @viewLease.
  ///
  /// In en, this message translates to:
  /// **'View lease'**
  String get viewLease;

  /// No description provided for @dueAcross.
  ///
  /// In en, this message translates to:
  /// **'{amount} due across {count, plural, =1{1 bill} other{{count} bills}}'**
  String dueAcross(String amount, int count);

  /// No description provided for @tabAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get tabAll;

  /// No description provided for @billColumn.
  ///
  /// In en, this message translates to:
  /// **'Bill'**
  String get billColumn;

  /// No description provided for @monthColumn.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get monthColumn;

  /// No description provided for @dueColumn.
  ///
  /// In en, this message translates to:
  /// **'Due'**
  String get dueColumn;

  /// No description provided for @statusColumn.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get statusColumn;

  /// No description provided for @paidByOn.
  ///
  /// In en, this message translates to:
  /// **'Paid {amount} by {mode} on {date}'**
  String paidByOn(String amount, String mode, String date);

  /// No description provided for @pdf.
  ///
  /// In en, this message translates to:
  /// **'PDF'**
  String get pdf;

  /// No description provided for @dateColumn.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get dateColumn;

  /// No description provided for @forColumn.
  ///
  /// In en, this message translates to:
  /// **'For'**
  String get forColumn;

  /// No description provided for @held.
  ///
  /// In en, this message translates to:
  /// **'Held'**
  String get held;

  /// No description provided for @depositNote.
  ///
  /// In en, this message translates to:
  /// **'Paid {date} · refundable when you move out, less any dues.'**
  String depositNote(String date);

  /// No description provided for @billed.
  ///
  /// In en, this message translates to:
  /// **'Billed'**
  String get billed;

  /// No description provided for @stillDue.
  ///
  /// In en, this message translates to:
  /// **'Still due'**
  String get stillDue;

  /// No description provided for @paymentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Payments & deposit'**
  String get paymentsTitle;

  /// No description provided for @paidThisYearReceipts.
  ///
  /// In en, this message translates to:
  /// **'{amount} paid this year · {count, plural, =1{1 receipt} other{{count} receipts}}'**
  String paidThisYearReceipts(String amount, int count);

  /// No description provided for @openResolved.
  ///
  /// In en, this message translates to:
  /// **'{open} open · {resolved} resolved'**
  String openResolved(int open, int resolved);

  /// No description provided for @tabOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get tabOpen;

  /// No description provided for @tabResolved.
  ///
  /// In en, this message translates to:
  /// **'Resolved'**
  String get tabResolved;

  /// No description provided for @stepRaised.
  ///
  /// In en, this message translates to:
  /// **'Raised'**
  String get stepRaised;

  /// No description provided for @stepAssigned.
  ///
  /// In en, this message translates to:
  /// **'Assigned'**
  String get stepAssigned;

  /// No description provided for @unreadCount.
  ///
  /// In en, this message translates to:
  /// **'{count} unread'**
  String unreadCount(int count);

  /// No description provided for @tabUnread.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get tabUnread;

  /// No description provided for @read.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get read;

  /// No description provided for @leasePeriod.
  ///
  /// In en, this message translates to:
  /// **'Lease period'**
  String get leasePeriod;

  /// No description provided for @rentDueOn.
  ///
  /// In en, this message translates to:
  /// **'Rent due on'**
  String get rentDueOn;

  /// No description provided for @everyMonth.
  ///
  /// In en, this message translates to:
  /// **'{day} of every month'**
  String everyMonth(String day);

  /// No description provided for @gracePeriod.
  ///
  /// In en, this message translates to:
  /// **'Grace period'**
  String get gracePeriod;

  /// No description provided for @daysCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String daysCount(int count);

  /// No description provided for @yearlyIncrease.
  ///
  /// In en, this message translates to:
  /// **'Yearly increase'**
  String get yearlyIncrease;

  /// No description provided for @terms.
  ///
  /// In en, this message translates to:
  /// **'Terms'**
  String get terms;

  /// No description provided for @peopleOnLease.
  ///
  /// In en, this message translates to:
  /// **'People on this lease'**
  String get peopleOnLease;

  /// No description provided for @movingOut.
  ///
  /// In en, this message translates to:
  /// **'Moving out?'**
  String get movingOut;

  /// No description provided for @movingOutBody.
  ///
  /// In en, this message translates to:
  /// **'Give at least 1 month\'s notice. Your deposit is refunded after the final bill, less any dues.'**
  String get movingOutBody;

  /// No description provided for @pendingReceipt.
  ///
  /// In en, this message translates to:
  /// **'Receipt pending'**
  String get pendingReceipt;

  /// No description provided for @reversal.
  ///
  /// In en, this message translates to:
  /// **'Reversed'**
  String get reversal;

  /// No description provided for @onlineNotSetUp.
  ///
  /// In en, this message translates to:
  /// **'Online payment isn\'t set up. Contact your owner.'**
  String get onlineNotSetUp;

  /// No description provided for @pendingLabel.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get pendingLabel;

  /// No description provided for @pendingCaption.
  ///
  /// In en, this message translates to:
  /// **'Due, not yet overdue'**
  String get pendingCaption;

  /// No description provided for @overdueCaption.
  ///
  /// In en, this message translates to:
  /// **'Past due date + grace'**
  String get overdueCaption;

  /// No description provided for @toPay.
  ///
  /// In en, this message translates to:
  /// **'To pay'**
  String get toPay;

  /// No description provided for @monthlyRecord.
  ///
  /// In en, this message translates to:
  /// **'Monthly payment record'**
  String get monthlyRecord;

  /// No description provided for @dueDateColumn.
  ///
  /// In en, this message translates to:
  /// **'Due date'**
  String get dueDateColumn;

  /// No description provided for @paidOnColumn.
  ///
  /// In en, this message translates to:
  /// **'Paid on'**
  String get paidOnColumn;

  /// No description provided for @receiptColumn.
  ///
  /// In en, this message translates to:
  /// **'Receipt'**
  String get receiptColumn;

  /// No description provided for @lateTag.
  ///
  /// In en, this message translates to:
  /// **'late'**
  String get lateTag;

  /// No description provided for @stPartPaid.
  ///
  /// In en, this message translates to:
  /// **'Part paid'**
  String get stPartPaid;

  /// No description provided for @stNotPaid.
  ///
  /// In en, this message translates to:
  /// **'Not paid'**
  String get stNotPaid;

  /// No description provided for @stUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get stUpcoming;

  /// No description provided for @stNoBill.
  ///
  /// In en, this message translates to:
  /// **'No bill'**
  String get stNoBill;

  /// No description provided for @depositToPayCaption.
  ///
  /// In en, this message translates to:
  /// **'{amount} still to pay'**
  String depositToPayCaption(String amount);

  /// No description provided for @payAll.
  ///
  /// In en, this message translates to:
  /// **'Pay all {amount}'**
  String payAll(String amount);

  /// No description provided for @navFamily.
  ///
  /// In en, this message translates to:
  /// **'Family'**
  String get navFamily;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// No description provided for @ownerPhoneLine.
  ///
  /// In en, this message translates to:
  /// **'{org} · {phone}'**
  String ownerPhoneLine(Object org, Object phone);

  /// No description provided for @noticeAuthor.
  ///
  /// In en, this message translates to:
  /// **'{name}, owner'**
  String noticeAuthor(Object name);

  /// No description provided for @hoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour ago} other{{count} hours ago}}'**
  String hoursAgo(num count);

  /// No description provided for @minutesAgo.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get minutesAgo;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @catGENERAL.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get catGENERAL;

  /// No description provided for @catMAINTENANCE.
  ///
  /// In en, this message translates to:
  /// **'Maintenance'**
  String get catMAINTENANCE;

  /// No description provided for @catMEETING.
  ///
  /// In en, this message translates to:
  /// **'Meeting'**
  String get catMEETING;

  /// No description provided for @catBILLING.
  ///
  /// In en, this message translates to:
  /// **'Billing'**
  String get catBILLING;

  /// No description provided for @overdueAmount.
  ///
  /// In en, this message translates to:
  /// **'{amount} overdue'**
  String overdueAmount(Object amount);

  /// No description provided for @billsPaidOnTime.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No bills paid on time yet} =1{1 bill paid on time} other{{count} bills paid on time}}'**
  String billsPaidOnTime(int count);

  /// No description provided for @payTitle.
  ///
  /// In en, this message translates to:
  /// **'Pay'**
  String get payTitle;

  /// No description provided for @backToBills.
  ///
  /// In en, this message translates to:
  /// **'← Back to bills'**
  String get backToBills;

  /// No description provided for @howMuch.
  ///
  /// In en, this message translates to:
  /// **'How much?'**
  String get howMuch;

  /// No description provided for @everythingDue.
  ///
  /// In en, this message translates to:
  /// **'Everything due'**
  String get everythingDue;

  /// No description provided for @billBalanceOption.
  ///
  /// In en, this message translates to:
  /// **'{bill} balance'**
  String billBalanceOption(Object bill);

  /// No description provided for @otherAmount.
  ///
  /// In en, this message translates to:
  /// **'Other amount'**
  String get otherAmount;

  /// No description provided for @otherAmountHint.
  ///
  /// In en, this message translates to:
  /// **'Part payment, min {amount}'**
  String otherAmountHint(Object amount);

  /// No description provided for @payWith.
  ///
  /// In en, this message translates to:
  /// **'Pay with'**
  String get payWith;

  /// No description provided for @payUpiSub.
  ///
  /// In en, this message translates to:
  /// **'GPay, PhonePe, Paytm'**
  String get payUpiSub;

  /// No description provided for @payCard.
  ///
  /// In en, this message translates to:
  /// **'Card'**
  String get payCard;

  /// No description provided for @payCardSub.
  ///
  /// In en, this message translates to:
  /// **'Debit or credit'**
  String get payCardSub;

  /// No description provided for @payNetbanking.
  ///
  /// In en, this message translates to:
  /// **'Net banking'**
  String get payNetbanking;

  /// No description provided for @payNetbankingSub.
  ///
  /// In en, this message translates to:
  /// **'All major banks'**
  String get payNetbankingSub;

  /// No description provided for @summary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get summary;

  /// No description provided for @flatLabel.
  ///
  /// In en, this message translates to:
  /// **'Flat'**
  String get flatLabel;

  /// No description provided for @payingFor.
  ///
  /// In en, this message translates to:
  /// **'Paying for'**
  String get payingFor;

  /// No description provided for @convenienceFee.
  ///
  /// In en, this message translates to:
  /// **'Convenience fee'**
  String get convenienceFee;

  /// No description provided for @youPay.
  ///
  /// In en, this message translates to:
  /// **'You pay'**
  String get youPay;

  /// No description provided for @securePayment.
  ///
  /// In en, this message translates to:
  /// **'Secure payment by Razorpay'**
  String get securePayment;

  /// No description provided for @allPayments.
  ///
  /// In en, this message translates to:
  /// **'← All payments'**
  String get allPayments;

  /// No description provided for @paymentReceipt.
  ///
  /// In en, this message translates to:
  /// **'Payment receipt'**
  String get paymentReceipt;

  /// No description provided for @backToDashboard.
  ///
  /// In en, this message translates to:
  /// **'Back to dashboard'**
  String get backToDashboard;

  /// No description provided for @paymentSuccessful.
  ///
  /// In en, this message translates to:
  /// **'Payment successful'**
  String get paymentSuccessful;

  /// No description provided for @stillDueLine.
  ///
  /// In en, this message translates to:
  /// **'Still due: {amount}, by {date}.'**
  String stillDueLine(Object amount, Object date);

  /// No description provided for @paidBy.
  ///
  /// In en, this message translates to:
  /// **'Paid by'**
  String get paidBy;

  /// No description provided for @forBill.
  ///
  /// In en, this message translates to:
  /// **'For bill'**
  String get forBill;

  /// No description provided for @billMonth.
  ///
  /// In en, this message translates to:
  /// **'Bill month'**
  String get billMonth;

  /// No description provided for @balanceBefore.
  ///
  /// In en, this message translates to:
  /// **'Bill balance before'**
  String get balanceBefore;

  /// No description provided for @balanceNow.
  ///
  /// In en, this message translates to:
  /// **'Bill balance now'**
  String get balanceNow;

  /// No description provided for @downloadAllReceipts.
  ///
  /// In en, this message translates to:
  /// **'Download all receipts'**
  String get downloadAllReceipts;

  /// No description provided for @maintenance.
  ///
  /// In en, this message translates to:
  /// **'Maintenance'**
  String get maintenance;

  /// No description provided for @perMonth.
  ///
  /// In en, this message translates to:
  /// **'{amount} / month'**
  String perMonth(Object amount);

  /// No description provided for @rentAgreement.
  ///
  /// In en, this message translates to:
  /// **'Rent agreement'**
  String get rentAgreement;

  /// No description provided for @monthsOf.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} months'**
  String monthsOf(Object done, Object total);

  /// No description provided for @onRenewal.
  ///
  /// In en, this message translates to:
  /// **'{pct}% on renewal'**
  String onRenewal(Object pct);

  /// No description provided for @fullName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get fullName;

  /// No description provided for @nameCaseHint.
  ///
  /// In en, this message translates to:
  /// **'Capital letters must match, e.g. Rahul Sharma'**
  String get nameCaseHint;

  /// No description provided for @familyPinTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign-in details for {name}'**
  String familyPinTitle(String name);

  /// No description provided for @copyDetails.
  ///
  /// In en, this message translates to:
  /// **'Copy details'**
  String get copyDetails;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copied;

  /// No description provided for @familyMessage.
  ///
  /// In en, this message translates to:
  /// **'You can now use our flat in the resident app: {url}\nName: {name}\nMobile: {phone}\nType the name exactly like this.'**
  String familyMessage(String url, String name, String phone);

  /// No description provided for @detailsSaved.
  ///
  /// In en, this message translates to:
  /// **'Details saved'**
  String get detailsSaved;

  /// No description provided for @fixHighlighted.
  ///
  /// In en, this message translates to:
  /// **'Please fix the highlighted fields'**
  String get fixHighlighted;

  /// No description provided for @editDetails.
  ///
  /// In en, this message translates to:
  /// **'Edit details'**
  String get editDetails;

  /// No description provided for @completeKyc.
  ///
  /// In en, this message translates to:
  /// **'Complete your KYC'**
  String get completeKyc;

  /// No description provided for @kycUnderReview.
  ///
  /// In en, this message translates to:
  /// **'KYC under review'**
  String get kycUnderReview;

  /// No description provided for @kycUnderReviewBody.
  ///
  /// In en, this message translates to:
  /// **'Your owner is checking your details and documents.'**
  String get kycUnderReviewBody;

  /// No description provided for @kycRejected.
  ///
  /// In en, this message translates to:
  /// **'KYC rejected'**
  String get kycRejected;

  /// No description provided for @kycVerified.
  ///
  /// In en, this message translates to:
  /// **'KYC verified ✓'**
  String get kycVerified;

  /// No description provided for @fixNow.
  ///
  /// In en, this message translates to:
  /// **'Fix now'**
  String get fixNow;

  /// No description provided for @start.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get start;

  /// No description provided for @continueLabel.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueLabel;

  /// No description provided for @reapprovalWarning.
  ///
  /// In en, this message translates to:
  /// **'Your KYC is approved. Changing this will need your owner\'s approval again.'**
  String get reapprovalWarning;

  /// No description provided for @copyUpi.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copyUpi;

  /// No description provided for @upiCopied.
  ///
  /// In en, this message translates to:
  /// **'UPI ID copied'**
  String get upiCopied;

  /// No description provided for @scanToPay.
  ///
  /// In en, this message translates to:
  /// **'Scan the QR or pay this UPI ID from any UPI app'**
  String get scanToPay;

  /// No description provided for @iHavePaid.
  ///
  /// In en, this message translates to:
  /// **'I\'ve paid — send the screenshot'**
  String get iHavePaid;

  /// No description provided for @uploadScreenshot.
  ///
  /// In en, this message translates to:
  /// **'Upload payment screenshot'**
  String get uploadScreenshot;

  /// No description provided for @uploadScreenshotFirst.
  ///
  /// In en, this message translates to:
  /// **'Upload the payment screenshot first'**
  String get uploadScreenshotFirst;

  /// No description provided for @utrLabel.
  ///
  /// In en, this message translates to:
  /// **'UTR / UPI reference number'**
  String get utrLabel;

  /// No description provided for @utrHint.
  ///
  /// In en, this message translates to:
  /// **'The 12-digit number on the payment screen of your UPI app'**
  String get utrHint;

  /// No description provided for @utrInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter the 12-digit UTR'**
  String get utrInvalid;

  /// No description provided for @amountPaid.
  ///
  /// In en, this message translates to:
  /// **'Amount paid'**
  String get amountPaid;

  /// No description provided for @sendForApproval.
  ///
  /// In en, this message translates to:
  /// **'Send to owner for approval'**
  String get sendForApproval;

  /// No description provided for @proofSent.
  ///
  /// In en, this message translates to:
  /// **'Sent to your owner for approval'**
  String get proofSent;

  /// No description provided for @waitingForOwner.
  ///
  /// In en, this message translates to:
  /// **'Paid {amount} · waiting for owner'**
  String waitingForOwner(String amount);

  /// No description provided for @proofRejected.
  ///
  /// In en, this message translates to:
  /// **'Not accepted: {reason}'**
  String proofRejected(String reason);

  /// No description provided for @pickOneBill.
  ///
  /// In en, this message translates to:
  /// **'Pick one bill to pay by UPI'**
  String get pickOneBill;

  /// No description provided for @payByUpiAmount.
  ///
  /// In en, this message translates to:
  /// **'Pay {amount} by UPI'**
  String payByUpiAmount(String amount);

  /// No description provided for @readingScreenshot.
  ///
  /// In en, this message translates to:
  /// **'Reading your screenshot…'**
  String get readingScreenshot;

  /// No description provided for @readOk.
  ///
  /// In en, this message translates to:
  /// **'Read from screenshot: {details}. Check and correct if needed.'**
  String readOk(String details);

  /// No description provided for @readFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read the screenshot — type the UTR and amount yourself.'**
  String get readFailed;

  /// No description provided for @readNotSuccess.
  ///
  /// In en, this message translates to:
  /// **'This screenshot shows the payment as failed or pending. Send it only if the money left your account.'**
  String get readNotSuccess;

  /// Login page banner after a moved-out resident was signed out (ADR-039)
  ///
  /// In en, this message translates to:
  /// **'Your access to the flat has ended. If this is a mistake, ask your owner to invite you again.'**
  String get accessEnded;

  /// No description provided for @policeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Apply once; the verification team submits it to the police for you.'**
  String get policeSubtitle;

  /// No description provided for @policeMainTenantOnly.
  ///
  /// In en, this message translates to:
  /// **'Only the main tenant of this flat can apply for police verification.'**
  String get policeMainTenantOnly;

  /// No description provided for @policeIntro.
  ///
  /// In en, this message translates to:
  /// **'Tenants must be verified by the local police. Fill in your details, previous and permanent address and family members, upload your photo and an identity document, and submit. We\'ll let you know when the certificate is ready.'**
  String get policeIntro;

  /// No description provided for @policeApply.
  ///
  /// In en, this message translates to:
  /// **'Apply for police verification'**
  String get policeApply;

  /// No description provided for @policeAppStatus.
  ///
  /// In en, this message translates to:
  /// **'{s, select, SUBMITTED{Submitted} APPROVED{Verified} REJECTED{Needs changes} other{{s}}}'**
  String policeAppStatus(String s);

  /// No description provided for @policeSubmittedBody.
  ///
  /// In en, this message translates to:
  /// **'Submitted on {date}. It is with the verification team; you\'ll get a notification when it is done.'**
  String policeSubmittedBody(String date);

  /// No description provided for @policeApprovedBody.
  ///
  /// In en, this message translates to:
  /// **'Your police verification is complete. Download the certificate below.'**
  String get policeApprovedBody;

  /// No description provided for @policeRejectedBody.
  ///
  /// In en, this message translates to:
  /// **'The verification team asked for changes: {reason}'**
  String policeRejectedBody(String reason);

  /// No description provided for @policeEditResubmit.
  ///
  /// In en, this message translates to:
  /// **'Edit and resubmit'**
  String get policeEditResubmit;

  /// No description provided for @downloadCertificate.
  ///
  /// In en, this message translates to:
  /// **'Download certificate'**
  String get downloadCertificate;

  /// No description provided for @personalInfo.
  ///
  /// In en, this message translates to:
  /// **'Personal information'**
  String get personalInfo;

  /// No description provided for @addresses.
  ///
  /// In en, this message translates to:
  /// **'Addresses'**
  String get addresses;

  /// No description provided for @familyMembers.
  ///
  /// In en, this message translates to:
  /// **'Family members'**
  String get familyMembers;

  /// No description provided for @documentsAndSubmit.
  ///
  /// In en, this message translates to:
  /// **'Documents & submit'**
  String get documentsAndSubmit;

  /// No description provided for @firstName.
  ///
  /// In en, this message translates to:
  /// **'First name'**
  String get firstName;

  /// No description provided for @middleName.
  ///
  /// In en, this message translates to:
  /// **'Middle name'**
  String get middleName;

  /// No description provided for @lastName.
  ///
  /// In en, this message translates to:
  /// **'Last name'**
  String get lastName;

  /// No description provided for @policeRelationType.
  ///
  /// In en, this message translates to:
  /// **'Relation type'**
  String get policeRelationType;

  /// No description provided for @relationType.
  ///
  /// In en, this message translates to:
  /// **'{r, select, S_O{Son of} D_O{Daughter of} W_O{Wife of} C_O{Care of} other{{r}}}'**
  String relationType(String r);

  /// No description provided for @policeRelative.
  ///
  /// In en, this message translates to:
  /// **'Father\'s / husband\'s name'**
  String get policeRelative;

  /// No description provided for @policePurpose.
  ///
  /// In en, this message translates to:
  /// **'Purpose of tenancy'**
  String get policePurpose;

  /// No description provided for @tenancyPurpose.
  ///
  /// In en, this message translates to:
  /// **'{p, select, RESIDENTIAL{Residential} COMMERCIAL{Commercial} other{{p}}}'**
  String tenancyPurpose(String p);

  /// No description provided for @presentAddress.
  ///
  /// In en, this message translates to:
  /// **'Present address (this flat)'**
  String get presentAddress;

  /// No description provided for @previousAddress.
  ///
  /// In en, this message translates to:
  /// **'Previous address'**
  String get previousAddress;

  /// No description provided for @optional.
  ///
  /// In en, this message translates to:
  /// **'optional'**
  String get optional;

  /// No description provided for @sameAsPresent.
  ///
  /// In en, this message translates to:
  /// **'Same as present address'**
  String get sameAsPresent;

  /// No description provided for @houseNo.
  ///
  /// In en, this message translates to:
  /// **'House no.'**
  String get houseNo;

  /// No description provided for @streetName.
  ///
  /// In en, this message translates to:
  /// **'Street name'**
  String get streetName;

  /// No description provided for @colony.
  ///
  /// In en, this message translates to:
  /// **'Colony / locality / area'**
  String get colony;

  /// No description provided for @cityTown.
  ///
  /// In en, this message translates to:
  /// **'Village / town / city'**
  String get cityTown;

  /// No description provided for @tehsil.
  ///
  /// In en, this message translates to:
  /// **'Tehsil / block / mandal'**
  String get tehsil;

  /// No description provided for @stateName.
  ///
  /// In en, this message translates to:
  /// **'State'**
  String get stateName;

  /// No description provided for @district.
  ///
  /// In en, this message translates to:
  /// **'District'**
  String get district;

  /// No description provided for @pincode.
  ///
  /// In en, this message translates to:
  /// **'Pincode'**
  String get pincode;

  /// No description provided for @invalidPincode.
  ///
  /// In en, this message translates to:
  /// **'Enter a 6-digit pincode'**
  String get invalidPincode;

  /// No description provided for @dateOfOccupancy.
  ///
  /// In en, this message translates to:
  /// **'Date of occupancy'**
  String get dateOfOccupancy;

  /// No description provided for @dateOfLeaving.
  ///
  /// In en, this message translates to:
  /// **'Date of leaving'**
  String get dateOfLeaving;

  /// No description provided for @familyHelp.
  ///
  /// In en, this message translates to:
  /// **'Everyone who will live in the flat with you. Leave empty if you live alone.'**
  String get familyHelp;

  /// No description provided for @member.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get member;

  /// No description provided for @relationship.
  ///
  /// In en, this message translates to:
  /// **'Relationship with the tenant'**
  String get relationship;

  /// No description provided for @addMember.
  ///
  /// In en, this message translates to:
  /// **'Add family member'**
  String get addMember;

  /// No description provided for @idDocument.
  ///
  /// In en, this message translates to:
  /// **'Identity document'**
  String get idDocument;

  /// No description provided for @idTypeName.
  ///
  /// In en, this message translates to:
  /// **'{d, select, AADHAAR{Aadhaar} PAN{PAN card} PASSPORT{Passport} VOTER_ID{Voter ID} DRIVING_LICENCE{Driving licence} other{{d}}}'**
  String idTypeName(String d);

  /// No description provided for @idLast4.
  ///
  /// In en, this message translates to:
  /// **'Last 4 characters of the ID number'**
  String get idLast4;

  /// No description provided for @idLast4Rule.
  ///
  /// In en, this message translates to:
  /// **'Enter the last 4 letters or digits'**
  String get idLast4Rule;

  /// No description provided for @tenantPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo of the tenant'**
  String get tenantPhoto;

  /// No description provided for @idScan.
  ///
  /// In en, this message translates to:
  /// **'Scan of the identity document'**
  String get idScan;

  /// No description provided for @imageRule.
  ///
  /// In en, this message translates to:
  /// **'JPG or PNG, up to 5 MB'**
  String get imageRule;

  /// No description provided for @fileRule.
  ///
  /// In en, this message translates to:
  /// **'PDF, JPG or PNG; PDF up to 10 MB, image up to 5 MB'**
  String get fileRule;

  /// No description provided for @uploaded.
  ///
  /// In en, this message translates to:
  /// **'Uploaded'**
  String get uploaded;

  /// No description provided for @policeDeclaration.
  ///
  /// In en, this message translates to:
  /// **'I confirm that the information given is true and complete.'**
  String get policeDeclaration;

  /// No description provided for @policeFilesNeeded.
  ///
  /// In en, this message translates to:
  /// **'Upload the tenant\'s photo and the identity document scan.'**
  String get policeFilesNeeded;

  /// No description provided for @policeConfirmNeeded.
  ///
  /// In en, this message translates to:
  /// **'Tick the declaration to submit.'**
  String get policeConfirmNeeded;

  /// No description provided for @policeSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit application'**
  String get policeSubmit;

  /// No description provided for @policeSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Application submitted.'**
  String get policeSubmitted;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @agr.
  ///
  /// In en, this message translates to:
  /// **'{k, select, name{Full name (as on Aadhaar)} mobile{Mobile number linked to Aadhaar} email{Email} dateOfBirth{Date of birth} occupation{Occupation} address{Permanent address} aadhaarLast4{Aadhaar: last 4 digits} panLast4{PAN: last 4 characters} aadhaarKey{Aadhaar card} panKey{PAN card} photoKey{Passport-size photo} addressProofKey{Permanent address proof} ownershipKey{Ownership proof} electricityKey{Electricity bill} proofType{Type of ownership proof} SALE_DEED{Sale deed} INDEX_II{Index II} TAX_RECEIPT{Property tax receipt} startDate{Start date} endDate{End date} months{Period in months} rent{Monthly rent} deposit{Deposit} purpose{Purpose} RESIDENTIAL{Residential} COMMERCIAL{Commercial} lockInMonths{Lock-in (months)} noticeMonths{Notice period (months)} maintenance{Maintenance} INCLUDED{Included in the rent} TENANT{Paid by the tenant} NONE{Not applicable} maintenanceAmount{Maintenance per month} WAITING_TENANT{Waiting for you} SUBMITTED{Submitted} IN_PROCESS{In process} REGISTERED{Registered} REJECTED{Needs changes} CANCELLED{Cancelled} terms{Terms} owner{Owner} tenantPart{Tenant} witness1{Witness 1 (owner)} witness2{Witness 2 (tenant)} property{Property} flat{Flat} area{Area (sq ft)} required{Required} badMobile{Enter a 10-digit Indian mobile number} badEmail{Enter a valid email} badLast4{Enter only the last 4 characters} needFile{Upload this document} upload{Upload} replace{Replace} uploaded{Uploaded} fileRule{PDF up to 10 MB, or JPG / PNG up to 5 MB} imageRule{JPG or PNG up to 5 MB} idHelp{Only the last 4 characters are saved. The full number is read from the document you upload.} other{{k}}}'**
  String agr(String k);

  /// No description provided for @agreementSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your owner starts it, you add your details, and the team registers it.'**
  String get agreementSubtitle;

  /// No description provided for @agreementMainTenantOnly.
  ///
  /// In en, this message translates to:
  /// **'Only the main tenant of this flat can fill the rent agreement.'**
  String get agreementMainTenantOnly;

  /// No description provided for @agreementNotStarted.
  ///
  /// In en, this message translates to:
  /// **'Your owner hasn\'t started a rent agreement yet. You will get a notification when they do.'**
  String get agreementNotStarted;

  /// No description provided for @agreementYourTurn.
  ///
  /// In en, this message translates to:
  /// **'Check the terms below, then add your details, a witness and your documents.'**
  String get agreementYourTurn;

  /// No description provided for @agreementSubmittedBody.
  ///
  /// In en, this message translates to:
  /// **'Your details are with the agreement team. You will get a notification when the status changes.'**
  String get agreementSubmittedBody;

  /// No description provided for @agreementInProcessBody.
  ///
  /// In en, this message translates to:
  /// **'The agreement team is registering your agreement.'**
  String get agreementInProcessBody;

  /// No description provided for @agreementRegisteredBody.
  ///
  /// In en, this message translates to:
  /// **'Your rent agreement is registered. You can download it here any time.'**
  String get agreementRegisteredBody;

  /// No description provided for @agreementRejectedTenant.
  ///
  /// In en, this message translates to:
  /// **'Please fix your part and submit again. Reason: {reason}'**
  String agreementRejectedTenant(String reason);

  /// No description provided for @agreementRejectedOwner.
  ///
  /// In en, this message translates to:
  /// **'Waiting for your owner to fix their part. Reason: {reason}'**
  String agreementRejectedOwner(String reason);

  /// No description provided for @agreementFill.
  ///
  /// In en, this message translates to:
  /// **'Add my details'**
  String get agreementFill;

  /// No description provided for @agreementDownload.
  ///
  /// In en, this message translates to:
  /// **'Download agreement'**
  String get agreementDownload;

  /// No description provided for @agreementSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get agreementSubmit;

  /// No description provided for @agreementSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Submitted to the agreement team.'**
  String get agreementSubmitted;

  /// No description provided for @agreementYourDetails.
  ///
  /// In en, this message translates to:
  /// **'Your details'**
  String get agreementYourDetails;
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
      <String>['en', 'hi', 'mr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'hi':
      return AppLocalizationsHi();
    case 'mr':
      return AppLocalizationsMr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
