// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get tagline => 'Rent, dues and repairs in one place';

  @override
  String get loginTitle => 'Log in';

  @override
  String get signupTitle => 'Create your account';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get fullName => 'Full name';

  @override
  String get mobile => 'Mobile number';

  @override
  String get mobileHint => '98765 43210';

  @override
  String get loginButton => 'Log in';

  @override
  String get signupButton => 'Create account';

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get noAccount => 'New here? Create an account';

  @override
  String get haveAccount => 'Already have an account? Log in';

  @override
  String get checkEmailTitle => 'Check your email';

  @override
  String checkEmailBody(String email) {
    return 'We sent a link to $email. Open it to verify your email, then log in.';
  }

  @override
  String get backToLogin => 'Back to login';

  @override
  String get resetTitle => 'Reset password';

  @override
  String get resetBody =>
      'Enter your email and we\'ll send a link to set a new password. The link works once and expires in 1 hour.';

  @override
  String get sendLink => 'Send link';

  @override
  String get resetSent =>
      'If an account exists for that email, a reset link is on its way.';

  @override
  String get newPasswordTitle => 'Set a new password';

  @override
  String get newPassword => 'New password';

  @override
  String get savePassword => 'Save password';

  @override
  String get onboardingTitle => 'Set up your account';

  @override
  String get onboardingIntro =>
      'Tell us about you and your business. Due date, invoice numbers and UPI ID start with sensible defaults; change them any time in Settings → Billing rules.';

  @override
  String get organizationName => 'Business or owner name';

  @override
  String get organizationHint => 'Sunrise Rentals';

  @override
  String get invoiceDetails => 'Invoice details';

  @override
  String get dueDay => 'Rent due on day';

  @override
  String get invoicePrefix => 'Invoice number prefix';

  @override
  String get receiptPrefix => 'Receipt number prefix';

  @override
  String get upiId => 'UPI ID (optional)';

  @override
  String get upiHint => 'name@bank';

  @override
  String get finishSetup => 'Finish setup';

  @override
  String welcome(String name) {
    return 'Welcome, $name';
  }

  @override
  String get homeNext => 'Next: add your first property.';

  @override
  String get signOut => 'Sign out';

  @override
  String get retry => 'Try again';

  @override
  String get genericError => 'Something went wrong. Please try again.';

  @override
  String get navDashboard => 'Dashboard';

  @override
  String get navProperties => 'Properties';

  @override
  String get propertiesTitle => 'Properties';

  @override
  String get addProperty => 'Add property';

  @override
  String get editProperty => 'Edit property';

  @override
  String get noProperties =>
      'No properties yet. Add your first building to start adding flats.';

  @override
  String get propertyName => 'Property name';

  @override
  String get address => 'Address';

  @override
  String get city => 'City';

  @override
  String get state => 'State';

  @override
  String get pincode => 'Pincode';

  @override
  String get invalidPincode => 'Enter a 6-digit pincode';

  @override
  String flatsSummary(int flats, int occupied) {
    return '$flats flats · $occupied occupied';
  }

  @override
  String get archive => 'Archive';

  @override
  String get archivePropertyConfirm =>
      'Archive this property? It will no longer appear in lists.';

  @override
  String archiveFlatConfirm(String number) {
    return 'Archive flat $number? Its number can be reused.';
  }

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get addFlat => 'Add flat';

  @override
  String get editFlat => 'Edit flat';

  @override
  String get addBlock => 'Add block';

  @override
  String get blockName => 'Block or wing name';

  @override
  String get allBlocks => 'All';

  @override
  String get noBlock => 'No block';

  @override
  String get noFlats => 'No flats in this property yet.';

  @override
  String get flatNumber => 'Flat number';

  @override
  String get floor => 'Floor';

  @override
  String get flatType => 'Type';

  @override
  String get area => 'Area (sq ft)';

  @override
  String get status => 'Status';

  @override
  String get statusVacant => 'Vacant';

  @override
  String get statusOccupied => 'Occupied';

  @override
  String get statusMaintenance => 'Maintenance';

  @override
  String get invalidNumber => 'Enter a number';

  @override
  String get required => 'Required';

  @override
  String get invalidEmail => 'Enter a valid email';

  @override
  String get passwordRule => 'At least 8 characters with a letter and a number';

  @override
  String get invalidMobile => 'Enter a 10-digit Indian mobile number';

  @override
  String get invalidPrefix => 'Use capital letters, digits or -';

  @override
  String get invalidUpi => 'Enter a UPI ID like name@bank';

  @override
  String get importFlats => 'Import from Excel';

  @override
  String get importHelp =>
      'Fill the template: one flat per row. Blocks that don\'t exist yet are created. Bad rows are skipped and listed below.';

  @override
  String get downloadTemplate => 'Download template';

  @override
  String get chooseFile => 'Choose .xlsx file';

  @override
  String importDone(int count) {
    return '$count flats added';
  }

  @override
  String importRowError(int row) {
    return 'Row $row';
  }

  @override
  String get close => 'Close';

  @override
  String get continueWithGoogle => 'Continue with Google';

  @override
  String get orDivider => 'or';

  @override
  String get block => 'Block';

  @override
  String get accountName => 'Account name';

  @override
  String get accountNumber => 'Account number';

  @override
  String get action => 'Action';

  @override
  String get activeFrom => 'Active from';

  @override
  String get activeTo => 'Active to';

  @override
  String get activeToOptional => 'Active to (optional)';

  @override
  String get addCharge => 'Add charge';

  @override
  String get addDocument => 'Add document';

  @override
  String get addExpense => 'Add expense';

  @override
  String get addLine => 'Add line';

  @override
  String get addNote => 'Write a note or reply';

  @override
  String get addOccupant => 'Add occupant';

  @override
  String get addOccupantFirst => 'Add the occupant first';

  @override
  String get addPhoto => 'Add photo';

  @override
  String get adhocInvoice => 'Ad hoc invoice';

  @override
  String get age => 'Age';

  @override
  String ageDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
      zero: 'Today',
    );
    return '$_temp0';
  }

  @override
  String get all => 'All';

  @override
  String get allowPartial => 'Residents may pay part of a bill online';

  @override
  String get allProperties => 'All properties';

  @override
  String alreadyBilled(int count) {
    return '$count flats were already billed for this month and were skipped.';
  }

  @override
  String get amount => 'Amount';

  @override
  String amountExceedsDue(String balance) {
    return 'Amount is more than the balance of $balance';
  }

  @override
  String get attachBill => 'Attach bill (PDF/JPG/PNG)';

  @override
  String get audience => 'Send to';

  @override
  String get auditLog => 'Audit log';

  @override
  String get balance => 'Balance';

  @override
  String get bankName => 'Bank name';

  @override
  String get bill => 'Bill';

  @override
  String get billAttached => 'Bill attached';

  @override
  String get billingRules => 'Billing rules';

  @override
  String get branch => 'Branch';

  @override
  String get calculation => 'Calculation';

  @override
  String get cancelInvoice => 'Cancel invoice';

  @override
  String cancelInvoiceTitle(String number) {
    return 'Cancel $number?';
  }

  @override
  String get category => 'Category';

  @override
  String get changes => 'Changes';

  @override
  String changeStatusTo(String status) {
    return 'Mark as $status';
  }

  @override
  String get channel => 'Channel';

  @override
  String get channels => 'Send by';

  @override
  String get channelsHelp =>
      'Push reaches residents in the app. SMS and WhatsApp count toward your monthly message quota.';

  @override
  String get chargesHelp =>
      'Monthly charges added to every invoice of this flat';

  @override
  String get chargeType => 'Charge';

  @override
  String get chequeNo => 'Cheque number';

  @override
  String get chooseFileFirst => 'Choose a file';

  @override
  String get chooseFlatForLedger => 'Choose a flat to see its ledger.';

  @override
  String get collectionByMonth => 'Collected by month';

  @override
  String get createLink => 'Create link';

  @override
  String get currentPlan => 'Plan';

  @override
  String get date => 'Date';

  @override
  String daysOverdue(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days overdue',
      one: '1 day overdue',
    );
    return '$_temp0';
  }

  @override
  String get deductions => 'Deductions';

  @override
  String get deductionsHelp =>
      'Kept from the deposit at move-out (repairs, cleaning, unpaid bills).';

  @override
  String get deposit => 'Deposit';

  @override
  String get depositAmount => 'Security deposit';

  @override
  String get depositDue => 'Deposit due';

  @override
  String get depositHeld => 'Deposit held';

  @override
  String get depositReceived => 'Received';

  @override
  String get depositRefunded => 'Refunded';

  @override
  String get description => 'Description';

  @override
  String get documents => 'Documents';

  @override
  String get documentType => 'Document type';

  @override
  String get downloadPdf => 'Download PDF';

  @override
  String get dueDate => 'Due date';

  @override
  String get duesFromDeposit => 'Dues paid from deposit';

  @override
  String get duesLeft => 'Dues still unpaid';

  @override
  String get edit => 'Edit';

  @override
  String get editCharge => 'Edit charge';

  @override
  String get editExpense => 'Edit expense';

  @override
  String get editLease => 'Edit lease';

  @override
  String get editOccupant => 'Edit occupant';

  @override
  String get emergencyContact => 'Emergency contact';

  @override
  String get endDate => 'End date';

  @override
  String get endDateOptional => 'End date (optional)';

  @override
  String get entity => 'Record';

  @override
  String enumLabel(String value) {
    String _temp0 = intl.Intl.selectLogic(value, {
      'UNPAID': 'Unpaid',
      'PARTIAL': 'Partly paid',
      'PAID': 'Paid',
      'OVERDUE': 'Overdue',
      'CANCELLED': 'Cancelled',
      'OPEN': 'Open',
      'IN_PROGRESS': 'In progress',
      'RESOLVED': 'Resolved',
      'CLOSED': 'Closed',
      'REOPENED': 'Reopened',
      'QUEUED': 'Queued',
      'SENT': 'Sent',
      'DELIVERED': 'Delivered',
      'FAILED': 'Failed',
      'ACTIVE': 'Active',
      'MOVED_OUT': 'Moved out',
      'ENDED': 'Ended',
      'TERMINATED': 'Terminated',
      'SUSPENDED': 'Suspended',
      'SETTLED': 'Settled',
      'PENDING': 'Pending',
      'REVIEWED': 'Reviewed',
      'REJECTED': 'Rejected',
      'REVERSED': 'Reversed',
      'TENANT': 'Tenant',
      'FAMILY': 'Family member',
      'SELF': 'Owner',
      'AADHAAR': 'Aadhaar card',
      'PAN': 'PAN card',
      'SIGNATURE': 'Signature',
      'PASSPORT': 'Passport',
      'DRIVING_LICENCE': 'Driving licence',
      'VOTER_ID': 'Voter ID',
      'OTHER': 'Other',
      'AGREEMENT': 'Agreement',
      'ID_PROOF': 'ID proof',
      'POLICE_VERIFICATION': 'Police verification',
      'PHOTO': 'Photo',
      'RENT': 'Rent',
      'MAINTENANCE': 'Maintenance',
      'WATER': 'Water',
      'ELECTRICITY': 'Electricity',
      'PARKING': 'Parking',
      'LATE_FEE': 'Late fee',
      'FIXED': 'Fixed per month',
      'PER_SQFT': 'Per sq ft',
      'PER_UNIT': 'Per unit',
      'PERCENT': 'Percent of balance',
      'NONE': 'None',
      'CASH': 'Cash',
      'UPI': 'UPI',
      'CHEQUE': 'Cheque',
      'BANK': 'Bank transfer',
      'ONLINE': 'Online',
      'INVOICE': 'Payment',
      'DEPOSIT': 'Deposit',
      'REFUND': 'Refund',
      'REVERSAL': 'Reversal',
      'REPAIR': 'Repair',
      'SALARY': 'Salary',
      'TAX': 'Tax',
      'CLEANING': 'Cleaning',
      'SECURITY': 'Security',
      'PLUMBING': 'Plumbing',
      'ELECTRICAL': 'Electrical',
      'CARPENTRY': 'Carpentry',
      'LIFT': 'Lift',
      'PAINTING': 'Painting',
      'APPLIANCE': 'Appliance',
      'LOW': 'Low',
      'MEDIUM': 'Medium',
      'HIGH': 'High',
      'URGENT': 'Urgent',
      'ALL': 'Everyone',
      'PROPERTY': 'One property',
      'FLATS': 'Chosen flats',
      'SMS': 'SMS',
      'WHATSAPP': 'WhatsApp',
      'PUSH': 'App',
      'MONTHLY': 'Monthly',
      'ADHOC': 'Ad hoc',
      'FINAL': 'Final',
      'INSERT': 'Created',
      'UPDATE': 'Changed',
      'DELETE': 'Deleted',
      'INVOICES': 'Invoice',
      'PAYMENTS': 'Payment',
      'LEASES': 'Lease',
      'DEPOSITS': 'Deposit',
      'OCCUPANTS': 'Occupant',
      'FLAT_CHARGES': 'Charge',
      'RAZORPAY_LINKS': 'Payment links',
      'REMINDERS': 'Reminders',
      'REPORTS': 'Reports',
      'EXPORTS': 'Exports',
      'WHATSAPP_MSGS': 'WhatsApp',
      'M': 'Male',
      'F': 'Female',
      'T': 'Transgender',
      'NOT_STARTED': 'Not started',
      'APPLIED': 'Applied',
      'VERIFIED': 'Verified',
      'APPROVED': 'Approved',
      'other': '$value',
    });
    return '$_temp0';
  }

  @override
  String get error => 'Error';

  @override
  String get exportExcel => 'Excel';

  @override
  String get exportPdf => 'PDF';

  @override
  String get fileName => 'File';

  @override
  String get flat => 'Flat';

  @override
  String get flatsUsed => 'Flats';

  @override
  String get from => 'From';

  @override
  String get generate => 'Generate';

  @override
  String generateDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count invoices created',
      one: '1 invoice created',
      zero: 'No new invoices',
    );
    return '$_temp0';
  }

  @override
  String get generateHelp =>
      'Creates this month\'s invoices for every flat with an active lease now, instead of waiting for the nightly run. Flats already billed are skipped.';

  @override
  String get generateInvoices => 'Generate now';

  @override
  String get graceDays => 'Grace days';

  @override
  String get history => 'History';

  @override
  String get idLast4 => 'ID last 4 characters';

  @override
  String get idLast4Rule => 'Enter only the last 4 characters';

  @override
  String get idProof => 'ID proof';

  @override
  String get ifsc => 'IFSC';

  @override
  String get internalNote => 'Internal note';

  @override
  String get internalNoteHelp => 'Internal note (the resident does not see it)';

  @override
  String get invalidAmount => 'Enter an amount';

  @override
  String get invoiceNo => 'Invoice';

  @override
  String get issueDate => 'Issued';

  @override
  String kpiBilled(String amount) {
    return 'Billed $amount';
  }

  @override
  String get kpiCollected => 'Collected this month';

  @override
  String get kpiComplaints => 'Open complaints';

  @override
  String get kpiExpenses => 'Expenses this month';

  @override
  String get kpiLeasesEnding => 'Leases ending in 30 days';

  @override
  String get kpiNet => 'Net income';

  @override
  String get kpiOccupancy => 'Occupancy';

  @override
  String kpiOccupancyCaption(int occupied, int flats, int properties) {
    return '$occupied of $flats flats · $properties properties';
  }

  @override
  String get kpiOverdue => 'Overdue';

  @override
  String kpiOverdueFlats(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count flats',
      one: '1 flat',
    );
    return '$_temp0';
  }

  @override
  String get kpiPending => 'Pending this month';

  @override
  String get labelOptional => 'Label (optional)';

  @override
  String get lateFee => 'Late fee';

  @override
  String get lateFeeAmount => 'Late fee (₹)';

  @override
  String get lateFeePercent => 'Late fee (% of balance)';

  @override
  String get leadDays => 'Invoice days before due';

  @override
  String get leaseEnds => 'Lease ends';

  @override
  String get lines => 'Lines';

  @override
  String get linkCreated => 'Payment link created';

  @override
  String get membersCount => 'People living here';

  @override
  String get message => 'Message';

  @override
  String get messageLog => 'Messages log';

  @override
  String get messagesUsed => 'Messages this month';

  @override
  String get mode => 'Mode';

  @override
  String get month => 'Month';

  @override
  String get monthlyRent => 'Monthly rent';

  @override
  String get moveOut => 'Move out';

  @override
  String get moveOutConfirm => 'Move out and settle';

  @override
  String get moveOutDate => 'Move-out date';

  @override
  String get moveOutHelp =>
      'This ends the lease, cancels unpaid bills for the months after the move-out, pays dues from the deposit, keeps the deductions and records the refund. Bills already issued are not changed. It cannot be undone.';

  @override
  String get navComplaints => 'Complaints';

  @override
  String get navExpenses => 'Expenses';

  @override
  String get navInvoices => 'Invoices';

  @override
  String get navNotices => 'Notices';

  @override
  String get navOccupants => 'Occupants';

  @override
  String get navPayments => 'Payments';

  @override
  String get navReports => 'Reports';

  @override
  String get navSettings => 'Settings';

  @override
  String newBalance(String amount) {
    return 'New balance $amount';
  }

  @override
  String get newComplaint => 'New complaint';

  @override
  String get leaseMissing => 'Lease missing';

  @override
  String get addLease => 'Add lease';

  @override
  String tenantNoLease(String name) {
    return '$name lives here but has no lease yet. Add the rent details to start billing and rent agreements.';
  }

  @override
  String get newLease => 'New lease';

  @override
  String get newNotice => 'New notice';

  @override
  String get nextDue => 'Next due';

  @override
  String get noAudit => 'No changes recorded yet.';

  @override
  String get noCharges =>
      'No monthly charges. Rent comes from the lease; add maintenance, water or parking here.';

  @override
  String get noComplaints => 'No complaints here.';

  @override
  String get noExpenses => 'No expenses for this filter.';

  @override
  String get noInvoices => 'No invoices yet.';

  @override
  String get noLease =>
      'No active lease. Add the occupant, then create a lease to start billing.';

  @override
  String get noMessages => 'No messages sent yet.';

  @override
  String get noNotices => 'No notices yet.';

  @override
  String get noOccupant => 'No occupant';

  @override
  String get noOccupants => 'No occupants here.';

  @override
  String get noOverdue => 'No overdue flats.';

  @override
  String get noPayments => 'No payments yet.';

  @override
  String get noReportRows => 'Nothing in this period.';

  @override
  String get noteOptional => 'Note (optional)';

  @override
  String get occupant => 'Occupant';

  @override
  String get occupantKind => 'Occupant type';

  @override
  String get occupants => 'Occupants';

  @override
  String get offsetsRule =>
      'Up to 8 numbers from -30 to 30, separated by commas';

  @override
  String get open => 'Open';

  @override
  String get organization => 'Organization';

  @override
  String get paid => 'Paid';

  @override
  String get paidOn => 'Paid on';

  @override
  String paymentLinkHelp(String amount) {
    return 'A Razorpay link for $amount. The invoice is marked paid as soon as the payment arrives.';
  }

  @override
  String get period => 'Period';

  @override
  String get photo => 'Photo';

  @override
  String planCaption(String price, String flats, int messages) {
    return '$price/flat · $flats flats · $messages messages';
  }

  @override
  String get plans => 'Plans';

  @override
  String get preferredVisit => 'Preferred visit time';

  @override
  String get priority => 'Priority';

  @override
  String get property => 'Property';

  @override
  String get publish => 'Publish';

  @override
  String get qty => 'Qty';

  @override
  String get raisedOn => 'Raised';

  @override
  String rangeRule(int min, int max) {
    return 'Enter $min to $max';
  }

  @override
  String get rate => 'Rate';

  @override
  String get ratePerMonth => 'Amount per month';

  @override
  String get ratePerSqft => 'Rate per sq ft';

  @override
  String get ratePerUnit => 'Rate per unit';

  @override
  String get reason => 'Reason';

  @override
  String get reasonRule => 'Write at least 3 characters';

  @override
  String get receipt => 'Receipt';

  @override
  String get receiptNo => 'Receipt';

  @override
  String get recipient => 'To';

  @override
  String get recordDeposit => 'Record deposit';

  @override
  String get recordPayment => 'Record payment';

  @override
  String get reference => 'Reference (UTR, txn id)';

  @override
  String get refund => 'Refund';

  @override
  String get refundMode => 'Refund paid by';

  @override
  String get reminderOffsets => 'Days from due date (−3 = 3 days before)';

  @override
  String get reminders => 'Reminders';

  @override
  String get remindersForFlat => 'Payment reminders for this flat';

  @override
  String get remindersForFlatHelp =>
      'SMS before and after the due date (Settings → Billing rules)';

  @override
  String get remindersOn => 'Send due reminders';

  @override
  String get remove => 'Remove';

  @override
  String get removeChargeConfirm =>
      'Remove this charge? Invoices already made keep it.';

  @override
  String get removeDocumentConfirm => 'Remove this document?';

  @override
  String get removeExpenseConfirm => 'Remove this expense?';

  @override
  String get removeNoticeConfirm =>
      'Remove this notice from the residents\' feed?';

  @override
  String get rentIncrease => 'Yearly rent increase (%)';

  @override
  String reportName(String name) {
    String _temp0 = intl.Intl.selectLogic(name, {
      'collection': 'Collection',
      'dues': 'Dues & defaulters',
      'expenses': 'Expenses by category',
      'income_expense': 'Income vs expense',
      'ledger': 'Flat ledger',
      'other': '$name',
    });
    return '$_temp0';
  }

  @override
  String get reverse => 'Reverse';

  @override
  String get reverseHelp =>
      'Use this for a payment recorded by mistake. The invoice balance goes back up; nothing is deleted.';

  @override
  String reverseTitle(String amount) {
    return 'Reverse payment of $amount?';
  }

  @override
  String get saved => 'Saved';

  @override
  String get savePayment => 'Save & send receipt';

  @override
  String get send => 'Send';

  @override
  String get sendPaymentLink => 'Send payment link';

  @override
  String get settlement => 'Settlement';

  @override
  String get startDate => 'Start date';

  @override
  String get subscription => 'Subscription';

  @override
  String get tabCharges => 'Charges';

  @override
  String get tabLease => 'Lease';

  @override
  String get tabOverview => 'Overview';

  @override
  String get thread => 'Updates';

  @override
  String get title => 'Title';

  @override
  String get to => 'To';

  @override
  String get topOverdue => 'Top overdue flats';

  @override
  String get total => 'Total';

  @override
  String get type => 'Type';

  @override
  String get unlimited => 'Unlimited';

  @override
  String get upgradeHelp =>
      'To change your plan, contact support. Online upgrades are coming soon.';

  @override
  String get uploadFile => 'Upload file';

  @override
  String get validTill => 'Valid till';

  @override
  String get vendorOptional => 'Vendor';

  @override
  String get security => 'Security';

  @override
  String get codeRule => 'Enter the 6-digit code';

  @override
  String get mfaTitle => 'Two-step verification';

  @override
  String get mfaBody =>
      'Open your authenticator app (Google Authenticator, Microsoft Authenticator, Authy) and enter the 6-digit code for FlatApp.';

  @override
  String get mfaCode => '6-digit code';

  @override
  String get verify => 'Verify';

  @override
  String get mfaSetupTitle => 'Set up the authenticator app';

  @override
  String get mfaSetupBody =>
      'In your authenticator app choose \"Add account\" → \"Enter a setup key\" and type the key below (time-based). Then enter the 6-digit code it shows.';

  @override
  String get mfaSecret => 'Setup key';

  @override
  String get mfaUri => 'Or paste this link into an app that accepts it';

  @override
  String get mfaHeading => 'Authenticator app';

  @override
  String get mfaRequiredSuperAdmin =>
      'Required for the operator account: operator pages work only after you verify with a code.';

  @override
  String get mfaOptional =>
      'Optional. When it is on, logging in also asks for a code from your phone, so a stolen password is not enough.';

  @override
  String get mfaEnable => 'Turn on';

  @override
  String get mfaOn => 'On';

  @override
  String get mfaRemoveConfirm =>
      'Turn off two-step verification for this account?';

  @override
  String get leasesEndingSoon => 'Leases ending in the next 60 days';

  @override
  String daysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days left',
      one: '1 day left',
      zero: 'Ends today',
    );
    return '$_temp0';
  }

  @override
  String get callTip => 'Call';

  @override
  String get whatsappTip => 'Message on WhatsApp';

  @override
  String overdueMessage(String name, String amount, String flat) {
    return 'Hello $name, $amount is overdue for flat $flat. Please pay at the earliest. Thank you.';
  }

  @override
  String leaseEndMessage(String name, String flat, String date) {
    return 'Hello $name, your lease for flat $flat ends on $date. Please let us know if you want to renew.';
  }

  @override
  String get navResidents => 'Resident app';

  @override
  String get tabInvites => 'Invites';

  @override
  String get tabLeaseRequests => 'Lease requests';

  @override
  String get tabDocReview => 'KYC to review';

  @override
  String get inviteTenant => 'Invite tenant';

  @override
  String get phone => 'Mobile (+91…)';

  @override
  String get inviteHelp =>
      'The tenant signs in to the resident app with their full name and mobile number, exactly as you save them here.';

  @override
  String get inviteCreated =>
      'Invite ready. Give the tenant these sign-in details:';

  @override
  String get shareWhatsapp => 'Share on WhatsApp';

  @override
  String get copyLink => 'Copy link';

  @override
  String get linkCopied => 'Link copied';

  @override
  String get resend => 'Resend';

  @override
  String get revoke => 'Revoke';

  @override
  String get removeAccess => 'Remove access';

  @override
  String get approve => 'Approve';

  @override
  String get reject => 'Reject';

  @override
  String inviteState(String s) {
    String _temp0 = intl.Intl.selectLogic(s, {
      'SENT': 'Not signed in yet',
      'JOINED': 'Joined',
      'LOCKED': 'Locked for 15 min',
      'REVOKED': 'Revoked',
      'other': '$s',
    });
    return '$_temp0';
  }

  @override
  String sentCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Sent $n times',
      one: 'Sent once',
    );
    return '$_temp0';
  }

  @override
  String get noInvites =>
      'No invites yet. Invite a tenant so they can see bills, pay online and raise complaints from their phone.';

  @override
  String get noLeaseRequests => 'No lease requests';

  @override
  String get noDocsToReview => 'No KYC waiting for review';

  @override
  String get decisionNote => 'Note to the resident (optional)';

  @override
  String leaseRequestLine(String type, String date) {
    String _temp0 = intl.Intl.selectLogic(type, {
      'RENEW': 'Renew until',
      'VACATE': 'Move out on',
      'other': '$type',
    });
    return '$_temp0 $date';
  }

  @override
  String inviteMessage(String name, String url, String phone) {
    return 'Hello $name, you are invited to the resident app: $url\nSign in with\nName: $name\nMobile: $phone\nType your name exactly like this. You can see your bills, pay and raise complaints.';
  }

  @override
  String familyOf(String name) {
    return 'Family of $name';
  }

  @override
  String requestedBy(String name, String date) {
    return 'Requested by $name · $date';
  }

  @override
  String get kycPending => 'KYC pending';

  @override
  String get kycVerified => 'KYC verified';

  @override
  String get kycToReview => 'KYC to review';

  @override
  String get kycTitle => 'Tenant profile & KYC';

  @override
  String get kycNotSubmitted => 'KYC not submitted yet';

  @override
  String get permanentAddress => 'Permanent address';

  @override
  String get occupation => 'Occupation';

  @override
  String get submittedOn => 'Submitted on';

  @override
  String get notUploaded => 'Not uploaded';

  @override
  String get openFlat => 'Open flat';

  @override
  String get viewKyc => 'Profile & KYC';

  @override
  String get aadhaarFilled =>
      'Details filled from the Aadhaar QR code. Please check them.';

  @override
  String get personalDetails => 'Personal details';

  @override
  String get gender => 'Gender';

  @override
  String get dateOfBirth => 'Date of birth';

  @override
  String get policeVerification => 'Police verification';

  @override
  String get aadhaarAutofillHint =>
      'Tip: upload a photo of the Aadhaar side with the QR code — name, date of birth, gender and address fill in automatically.';

  @override
  String get uploadAadhaar => 'Upload Aadhaar (auto-fill)';

  @override
  String get tenantProfile => 'Tenant profile';

  @override
  String get download => 'Download';

  @override
  String get authHeadline => 'Rent, dues and repairs in one place.';

  @override
  String get authBody =>
      'Automatic monthly invoices, reminders by SMS and WhatsApp, and a clear ledger for every flat.';

  @override
  String get termsLine =>
      'By continuing you agree to the Terms and the Privacy notice (DPDP Act).';

  @override
  String get welcomeBack => 'Welcome back';

  @override
  String chooseHowYouUse(String name) {
    return 'Choose how you use $name.';
  }

  @override
  String get roleOwner => 'Owner / admin';

  @override
  String get roleOwnerCaption => 'Manage flats and rent';

  @override
  String get roleResident => 'Resident';

  @override
  String get roleResidentCaption => 'Pay rent, raise requests';

  @override
  String get residentSignInHint =>
      'Use your full name exactly as your owner saved it and your mobile number.';

  @override
  String get nameCaseHint => 'Capitals must match, e.g. Rahul Sharma';

  @override
  String get loginAsResident => 'Sign in as resident';

  @override
  String get residentNoAccount =>
      'No account needed. Your owner adds you when your lease starts.';

  @override
  String get orWithEmail => 'or with email';

  @override
  String get loginAsAdmin => 'Log in as admin';

  @override
  String get newOwner => 'New owner?';

  @override
  String get createAccount => 'Create an account';

  @override
  String get proTrial => '14-day Pro trial';

  @override
  String get roleSuperAdmin => 'Super admin';

  @override
  String get roleOwnerAdmin => 'Owner admin';

  @override
  String get roleStaff => 'Staff';

  @override
  String get searchHint => 'Search flat, tenant or invoice';

  @override
  String searchNoMatch(String query) {
    return 'Nothing matches \"$query\"';
  }

  @override
  String get navFlats => 'Flats';

  @override
  String get navHelp => 'Help';

  @override
  String get ok => 'OK';

  @override
  String get helpBody =>
      'Start with Properties: add a property and its flats. Then add occupants and their leases from a flat. Invoices are generated automatically each month; record payments from an invoice or a flat. Residents can pay and raise complaints from the resident app once you invite them.';

  @override
  String get promoTitle => 'Resident app';

  @override
  String get promoBody =>
      'Let tenants pay rent and raise complaints from their phone.';

  @override
  String get promoAction => 'Invite residents';

  @override
  String get rentAndPayment => 'Rent & payment';

  @override
  String get paymentDay => 'Payment day of month (1–28)';

  @override
  String get graceDaysLease => 'Grace days (0–15)';

  @override
  String get maintenancePerMonth => 'Maintenance per month (optional)';

  @override
  String get waterPerMonth => 'Water per month (optional)';

  @override
  String get rentChangeNote =>
      'Changes apply from the next bill. Bills already made keep their amounts.';

  @override
  String rentDueOn(String amount, String day) {
    return 'Rent $amount due on the $day';
  }

  @override
  String get razorpayTitle => 'Online payments (Razorpay)';

  @override
  String get razorpayHelp =>
      'Rent paid online goes straight into your own Razorpay account. In the Razorpay dashboard create API keys and a webhook (events payment.captured, order.paid, payment_link.paid) pointing at the URL below, then paste the keys here.';

  @override
  String razorpayConnected(String keyId) {
    return 'Connected: $keyId';
  }

  @override
  String get razorpayNotConnected =>
      'Not connected. Residents see your UPI ID and pay you directly; record those payments yourself.';

  @override
  String get razorpayWebhookUrl => 'Webhook URL';

  @override
  String get razorpayKeyId => 'Key ID (rzp_live_… or rzp_test_…)';

  @override
  String get razorpayKeySecret => 'Key secret';

  @override
  String get razorpayWebhookSecret => 'Webhook secret';

  @override
  String get razorpayConnect => 'Connect Razorpay';

  @override
  String get razorpayChange => 'Change keys';

  @override
  String get signInWithMobile => 'Sign in with mobile number';

  @override
  String get signInWithEmail => 'Sign in with email';

  @override
  String get sendSmsCode => 'Send code by SMS';

  @override
  String smsCodeSentTo(String phone) {
    return 'We sent a 6-digit code to $phone';
  }

  @override
  String get smsCode => '6-digit code';

  @override
  String get useAnotherNumber => 'Use another number';

  @override
  String get resendCode => 'Send the code again';

  @override
  String get reminderDays => 'Reminder days';

  @override
  String get sameAsSettings => 'Same as Settings → Billing rules';

  @override
  String get change => 'Change';

  @override
  String get onDueDay => 'On the due date';

  @override
  String daysBefore(int count) {
    return '$count days before';
  }

  @override
  String daysAfter(int count) {
    return '$count days after';
  }

  @override
  String get reminderDaysHelp =>
      'Days from the due date for this flat only, e.g. -3, 0, 5 (−3 = 3 days before). Leave empty to use the days in Settings.';

  @override
  String get searchFlatsHint => 'Search flat, property or occupant';

  @override
  String get noFlatsFound => 'No flats match. Add flats from a property.';

  @override
  String get dueColumn => 'Due';

  @override
  String flatsCount(int count, int occupied) {
    return '$count flats · $occupied occupied';
  }

  @override
  String get occupantShortHelp =>
      'Only the basics here. The tenant fills in address, ID, emergency contact, police verification and documents through KYC in the resident app; you see them on their profile.';

  @override
  String get tenDigitMobile => 'Enter a 10-digit mobile number';

  @override
  String get sendResidentInvite => 'Invite to the resident app';

  @override
  String get sendResidentInviteHelp =>
      'They sign in with this name and mobile, then complete their KYC.';

  @override
  String get leaseStartDate => 'Lease start';

  @override
  String get rentRequired => 'Enter the monthly rent (more than ₹0)';

  @override
  String get noVacantFlats =>
      'No vacant flat. Add a flat or move the current occupant out first.';

  @override
  String rentPreview(String rent, String day, String amount, String date) {
    return 'Rent $rent due on the $day · first bill $amount on $date';
  }

  @override
  String get amountPerMonth => 'Amount per month';

  @override
  String get fromMonth => 'From month';

  @override
  String get oneTimeCharge => 'One-time';

  @override
  String get monthlyCharge => 'Every month';

  @override
  String get trkTitle => 'Monthly payment record';

  @override
  String get trkMonth => 'Month';

  @override
  String get trkBilled => 'Billed';

  @override
  String get trkPaid => 'Paid';

  @override
  String get trkBalance => 'Balance';

  @override
  String get trkDue => 'Due date';

  @override
  String get trkPaidOn => 'Paid on';

  @override
  String get trkStatus => 'Status';

  @override
  String get trkReceipt => 'Receipt';

  @override
  String get trkLate => 'late';

  @override
  String get trkStPaid => 'Paid';

  @override
  String get trkStPart => 'Part paid';

  @override
  String get trkStNotPaid => 'Not paid';

  @override
  String get trkStOverdue => 'Overdue';

  @override
  String get trkStUpcoming => 'Upcoming';

  @override
  String get trkStNoBill => 'No bill';

  @override
  String get thisMonth => 'This month';

  @override
  String get depositStatus => 'Deposit';

  @override
  String depositState(String received, String amount) {
    return '$received of $amount received';
  }

  @override
  String get searchOccupantsHint => 'Search name, mobile, flat or property';

  @override
  String get paymentDayShort => 'Due';

  @override
  String get depositDueChip => 'Deposit due';

  @override
  String get addFlats => 'Add flats';

  @override
  String get addOneFlat => 'Add one flat';

  @override
  String get moreActions => 'More';

  @override
  String get newBlock => 'New block or wing…';

  @override
  String get howManyFloors => 'How many floors?';

  @override
  String get hasGroundFloor => 'Has a ground floor';

  @override
  String floorN(int n) {
    return 'Floor $n';
  }

  @override
  String basementN(int n) {
    return 'Basement $n';
  }

  @override
  String get groundFloor => 'Ground';

  @override
  String get otherFloor => 'Other';

  @override
  String get shop => 'Shop';

  @override
  String fewerOf(String type, String floor) {
    return 'Fewer $type, $floor';
  }

  @override
  String moreOf(String type, String floor) {
    return 'More $type, $floor';
  }

  @override
  String maxFlatsAtOnce(int max) {
    return 'At most $max flats at a time';
  }

  @override
  String planLimitWarning(int total, int max) {
    return 'You will have $total flats; your plan allows $max. Upgrade your plan to add more.';
  }

  @override
  String createFlats(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Create $count flats',
      one: 'Create 1 flat',
      zero: 'Create flats',
    );
    return '$_temp0';
  }

  @override
  String blockSummary(int flats, int occupied, int vacant) {
    String _temp0 = intl.Intl.pluralLogic(
      flats,
      locale: localeName,
      other: '$flats flats',
      one: '1 flat',
    );
    return '$_temp0 · $occupied occupied · $vacant vacant';
  }

  @override
  String get filterDue => 'Due';

  @override
  String get allTypes => 'All types';

  @override
  String get duePaid => 'Paid';

  @override
  String dueAmount(String amount) {
    return '$amount due';
  }

  @override
  String overdueAmount(String amount) {
    return '$amount overdue';
  }

  @override
  String get flatsOnEachFloor => 'Flats on each floor';

  @override
  String get flatsOnEachFloorHelp =>
      'Every floor gets the same flats. To change one floor, press the pencil next to it in the preview.';

  @override
  String previewFlats(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Preview · $count flats',
      one: 'Preview · 1 flat',
      zero: 'Preview',
    );
    return '$_temp0';
  }

  @override
  String get addFlatsEmpty =>
      'Enter the floors and how many flats of each type to see the building here.';

  @override
  String editFloor(String floor) {
    return 'Change $floor';
  }

  @override
  String get ownLayout => 'Own layout';

  @override
  String get sameAsOtherFloors => 'Same as other floors';

  @override
  String get usedNumbersSkipped =>
      'Numbers already used in this block are skipped.';

  @override
  String get renameBlock => 'Rename block';

  @override
  String get deleteBlock => 'Delete block';

  @override
  String deleteBlockConfirm(String name) {
    return 'Delete block $name?';
  }

  @override
  String deleteBlockAndFlatsConfirm(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count flats',
      one: '1 flat',
    );
    return 'Delete block $name and its $_temp0? Their bills and history are kept.';
  }

  @override
  String blockHasTenants(String name, String flats) {
    return '$name can\'t be deleted: these flats have tenants ($flats). End their leases first.';
  }

  @override
  String get delete => 'Delete';

  @override
  String deleteFlatConfirm(String number) {
    return 'Delete flat $number? Its bills and history are kept, and the number can be used again.';
  }

  @override
  String get endLeaseFirst => 'End the lease before deleting this flat';

  @override
  String get blockOptions => 'Block options';

  @override
  String get flatOptions => 'Flat options';

  @override
  String get chooseProperty => 'Choose a property';

  @override
  String get nameExactHelp =>
      'The tenant must type the name exactly like this, capitals included.';

  @override
  String get signInName => 'Name';

  @override
  String get copyDetails => 'Copy details';

  @override
  String get detailsCopied => 'Copied';

  @override
  String get branding => 'Branding';

  @override
  String brandingHelp(String app) {
    return 'Your name and logo replace $app in the menu, the browser tab, the resident app, bills, receipts and the payment screen.';
  }

  @override
  String get brandName => 'Brand name';

  @override
  String get brandNameHint => 'Leave empty to use the business name';

  @override
  String get logo => 'Logo';

  @override
  String get uploadLogo => 'Upload logo';

  @override
  String get logoRule => 'PNG or JPG, up to 2 MB. Square logos look best.';

  @override
  String get logoTooLarge =>
      'The logo is larger than 2 MB. Choose a smaller file.';

  @override
  String signedInAs(String who) {
    return 'Signed in as $who';
  }

  @override
  String get useAnotherAccount => 'Use another account';

  @override
  String get deleteAllFlats => 'Delete all flats';

  @override
  String deleteAllFlatsConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count flats',
      one: '1 flat',
    );
    return 'Delete all $_temp0? Their bills and history are kept.';
  }

  @override
  String get back => 'Back';

  @override
  String get kycRejectedChip => 'KYC rejected';

  @override
  String get approveKyc => 'Approve KYC';

  @override
  String get rejectKyc => 'Reject KYC';

  @override
  String approveKycConfirm(String name) {
    return 'Approve the KYC of $name? Their details and all four documents are marked approved.';
  }

  @override
  String get rejectReasonLabel => 'What must the tenant fix?';

  @override
  String get rejectReasonHint => 'e.g. PAN photo is blurry, upload a clear one';

  @override
  String get kycWaitingReview => 'KYC submitted — waiting for your review';

  @override
  String kycApprovedOn(String date) {
    return 'KYC approved on $date';
  }

  @override
  String kycRejectedWith(String reason) {
    return 'KYC rejected: $reason';
  }

  @override
  String get kycToReviewFilter => 'KYC to review';

  @override
  String get allPayments => 'All payments';

  @override
  String toApprove(int count) {
    return 'To approve ($count)';
  }

  @override
  String get viewScreenshot => 'View screenshot';

  @override
  String get approvePayment => 'Approve payment';

  @override
  String approvePaymentConfirm(String amount, String name, String utr) {
    return '$amount from $name, UTR $utr. Did you receive it in your account? The bill will be marked paid and a receipt made.';
  }

  @override
  String get rejectPayment => 'Reject payment';

  @override
  String get rejectPaymentHint => 'e.g. Amount not received in my account';

  @override
  String get noProofs => 'No payment screenshots waiting for approval';

  @override
  String get upiQr => 'UPI QR code';

  @override
  String get upiQrHint =>
      'Residents scan this to pay. Save the QR image from your PhonePe / GPay / bank app and upload it here.';

  @override
  String get uploadQr => 'Upload QR image';

  @override
  String get replaceQr => 'Replace QR image';

  @override
  String get removeQr => 'Remove';

  @override
  String get aiVerified => 'Screenshot verified ✓';

  @override
  String get aiReadFailed => 'Couldn\'t verify screenshot';

  @override
  String get aiNotSuccess => 'Payment not successful on screenshot';

  @override
  String aiUtrChanged(String utr) {
    return 'UTR changed by resident (screenshot: $utr)';
  }

  @override
  String aiAmountChanged(String amount) {
    return 'Amount changed by resident (screenshot: $amount)';
  }

  @override
  String aiPayeeMismatch(String upi) {
    return 'Paid to another UPI ID ($upi)';
  }

  @override
  String get aiAmountNotBill => 'Screenshot amount ≠ bill';

  @override
  String get aiDateOld => 'Payment older than 7 days';

  @override
  String aiWarnings(int count) {
    return 'AI warnings: $count. Check your bank app before approving.';
  }

  @override
  String chargeBilledNow(String months) {
    return 'Billed now for $months: the tenant can pay it in the app';
  }

  @override
  String get inviteOnlyTitle => 'This website is by invitation only';

  @override
  String inviteOnlyBody(String app) {
    return '$app sets up new owners by invitation. Ask us for an invite, then sign in with the email or mobile number the invite was sent to.';
  }

  @override
  String get choosePassword => 'Choose a password (for your next sign-in)';

  @override
  String get certificate => 'Certificate';

  @override
  String get downloadCertificate => 'Download certificate';

  @override
  String get familyMembers => 'Family members';

  @override
  String get name => 'Name';

  @override
  String get newLabel => 'New';

  @override
  String get noPoliceApplications =>
      'No police verification applications yet. Tenants apply from the resident app.';

  @override
  String policeAppStatus(String s) {
    String _temp0 = intl.Intl.selectLogic(s, {
      'SUBMITTED': 'Submitted',
      'APPROVED': 'Verified',
      'REJECTED': 'Needs changes',
      'other': '$s',
    });
    return '$_temp0';
  }

  @override
  String get policeNotApplied => 'Not applied';

  @override
  String policeOwnerSubtitle(String app) {
    return 'Tenants apply in the resident app; the $app verification team submits it to the police and uploads the certificate.';
  }

  @override
  String get policeRelative => 'Father\'s / husband\'s name';

  @override
  String get presentAddress => 'Present address';

  @override
  String get previousAddress => 'Previous address';

  @override
  String reasonWas(String reason) {
    return 'Reason: $reason';
  }

  @override
  String get tenant => 'Tenant';

  @override
  String get viewDetails => 'View details';

  @override
  String agr(String k) {
    String _temp0 = intl.Intl.selectLogic(k, {
      'name': 'Full name (as on Aadhaar)',
      'mobile': 'Mobile number linked to Aadhaar',
      'email': 'Email',
      'dateOfBirth': 'Date of birth',
      'occupation': 'Occupation',
      'address': 'Permanent address',
      'aadhaarLast4': 'Aadhaar: last 4 digits',
      'panLast4': 'PAN: last 4 characters',
      'aadhaarKey': 'Aadhaar card',
      'panKey': 'PAN card',
      'photoKey': 'Passport-size photo',
      'addressProofKey': 'Permanent address proof',
      'ownershipKey': 'Ownership proof',
      'electricityKey': 'Electricity bill',
      'proofType': 'Type of ownership proof',
      'SALE_DEED': 'Sale deed',
      'INDEX_II': 'Index II',
      'TAX_RECEIPT': 'Property tax receipt',
      'startDate': 'Start date',
      'endDate': 'End date',
      'months': 'Period in months',
      'rent': 'Monthly rent',
      'deposit': 'Deposit',
      'purpose': 'Purpose',
      'RESIDENTIAL': 'Residential',
      'COMMERCIAL': 'Commercial',
      'lockInMonths': 'Lock-in (months)',
      'noticeMonths': 'Notice period (months)',
      'maintenance': 'Maintenance',
      'INCLUDED': 'Included in the rent',
      'TENANT': 'Paid by the tenant',
      'NONE': 'Not applicable',
      'maintenanceAmount': 'Maintenance per month',
      'WAITING_TENANT': 'Waiting for tenant',
      'SUBMITTED': 'Submitted',
      'IN_PROCESS': 'In process',
      'REGISTERED': 'Registered',
      'REJECTED': 'Needs changes',
      'CANCELLED': 'Cancelled',
      'terms': 'Terms',
      'owner': 'Owner',
      'tenantPart': 'Tenant',
      'witness1': 'Witness 1 (owner)',
      'witness2': 'Witness 2 (tenant)',
      'property': 'Property',
      'flat': 'Flat',
      'area': 'Area (sq ft)',
      'required': 'Required',
      'badMobile': 'Enter a 10-digit Indian mobile number',
      'badEmail': 'Enter a valid email',
      'badLast4': 'Enter only the last 4 characters',
      'needFile': 'Upload this document',
      'upload': 'Upload',
      'replace': 'Replace',
      'uploaded': 'Uploaded',
      'fileRule': 'PDF up to 10 MB, or JPG / PNG up to 5 MB',
      'imageRule': 'JPG or PNG up to 5 MB',
      'idHelp':
          'Only the last 4 characters are saved. The full number is read from the document you upload.',
      'other': '$k',
    });
    return '$_temp0';
  }

  @override
  String get rentAgreement => 'Rent agreement';

  @override
  String rentAgreementSubtitle(String app) {
    return 'You start it, the tenant adds their details, and the $app team registers it and uploads the agreement.';
  }

  @override
  String get agrApply => 'Apply for rent agreement';

  @override
  String get agrOwnerDetails => 'Owner details';

  @override
  String get agrNone =>
      'No rent agreements yet. Apply for one for a flat with a tenant.';

  @override
  String get agrSentOn => 'Sent on';

  @override
  String get agrPickFlat => 'Flat';

  @override
  String get agrNoTenants =>
      'No flat has an active tenant. Add a tenant first.';

  @override
  String get agrOwnerHelp =>
      'Saved once and reused for every agreement. Changes apply to agreements you send from now on.';

  @override
  String get agrDocsHelp =>
      'Saved once for this property and reused for all its flats.';

  @override
  String get agrDocs => 'Property documents';

  @override
  String get agrDocsSaved => 'Documents saved';

  @override
  String get agrDocsMissing => 'Not uploaded yet';

  @override
  String get agrOwnerSaved => 'Owner details saved.';

  @override
  String get agrStepOwner => 'Your details and witness 1';

  @override
  String get agrSaveNext => 'Save and continue';

  @override
  String get agrOtherWitness => 'Use a different witness for this agreement';

  @override
  String get agrSend => 'Send to tenant';

  @override
  String get agrSaveChanges => 'Save changes';

  @override
  String get agrResubmit => 'Fix and resubmit';

  @override
  String get agrSent =>
      'Sent. The tenant can now add their details in the resident app.';

  @override
  String get agrSaved => 'Rent agreement updated.';

  @override
  String get agrLocked =>
      'This flat already has a rent agreement in progress. It cannot be changed right now.';

  @override
  String get agrCancel => 'Cancel request';

  @override
  String get agrCancelConfirm =>
      'Cancel this rent agreement request? The tenant will be told.';

  @override
  String get agrDownload => 'Download agreement';

  @override
  String get agrNotStarted => 'Not started';

  @override
  String get agrFixOwner => 'You need to fix this and resubmit.';

  @override
  String get agrFixTenant => 'The tenant needs to fix this and resubmit.';

  @override
  String agrBadMonths(String max) {
    return 'Enter 0 to $max';
  }

  @override
  String get agrEndBeforeStart => 'The end date must be after the start date';

  @override
  String agrPeriod(String months) {
    return 'Period: $months months';
  }

  @override
  String get agrTenantPending => 'The tenant has not added their details yet.';
}
