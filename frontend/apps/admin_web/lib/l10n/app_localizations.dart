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

  /// No description provided for @tagline.
  ///
  /// In en, this message translates to:
  /// **'Rent, dues and repairs in one place'**
  String get tagline;

  /// No description provided for @loginTitle.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get loginTitle;

  /// No description provided for @signupTitle.
  ///
  /// In en, this message translates to:
  /// **'Create your account'**
  String get signupTitle;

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

  /// No description provided for @fullName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get fullName;

  /// No description provided for @mobile.
  ///
  /// In en, this message translates to:
  /// **'Mobile number'**
  String get mobile;

  /// No description provided for @mobileHint.
  ///
  /// In en, this message translates to:
  /// **'98765 43210'**
  String get mobileHint;

  /// No description provided for @loginButton.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get loginButton;

  /// No description provided for @signupButton.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get signupButton;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// No description provided for @noAccount.
  ///
  /// In en, this message translates to:
  /// **'New here? Create an account'**
  String get noAccount;

  /// No description provided for @haveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? Log in'**
  String get haveAccount;

  /// No description provided for @checkEmailTitle.
  ///
  /// In en, this message translates to:
  /// **'Check your email'**
  String get checkEmailTitle;

  /// No description provided for @checkEmailBody.
  ///
  /// In en, this message translates to:
  /// **'We sent a link to {email}. Open it to verify your email, then log in.'**
  String checkEmailBody(String email);

  /// No description provided for @backToLogin.
  ///
  /// In en, this message translates to:
  /// **'Back to login'**
  String get backToLogin;

  /// No description provided for @resetTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get resetTitle;

  /// No description provided for @resetBody.
  ///
  /// In en, this message translates to:
  /// **'Enter your email and we\'ll send a link to set a new password. The link works once and expires in 1 hour.'**
  String get resetBody;

  /// No description provided for @sendLink.
  ///
  /// In en, this message translates to:
  /// **'Send link'**
  String get sendLink;

  /// No description provided for @resetSent.
  ///
  /// In en, this message translates to:
  /// **'If an account exists for that email, a reset link is on its way.'**
  String get resetSent;

  /// No description provided for @newPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Set a new password'**
  String get newPasswordTitle;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPassword;

  /// No description provided for @savePassword.
  ///
  /// In en, this message translates to:
  /// **'Save password'**
  String get savePassword;

  /// No description provided for @onboardingTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up your account'**
  String get onboardingTitle;

  /// No description provided for @onboardingIntro.
  ///
  /// In en, this message translates to:
  /// **'Tell us about you and your business. Due date, invoice numbers and UPI ID start with sensible defaults; change them any time in Settings → Billing rules.'**
  String get onboardingIntro;

  /// No description provided for @organizationName.
  ///
  /// In en, this message translates to:
  /// **'Business or owner name'**
  String get organizationName;

  /// No description provided for @organizationHint.
  ///
  /// In en, this message translates to:
  /// **'Sunrise Rentals'**
  String get organizationHint;

  /// No description provided for @invoiceDetails.
  ///
  /// In en, this message translates to:
  /// **'Invoice details'**
  String get invoiceDetails;

  /// No description provided for @dueDay.
  ///
  /// In en, this message translates to:
  /// **'Rent due on day'**
  String get dueDay;

  /// No description provided for @invoicePrefix.
  ///
  /// In en, this message translates to:
  /// **'Invoice number prefix'**
  String get invoicePrefix;

  /// No description provided for @receiptPrefix.
  ///
  /// In en, this message translates to:
  /// **'Receipt number prefix'**
  String get receiptPrefix;

  /// No description provided for @upiId.
  ///
  /// In en, this message translates to:
  /// **'UPI ID (optional)'**
  String get upiId;

  /// No description provided for @upiHint.
  ///
  /// In en, this message translates to:
  /// **'name@bank'**
  String get upiHint;

  /// No description provided for @finishSetup.
  ///
  /// In en, this message translates to:
  /// **'Finish setup'**
  String get finishSetup;

  /// No description provided for @welcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome, {name}'**
  String welcome(String name);

  /// No description provided for @homeNext.
  ///
  /// In en, this message translates to:
  /// **'Next: add your first property.'**
  String get homeNext;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @genericError.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get genericError;

  /// No description provided for @navDashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get navDashboard;

  /// No description provided for @navProperties.
  ///
  /// In en, this message translates to:
  /// **'Properties'**
  String get navProperties;

  /// No description provided for @propertiesTitle.
  ///
  /// In en, this message translates to:
  /// **'Properties'**
  String get propertiesTitle;

  /// No description provided for @addProperty.
  ///
  /// In en, this message translates to:
  /// **'Add property'**
  String get addProperty;

  /// No description provided for @editProperty.
  ///
  /// In en, this message translates to:
  /// **'Edit property'**
  String get editProperty;

  /// No description provided for @noProperties.
  ///
  /// In en, this message translates to:
  /// **'No properties yet. Add your first building to start adding flats.'**
  String get noProperties;

  /// No description provided for @propertyName.
  ///
  /// In en, this message translates to:
  /// **'Property name'**
  String get propertyName;

  /// No description provided for @address.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get address;

  /// No description provided for @city.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get city;

  /// No description provided for @state.
  ///
  /// In en, this message translates to:
  /// **'State'**
  String get state;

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

  /// No description provided for @flatsSummary.
  ///
  /// In en, this message translates to:
  /// **'{flats} flats · {occupied} occupied'**
  String flatsSummary(int flats, int occupied);

  /// No description provided for @archive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archive;

  /// No description provided for @archivePropertyConfirm.
  ///
  /// In en, this message translates to:
  /// **'Archive this property? It will no longer appear in lists.'**
  String get archivePropertyConfirm;

  /// No description provided for @archiveFlatConfirm.
  ///
  /// In en, this message translates to:
  /// **'Archive flat {number}? Its number can be reused.'**
  String archiveFlatConfirm(String number);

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

  /// No description provided for @addFlat.
  ///
  /// In en, this message translates to:
  /// **'Add flat'**
  String get addFlat;

  /// No description provided for @editFlat.
  ///
  /// In en, this message translates to:
  /// **'Edit flat'**
  String get editFlat;

  /// No description provided for @addBlock.
  ///
  /// In en, this message translates to:
  /// **'Add block'**
  String get addBlock;

  /// No description provided for @blockName.
  ///
  /// In en, this message translates to:
  /// **'Block or wing name'**
  String get blockName;

  /// No description provided for @allBlocks.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get allBlocks;

  /// No description provided for @noBlock.
  ///
  /// In en, this message translates to:
  /// **'No block'**
  String get noBlock;

  /// No description provided for @noFlats.
  ///
  /// In en, this message translates to:
  /// **'No flats in this property yet.'**
  String get noFlats;

  /// No description provided for @flatNumber.
  ///
  /// In en, this message translates to:
  /// **'Flat number'**
  String get flatNumber;

  /// No description provided for @floor.
  ///
  /// In en, this message translates to:
  /// **'Floor'**
  String get floor;

  /// No description provided for @flatType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get flatType;

  /// No description provided for @area.
  ///
  /// In en, this message translates to:
  /// **'Area (sq ft)'**
  String get area;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @statusVacant.
  ///
  /// In en, this message translates to:
  /// **'Vacant'**
  String get statusVacant;

  /// No description provided for @statusOccupied.
  ///
  /// In en, this message translates to:
  /// **'Occupied'**
  String get statusOccupied;

  /// No description provided for @statusMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Maintenance'**
  String get statusMaintenance;

  /// No description provided for @invalidNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a number'**
  String get invalidNumber;

  /// No description provided for @required.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get required;

  /// No description provided for @invalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email'**
  String get invalidEmail;

  /// No description provided for @passwordRule.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters with a letter and a number'**
  String get passwordRule;

  /// No description provided for @invalidMobile.
  ///
  /// In en, this message translates to:
  /// **'Enter a 10-digit Indian mobile number'**
  String get invalidMobile;

  /// No description provided for @invalidPrefix.
  ///
  /// In en, this message translates to:
  /// **'Use capital letters, digits or -'**
  String get invalidPrefix;

  /// No description provided for @invalidUpi.
  ///
  /// In en, this message translates to:
  /// **'Enter a UPI ID like name@bank'**
  String get invalidUpi;

  /// No description provided for @importFlats.
  ///
  /// In en, this message translates to:
  /// **'Import from Excel'**
  String get importFlats;

  /// No description provided for @importHelp.
  ///
  /// In en, this message translates to:
  /// **'Fill the template: one flat per row. Blocks that don\'t exist yet are created. Bad rows are skipped and listed below.'**
  String get importHelp;

  /// No description provided for @downloadTemplate.
  ///
  /// In en, this message translates to:
  /// **'Download template'**
  String get downloadTemplate;

  /// No description provided for @chooseFile.
  ///
  /// In en, this message translates to:
  /// **'Choose .xlsx file'**
  String get chooseFile;

  /// No description provided for @importDone.
  ///
  /// In en, this message translates to:
  /// **'{count} flats added'**
  String importDone(int count);

  /// No description provided for @importRowError.
  ///
  /// In en, this message translates to:
  /// **'Row {row}'**
  String importRowError(int row);

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @continueWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get continueWithGoogle;

  /// No description provided for @orDivider.
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get orDivider;

  /// No description provided for @block.
  ///
  /// In en, this message translates to:
  /// **'Block'**
  String get block;

  /// No description provided for @accountName.
  ///
  /// In en, this message translates to:
  /// **'Account name'**
  String get accountName;

  /// No description provided for @accountNumber.
  ///
  /// In en, this message translates to:
  /// **'Account number'**
  String get accountNumber;

  /// No description provided for @action.
  ///
  /// In en, this message translates to:
  /// **'Action'**
  String get action;

  /// No description provided for @activeFrom.
  ///
  /// In en, this message translates to:
  /// **'Active from'**
  String get activeFrom;

  /// No description provided for @activeTo.
  ///
  /// In en, this message translates to:
  /// **'Active to'**
  String get activeTo;

  /// No description provided for @activeToOptional.
  ///
  /// In en, this message translates to:
  /// **'Active to (optional)'**
  String get activeToOptional;

  /// No description provided for @addCharge.
  ///
  /// In en, this message translates to:
  /// **'Add charge'**
  String get addCharge;

  /// No description provided for @addDocument.
  ///
  /// In en, this message translates to:
  /// **'Add document'**
  String get addDocument;

  /// No description provided for @addExpense.
  ///
  /// In en, this message translates to:
  /// **'Add expense'**
  String get addExpense;

  /// No description provided for @addLine.
  ///
  /// In en, this message translates to:
  /// **'Add line'**
  String get addLine;

  /// No description provided for @addNote.
  ///
  /// In en, this message translates to:
  /// **'Write a note or reply'**
  String get addNote;

  /// No description provided for @addOccupant.
  ///
  /// In en, this message translates to:
  /// **'Add occupant'**
  String get addOccupant;

  /// No description provided for @addOccupantFirst.
  ///
  /// In en, this message translates to:
  /// **'Add the occupant first'**
  String get addOccupantFirst;

  /// No description provided for @addPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get addPhoto;

  /// No description provided for @adhocInvoice.
  ///
  /// In en, this message translates to:
  /// **'Ad hoc invoice'**
  String get adhocInvoice;

  /// No description provided for @age.
  ///
  /// In en, this message translates to:
  /// **'Age'**
  String get age;

  /// No description provided for @ageDays.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =0{Today} =1{1 day} other{{days} days}}'**
  String ageDays(int days);

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @allowPartial.
  ///
  /// In en, this message translates to:
  /// **'Residents may pay part of a bill online'**
  String get allowPartial;

  /// No description provided for @allProperties.
  ///
  /// In en, this message translates to:
  /// **'All properties'**
  String get allProperties;

  /// No description provided for @alreadyBilled.
  ///
  /// In en, this message translates to:
  /// **'{count} flats were already billed for this month and were skipped.'**
  String alreadyBilled(int count);

  /// No description provided for @amount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get amount;

  /// No description provided for @amountExceedsDue.
  ///
  /// In en, this message translates to:
  /// **'Amount is more than the balance of {balance}'**
  String amountExceedsDue(String balance);

  /// No description provided for @attachBill.
  ///
  /// In en, this message translates to:
  /// **'Attach bill (PDF/JPG/PNG)'**
  String get attachBill;

  /// No description provided for @audience.
  ///
  /// In en, this message translates to:
  /// **'Send to'**
  String get audience;

  /// No description provided for @auditLog.
  ///
  /// In en, this message translates to:
  /// **'Audit log'**
  String get auditLog;

  /// No description provided for @balance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get balance;

  /// No description provided for @bankName.
  ///
  /// In en, this message translates to:
  /// **'Bank name'**
  String get bankName;

  /// No description provided for @bill.
  ///
  /// In en, this message translates to:
  /// **'Bill'**
  String get bill;

  /// No description provided for @billAttached.
  ///
  /// In en, this message translates to:
  /// **'Bill attached'**
  String get billAttached;

  /// No description provided for @billingRules.
  ///
  /// In en, this message translates to:
  /// **'Billing rules'**
  String get billingRules;

  /// No description provided for @branch.
  ///
  /// In en, this message translates to:
  /// **'Branch'**
  String get branch;

  /// No description provided for @calculation.
  ///
  /// In en, this message translates to:
  /// **'Calculation'**
  String get calculation;

  /// No description provided for @cancelInvoice.
  ///
  /// In en, this message translates to:
  /// **'Cancel invoice'**
  String get cancelInvoice;

  /// No description provided for @cancelInvoiceTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel {number}?'**
  String cancelInvoiceTitle(String number);

  /// No description provided for @category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// No description provided for @changes.
  ///
  /// In en, this message translates to:
  /// **'Changes'**
  String get changes;

  /// No description provided for @changeStatusTo.
  ///
  /// In en, this message translates to:
  /// **'Mark as {status}'**
  String changeStatusTo(String status);

  /// No description provided for @channel.
  ///
  /// In en, this message translates to:
  /// **'Channel'**
  String get channel;

  /// No description provided for @channels.
  ///
  /// In en, this message translates to:
  /// **'Send by'**
  String get channels;

  /// No description provided for @channelsHelp.
  ///
  /// In en, this message translates to:
  /// **'Push reaches residents in the app. SMS and WhatsApp count toward your monthly message quota.'**
  String get channelsHelp;

  /// No description provided for @chargesHelp.
  ///
  /// In en, this message translates to:
  /// **'Monthly charges added to every invoice of this flat'**
  String get chargesHelp;

  /// No description provided for @chargeType.
  ///
  /// In en, this message translates to:
  /// **'Charge'**
  String get chargeType;

  /// No description provided for @chequeNo.
  ///
  /// In en, this message translates to:
  /// **'Cheque number'**
  String get chequeNo;

  /// No description provided for @chooseFileFirst.
  ///
  /// In en, this message translates to:
  /// **'Choose a file'**
  String get chooseFileFirst;

  /// No description provided for @chooseFlatForLedger.
  ///
  /// In en, this message translates to:
  /// **'Choose a flat to see its ledger.'**
  String get chooseFlatForLedger;

  /// No description provided for @collectionByMonth.
  ///
  /// In en, this message translates to:
  /// **'Collected by month'**
  String get collectionByMonth;

  /// No description provided for @createLink.
  ///
  /// In en, this message translates to:
  /// **'Create link'**
  String get createLink;

  /// No description provided for @currentPlan.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get currentPlan;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @daysOverdue.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1 day overdue} other{{days} days overdue}}'**
  String daysOverdue(int days);

  /// No description provided for @deductions.
  ///
  /// In en, this message translates to:
  /// **'Deductions'**
  String get deductions;

  /// No description provided for @deductionsHelp.
  ///
  /// In en, this message translates to:
  /// **'Kept from the deposit at move-out (repairs, cleaning, unpaid bills).'**
  String get deductionsHelp;

  /// No description provided for @deposit.
  ///
  /// In en, this message translates to:
  /// **'Deposit'**
  String get deposit;

  /// No description provided for @depositAmount.
  ///
  /// In en, this message translates to:
  /// **'Security deposit'**
  String get depositAmount;

  /// No description provided for @depositDue.
  ///
  /// In en, this message translates to:
  /// **'Deposit due'**
  String get depositDue;

  /// No description provided for @depositHeld.
  ///
  /// In en, this message translates to:
  /// **'Deposit held'**
  String get depositHeld;

  /// No description provided for @depositReceived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get depositReceived;

  /// No description provided for @depositRefunded.
  ///
  /// In en, this message translates to:
  /// **'Refunded'**
  String get depositRefunded;

  /// No description provided for @description.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get description;

  /// No description provided for @documents.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get documents;

  /// No description provided for @documentType.
  ///
  /// In en, this message translates to:
  /// **'Document type'**
  String get documentType;

  /// No description provided for @downloadPdf.
  ///
  /// In en, this message translates to:
  /// **'Download PDF'**
  String get downloadPdf;

  /// No description provided for @dueDate.
  ///
  /// In en, this message translates to:
  /// **'Due date'**
  String get dueDate;

  /// No description provided for @duesFromDeposit.
  ///
  /// In en, this message translates to:
  /// **'Dues paid from deposit'**
  String get duesFromDeposit;

  /// No description provided for @duesLeft.
  ///
  /// In en, this message translates to:
  /// **'Dues still unpaid'**
  String get duesLeft;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @editCharge.
  ///
  /// In en, this message translates to:
  /// **'Edit charge'**
  String get editCharge;

  /// No description provided for @editExpense.
  ///
  /// In en, this message translates to:
  /// **'Edit expense'**
  String get editExpense;

  /// No description provided for @editLease.
  ///
  /// In en, this message translates to:
  /// **'Edit lease'**
  String get editLease;

  /// No description provided for @editOccupant.
  ///
  /// In en, this message translates to:
  /// **'Edit occupant'**
  String get editOccupant;

  /// No description provided for @emergencyContact.
  ///
  /// In en, this message translates to:
  /// **'Emergency contact'**
  String get emergencyContact;

  /// No description provided for @endDate.
  ///
  /// In en, this message translates to:
  /// **'End date'**
  String get endDate;

  /// No description provided for @endDateOptional.
  ///
  /// In en, this message translates to:
  /// **'End date (optional)'**
  String get endDateOptional;

  /// No description provided for @entity.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get entity;

  /// No description provided for @enumLabel.
  ///
  /// In en, this message translates to:
  /// **'{value, select, UNPAID{Unpaid} PARTIAL{Partly paid} PAID{Paid} OVERDUE{Overdue} CANCELLED{Cancelled} OPEN{Open} IN_PROGRESS{In progress} RESOLVED{Resolved} CLOSED{Closed} REOPENED{Reopened} QUEUED{Queued} SENT{Sent} DELIVERED{Delivered} FAILED{Failed} ACTIVE{Active} MOVED_OUT{Moved out} ENDED{Ended} TERMINATED{Terminated} SUSPENDED{Suspended} SETTLED{Settled} PENDING{Pending} REVIEWED{Reviewed} REJECTED{Rejected} REVERSED{Reversed} TENANT{Tenant} FAMILY{Family member} SELF{Owner} AADHAAR{Aadhaar card} PAN{PAN card} SIGNATURE{Signature} PASSPORT{Passport} DRIVING_LICENCE{Driving licence} VOTER_ID{Voter ID} OTHER{Other} AGREEMENT{Agreement} ID_PROOF{ID proof} POLICE_VERIFICATION{Police verification} PHOTO{Photo} RENT{Rent} MAINTENANCE{Maintenance} WATER{Water} ELECTRICITY{Electricity} PARKING{Parking} LATE_FEE{Late fee} FIXED{Fixed per month} PER_SQFT{Per sq ft} PER_UNIT{Per unit} PERCENT{Percent of balance} NONE{None} CASH{Cash} UPI{UPI} CHEQUE{Cheque} BANK{Bank transfer} ONLINE{Online} INVOICE{Payment} DEPOSIT{Deposit} REFUND{Refund} REVERSAL{Reversal} REPAIR{Repair} SALARY{Salary} TAX{Tax} CLEANING{Cleaning} SECURITY{Security} PLUMBING{Plumbing} ELECTRICAL{Electrical} CARPENTRY{Carpentry} LIFT{Lift} PAINTING{Painting} APPLIANCE{Appliance} LOW{Low} MEDIUM{Medium} HIGH{High} URGENT{Urgent} ALL{Everyone} PROPERTY{One property} FLATS{Chosen flats} SMS{SMS} WHATSAPP{WhatsApp} PUSH{App} MONTHLY{Monthly} ADHOC{Ad hoc} FINAL{Final} INSERT{Created} UPDATE{Changed} DELETE{Deleted} INVOICES{Invoice} PAYMENTS{Payment} LEASES{Lease} DEPOSITS{Deposit} OCCUPANTS{Occupant} FLAT_CHARGES{Charge} RAZORPAY_LINKS{Payment links} REMINDERS{Reminders} REPORTS{Reports} EXPORTS{Exports} WHATSAPP_MSGS{WhatsApp} M{Male} F{Female} T{Transgender} NOT_STARTED{Not started} APPLIED{Applied} VERIFIED{Verified} APPROVED{Approved} other{{value}}}'**
  String enumLabel(String value);

  /// No description provided for @error.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get error;

  /// No description provided for @exportExcel.
  ///
  /// In en, this message translates to:
  /// **'Excel'**
  String get exportExcel;

  /// No description provided for @exportPdf.
  ///
  /// In en, this message translates to:
  /// **'PDF'**
  String get exportPdf;

  /// No description provided for @fileName.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get fileName;

  /// No description provided for @flat.
  ///
  /// In en, this message translates to:
  /// **'Flat'**
  String get flat;

  /// No description provided for @flatsUsed.
  ///
  /// In en, this message translates to:
  /// **'Flats'**
  String get flatsUsed;

  /// No description provided for @from.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get from;

  /// No description provided for @generate.
  ///
  /// In en, this message translates to:
  /// **'Generate'**
  String get generate;

  /// No description provided for @generateDone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No new invoices} =1{1 invoice created} other{{count} invoices created}}'**
  String generateDone(int count);

  /// No description provided for @generateHelp.
  ///
  /// In en, this message translates to:
  /// **'Creates this month\'s invoices for every flat with an active lease now, instead of waiting for the nightly run. Flats already billed are skipped.'**
  String get generateHelp;

  /// No description provided for @generateInvoices.
  ///
  /// In en, this message translates to:
  /// **'Generate now'**
  String get generateInvoices;

  /// No description provided for @graceDays.
  ///
  /// In en, this message translates to:
  /// **'Grace days'**
  String get graceDays;

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get history;

  /// No description provided for @idLast4.
  ///
  /// In en, this message translates to:
  /// **'ID last 4 characters'**
  String get idLast4;

  /// No description provided for @idLast4Rule.
  ///
  /// In en, this message translates to:
  /// **'Enter only the last 4 characters'**
  String get idLast4Rule;

  /// No description provided for @idProof.
  ///
  /// In en, this message translates to:
  /// **'ID proof'**
  String get idProof;

  /// No description provided for @ifsc.
  ///
  /// In en, this message translates to:
  /// **'IFSC'**
  String get ifsc;

  /// No description provided for @internalNote.
  ///
  /// In en, this message translates to:
  /// **'Internal note'**
  String get internalNote;

  /// No description provided for @internalNoteHelp.
  ///
  /// In en, this message translates to:
  /// **'Internal note (the resident does not see it)'**
  String get internalNoteHelp;

  /// No description provided for @invalidAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount'**
  String get invalidAmount;

  /// No description provided for @invoiceNo.
  ///
  /// In en, this message translates to:
  /// **'Invoice'**
  String get invoiceNo;

  /// No description provided for @issueDate.
  ///
  /// In en, this message translates to:
  /// **'Issued'**
  String get issueDate;

  /// No description provided for @kpiBilled.
  ///
  /// In en, this message translates to:
  /// **'Billed {amount}'**
  String kpiBilled(String amount);

  /// No description provided for @kpiCollected.
  ///
  /// In en, this message translates to:
  /// **'Collected this month'**
  String get kpiCollected;

  /// No description provided for @kpiComplaints.
  ///
  /// In en, this message translates to:
  /// **'Open complaints'**
  String get kpiComplaints;

  /// No description provided for @kpiExpenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses this month'**
  String get kpiExpenses;

  /// No description provided for @kpiLeasesEnding.
  ///
  /// In en, this message translates to:
  /// **'Leases ending in 30 days'**
  String get kpiLeasesEnding;

  /// No description provided for @kpiNet.
  ///
  /// In en, this message translates to:
  /// **'Net income'**
  String get kpiNet;

  /// No description provided for @kpiOccupancy.
  ///
  /// In en, this message translates to:
  /// **'Occupancy'**
  String get kpiOccupancy;

  /// No description provided for @kpiOccupancyCaption.
  ///
  /// In en, this message translates to:
  /// **'{occupied} of {flats} flats · {properties} properties'**
  String kpiOccupancyCaption(int occupied, int flats, int properties);

  /// No description provided for @kpiOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get kpiOverdue;

  /// No description provided for @kpiOverdueFlats.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 flat} other{{count} flats}}'**
  String kpiOverdueFlats(int count);

  /// No description provided for @kpiPending.
  ///
  /// In en, this message translates to:
  /// **'Pending this month'**
  String get kpiPending;

  /// No description provided for @labelOptional.
  ///
  /// In en, this message translates to:
  /// **'Label (optional)'**
  String get labelOptional;

  /// No description provided for @lateFee.
  ///
  /// In en, this message translates to:
  /// **'Late fee'**
  String get lateFee;

  /// No description provided for @lateFeeAmount.
  ///
  /// In en, this message translates to:
  /// **'Late fee (₹)'**
  String get lateFeeAmount;

  /// No description provided for @lateFeePercent.
  ///
  /// In en, this message translates to:
  /// **'Late fee (% of balance)'**
  String get lateFeePercent;

  /// No description provided for @leadDays.
  ///
  /// In en, this message translates to:
  /// **'Invoice days before due'**
  String get leadDays;

  /// No description provided for @leaseEnds.
  ///
  /// In en, this message translates to:
  /// **'Lease ends'**
  String get leaseEnds;

  /// No description provided for @lines.
  ///
  /// In en, this message translates to:
  /// **'Lines'**
  String get lines;

  /// No description provided for @linkCreated.
  ///
  /// In en, this message translates to:
  /// **'Payment link created'**
  String get linkCreated;

  /// No description provided for @membersCount.
  ///
  /// In en, this message translates to:
  /// **'People living here'**
  String get membersCount;

  /// No description provided for @message.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get message;

  /// No description provided for @messageLog.
  ///
  /// In en, this message translates to:
  /// **'Messages log'**
  String get messageLog;

  /// No description provided for @messagesUsed.
  ///
  /// In en, this message translates to:
  /// **'Messages this month'**
  String get messagesUsed;

  /// No description provided for @mode.
  ///
  /// In en, this message translates to:
  /// **'Mode'**
  String get mode;

  /// No description provided for @month.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get month;

  /// No description provided for @monthlyRent.
  ///
  /// In en, this message translates to:
  /// **'Monthly rent'**
  String get monthlyRent;

  /// No description provided for @moveOut.
  ///
  /// In en, this message translates to:
  /// **'Move out'**
  String get moveOut;

  /// No description provided for @moveOutConfirm.
  ///
  /// In en, this message translates to:
  /// **'Move out and settle'**
  String get moveOutConfirm;

  /// No description provided for @moveOutDate.
  ///
  /// In en, this message translates to:
  /// **'Move-out date'**
  String get moveOutDate;

  /// No description provided for @moveOutHelp.
  ///
  /// In en, this message translates to:
  /// **'This ends the lease, cancels unpaid bills for the months after the move-out, pays dues from the deposit, keeps the deductions and records the refund. Bills already issued are not changed. It cannot be undone.'**
  String get moveOutHelp;

  /// No description provided for @navComplaints.
  ///
  /// In en, this message translates to:
  /// **'Complaints'**
  String get navComplaints;

  /// No description provided for @navExpenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get navExpenses;

  /// No description provided for @navInvoices.
  ///
  /// In en, this message translates to:
  /// **'Invoices'**
  String get navInvoices;

  /// No description provided for @navNotices.
  ///
  /// In en, this message translates to:
  /// **'Notices'**
  String get navNotices;

  /// No description provided for @navOccupants.
  ///
  /// In en, this message translates to:
  /// **'Occupants'**
  String get navOccupants;

  /// No description provided for @navPayments.
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get navPayments;

  /// No description provided for @navReports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get navReports;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @newBalance.
  ///
  /// In en, this message translates to:
  /// **'New balance {amount}'**
  String newBalance(String amount);

  /// No description provided for @newComplaint.
  ///
  /// In en, this message translates to:
  /// **'New complaint'**
  String get newComplaint;

  /// No description provided for @leaseMissing.
  ///
  /// In en, this message translates to:
  /// **'Lease missing'**
  String get leaseMissing;

  /// No description provided for @addLease.
  ///
  /// In en, this message translates to:
  /// **'Add lease'**
  String get addLease;

  /// No description provided for @tenantNoLease.
  ///
  /// In en, this message translates to:
  /// **'{name} lives here but has no lease yet. Add the rent details to start billing and rent agreements.'**
  String tenantNoLease(String name);

  /// No description provided for @newLease.
  ///
  /// In en, this message translates to:
  /// **'New lease'**
  String get newLease;

  /// No description provided for @newNotice.
  ///
  /// In en, this message translates to:
  /// **'New notice'**
  String get newNotice;

  /// No description provided for @nextDue.
  ///
  /// In en, this message translates to:
  /// **'Next due'**
  String get nextDue;

  /// No description provided for @noAudit.
  ///
  /// In en, this message translates to:
  /// **'No changes recorded yet.'**
  String get noAudit;

  /// No description provided for @noCharges.
  ///
  /// In en, this message translates to:
  /// **'No monthly charges. Rent comes from the lease; add maintenance, water or parking here.'**
  String get noCharges;

  /// No description provided for @noComplaints.
  ///
  /// In en, this message translates to:
  /// **'No complaints here.'**
  String get noComplaints;

  /// No description provided for @noExpenses.
  ///
  /// In en, this message translates to:
  /// **'No expenses for this filter.'**
  String get noExpenses;

  /// No description provided for @noInvoices.
  ///
  /// In en, this message translates to:
  /// **'No invoices yet.'**
  String get noInvoices;

  /// No description provided for @noLease.
  ///
  /// In en, this message translates to:
  /// **'No active lease. Add the occupant, then create a lease to start billing.'**
  String get noLease;

  /// No description provided for @noMessages.
  ///
  /// In en, this message translates to:
  /// **'No messages sent yet.'**
  String get noMessages;

  /// No description provided for @noNotices.
  ///
  /// In en, this message translates to:
  /// **'No notices yet.'**
  String get noNotices;

  /// No description provided for @noOccupant.
  ///
  /// In en, this message translates to:
  /// **'No occupant'**
  String get noOccupant;

  /// No description provided for @noOccupants.
  ///
  /// In en, this message translates to:
  /// **'No occupants here.'**
  String get noOccupants;

  /// No description provided for @noOverdue.
  ///
  /// In en, this message translates to:
  /// **'No overdue flats.'**
  String get noOverdue;

  /// No description provided for @noPayments.
  ///
  /// In en, this message translates to:
  /// **'No payments yet.'**
  String get noPayments;

  /// No description provided for @noReportRows.
  ///
  /// In en, this message translates to:
  /// **'Nothing in this period.'**
  String get noReportRows;

  /// No description provided for @noteOptional.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get noteOptional;

  /// No description provided for @occupant.
  ///
  /// In en, this message translates to:
  /// **'Occupant'**
  String get occupant;

  /// No description provided for @occupantKind.
  ///
  /// In en, this message translates to:
  /// **'Occupant type'**
  String get occupantKind;

  /// No description provided for @occupants.
  ///
  /// In en, this message translates to:
  /// **'Occupants'**
  String get occupants;

  /// No description provided for @offsetsRule.
  ///
  /// In en, this message translates to:
  /// **'Up to 8 numbers from -30 to 30, separated by commas'**
  String get offsetsRule;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @organization.
  ///
  /// In en, this message translates to:
  /// **'Organization'**
  String get organization;

  /// No description provided for @paid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get paid;

  /// No description provided for @paidOn.
  ///
  /// In en, this message translates to:
  /// **'Paid on'**
  String get paidOn;

  /// No description provided for @paymentLinkHelp.
  ///
  /// In en, this message translates to:
  /// **'A Razorpay link for {amount}. The invoice is marked paid as soon as the payment arrives.'**
  String paymentLinkHelp(String amount);

  /// No description provided for @period.
  ///
  /// In en, this message translates to:
  /// **'Period'**
  String get period;

  /// No description provided for @photo.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get photo;

  /// No description provided for @planCaption.
  ///
  /// In en, this message translates to:
  /// **'{price}/flat · {flats} flats · {messages} messages'**
  String planCaption(String price, String flats, int messages);

  /// No description provided for @plans.
  ///
  /// In en, this message translates to:
  /// **'Plans'**
  String get plans;

  /// No description provided for @preferredVisit.
  ///
  /// In en, this message translates to:
  /// **'Preferred visit time'**
  String get preferredVisit;

  /// No description provided for @priority.
  ///
  /// In en, this message translates to:
  /// **'Priority'**
  String get priority;

  /// No description provided for @property.
  ///
  /// In en, this message translates to:
  /// **'Property'**
  String get property;

  /// No description provided for @publish.
  ///
  /// In en, this message translates to:
  /// **'Publish'**
  String get publish;

  /// No description provided for @qty.
  ///
  /// In en, this message translates to:
  /// **'Qty'**
  String get qty;

  /// No description provided for @raisedOn.
  ///
  /// In en, this message translates to:
  /// **'Raised'**
  String get raisedOn;

  /// No description provided for @rangeRule.
  ///
  /// In en, this message translates to:
  /// **'Enter {min} to {max}'**
  String rangeRule(int min, int max);

  /// No description provided for @rate.
  ///
  /// In en, this message translates to:
  /// **'Rate'**
  String get rate;

  /// No description provided for @ratePerMonth.
  ///
  /// In en, this message translates to:
  /// **'Amount per month'**
  String get ratePerMonth;

  /// No description provided for @ratePerSqft.
  ///
  /// In en, this message translates to:
  /// **'Rate per sq ft'**
  String get ratePerSqft;

  /// No description provided for @ratePerUnit.
  ///
  /// In en, this message translates to:
  /// **'Rate per unit'**
  String get ratePerUnit;

  /// No description provided for @reason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get reason;

  /// No description provided for @reasonRule.
  ///
  /// In en, this message translates to:
  /// **'Write at least 3 characters'**
  String get reasonRule;

  /// No description provided for @receipt.
  ///
  /// In en, this message translates to:
  /// **'Receipt'**
  String get receipt;

  /// No description provided for @receiptNo.
  ///
  /// In en, this message translates to:
  /// **'Receipt'**
  String get receiptNo;

  /// No description provided for @recipient.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get recipient;

  /// No description provided for @recordDeposit.
  ///
  /// In en, this message translates to:
  /// **'Record deposit'**
  String get recordDeposit;

  /// No description provided for @recordPayment.
  ///
  /// In en, this message translates to:
  /// **'Record payment'**
  String get recordPayment;

  /// No description provided for @reference.
  ///
  /// In en, this message translates to:
  /// **'Reference (UTR, txn id)'**
  String get reference;

  /// No description provided for @refund.
  ///
  /// In en, this message translates to:
  /// **'Refund'**
  String get refund;

  /// No description provided for @refundMode.
  ///
  /// In en, this message translates to:
  /// **'Refund paid by'**
  String get refundMode;

  /// No description provided for @reminderOffsets.
  ///
  /// In en, this message translates to:
  /// **'Days from due date (−3 = 3 days before)'**
  String get reminderOffsets;

  /// No description provided for @reminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get reminders;

  /// No description provided for @remindersForFlat.
  ///
  /// In en, this message translates to:
  /// **'Payment reminders for this flat'**
  String get remindersForFlat;

  /// No description provided for @remindersForFlatHelp.
  ///
  /// In en, this message translates to:
  /// **'SMS before and after the due date (Settings → Billing rules)'**
  String get remindersForFlatHelp;

  /// No description provided for @remindersOn.
  ///
  /// In en, this message translates to:
  /// **'Send due reminders'**
  String get remindersOn;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @removeChargeConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove this charge? Invoices already made keep it.'**
  String get removeChargeConfirm;

  /// No description provided for @removeDocumentConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove this document?'**
  String get removeDocumentConfirm;

  /// No description provided for @removeExpenseConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove this expense?'**
  String get removeExpenseConfirm;

  /// No description provided for @removeNoticeConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove this notice from the residents\' feed?'**
  String get removeNoticeConfirm;

  /// No description provided for @rentIncrease.
  ///
  /// In en, this message translates to:
  /// **'Yearly rent increase (%)'**
  String get rentIncrease;

  /// No description provided for @reportName.
  ///
  /// In en, this message translates to:
  /// **'{name, select, collection{Collection} dues{Dues & defaulters} expenses{Expenses by category} income_expense{Income vs expense} ledger{Flat ledger} other{{name}}}'**
  String reportName(String name);

  /// No description provided for @reverse.
  ///
  /// In en, this message translates to:
  /// **'Reverse'**
  String get reverse;

  /// No description provided for @reverseHelp.
  ///
  /// In en, this message translates to:
  /// **'Use this for a payment recorded by mistake. The invoice balance goes back up; nothing is deleted.'**
  String get reverseHelp;

  /// No description provided for @reverseTitle.
  ///
  /// In en, this message translates to:
  /// **'Reverse payment of {amount}?'**
  String reverseTitle(String amount);

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @savePayment.
  ///
  /// In en, this message translates to:
  /// **'Save & send receipt'**
  String get savePayment;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @sendPaymentLink.
  ///
  /// In en, this message translates to:
  /// **'Send payment link'**
  String get sendPaymentLink;

  /// No description provided for @settlement.
  ///
  /// In en, this message translates to:
  /// **'Settlement'**
  String get settlement;

  /// No description provided for @startDate.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get startDate;

  /// No description provided for @subscription.
  ///
  /// In en, this message translates to:
  /// **'Subscription'**
  String get subscription;

  /// No description provided for @tabCharges.
  ///
  /// In en, this message translates to:
  /// **'Charges'**
  String get tabCharges;

  /// No description provided for @tabLease.
  ///
  /// In en, this message translates to:
  /// **'Lease'**
  String get tabLease;

  /// No description provided for @tabOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get tabOverview;

  /// No description provided for @thread.
  ///
  /// In en, this message translates to:
  /// **'Updates'**
  String get thread;

  /// No description provided for @title.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get title;

  /// No description provided for @to.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get to;

  /// No description provided for @topOverdue.
  ///
  /// In en, this message translates to:
  /// **'Top overdue flats'**
  String get topOverdue;

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @type.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get type;

  /// No description provided for @unlimited.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get unlimited;

  /// No description provided for @upgradeHelp.
  ///
  /// In en, this message translates to:
  /// **'To change your plan, contact support. Online upgrades are coming soon.'**
  String get upgradeHelp;

  /// No description provided for @uploadFile.
  ///
  /// In en, this message translates to:
  /// **'Upload file'**
  String get uploadFile;

  /// No description provided for @validTill.
  ///
  /// In en, this message translates to:
  /// **'Valid till'**
  String get validTill;

  /// No description provided for @vendorOptional.
  ///
  /// In en, this message translates to:
  /// **'Vendor'**
  String get vendorOptional;

  /// No description provided for @security.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get security;

  /// No description provided for @codeRule.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code'**
  String get codeRule;

  /// No description provided for @mfaTitle.
  ///
  /// In en, this message translates to:
  /// **'Two-step verification'**
  String get mfaTitle;

  /// No description provided for @mfaBody.
  ///
  /// In en, this message translates to:
  /// **'Open your authenticator app (Google Authenticator, Microsoft Authenticator, Authy) and enter the 6-digit code for FlatApp.'**
  String get mfaBody;

  /// No description provided for @mfaCode.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get mfaCode;

  /// No description provided for @verify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get verify;

  /// No description provided for @mfaSetupTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up the authenticator app'**
  String get mfaSetupTitle;

  /// No description provided for @mfaSetupBody.
  ///
  /// In en, this message translates to:
  /// **'In your authenticator app choose \"Add account\" → \"Enter a setup key\" and type the key below (time-based). Then enter the 6-digit code it shows.'**
  String get mfaSetupBody;

  /// No description provided for @mfaSecret.
  ///
  /// In en, this message translates to:
  /// **'Setup key'**
  String get mfaSecret;

  /// No description provided for @mfaUri.
  ///
  /// In en, this message translates to:
  /// **'Or paste this link into an app that accepts it'**
  String get mfaUri;

  /// No description provided for @mfaHeading.
  ///
  /// In en, this message translates to:
  /// **'Authenticator app'**
  String get mfaHeading;

  /// No description provided for @mfaRequiredSuperAdmin.
  ///
  /// In en, this message translates to:
  /// **'Required for the operator account: operator pages work only after you verify with a code.'**
  String get mfaRequiredSuperAdmin;

  /// No description provided for @mfaOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional. When it is on, logging in also asks for a code from your phone, so a stolen password is not enough.'**
  String get mfaOptional;

  /// No description provided for @mfaEnable.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get mfaEnable;

  /// No description provided for @mfaOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get mfaOn;

  /// No description provided for @mfaRemoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Turn off two-step verification for this account?'**
  String get mfaRemoveConfirm;

  /// No description provided for @leasesEndingSoon.
  ///
  /// In en, this message translates to:
  /// **'Leases ending in the next 60 days'**
  String get leasesEndingSoon;

  /// No description provided for @daysLeft.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =0{Ends today} =1{1 day left} other{{days} days left}}'**
  String daysLeft(int days);

  /// No description provided for @callTip.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get callTip;

  /// No description provided for @whatsappTip.
  ///
  /// In en, this message translates to:
  /// **'Message on WhatsApp'**
  String get whatsappTip;

  /// No description provided for @overdueMessage.
  ///
  /// In en, this message translates to:
  /// **'Hello {name}, {amount} is overdue for flat {flat}. Please pay at the earliest. Thank you.'**
  String overdueMessage(String name, String amount, String flat);

  /// No description provided for @leaseEndMessage.
  ///
  /// In en, this message translates to:
  /// **'Hello {name}, your lease for flat {flat} ends on {date}. Please let us know if you want to renew.'**
  String leaseEndMessage(String name, String flat, String date);

  /// No description provided for @navResidents.
  ///
  /// In en, this message translates to:
  /// **'Resident app'**
  String get navResidents;

  /// No description provided for @tabInvites.
  ///
  /// In en, this message translates to:
  /// **'Invites'**
  String get tabInvites;

  /// No description provided for @tabLeaseRequests.
  ///
  /// In en, this message translates to:
  /// **'Lease requests'**
  String get tabLeaseRequests;

  /// No description provided for @tabDocReview.
  ///
  /// In en, this message translates to:
  /// **'KYC to review'**
  String get tabDocReview;

  /// No description provided for @inviteTenant.
  ///
  /// In en, this message translates to:
  /// **'Invite tenant'**
  String get inviteTenant;

  /// No description provided for @phone.
  ///
  /// In en, this message translates to:
  /// **'Mobile (+91…)'**
  String get phone;

  /// No description provided for @inviteHelp.
  ///
  /// In en, this message translates to:
  /// **'The tenant signs in to the resident app with their full name and mobile number, exactly as you save them here.'**
  String get inviteHelp;

  /// No description provided for @inviteCreated.
  ///
  /// In en, this message translates to:
  /// **'Invite ready. Give the tenant these sign-in details:'**
  String get inviteCreated;

  /// No description provided for @shareWhatsapp.
  ///
  /// In en, this message translates to:
  /// **'Share on WhatsApp'**
  String get shareWhatsapp;

  /// No description provided for @copyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get copyLink;

  /// No description provided for @linkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get linkCopied;

  /// No description provided for @resend.
  ///
  /// In en, this message translates to:
  /// **'Resend'**
  String get resend;

  /// No description provided for @revoke.
  ///
  /// In en, this message translates to:
  /// **'Revoke'**
  String get revoke;

  /// No description provided for @removeAccess.
  ///
  /// In en, this message translates to:
  /// **'Remove access'**
  String get removeAccess;

  /// No description provided for @approve.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get approve;

  /// No description provided for @reject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get reject;

  /// No description provided for @inviteState.
  ///
  /// In en, this message translates to:
  /// **'{s, select, SENT{Not signed in yet} JOINED{Joined} LOCKED{Locked for 15 min} REVOKED{Revoked} other{{s}}}'**
  String inviteState(String s);

  /// No description provided for @sentCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{Sent once} other{Sent {n} times}}'**
  String sentCount(int n);

  /// No description provided for @noInvites.
  ///
  /// In en, this message translates to:
  /// **'No invites yet. Invite a tenant so they can see bills, pay online and raise complaints from their phone.'**
  String get noInvites;

  /// No description provided for @noLeaseRequests.
  ///
  /// In en, this message translates to:
  /// **'No lease requests'**
  String get noLeaseRequests;

  /// No description provided for @noDocsToReview.
  ///
  /// In en, this message translates to:
  /// **'No KYC waiting for review'**
  String get noDocsToReview;

  /// No description provided for @decisionNote.
  ///
  /// In en, this message translates to:
  /// **'Note to the resident (optional)'**
  String get decisionNote;

  /// No description provided for @leaseRequestLine.
  ///
  /// In en, this message translates to:
  /// **'{type, select, RENEW{Renew until} VACATE{Move out on} other{{type}}} {date}'**
  String leaseRequestLine(String type, String date);

  /// No description provided for @inviteMessage.
  ///
  /// In en, this message translates to:
  /// **'Hello {name}, you are invited to the resident app: {url}\nSign in with\nName: {name}\nMobile: {phone}\nType your name exactly like this. You can see your bills, pay and raise complaints.'**
  String inviteMessage(String name, String url, String phone);

  /// No description provided for @familyOf.
  ///
  /// In en, this message translates to:
  /// **'Family of {name}'**
  String familyOf(String name);

  /// No description provided for @requestedBy.
  ///
  /// In en, this message translates to:
  /// **'Requested by {name} · {date}'**
  String requestedBy(String name, String date);

  /// No description provided for @kycPending.
  ///
  /// In en, this message translates to:
  /// **'KYC pending'**
  String get kycPending;

  /// No description provided for @kycVerified.
  ///
  /// In en, this message translates to:
  /// **'KYC verified'**
  String get kycVerified;

  /// No description provided for @kycToReview.
  ///
  /// In en, this message translates to:
  /// **'KYC to review'**
  String get kycToReview;

  /// No description provided for @kycTitle.
  ///
  /// In en, this message translates to:
  /// **'Tenant profile & KYC'**
  String get kycTitle;

  /// No description provided for @kycNotSubmitted.
  ///
  /// In en, this message translates to:
  /// **'KYC not submitted yet'**
  String get kycNotSubmitted;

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

  /// No description provided for @submittedOn.
  ///
  /// In en, this message translates to:
  /// **'Submitted on'**
  String get submittedOn;

  /// No description provided for @notUploaded.
  ///
  /// In en, this message translates to:
  /// **'Not uploaded'**
  String get notUploaded;

  /// No description provided for @openFlat.
  ///
  /// In en, this message translates to:
  /// **'Open flat'**
  String get openFlat;

  /// No description provided for @viewKyc.
  ///
  /// In en, this message translates to:
  /// **'Profile & KYC'**
  String get viewKyc;

  /// No description provided for @aadhaarFilled.
  ///
  /// In en, this message translates to:
  /// **'Details filled from the Aadhaar QR code. Please check them.'**
  String get aadhaarFilled;

  /// No description provided for @personalDetails.
  ///
  /// In en, this message translates to:
  /// **'Personal details'**
  String get personalDetails;

  /// No description provided for @gender.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get gender;

  /// No description provided for @dateOfBirth.
  ///
  /// In en, this message translates to:
  /// **'Date of birth'**
  String get dateOfBirth;

  /// No description provided for @policeVerification.
  ///
  /// In en, this message translates to:
  /// **'Police verification'**
  String get policeVerification;

  /// No description provided for @aadhaarAutofillHint.
  ///
  /// In en, this message translates to:
  /// **'Tip: upload a photo of the Aadhaar side with the QR code — name, date of birth, gender and address fill in automatically.'**
  String get aadhaarAutofillHint;

  /// No description provided for @uploadAadhaar.
  ///
  /// In en, this message translates to:
  /// **'Upload Aadhaar (auto-fill)'**
  String get uploadAadhaar;

  /// No description provided for @tenantProfile.
  ///
  /// In en, this message translates to:
  /// **'Tenant profile'**
  String get tenantProfile;

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @authHeadline.
  ///
  /// In en, this message translates to:
  /// **'Rent, dues and repairs in one place.'**
  String get authHeadline;

  /// No description provided for @authBody.
  ///
  /// In en, this message translates to:
  /// **'Automatic monthly invoices, reminders by SMS and WhatsApp, and a clear ledger for every flat.'**
  String get authBody;

  /// No description provided for @termsLine.
  ///
  /// In en, this message translates to:
  /// **'By continuing you agree to the Terms and the Privacy notice (DPDP Act).'**
  String get termsLine;

  /// No description provided for @welcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get welcomeBack;

  /// No description provided for @chooseHowYouUse.
  ///
  /// In en, this message translates to:
  /// **'Choose how you use {name}.'**
  String chooseHowYouUse(String name);

  /// No description provided for @roleOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner / admin'**
  String get roleOwner;

  /// No description provided for @roleOwnerCaption.
  ///
  /// In en, this message translates to:
  /// **'Manage flats and rent'**
  String get roleOwnerCaption;

  /// No description provided for @roleResident.
  ///
  /// In en, this message translates to:
  /// **'Resident'**
  String get roleResident;

  /// No description provided for @roleResidentCaption.
  ///
  /// In en, this message translates to:
  /// **'Pay rent, raise requests'**
  String get roleResidentCaption;

  /// No description provided for @residentSignInHint.
  ///
  /// In en, this message translates to:
  /// **'Use your full name exactly as your owner saved it and your mobile number.'**
  String get residentSignInHint;

  /// No description provided for @nameCaseHint.
  ///
  /// In en, this message translates to:
  /// **'Capitals must match, e.g. Rahul Sharma'**
  String get nameCaseHint;

  /// No description provided for @loginAsResident.
  ///
  /// In en, this message translates to:
  /// **'Sign in as resident'**
  String get loginAsResident;

  /// No description provided for @residentNoAccount.
  ///
  /// In en, this message translates to:
  /// **'No account needed. Your owner adds you when your lease starts.'**
  String get residentNoAccount;

  /// No description provided for @orWithEmail.
  ///
  /// In en, this message translates to:
  /// **'or with email'**
  String get orWithEmail;

  /// No description provided for @loginAsAdmin.
  ///
  /// In en, this message translates to:
  /// **'Log in as admin'**
  String get loginAsAdmin;

  /// No description provided for @newOwner.
  ///
  /// In en, this message translates to:
  /// **'New owner?'**
  String get newOwner;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create an account'**
  String get createAccount;

  /// No description provided for @proTrial.
  ///
  /// In en, this message translates to:
  /// **'14-day Pro trial'**
  String get proTrial;

  /// No description provided for @roleSuperAdmin.
  ///
  /// In en, this message translates to:
  /// **'Super admin'**
  String get roleSuperAdmin;

  /// No description provided for @roleOwnerAdmin.
  ///
  /// In en, this message translates to:
  /// **'Owner admin'**
  String get roleOwnerAdmin;

  /// No description provided for @roleStaff.
  ///
  /// In en, this message translates to:
  /// **'Staff'**
  String get roleStaff;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search flat, tenant or invoice'**
  String get searchHint;

  /// No description provided for @searchNoMatch.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches \"{query}\"'**
  String searchNoMatch(String query);

  /// No description provided for @navFlats.
  ///
  /// In en, this message translates to:
  /// **'Flats'**
  String get navFlats;

  /// No description provided for @navHelp.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get navHelp;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @helpBody.
  ///
  /// In en, this message translates to:
  /// **'Start with Properties: add a property and its flats. Then add occupants and their leases from a flat. Invoices are generated automatically each month; record payments from an invoice or a flat. Residents can pay and raise complaints from the resident app once you invite them.'**
  String get helpBody;

  /// No description provided for @promoTitle.
  ///
  /// In en, this message translates to:
  /// **'Resident app'**
  String get promoTitle;

  /// No description provided for @promoBody.
  ///
  /// In en, this message translates to:
  /// **'Let tenants pay rent and raise complaints from their phone.'**
  String get promoBody;

  /// No description provided for @promoAction.
  ///
  /// In en, this message translates to:
  /// **'Invite residents'**
  String get promoAction;

  /// No description provided for @rentAndPayment.
  ///
  /// In en, this message translates to:
  /// **'Rent & payment'**
  String get rentAndPayment;

  /// No description provided for @paymentDay.
  ///
  /// In en, this message translates to:
  /// **'Payment day of month (1–28)'**
  String get paymentDay;

  /// No description provided for @graceDaysLease.
  ///
  /// In en, this message translates to:
  /// **'Grace days (0–15)'**
  String get graceDaysLease;

  /// No description provided for @maintenancePerMonth.
  ///
  /// In en, this message translates to:
  /// **'Maintenance per month (optional)'**
  String get maintenancePerMonth;

  /// No description provided for @waterPerMonth.
  ///
  /// In en, this message translates to:
  /// **'Water per month (optional)'**
  String get waterPerMonth;

  /// No description provided for @rentChangeNote.
  ///
  /// In en, this message translates to:
  /// **'Changes apply from the next bill. Bills already made keep their amounts.'**
  String get rentChangeNote;

  /// No description provided for @rentDueOn.
  ///
  /// In en, this message translates to:
  /// **'Rent {amount} due on the {day}'**
  String rentDueOn(String amount, String day);

  /// No description provided for @razorpayTitle.
  ///
  /// In en, this message translates to:
  /// **'Online payments (Razorpay)'**
  String get razorpayTitle;

  /// No description provided for @razorpayHelp.
  ///
  /// In en, this message translates to:
  /// **'Rent paid online goes straight into your own Razorpay account. In the Razorpay dashboard create API keys and a webhook (events payment.captured, order.paid, payment_link.paid) pointing at the URL below, then paste the keys here.'**
  String get razorpayHelp;

  /// No description provided for @razorpayConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected: {keyId}'**
  String razorpayConnected(String keyId);

  /// No description provided for @razorpayNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Not connected. Residents see your UPI ID and pay you directly; record those payments yourself.'**
  String get razorpayNotConnected;

  /// No description provided for @razorpayWebhookUrl.
  ///
  /// In en, this message translates to:
  /// **'Webhook URL'**
  String get razorpayWebhookUrl;

  /// No description provided for @razorpayKeyId.
  ///
  /// In en, this message translates to:
  /// **'Key ID (rzp_live_… or rzp_test_…)'**
  String get razorpayKeyId;

  /// No description provided for @razorpayKeySecret.
  ///
  /// In en, this message translates to:
  /// **'Key secret'**
  String get razorpayKeySecret;

  /// No description provided for @razorpayWebhookSecret.
  ///
  /// In en, this message translates to:
  /// **'Webhook secret'**
  String get razorpayWebhookSecret;

  /// No description provided for @razorpayConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect Razorpay'**
  String get razorpayConnect;

  /// No description provided for @razorpayChange.
  ///
  /// In en, this message translates to:
  /// **'Change keys'**
  String get razorpayChange;

  /// No description provided for @signInWithMobile.
  ///
  /// In en, this message translates to:
  /// **'Sign in with mobile number'**
  String get signInWithMobile;

  /// No description provided for @signInWithEmail.
  ///
  /// In en, this message translates to:
  /// **'Sign in with email'**
  String get signInWithEmail;

  /// No description provided for @sendSmsCode.
  ///
  /// In en, this message translates to:
  /// **'Send code by SMS'**
  String get sendSmsCode;

  /// No description provided for @smsCodeSentTo.
  ///
  /// In en, this message translates to:
  /// **'We sent a 6-digit code to {phone}'**
  String smsCodeSentTo(String phone);

  /// No description provided for @smsCode.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get smsCode;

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

  /// No description provided for @reminderDays.
  ///
  /// In en, this message translates to:
  /// **'Reminder days'**
  String get reminderDays;

  /// No description provided for @sameAsSettings.
  ///
  /// In en, this message translates to:
  /// **'Same as Settings → Billing rules'**
  String get sameAsSettings;

  /// No description provided for @change.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get change;

  /// No description provided for @onDueDay.
  ///
  /// In en, this message translates to:
  /// **'On the due date'**
  String get onDueDay;

  /// No description provided for @daysBefore.
  ///
  /// In en, this message translates to:
  /// **'{count} days before'**
  String daysBefore(int count);

  /// No description provided for @daysAfter.
  ///
  /// In en, this message translates to:
  /// **'{count} days after'**
  String daysAfter(int count);

  /// No description provided for @reminderDaysHelp.
  ///
  /// In en, this message translates to:
  /// **'Days from the due date for this flat only, e.g. -3, 0, 5 (−3 = 3 days before). Leave empty to use the days in Settings.'**
  String get reminderDaysHelp;

  /// No description provided for @searchFlatsHint.
  ///
  /// In en, this message translates to:
  /// **'Search flat, property or occupant'**
  String get searchFlatsHint;

  /// No description provided for @noFlatsFound.
  ///
  /// In en, this message translates to:
  /// **'No flats match. Add flats from a property.'**
  String get noFlatsFound;

  /// No description provided for @dueColumn.
  ///
  /// In en, this message translates to:
  /// **'Due'**
  String get dueColumn;

  /// No description provided for @flatsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} flats · {occupied} occupied'**
  String flatsCount(int count, int occupied);

  /// No description provided for @occupantShortHelp.
  ///
  /// In en, this message translates to:
  /// **'Only the basics here. The tenant fills in address, ID, emergency contact, police verification and documents through KYC in the resident app; you see them on their profile.'**
  String get occupantShortHelp;

  /// No description provided for @tenDigitMobile.
  ///
  /// In en, this message translates to:
  /// **'Enter a 10-digit mobile number'**
  String get tenDigitMobile;

  /// No description provided for @sendResidentInvite.
  ///
  /// In en, this message translates to:
  /// **'Invite to the resident app'**
  String get sendResidentInvite;

  /// No description provided for @sendResidentInviteHelp.
  ///
  /// In en, this message translates to:
  /// **'They sign in with this name and mobile, then complete their KYC.'**
  String get sendResidentInviteHelp;

  /// No description provided for @leaseStartDate.
  ///
  /// In en, this message translates to:
  /// **'Lease start'**
  String get leaseStartDate;

  /// No description provided for @rentRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the monthly rent (more than ₹0)'**
  String get rentRequired;

  /// No description provided for @noVacantFlats.
  ///
  /// In en, this message translates to:
  /// **'No vacant flat. Add a flat or move the current occupant out first.'**
  String get noVacantFlats;

  /// No description provided for @rentPreview.
  ///
  /// In en, this message translates to:
  /// **'Rent {rent} due on the {day} · first bill {amount} on {date}'**
  String rentPreview(String rent, String day, String amount, String date);

  /// No description provided for @amountPerMonth.
  ///
  /// In en, this message translates to:
  /// **'Amount per month'**
  String get amountPerMonth;

  /// No description provided for @fromMonth.
  ///
  /// In en, this message translates to:
  /// **'From month'**
  String get fromMonth;

  /// No description provided for @oneTimeCharge.
  ///
  /// In en, this message translates to:
  /// **'One-time'**
  String get oneTimeCharge;

  /// No description provided for @monthlyCharge.
  ///
  /// In en, this message translates to:
  /// **'Every month'**
  String get monthlyCharge;

  /// No description provided for @trkTitle.
  ///
  /// In en, this message translates to:
  /// **'Monthly payment record'**
  String get trkTitle;

  /// No description provided for @trkMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get trkMonth;

  /// No description provided for @trkBilled.
  ///
  /// In en, this message translates to:
  /// **'Billed'**
  String get trkBilled;

  /// No description provided for @trkPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get trkPaid;

  /// No description provided for @trkBalance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get trkBalance;

  /// No description provided for @trkDue.
  ///
  /// In en, this message translates to:
  /// **'Due date'**
  String get trkDue;

  /// No description provided for @trkPaidOn.
  ///
  /// In en, this message translates to:
  /// **'Paid on'**
  String get trkPaidOn;

  /// No description provided for @trkStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get trkStatus;

  /// No description provided for @trkReceipt.
  ///
  /// In en, this message translates to:
  /// **'Receipt'**
  String get trkReceipt;

  /// No description provided for @trkLate.
  ///
  /// In en, this message translates to:
  /// **'late'**
  String get trkLate;

  /// No description provided for @trkStPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get trkStPaid;

  /// No description provided for @trkStPart.
  ///
  /// In en, this message translates to:
  /// **'Part paid'**
  String get trkStPart;

  /// No description provided for @trkStNotPaid.
  ///
  /// In en, this message translates to:
  /// **'Not paid'**
  String get trkStNotPaid;

  /// No description provided for @trkStOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get trkStOverdue;

  /// No description provided for @trkStUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get trkStUpcoming;

  /// No description provided for @trkStNoBill.
  ///
  /// In en, this message translates to:
  /// **'No bill'**
  String get trkStNoBill;

  /// No description provided for @thisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get thisMonth;

  /// No description provided for @depositStatus.
  ///
  /// In en, this message translates to:
  /// **'Deposit'**
  String get depositStatus;

  /// No description provided for @depositState.
  ///
  /// In en, this message translates to:
  /// **'{received} of {amount} received'**
  String depositState(String received, String amount);

  /// No description provided for @searchOccupantsHint.
  ///
  /// In en, this message translates to:
  /// **'Search name, mobile, flat or property'**
  String get searchOccupantsHint;

  /// No description provided for @paymentDayShort.
  ///
  /// In en, this message translates to:
  /// **'Due'**
  String get paymentDayShort;

  /// No description provided for @depositDueChip.
  ///
  /// In en, this message translates to:
  /// **'Deposit due'**
  String get depositDueChip;

  /// No description provided for @addFlats.
  ///
  /// In en, this message translates to:
  /// **'Add flats'**
  String get addFlats;

  /// No description provided for @addOneFlat.
  ///
  /// In en, this message translates to:
  /// **'Add one flat'**
  String get addOneFlat;

  /// No description provided for @moreActions.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get moreActions;

  /// No description provided for @newBlock.
  ///
  /// In en, this message translates to:
  /// **'New block or wing…'**
  String get newBlock;

  /// No description provided for @howManyFloors.
  ///
  /// In en, this message translates to:
  /// **'How many floors?'**
  String get howManyFloors;

  /// No description provided for @hasGroundFloor.
  ///
  /// In en, this message translates to:
  /// **'Has a ground floor'**
  String get hasGroundFloor;

  /// No description provided for @floorN.
  ///
  /// In en, this message translates to:
  /// **'Floor {n}'**
  String floorN(int n);

  /// No description provided for @basementN.
  ///
  /// In en, this message translates to:
  /// **'Basement {n}'**
  String basementN(int n);

  /// No description provided for @groundFloor.
  ///
  /// In en, this message translates to:
  /// **'Ground'**
  String get groundFloor;

  /// No description provided for @otherFloor.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get otherFloor;

  /// No description provided for @shop.
  ///
  /// In en, this message translates to:
  /// **'Shop'**
  String get shop;

  /// No description provided for @fewerOf.
  ///
  /// In en, this message translates to:
  /// **'Fewer {type}, {floor}'**
  String fewerOf(String type, String floor);

  /// No description provided for @moreOf.
  ///
  /// In en, this message translates to:
  /// **'More {type}, {floor}'**
  String moreOf(String type, String floor);

  /// No description provided for @maxFlatsAtOnce.
  ///
  /// In en, this message translates to:
  /// **'At most {max} flats at a time'**
  String maxFlatsAtOnce(int max);

  /// No description provided for @planLimitWarning.
  ///
  /// In en, this message translates to:
  /// **'You will have {total} flats; your plan allows {max}. Upgrade your plan to add more.'**
  String planLimitWarning(int total, int max);

  /// No description provided for @createFlats.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Create flats} =1{Create 1 flat} other{Create {count} flats}}'**
  String createFlats(int count);

  /// No description provided for @blockSummary.
  ///
  /// In en, this message translates to:
  /// **'{flats, plural, =1{1 flat} other{{flats} flats}} · {occupied} occupied · {vacant} vacant'**
  String blockSummary(int flats, int occupied, int vacant);

  /// No description provided for @filterDue.
  ///
  /// In en, this message translates to:
  /// **'Due'**
  String get filterDue;

  /// No description provided for @allTypes.
  ///
  /// In en, this message translates to:
  /// **'All types'**
  String get allTypes;

  /// No description provided for @duePaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get duePaid;

  /// No description provided for @dueAmount.
  ///
  /// In en, this message translates to:
  /// **'{amount} due'**
  String dueAmount(String amount);

  /// No description provided for @overdueAmount.
  ///
  /// In en, this message translates to:
  /// **'{amount} overdue'**
  String overdueAmount(String amount);

  /// No description provided for @flatsOnEachFloor.
  ///
  /// In en, this message translates to:
  /// **'Flats on each floor'**
  String get flatsOnEachFloor;

  /// No description provided for @flatsOnEachFloorHelp.
  ///
  /// In en, this message translates to:
  /// **'Every floor gets the same flats. To change one floor, press the pencil next to it in the preview.'**
  String get flatsOnEachFloorHelp;

  /// No description provided for @previewFlats.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Preview} =1{Preview · 1 flat} other{Preview · {count} flats}}'**
  String previewFlats(int count);

  /// No description provided for @addFlatsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter the floors and how many flats of each type to see the building here.'**
  String get addFlatsEmpty;

  /// No description provided for @editFloor.
  ///
  /// In en, this message translates to:
  /// **'Change {floor}'**
  String editFloor(String floor);

  /// No description provided for @ownLayout.
  ///
  /// In en, this message translates to:
  /// **'Own layout'**
  String get ownLayout;

  /// No description provided for @sameAsOtherFloors.
  ///
  /// In en, this message translates to:
  /// **'Same as other floors'**
  String get sameAsOtherFloors;

  /// No description provided for @usedNumbersSkipped.
  ///
  /// In en, this message translates to:
  /// **'Numbers already used in this block are skipped.'**
  String get usedNumbersSkipped;

  /// No description provided for @renameBlock.
  ///
  /// In en, this message translates to:
  /// **'Rename block'**
  String get renameBlock;

  /// No description provided for @deleteBlock.
  ///
  /// In en, this message translates to:
  /// **'Delete block'**
  String get deleteBlock;

  /// No description provided for @deleteBlockConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete block {name}?'**
  String deleteBlockConfirm(String name);

  /// No description provided for @deleteBlockAndFlatsConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete block {name} and its {count, plural, =1{1 flat} other{{count} flats}}? Their bills and history are kept.'**
  String deleteBlockAndFlatsConfirm(String name, int count);

  /// No description provided for @blockHasTenants.
  ///
  /// In en, this message translates to:
  /// **'{name} can\'t be deleted: these flats have tenants ({flats}). End their leases first.'**
  String blockHasTenants(String name, String flats);

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @deleteFlatConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete flat {number}? Its bills and history are kept, and the number can be used again.'**
  String deleteFlatConfirm(String number);

  /// No description provided for @endLeaseFirst.
  ///
  /// In en, this message translates to:
  /// **'End the lease before deleting this flat'**
  String get endLeaseFirst;

  /// No description provided for @blockOptions.
  ///
  /// In en, this message translates to:
  /// **'Block options'**
  String get blockOptions;

  /// No description provided for @flatOptions.
  ///
  /// In en, this message translates to:
  /// **'Flat options'**
  String get flatOptions;

  /// No description provided for @chooseProperty.
  ///
  /// In en, this message translates to:
  /// **'Choose a property'**
  String get chooseProperty;

  /// No description provided for @nameExactHelp.
  ///
  /// In en, this message translates to:
  /// **'The tenant must type the name exactly like this, capitals included.'**
  String get nameExactHelp;

  /// No description provided for @signInName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get signInName;

  /// No description provided for @copyDetails.
  ///
  /// In en, this message translates to:
  /// **'Copy details'**
  String get copyDetails;

  /// No description provided for @detailsCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get detailsCopied;

  /// No description provided for @branding.
  ///
  /// In en, this message translates to:
  /// **'Branding'**
  String get branding;

  /// No description provided for @brandingHelp.
  ///
  /// In en, this message translates to:
  /// **'Your name and logo replace {app} in the menu, the browser tab, the resident app, bills, receipts and the payment screen.'**
  String brandingHelp(String app);

  /// No description provided for @brandName.
  ///
  /// In en, this message translates to:
  /// **'Brand name'**
  String get brandName;

  /// No description provided for @brandNameHint.
  ///
  /// In en, this message translates to:
  /// **'Leave empty to use the business name'**
  String get brandNameHint;

  /// No description provided for @logo.
  ///
  /// In en, this message translates to:
  /// **'Logo'**
  String get logo;

  /// No description provided for @uploadLogo.
  ///
  /// In en, this message translates to:
  /// **'Upload logo'**
  String get uploadLogo;

  /// No description provided for @logoRule.
  ///
  /// In en, this message translates to:
  /// **'PNG or JPG, up to 2 MB. Square logos look best.'**
  String get logoRule;

  /// No description provided for @logoTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The logo is larger than 2 MB. Choose a smaller file.'**
  String get logoTooLarge;

  /// No description provided for @signedInAs.
  ///
  /// In en, this message translates to:
  /// **'Signed in as {who}'**
  String signedInAs(String who);

  /// No description provided for @useAnotherAccount.
  ///
  /// In en, this message translates to:
  /// **'Use another account'**
  String get useAnotherAccount;

  /// No description provided for @deleteAllFlats.
  ///
  /// In en, this message translates to:
  /// **'Delete all flats'**
  String get deleteAllFlats;

  /// No description provided for @deleteAllFlatsConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete all {count, plural, =1{1 flat} other{{count} flats}}? Their bills and history are kept.'**
  String deleteAllFlatsConfirm(int count);

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @kycRejectedChip.
  ///
  /// In en, this message translates to:
  /// **'KYC rejected'**
  String get kycRejectedChip;

  /// No description provided for @approveKyc.
  ///
  /// In en, this message translates to:
  /// **'Approve KYC'**
  String get approveKyc;

  /// No description provided for @rejectKyc.
  ///
  /// In en, this message translates to:
  /// **'Reject KYC'**
  String get rejectKyc;

  /// No description provided for @approveKycConfirm.
  ///
  /// In en, this message translates to:
  /// **'Approve the KYC of {name}? Their details and all four documents are marked approved.'**
  String approveKycConfirm(String name);

  /// No description provided for @rejectReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'What must the tenant fix?'**
  String get rejectReasonLabel;

  /// No description provided for @rejectReasonHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. PAN photo is blurry, upload a clear one'**
  String get rejectReasonHint;

  /// No description provided for @kycWaitingReview.
  ///
  /// In en, this message translates to:
  /// **'KYC submitted — waiting for your review'**
  String get kycWaitingReview;

  /// No description provided for @kycApprovedOn.
  ///
  /// In en, this message translates to:
  /// **'KYC approved on {date}'**
  String kycApprovedOn(String date);

  /// No description provided for @kycRejectedWith.
  ///
  /// In en, this message translates to:
  /// **'KYC rejected: {reason}'**
  String kycRejectedWith(String reason);

  /// No description provided for @kycToReviewFilter.
  ///
  /// In en, this message translates to:
  /// **'KYC to review'**
  String get kycToReviewFilter;

  /// No description provided for @allPayments.
  ///
  /// In en, this message translates to:
  /// **'All payments'**
  String get allPayments;

  /// No description provided for @toApprove.
  ///
  /// In en, this message translates to:
  /// **'To approve ({count})'**
  String toApprove(int count);

  /// No description provided for @viewScreenshot.
  ///
  /// In en, this message translates to:
  /// **'View screenshot'**
  String get viewScreenshot;

  /// No description provided for @approvePayment.
  ///
  /// In en, this message translates to:
  /// **'Approve payment'**
  String get approvePayment;

  /// No description provided for @approvePaymentConfirm.
  ///
  /// In en, this message translates to:
  /// **'{amount} from {name}, UTR {utr}. Did you receive it in your account? The bill will be marked paid and a receipt made.'**
  String approvePaymentConfirm(String amount, String name, String utr);

  /// No description provided for @rejectPayment.
  ///
  /// In en, this message translates to:
  /// **'Reject payment'**
  String get rejectPayment;

  /// No description provided for @rejectPaymentHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Amount not received in my account'**
  String get rejectPaymentHint;

  /// No description provided for @noProofs.
  ///
  /// In en, this message translates to:
  /// **'No payment screenshots waiting for approval'**
  String get noProofs;

  /// No description provided for @upiQr.
  ///
  /// In en, this message translates to:
  /// **'UPI QR code'**
  String get upiQr;

  /// No description provided for @upiQrHint.
  ///
  /// In en, this message translates to:
  /// **'Residents scan this to pay. Save the QR image from your PhonePe / GPay / bank app and upload it here.'**
  String get upiQrHint;

  /// No description provided for @uploadQr.
  ///
  /// In en, this message translates to:
  /// **'Upload QR image'**
  String get uploadQr;

  /// No description provided for @replaceQr.
  ///
  /// In en, this message translates to:
  /// **'Replace QR image'**
  String get replaceQr;

  /// No description provided for @removeQr.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeQr;

  /// No description provided for @aiVerified.
  ///
  /// In en, this message translates to:
  /// **'Screenshot verified ✓'**
  String get aiVerified;

  /// No description provided for @aiReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t verify screenshot'**
  String get aiReadFailed;

  /// No description provided for @aiNotSuccess.
  ///
  /// In en, this message translates to:
  /// **'Payment not successful on screenshot'**
  String get aiNotSuccess;

  /// No description provided for @aiUtrChanged.
  ///
  /// In en, this message translates to:
  /// **'UTR changed by resident (screenshot: {utr})'**
  String aiUtrChanged(String utr);

  /// No description provided for @aiAmountChanged.
  ///
  /// In en, this message translates to:
  /// **'Amount changed by resident (screenshot: {amount})'**
  String aiAmountChanged(String amount);

  /// No description provided for @aiPayeeMismatch.
  ///
  /// In en, this message translates to:
  /// **'Paid to another UPI ID ({upi})'**
  String aiPayeeMismatch(String upi);

  /// No description provided for @aiAmountNotBill.
  ///
  /// In en, this message translates to:
  /// **'Screenshot amount ≠ bill'**
  String get aiAmountNotBill;

  /// No description provided for @aiDateOld.
  ///
  /// In en, this message translates to:
  /// **'Payment older than 7 days'**
  String get aiDateOld;

  /// No description provided for @aiWarnings.
  ///
  /// In en, this message translates to:
  /// **'AI warnings: {count}. Check your bank app before approving.'**
  String aiWarnings(int count);

  /// No description provided for @chargeBilledNow.
  ///
  /// In en, this message translates to:
  /// **'Billed now for {months}: the tenant can pay it in the app'**
  String chargeBilledNow(String months);

  /// No description provided for @inviteOnlyTitle.
  ///
  /// In en, this message translates to:
  /// **'This website is by invitation only'**
  String get inviteOnlyTitle;

  /// No description provided for @inviteOnlyBody.
  ///
  /// In en, this message translates to:
  /// **'{app} sets up new owners by invitation. Ask us for an invite, then sign in with the email or mobile number the invite was sent to.'**
  String inviteOnlyBody(String app);

  /// No description provided for @choosePassword.
  ///
  /// In en, this message translates to:
  /// **'Choose a password (for your next sign-in)'**
  String get choosePassword;

  /// No description provided for @certificate.
  ///
  /// In en, this message translates to:
  /// **'Certificate'**
  String get certificate;

  /// No description provided for @downloadCertificate.
  ///
  /// In en, this message translates to:
  /// **'Download certificate'**
  String get downloadCertificate;

  /// No description provided for @familyMembers.
  ///
  /// In en, this message translates to:
  /// **'Family members'**
  String get familyMembers;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @newLabel.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get newLabel;

  /// No description provided for @noPoliceApplications.
  ///
  /// In en, this message translates to:
  /// **'No police verification applications yet. Tenants apply from the resident app.'**
  String get noPoliceApplications;

  /// No description provided for @policeAppStatus.
  ///
  /// In en, this message translates to:
  /// **'{s, select, SUBMITTED{Submitted} APPROVED{Verified} REJECTED{Needs changes} other{{s}}}'**
  String policeAppStatus(String s);

  /// No description provided for @policeNotApplied.
  ///
  /// In en, this message translates to:
  /// **'Not applied'**
  String get policeNotApplied;

  /// No description provided for @policeOwnerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tenants apply in the resident app; the {app} verification team submits it to the police and uploads the certificate.'**
  String policeOwnerSubtitle(String app);

  /// No description provided for @policeRelative.
  ///
  /// In en, this message translates to:
  /// **'Father\'s / husband\'s name'**
  String get policeRelative;

  /// No description provided for @presentAddress.
  ///
  /// In en, this message translates to:
  /// **'Present address'**
  String get presentAddress;

  /// No description provided for @previousAddress.
  ///
  /// In en, this message translates to:
  /// **'Previous address'**
  String get previousAddress;

  /// No description provided for @reasonWas.
  ///
  /// In en, this message translates to:
  /// **'Reason: {reason}'**
  String reasonWas(String reason);

  /// No description provided for @tenant.
  ///
  /// In en, this message translates to:
  /// **'Tenant'**
  String get tenant;

  /// No description provided for @viewDetails.
  ///
  /// In en, this message translates to:
  /// **'View details'**
  String get viewDetails;

  /// No description provided for @agr.
  ///
  /// In en, this message translates to:
  /// **'{k, select, name{Full name (as on Aadhaar)} mobile{Mobile number linked to Aadhaar} email{Email} dateOfBirth{Date of birth} occupation{Occupation} address{Permanent address} aadhaarLast4{Aadhaar: last 4 digits} panLast4{PAN: last 4 characters} aadhaarKey{Aadhaar card} panKey{PAN card} photoKey{Passport-size photo} addressProofKey{Permanent address proof} ownershipKey{Ownership proof} electricityKey{Electricity bill} proofType{Type of ownership proof} SALE_DEED{Sale deed} INDEX_II{Index II} TAX_RECEIPT{Property tax receipt} startDate{Start date} endDate{End date} months{Period in months} rent{Monthly rent} deposit{Deposit} purpose{Purpose} RESIDENTIAL{Residential} COMMERCIAL{Commercial} lockInMonths{Lock-in (months)} noticeMonths{Notice period (months)} maintenance{Maintenance} INCLUDED{Included in the rent} TENANT{Paid by the tenant} NONE{Not applicable} maintenanceAmount{Maintenance per month} WAITING_TENANT{Waiting for tenant} SUBMITTED{Submitted} IN_PROCESS{In process} REGISTERED{Registered} REJECTED{Needs changes} CANCELLED{Cancelled} terms{Terms} owner{Owner} tenantPart{Tenant} witness1{Witness 1 (owner)} witness2{Witness 2 (tenant)} property{Property} flat{Flat} area{Area (sq ft)} required{Required} badMobile{Enter a 10-digit Indian mobile number} badEmail{Enter a valid email} badLast4{Enter only the last 4 characters} needFile{Upload this document} upload{Upload} replace{Replace} uploaded{Uploaded} fileRule{PDF up to 10 MB, or JPG / PNG up to 5 MB} imageRule{JPG or PNG up to 5 MB} idHelp{Only the last 4 characters are saved. The full number is read from the document you upload.} other{{k}}}'**
  String agr(String k);

  /// No description provided for @rentAgreement.
  ///
  /// In en, this message translates to:
  /// **'Rent agreement'**
  String get rentAgreement;

  /// No description provided for @rentAgreementSubtitle.
  ///
  /// In en, this message translates to:
  /// **'You start it, the tenant adds their details, and the {app} team registers it and uploads the agreement.'**
  String rentAgreementSubtitle(String app);

  /// No description provided for @agrApply.
  ///
  /// In en, this message translates to:
  /// **'Apply for rent agreement'**
  String get agrApply;

  /// No description provided for @agrOwnerDetails.
  ///
  /// In en, this message translates to:
  /// **'Owner details'**
  String get agrOwnerDetails;

  /// No description provided for @agrNone.
  ///
  /// In en, this message translates to:
  /// **'No rent agreements yet. Apply for one for a flat with a tenant.'**
  String get agrNone;

  /// No description provided for @agrSentOn.
  ///
  /// In en, this message translates to:
  /// **'Sent on'**
  String get agrSentOn;

  /// No description provided for @agrPickFlat.
  ///
  /// In en, this message translates to:
  /// **'Flat'**
  String get agrPickFlat;

  /// No description provided for @agrNoTenants.
  ///
  /// In en, this message translates to:
  /// **'No flat has an active tenant. Add a tenant first.'**
  String get agrNoTenants;

  /// No description provided for @agrOwnerHelp.
  ///
  /// In en, this message translates to:
  /// **'Saved once and reused for every agreement. Changes apply to agreements you send from now on.'**
  String get agrOwnerHelp;

  /// No description provided for @agrDocsHelp.
  ///
  /// In en, this message translates to:
  /// **'Saved once for this property and reused for all its flats.'**
  String get agrDocsHelp;

  /// No description provided for @agrDocs.
  ///
  /// In en, this message translates to:
  /// **'Property documents'**
  String get agrDocs;

  /// No description provided for @agrDocsSaved.
  ///
  /// In en, this message translates to:
  /// **'Documents saved'**
  String get agrDocsSaved;

  /// No description provided for @agrDocsMissing.
  ///
  /// In en, this message translates to:
  /// **'Not uploaded yet'**
  String get agrDocsMissing;

  /// No description provided for @agrOwnerSaved.
  ///
  /// In en, this message translates to:
  /// **'Owner details saved.'**
  String get agrOwnerSaved;

  /// No description provided for @agrStepOwner.
  ///
  /// In en, this message translates to:
  /// **'Your details and witness 1'**
  String get agrStepOwner;

  /// No description provided for @agrSaveNext.
  ///
  /// In en, this message translates to:
  /// **'Save and continue'**
  String get agrSaveNext;

  /// No description provided for @agrOtherWitness.
  ///
  /// In en, this message translates to:
  /// **'Use a different witness for this agreement'**
  String get agrOtherWitness;

  /// No description provided for @agrSend.
  ///
  /// In en, this message translates to:
  /// **'Send to tenant'**
  String get agrSend;

  /// No description provided for @agrSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get agrSaveChanges;

  /// No description provided for @agrResubmit.
  ///
  /// In en, this message translates to:
  /// **'Fix and resubmit'**
  String get agrResubmit;

  /// No description provided for @agrSent.
  ///
  /// In en, this message translates to:
  /// **'Sent. The tenant can now add their details in the resident app.'**
  String get agrSent;

  /// No description provided for @agrSaved.
  ///
  /// In en, this message translates to:
  /// **'Rent agreement updated.'**
  String get agrSaved;

  /// No description provided for @agrLocked.
  ///
  /// In en, this message translates to:
  /// **'This flat already has a rent agreement in progress. It cannot be changed right now.'**
  String get agrLocked;

  /// No description provided for @agrCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel request'**
  String get agrCancel;

  /// No description provided for @agrCancelConfirm.
  ///
  /// In en, this message translates to:
  /// **'Cancel this rent agreement request? The tenant will be told.'**
  String get agrCancelConfirm;

  /// No description provided for @agrDownload.
  ///
  /// In en, this message translates to:
  /// **'Download agreement'**
  String get agrDownload;

  /// No description provided for @agrNotStarted.
  ///
  /// In en, this message translates to:
  /// **'Not started'**
  String get agrNotStarted;

  /// No description provided for @agrFixOwner.
  ///
  /// In en, this message translates to:
  /// **'You need to fix this and resubmit.'**
  String get agrFixOwner;

  /// No description provided for @agrFixTenant.
  ///
  /// In en, this message translates to:
  /// **'The tenant needs to fix this and resubmit.'**
  String get agrFixTenant;

  /// No description provided for @agrBadMonths.
  ///
  /// In en, this message translates to:
  /// **'Enter 0 to {max}'**
  String agrBadMonths(String max);

  /// No description provided for @agrEndBeforeStart.
  ///
  /// In en, this message translates to:
  /// **'The end date must be after the start date'**
  String get agrEndBeforeStart;

  /// No description provided for @agrPeriod.
  ///
  /// In en, this message translates to:
  /// **'Period: {months} months'**
  String agrPeriod(String months);

  /// No description provided for @agrTenantPending.
  ///
  /// In en, this message translates to:
  /// **'The tenant has not added their details yet.'**
  String get agrTenantPending;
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
