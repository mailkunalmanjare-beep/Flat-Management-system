// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get tagline =>
      'Bills, payments, complaints and notices for your flat — in one place.';

  @override
  String get genericError => 'Something went wrong. Please try again.';

  @override
  String get offline => 'No internet connection. Check it and try again.';

  @override
  String get retry => 'Retry';

  @override
  String get required => 'Required';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get send => 'Send';

  @override
  String get close => 'Close';

  @override
  String get submit => 'Submit';

  @override
  String get remove => 'Remove';

  @override
  String get seeAll => 'See all';

  @override
  String get signOut => 'Sign out';

  @override
  String get language => 'Language';

  @override
  String get signInTitle => 'Sign in';

  @override
  String get signInHint =>
      'Use your full name exactly as your owner saved it and your mobile number.';

  @override
  String get continueWithGoogle => 'Continue with Google';

  @override
  String get or => 'or';

  @override
  String get email => 'Email';

  @override
  String get invalidEmail => 'Enter a valid email';

  @override
  String get sendCode => 'Send sign-in code';

  @override
  String codeSentTo(String email) {
    return 'We sent a 6-digit code to $email';
  }

  @override
  String get code => '6-digit code';

  @override
  String get verify => 'Verify and sign in';

  @override
  String get useAnotherEmail => 'Use another email';

  @override
  String get noInviteTitle => 'No invite found';

  @override
  String noInviteBody(String who) {
    return 'Your owner has not given you access to a flat yet, or it was removed ($who). Ask your owner to invite you again.';
  }

  @override
  String get notResidentTitle => 'This app is for residents';

  @override
  String get notResidentBody =>
      'You are signed in as an owner. Owners use the admin website.';

  @override
  String get tryAgain => 'Try again';

  @override
  String get navHome => 'Home';

  @override
  String get navBills => 'Bills';

  @override
  String get navComplaints => 'Complaints';

  @override
  String get navNotices => 'Notices';

  @override
  String get navMore => 'More';

  @override
  String get notifications => 'Notifications';

  @override
  String get yourFlats => 'Your flats';

  @override
  String get primaryTenant => 'Main tenant';

  @override
  String get familyMember => 'Family member';

  @override
  String hello(String name) {
    return 'Hello, $name';
  }

  @override
  String get totalDue => 'Total due';

  @override
  String nextDue(String date) {
    return 'Next due date: $date';
  }

  @override
  String get allPaid => 'No dues. You are all paid up!';

  @override
  String get payNow => 'Pay now';

  @override
  String get latestNotices => 'Latest notices';

  @override
  String get openComplaints => 'Open complaints';

  @override
  String get noNotices => 'No notices yet';

  @override
  String get noOpenComplaints => 'No open complaints';

  @override
  String get tabUnpaid => 'Unpaid';

  @override
  String get tabOverdue => 'Overdue';

  @override
  String get tabPaid => 'Paid';

  @override
  String get noBills => 'No bills here';

  @override
  String billNo(String no) {
    return 'Bill $no';
  }

  @override
  String dueOn(String date) {
    return 'Due $date';
  }

  @override
  String issuedOn(String date) {
    return 'Issued $date';
  }

  @override
  String get total => 'Total';

  @override
  String get paid => 'Paid';

  @override
  String get balance => 'Balance';

  @override
  String get lateFee => 'Late fee';

  @override
  String get discount => 'Discount';

  @override
  String get downloadPdf => 'Download PDF';

  @override
  String payAmount(String amount) {
    return 'Pay $amount';
  }

  @override
  String get amountToPay => 'Amount to pay (₹)';

  @override
  String get partialHint =>
      'You can pay part of the bill now and the rest later.';

  @override
  String amountTooHigh(String max) {
    return 'Enter an amount up to $max';
  }

  @override
  String get paymentDone => 'Payment received';

  @override
  String receiptNo(String no) {
    return 'Receipt $no';
  }

  @override
  String get downloadReceipt => 'Download receipt';

  @override
  String payOffline(String upi) {
    return 'Online payment is not available yet. Pay by UPI to $upi and your owner will record it.';
  }

  @override
  String get payOfflineNoUpi =>
      'Online payment is not available yet. Please pay your owner directly.';

  @override
  String get paymentHistory => 'Payment history';

  @override
  String get noPayments => 'No payments yet';

  @override
  String get deposit => 'Security deposit';

  @override
  String depositLine(String received, String amount, String refunded) {
    return 'Received $received of $amount · Refunded $refunded';
  }

  @override
  String invoiceStatus(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'UNPAID': 'Unpaid',
      'PARTIAL': 'Part paid',
      'PAID': 'Paid',
      'OVERDUE': 'Overdue',
      'CANCELLED': 'Cancelled',
      'other': '$status',
    });
    return '$_temp0';
  }

  @override
  String get noComplaints => 'No complaints yet';

  @override
  String get newComplaint => 'New complaint';

  @override
  String get category => 'Category';

  @override
  String complaintCategory(String c) {
    String _temp0 = intl.Intl.selectLogic(c, {
      'PLUMBING': 'Plumbing',
      'ELECTRICAL': 'Electrical',
      'CARPENTRY': 'Carpentry',
      'CLEANING': 'Cleaning',
      'SECURITY': 'Security',
      'LIFT': 'Lift',
      'PAINTING': 'Painting',
      'APPLIANCE': 'Appliance',
      'OTHER': 'Other',
      'other': '$c',
    });
    return '$_temp0';
  }

  @override
  String complaintStatus(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'OPEN': 'Open',
      'IN_PROGRESS': 'In progress',
      'RESOLVED': 'Resolved',
      'CLOSED': 'Closed',
      'REOPENED': 'Reopened',
      'other': '$status',
    });
    return '$_temp0';
  }

  @override
  String get title => 'Title';

  @override
  String get describeProblem => 'Describe the problem';

  @override
  String get preferredVisit => 'Preferred visit time (e.g. Sat 10–12)';

  @override
  String addPhotos(int count) {
    return 'Add photos ($count/5)';
  }

  @override
  String get conversation => 'Conversation';

  @override
  String get writeMessage => 'Write a message';

  @override
  String get noMessages => 'No messages yet. Your owner will reply here.';

  @override
  String get isItFixed => 'Is the problem fixed?';

  @override
  String get yesFixed => 'Yes, it is fixed';

  @override
  String get notFixed => 'No, reopen it';

  @override
  String get rateService => 'Rate the service';

  @override
  String get feedback => 'Feedback (optional)';

  @override
  String youRated(int rating) {
    return 'You rated $rating/5';
  }

  @override
  String raisedOn(String date) {
    return 'Raised $date';
  }

  @override
  String get you => 'You';

  @override
  String get owner => 'Owner';

  @override
  String get noticesEmpty => 'No notices yet';

  @override
  String get newBadge => 'New';

  @override
  String get noNotifications => 'You are all caught up';

  @override
  String get markAllRead => 'Mark all read';

  @override
  String get myFlats => 'My flats';

  @override
  String get family => 'Family members';

  @override
  String get addFamily => 'Add family member';

  @override
  String get name => 'Name';

  @override
  String get relation => 'Relation (e.g. Spouse)';

  @override
  String get mobile => 'Mobile number (10 digits)';

  @override
  String get invalidMobile => 'Enter a 10-digit mobile number';

  @override
  String get emailOrPhone => 'Add an email or a mobile number';

  @override
  String get familyInvited =>
      'Added. Give them the details below so they can sign in.';

  @override
  String get familyEmpty => 'No family members added';

  @override
  String get familyOnlyPrimary =>
      'Only the main tenant can add family members.';

  @override
  String get invitePending => 'Invite pending';

  @override
  String get joined => 'Joined';

  @override
  String get lease => 'My lease';

  @override
  String get leaseStart => 'Start date';

  @override
  String get leaseEnd => 'End date';

  @override
  String get noEndDate => 'Open-ended';

  @override
  String get monthlyRent => 'Monthly rent';

  @override
  String get noLease => 'No active lease';

  @override
  String get requestRenewal => 'Request renewal';

  @override
  String get giveNotice => 'Give notice to vacate';

  @override
  String get newEndDate => 'New end date';

  @override
  String get moveOutDate => 'Move-out date';

  @override
  String get pickDate => 'Pick a date';

  @override
  String get noteOptional => 'Note (optional)';

  @override
  String get requestSent => 'Request sent to your owner';

  @override
  String get yourRequests => 'Your requests';

  @override
  String leaseRequest(String type, String date, String status) {
    String _temp0 = intl.Intl.selectLogic(type, {
      'RENEW': 'Renewal',
      'VACATE': 'Notice to vacate',
      'other': '$type',
    });
    String _temp1 = intl.Intl.selectLogic(status, {
      'PENDING': 'waiting',
      'APPROVED': 'approved',
      'REJECTED': 'rejected',
      'other': '$status',
    });
    return '$_temp0 for $date: $_temp1';
  }

  @override
  String get documents => 'Documents';

  @override
  String get uploadDocument => 'Upload document';

  @override
  String docType(String t) {
    String _temp0 = intl.Intl.selectLogic(t, {
      'PASSPORT': 'Passport',
      'AADHAAR': 'Aadhaar card',
      'PAN': 'PAN card',
      'SIGNATURE': 'Signature',
      'AGREEMENT': 'Agreement',
      'ID_PROOF': 'ID proof',
      'POLICE_VERIFICATION': 'Police verification',
      'PHOTO': 'Photo',
      'OTHER': 'Other',
      'other': '$t',
    });
    return '$_temp0';
  }

  @override
  String docStatus(String s) {
    String _temp0 = intl.Intl.selectLogic(s, {
      'PENDING': 'Waiting for review',
      'APPROVED': 'Approved',
      'REJECTED': 'Rejected',
      'other': '$s',
    });
    return '$_temp0';
  }

  @override
  String get noDocuments => 'No documents yet';

  @override
  String get deleteAccount => 'Delete account';

  @override
  String get deleteConfirm =>
      'Your access ends now and your personal details are removed after 30 days. This cannot be undone.';

  @override
  String get delete => 'Delete';

  @override
  String get myProfile => 'My profile & KYC';

  @override
  String get kycIntro =>
      'Please fill in your details and upload Aadhaar, PAN, a photo and your signature. Your owner will check them.';

  @override
  String get yourDetails => 'Your details';

  @override
  String get kycDocuments => 'KYC documents';

  @override
  String get phone => 'Mobile number (10 digits)';

  @override
  String get phoneInvalid => 'Enter a 10-digit mobile number';

  @override
  String get permanentAddress => 'Permanent address';

  @override
  String get occupation => 'Occupation';

  @override
  String get membersCount => 'People living in the flat';

  @override
  String get emergencyName => 'Emergency contact name';

  @override
  String get emergencyPhone => 'Emergency contact mobile';

  @override
  String get saveDetails => 'Save details';

  @override
  String get notUploaded => 'Not uploaded yet';

  @override
  String get upload => 'Upload';

  @override
  String get replace => 'Replace';

  @override
  String get next => 'Next';

  @override
  String get last4 => 'Last 4 characters';

  @override
  String get last4Hint =>
      'Type only the last 4 characters of the number. We never store the full number.';

  @override
  String get completeProfile => 'Complete your profile';

  @override
  String get completeProfileBody =>
      'Add your details and KYC documents (Aadhaar, PAN, photo, signature).';

  @override
  String get autofillAadhaar => 'Fill from Aadhaar (scan QR)';

  @override
  String get autofillHint =>
      'Upload a clear photo of the Aadhaar side with the QR code. Your name, date of birth, gender and address fill in automatically, and the photo is saved as your Aadhaar document.';

  @override
  String get aadhaarFilled =>
      'Details filled from your Aadhaar. Please check and save.';

  @override
  String get dateOfBirth => 'Date of birth';

  @override
  String get gender => 'Gender';

  @override
  String genderName(String g) {
    String _temp0 = intl.Intl.selectLogic(g, {
      'M': 'Male',
      'F': 'Female',
      'T': 'Transgender',
      'other': '$g',
    });
    return '$_temp0';
  }

  @override
  String get policeVerification => 'Police verification';

  @override
  String get policeStation => 'Police station';

  @override
  String get optionalDocuments => 'Other documents (optional)';

  @override
  String get dashboard => 'Dashboard';

  @override
  String get rentPaid => 'Rent paid';

  @override
  String get totalPaid => 'Total paid';

  @override
  String get thisYear => 'This year';

  @override
  String get depositGiven => 'Deposit given';

  @override
  String get noDeposit => 'No deposit';

  @override
  String ofAmount(String amount) {
    return 'of $amount agreed';
  }

  @override
  String get paymentsLast12 => 'Rent paid · last 12 months';

  @override
  String get leaseAndDeposit => 'Lease & deposit';

  @override
  String get depositAgreed => 'Deposit agreed';

  @override
  String get depositRefunded => 'Deposit refunded';

  @override
  String get depositHeld => 'Held by owner';

  @override
  String get noPaymentsYet => 'No payments yet';

  @override
  String get highestMonth => 'Highest month';

  @override
  String get allPaidCheck => 'All paid ✓';

  @override
  String overdueSince(String amount, String date) {
    return '$amount overdue since $date';
  }

  @override
  String dueBy(String date) {
    return 'Due by $date';
  }

  @override
  String nextRent(String amount, String date) {
    return 'Next rent $amount on $date';
  }

  @override
  String rentLine(String amount, String day) {
    return 'Rent $amount · due on the $day';
  }

  @override
  String lastReceipt(String no) {
    return 'Last receipt $no';
  }

  @override
  String minPart(String min) {
    return 'Pay at least $min, or the full amount';
  }

  @override
  String get payByUpi => 'Pay by UPI';

  @override
  String get openUpiApp => 'Open UPI app';

  @override
  String get upiPendingNote =>
      'After paying, upload the screenshot here. Your bill shows as paid once the owner approves it.';

  @override
  String get receiptLabel => 'Receipt no.';

  @override
  String get amountLabel => 'Amount';

  @override
  String get methodLabel => 'Method';

  @override
  String get referenceLabel => 'Reference';

  @override
  String get newBalance => 'New balance';

  @override
  String get useAnotherNumber => 'Use another number';

  @override
  String get resendCode => 'Send the code again';

  @override
  String searchNoMatch(String q) {
    return 'Nothing found for \"$q\"';
  }

  @override
  String get myAccount => 'My account';

  @override
  String get navPayments => 'Payments';

  @override
  String get myLease => 'My lease';

  @override
  String get profileSettings => 'Profile & settings';

  @override
  String get yourOwner => 'Your owner';

  @override
  String get raiseComplaint => 'Raise complaint';

  @override
  String get residentRole => 'Resident';

  @override
  String get searchResident => 'Search bills, receipts or notices';

  @override
  String goodMorning(String name) {
    return 'Good morning, $name';
  }

  @override
  String goodAfternoon(String name) {
    return 'Good afternoon, $name';
  }

  @override
  String goodEvening(String name) {
    return 'Good evening, $name';
  }

  @override
  String amountOverdue(String amount) {
    return '$amount overdue';
  }

  @override
  String amountBy(String amount, String date) {
    return '$amount by $date';
  }

  @override
  String plusMaintenance(String amount) {
    return '+ $amount maintenance';
  }

  @override
  String get securityDeposit => 'Security deposit';

  @override
  String heldSince(String date) {
    return 'Held since $date';
  }

  @override
  String get paidThisYear => 'Paid this year';

  @override
  String billsPaid(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bills paid',
      one: '1 bill paid',
      zero: 'No bills paid yet',
    );
    return '$_temp0';
  }

  @override
  String get paidOnTime => 'Paid on time';

  @override
  String get partOrLate => 'Part / late';

  @override
  String get unpaidBills => 'Unpaid bills';

  @override
  String get allBills => 'All bills';

  @override
  String balanceDueOn(String date) {
    return 'Balance · due $date';
  }

  @override
  String graceTill(String date) {
    return 'Grace till $date';
  }

  @override
  String get myComplaints => 'My complaints';

  @override
  String get active => 'Active';

  @override
  String daysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days left',
      one: '1 day left',
    );
    return '$_temp0';
  }

  @override
  String get viewLease => 'View lease';

  @override
  String dueAcross(String amount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bills',
      one: '1 bill',
    );
    return '$amount due across $_temp0';
  }

  @override
  String get tabAll => 'All';

  @override
  String get billColumn => 'Bill';

  @override
  String get monthColumn => 'Month';

  @override
  String get dueColumn => 'Due';

  @override
  String get statusColumn => 'Status';

  @override
  String paidByOn(String amount, String mode, String date) {
    return 'Paid $amount by $mode on $date';
  }

  @override
  String get pdf => 'PDF';

  @override
  String get dateColumn => 'Date';

  @override
  String get forColumn => 'For';

  @override
  String get held => 'Held';

  @override
  String depositNote(String date) {
    return 'Paid $date · refundable when you move out, less any dues.';
  }

  @override
  String get billed => 'Billed';

  @override
  String get stillDue => 'Still due';

  @override
  String get paymentsTitle => 'Payments & deposit';

  @override
  String paidThisYearReceipts(String amount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count receipts',
      one: '1 receipt',
    );
    return '$amount paid this year · $_temp0';
  }

  @override
  String openResolved(int open, int resolved) {
    return '$open open · $resolved resolved';
  }

  @override
  String get tabOpen => 'Open';

  @override
  String get tabResolved => 'Resolved';

  @override
  String get stepRaised => 'Raised';

  @override
  String get stepAssigned => 'Assigned';

  @override
  String unreadCount(int count) {
    return '$count unread';
  }

  @override
  String get tabUnread => 'Unread';

  @override
  String get read => 'Read';

  @override
  String get leasePeriod => 'Lease period';

  @override
  String get rentDueOn => 'Rent due on';

  @override
  String everyMonth(String day) {
    return '$day of every month';
  }

  @override
  String get gracePeriod => 'Grace period';

  @override
  String daysCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get yearlyIncrease => 'Yearly increase';

  @override
  String get terms => 'Terms';

  @override
  String get peopleOnLease => 'People on this lease';

  @override
  String get movingOut => 'Moving out?';

  @override
  String get movingOutBody =>
      'Give at least 1 month\'s notice. Your deposit is refunded after the final bill, less any dues.';

  @override
  String get pendingReceipt => 'Receipt pending';

  @override
  String get reversal => 'Reversed';

  @override
  String get onlineNotSetUp =>
      'Online payment isn\'t set up. Contact your owner.';

  @override
  String get pendingLabel => 'Pending';

  @override
  String get pendingCaption => 'Due, not yet overdue';

  @override
  String get overdueCaption => 'Past due date + grace';

  @override
  String get toPay => 'To pay';

  @override
  String get monthlyRecord => 'Monthly payment record';

  @override
  String get dueDateColumn => 'Due date';

  @override
  String get paidOnColumn => 'Paid on';

  @override
  String get receiptColumn => 'Receipt';

  @override
  String get lateTag => 'late';

  @override
  String get stPartPaid => 'Part paid';

  @override
  String get stNotPaid => 'Not paid';

  @override
  String get stUpcoming => 'Upcoming';

  @override
  String get stNoBill => 'No bill';

  @override
  String depositToPayCaption(String amount) {
    return '$amount still to pay';
  }

  @override
  String payAll(String amount) {
    return 'Pay all $amount';
  }

  @override
  String get navFamily => 'Family';

  @override
  String get logout => 'Logout';

  @override
  String ownerPhoneLine(Object org, Object phone) {
    return '$org · $phone';
  }

  @override
  String noticeAuthor(Object name) {
    return '$name, owner';
  }

  @override
  String hoursAgo(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours ago',
      one: '1 hour ago',
    );
    return '$_temp0';
  }

  @override
  String get minutesAgo => 'Just now';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get catGENERAL => 'General';

  @override
  String get catMAINTENANCE => 'Maintenance';

  @override
  String get catMEETING => 'Meeting';

  @override
  String get catBILLING => 'Billing';

  @override
  String overdueAmount(Object amount) {
    return '$amount overdue';
  }

  @override
  String billsPaidOnTime(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bills paid on time',
      one: '1 bill paid on time',
      zero: 'No bills paid on time yet',
    );
    return '$_temp0';
  }

  @override
  String get payTitle => 'Pay';

  @override
  String get backToBills => '← Back to bills';

  @override
  String get howMuch => 'How much?';

  @override
  String get everythingDue => 'Everything due';

  @override
  String billBalanceOption(Object bill) {
    return '$bill balance';
  }

  @override
  String get otherAmount => 'Other amount';

  @override
  String otherAmountHint(Object amount) {
    return 'Part payment, min $amount';
  }

  @override
  String get payWith => 'Pay with';

  @override
  String get payUpiSub => 'GPay, PhonePe, Paytm';

  @override
  String get payCard => 'Card';

  @override
  String get payCardSub => 'Debit or credit';

  @override
  String get payNetbanking => 'Net banking';

  @override
  String get payNetbankingSub => 'All major banks';

  @override
  String get summary => 'Summary';

  @override
  String get flatLabel => 'Flat';

  @override
  String get payingFor => 'Paying for';

  @override
  String get convenienceFee => 'Convenience fee';

  @override
  String get youPay => 'You pay';

  @override
  String get securePayment => 'Secure payment by Razorpay';

  @override
  String get allPayments => '← All payments';

  @override
  String get paymentReceipt => 'Payment receipt';

  @override
  String get backToDashboard => 'Back to dashboard';

  @override
  String get paymentSuccessful => 'Payment successful';

  @override
  String stillDueLine(Object amount, Object date) {
    return 'Still due: $amount, by $date.';
  }

  @override
  String get paidBy => 'Paid by';

  @override
  String get forBill => 'For bill';

  @override
  String get billMonth => 'Bill month';

  @override
  String get balanceBefore => 'Bill balance before';

  @override
  String get balanceNow => 'Bill balance now';

  @override
  String get downloadAllReceipts => 'Download all receipts';

  @override
  String get maintenance => 'Maintenance';

  @override
  String perMonth(Object amount) {
    return '$amount / month';
  }

  @override
  String get rentAgreement => 'Rent agreement';

  @override
  String monthsOf(Object done, Object total) {
    return '$done of $total months';
  }

  @override
  String onRenewal(Object pct) {
    return '$pct% on renewal';
  }

  @override
  String get fullName => 'Full name';

  @override
  String get nameCaseHint => 'Capital letters must match, e.g. Rahul Sharma';

  @override
  String familyPinTitle(String name) {
    return 'Sign-in details for $name';
  }

  @override
  String get copyDetails => 'Copy details';

  @override
  String get copied => 'Copied';

  @override
  String familyMessage(String url, String name, String phone) {
    return 'You can now use our flat in the resident app: $url\nName: $name\nMobile: $phone\nType the name exactly like this.';
  }

  @override
  String get detailsSaved => 'Details saved';

  @override
  String get fixHighlighted => 'Please fix the highlighted fields';

  @override
  String get editDetails => 'Edit details';

  @override
  String get completeKyc => 'Complete your KYC';

  @override
  String get kycUnderReview => 'KYC under review';

  @override
  String get kycUnderReviewBody =>
      'Your owner is checking your details and documents.';

  @override
  String get kycRejected => 'KYC rejected';

  @override
  String get kycVerified => 'KYC verified ✓';

  @override
  String get fixNow => 'Fix now';

  @override
  String get start => 'Start';

  @override
  String get continueLabel => 'Continue';

  @override
  String get reapprovalWarning =>
      'Your KYC is approved. Changing this will need your owner\'s approval again.';

  @override
  String get copyUpi => 'Copy';

  @override
  String get upiCopied => 'UPI ID copied';

  @override
  String get scanToPay => 'Scan the QR or pay this UPI ID from any UPI app';

  @override
  String get iHavePaid => 'I\'ve paid — send the screenshot';

  @override
  String get uploadScreenshot => 'Upload payment screenshot';

  @override
  String get uploadScreenshotFirst => 'Upload the payment screenshot first';

  @override
  String get utrLabel => 'UTR / UPI reference number';

  @override
  String get utrHint =>
      'The 12-digit number on the payment screen of your UPI app';

  @override
  String get utrInvalid => 'Enter the 12-digit UTR';

  @override
  String get amountPaid => 'Amount paid';

  @override
  String get sendForApproval => 'Send to owner for approval';

  @override
  String get proofSent => 'Sent to your owner for approval';

  @override
  String waitingForOwner(String amount) {
    return 'Paid $amount · waiting for owner';
  }

  @override
  String proofRejected(String reason) {
    return 'Not accepted: $reason';
  }

  @override
  String get pickOneBill => 'Pick one bill to pay by UPI';

  @override
  String payByUpiAmount(String amount) {
    return 'Pay $amount by UPI';
  }

  @override
  String get readingScreenshot => 'Reading your screenshot…';

  @override
  String readOk(String details) {
    return 'Read from screenshot: $details. Check and correct if needed.';
  }

  @override
  String get readFailed =>
      'Couldn\'t read the screenshot — type the UTR and amount yourself.';

  @override
  String get readNotSuccess =>
      'This screenshot shows the payment as failed or pending. Send it only if the money left your account.';

  @override
  String get accessEnded =>
      'Your access to the flat has ended. If this is a mistake, ask your owner to invite you again.';

  @override
  String get policeSubtitle =>
      'Apply once; the verification team submits it to the police for you.';

  @override
  String get policeMainTenantOnly =>
      'Only the main tenant of this flat can apply for police verification.';

  @override
  String get policeIntro =>
      'Tenants must be verified by the local police. Fill in your details, previous and permanent address and family members, upload your photo and an identity document, and submit. We\'ll let you know when the certificate is ready.';

  @override
  String get policeApply => 'Apply for police verification';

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
  String policeSubmittedBody(String date) {
    return 'Submitted on $date. It is with the verification team; you\'ll get a notification when it is done.';
  }

  @override
  String get policeApprovedBody =>
      'Your police verification is complete. Download the certificate below.';

  @override
  String policeRejectedBody(String reason) {
    return 'The verification team asked for changes: $reason';
  }

  @override
  String get policeEditResubmit => 'Edit and resubmit';

  @override
  String get downloadCertificate => 'Download certificate';

  @override
  String get personalInfo => 'Personal information';

  @override
  String get addresses => 'Addresses';

  @override
  String get familyMembers => 'Family members';

  @override
  String get documentsAndSubmit => 'Documents & submit';

  @override
  String get firstName => 'First name';

  @override
  String get middleName => 'Middle name';

  @override
  String get lastName => 'Last name';

  @override
  String get policeRelationType => 'Relation type';

  @override
  String relationType(String r) {
    String _temp0 = intl.Intl.selectLogic(r, {
      'S_O': 'Son of',
      'D_O': 'Daughter of',
      'W_O': 'Wife of',
      'C_O': 'Care of',
      'other': '$r',
    });
    return '$_temp0';
  }

  @override
  String get policeRelative => 'Father\'s / husband\'s name';

  @override
  String get policePurpose => 'Purpose of tenancy';

  @override
  String tenancyPurpose(String p) {
    String _temp0 = intl.Intl.selectLogic(p, {
      'RESIDENTIAL': 'Residential',
      'COMMERCIAL': 'Commercial',
      'other': '$p',
    });
    return '$_temp0';
  }

  @override
  String get presentAddress => 'Present address (this flat)';

  @override
  String get previousAddress => 'Previous address';

  @override
  String get optional => 'optional';

  @override
  String get sameAsPresent => 'Same as present address';

  @override
  String get houseNo => 'House no.';

  @override
  String get streetName => 'Street name';

  @override
  String get colony => 'Colony / locality / area';

  @override
  String get cityTown => 'Village / town / city';

  @override
  String get tehsil => 'Tehsil / block / mandal';

  @override
  String get stateName => 'State';

  @override
  String get district => 'District';

  @override
  String get pincode => 'Pincode';

  @override
  String get invalidPincode => 'Enter a 6-digit pincode';

  @override
  String get dateOfOccupancy => 'Date of occupancy';

  @override
  String get dateOfLeaving => 'Date of leaving';

  @override
  String get familyHelp =>
      'Everyone who will live in the flat with you. Leave empty if you live alone.';

  @override
  String get member => 'Member';

  @override
  String get relationship => 'Relationship with the tenant';

  @override
  String get addMember => 'Add family member';

  @override
  String get idDocument => 'Identity document';

  @override
  String idTypeName(String d) {
    String _temp0 = intl.Intl.selectLogic(d, {
      'AADHAAR': 'Aadhaar',
      'PAN': 'PAN card',
      'PASSPORT': 'Passport',
      'VOTER_ID': 'Voter ID',
      'DRIVING_LICENCE': 'Driving licence',
      'other': '$d',
    });
    return '$_temp0';
  }

  @override
  String get idLast4 => 'Last 4 characters of the ID number';

  @override
  String get idLast4Rule => 'Enter the last 4 letters or digits';

  @override
  String get tenantPhoto => 'Photo of the tenant';

  @override
  String get idScan => 'Scan of the identity document';

  @override
  String get imageRule => 'JPG or PNG, up to 5 MB';

  @override
  String get fileRule => 'PDF, JPG or PNG; PDF up to 10 MB, image up to 5 MB';

  @override
  String get uploaded => 'Uploaded';

  @override
  String get policeDeclaration =>
      'I confirm that the information given is true and complete.';

  @override
  String get policeFilesNeeded =>
      'Upload the tenant\'s photo and the identity document scan.';

  @override
  String get policeConfirmNeeded => 'Tick the declaration to submit.';

  @override
  String get policeSubmit => 'Submit application';

  @override
  String get policeSubmitted => 'Application submitted.';

  @override
  String get back => 'Back';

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
      'WAITING_TENANT': 'Waiting for you',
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
  String get agreementSubtitle =>
      'Your owner starts it, you add your details, and the team registers it.';

  @override
  String get agreementMainTenantOnly =>
      'Only the main tenant of this flat can fill the rent agreement.';

  @override
  String get agreementNotStarted =>
      'Your owner hasn\'t started a rent agreement yet. You will get a notification when they do.';

  @override
  String get agreementYourTurn =>
      'Check the terms below, then add your details, a witness and your documents.';

  @override
  String get agreementSubmittedBody =>
      'Your details are with the agreement team. You will get a notification when the status changes.';

  @override
  String get agreementInProcessBody =>
      'The agreement team is registering your agreement.';

  @override
  String get agreementRegisteredBody =>
      'Your rent agreement is registered. You can download it here any time.';

  @override
  String agreementRejectedTenant(String reason) {
    return 'Please fix your part and submit again. Reason: $reason';
  }

  @override
  String agreementRejectedOwner(String reason) {
    return 'Waiting for your owner to fix their part. Reason: $reason';
  }

  @override
  String get agreementFill => 'Add my details';

  @override
  String get agreementDownload => 'Download agreement';

  @override
  String get agreementSubmit => 'Submit';

  @override
  String get agreementSubmitted => 'Submitted to the agreement team.';

  @override
  String get agreementYourDetails => 'Your details';
}
