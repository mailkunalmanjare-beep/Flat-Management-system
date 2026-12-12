// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Marathi (`mr`).
class AppLocalizationsMr extends AppLocalizations {
  AppLocalizationsMr([String locale = 'mr']) : super(locale);

  @override
  String get appName => 'FlatDesk';

  @override
  String get tagline =>
      'तुमच्या फ्लॅटची बिले, पेमेंट, तक्रारी आणि सूचना — एकाच ठिकाणी.';

  @override
  String get genericError => 'काहीतरी चुकले. कृपया पुन्हा प्रयत्न करा.';

  @override
  String get retry => 'पुन्हा प्रयत्न करा';

  @override
  String get required => 'आवश्यक';

  @override
  String get cancel => 'रद्द करा';

  @override
  String get save => 'जतन करा';

  @override
  String get send => 'पाठवा';

  @override
  String get close => 'बंद करा';

  @override
  String get submit => 'सबमिट करा';

  @override
  String get remove => 'काढा';

  @override
  String get seeAll => 'सर्व पहा';

  @override
  String get signOut => 'साइन आउट';

  @override
  String get language => 'भाषा';

  @override
  String get signInTitle => 'साइन इन करा';

  @override
  String get signInHint =>
      'मालकाने सेव्ह केले तसेच तुमचे पूर्ण नाव आणि तुमचा मोबाइल नंबर वापरा.';

  @override
  String get continueWithGoogle => 'Google ने पुढे जा';

  @override
  String get or => 'किंवा';

  @override
  String get email => 'ईमेल';

  @override
  String get invalidEmail => 'योग्य ईमेल टाका';

  @override
  String get sendCode => 'साइन-इन कोड पाठवा';

  @override
  String codeSentTo(String email) {
    return 'आम्ही $email वर 6 अंकी कोड पाठवला आहे';
  }

  @override
  String get code => '6 अंकी कोड';

  @override
  String get verify => 'पडताळा आणि साइन इन करा';

  @override
  String get useAnotherEmail => 'दुसरा ईमेल वापरा';

  @override
  String get noInviteTitle => 'आमंत्रण सापडले नाही';

  @override
  String noInviteBody(String who) {
    return 'मालकाने अजून तुम्हाला कोणत्याही फ्लॅटचा प्रवेश दिलेला नाही, किंवा तो काढला आहे ($who). मालकाकडे पुन्हा आमंत्रण मागा.';
  }

  @override
  String get notResidentTitle => 'हे ॲप रहिवाशांसाठी आहे';

  @override
  String get notResidentBody =>
      'तुम्ही मालक म्हणून साइन इन आहात. मालक ॲडमिन वेबसाइट वापरतात.';

  @override
  String get tryAgain => 'पुन्हा प्रयत्न करा';

  @override
  String get navHome => 'होम';

  @override
  String get navBills => 'बिले';

  @override
  String get navComplaints => 'तक्रारी';

  @override
  String get navNotices => 'सूचना';

  @override
  String get navMore => 'अधिक';

  @override
  String get notifications => 'सूचना संदेश';

  @override
  String get yourFlats => 'तुमचे फ्लॅट';

  @override
  String get primaryTenant => 'मुख्य भाडेकरू';

  @override
  String get familyMember => 'कुटुंबातील सदस्य';

  @override
  String hello(String name) {
    return 'नमस्कार, $name';
  }

  @override
  String get totalDue => 'एकूण थकबाकी';

  @override
  String nextDue(String date) {
    return 'पुढील देय तारीख: $date';
  }

  @override
  String get allPaid => 'कोणतीही थकबाकी नाही. सर्व भरले आहे!';

  @override
  String get payNow => 'आता भरा';

  @override
  String get latestNotices => 'नवीन सूचना';

  @override
  String get openComplaints => 'चालू तक्रारी';

  @override
  String get noNotices => 'अजून सूचना नाहीत';

  @override
  String get noOpenComplaints => 'चालू तक्रारी नाहीत';

  @override
  String get tabUnpaid => 'न भरलेली';

  @override
  String get tabOverdue => 'मुदत संपलेली';

  @override
  String get tabPaid => 'भरलेली';

  @override
  String get noBills => 'इथे बिले नाहीत';

  @override
  String billNo(String no) {
    return 'बिल $no';
  }

  @override
  String dueOn(String date) {
    return 'देय $date';
  }

  @override
  String issuedOn(String date) {
    return 'दिले $date';
  }

  @override
  String get total => 'एकूण';

  @override
  String get paid => 'भरले';

  @override
  String get balance => 'बाकी';

  @override
  String get lateFee => 'विलंब शुल्क';

  @override
  String get discount => 'सूट';

  @override
  String get downloadPdf => 'PDF डाउनलोड करा';

  @override
  String payAmount(String amount) {
    return '$amount भरा';
  }

  @override
  String get amountToPay => 'भरायची रक्कम (₹)';

  @override
  String get partialHint =>
      'तुम्ही आता बिलाचा काही भाग आणि उरलेला नंतर भरू शकता.';

  @override
  String amountTooHigh(String max) {
    return '$max पर्यंत रक्कम टाका';
  }

  @override
  String get paymentDone => 'पेमेंट मिळाले';

  @override
  String receiptNo(String no) {
    return 'पावती $no';
  }

  @override
  String get downloadReceipt => 'पावती डाउनलोड करा';

  @override
  String payOffline(String upi) {
    return 'ऑनलाइन पेमेंट अजून उपलब्ध नाही. $upi वर UPI ने भरा, मालक त्याची नोंद करतील.';
  }

  @override
  String get payOfflineNoUpi =>
      'ऑनलाइन पेमेंट अजून उपलब्ध नाही. कृपया थेट मालकाला पैसे द्या.';

  @override
  String get paymentHistory => 'पेमेंट इतिहास';

  @override
  String get noPayments => 'अजून पेमेंट नाही';

  @override
  String get deposit => 'सुरक्षा ठेव';

  @override
  String depositLine(String received, String amount, String refunded) {
    return '$amount पैकी $received मिळाले · $refunded परत';
  }

  @override
  String invoiceStatus(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'UNPAID': 'न भरलेले',
      'PARTIAL': 'अंशतः भरलेले',
      'PAID': 'भरलेले',
      'OVERDUE': 'मुदत संपली',
      'CANCELLED': 'रद्द',
      'other': '$status',
    });
    return '$_temp0';
  }

  @override
  String get noComplaints => 'अजून तक्रारी नाहीत';

  @override
  String get newComplaint => 'नवीन तक्रार';

  @override
  String get category => 'प्रकार';

  @override
  String complaintCategory(String c) {
    String _temp0 = intl.Intl.selectLogic(c, {
      'PLUMBING': 'प्लंबिंग',
      'ELECTRICAL': 'वीज',
      'CARPENTRY': 'सुतारकाम',
      'CLEANING': 'स्वच्छता',
      'SECURITY': 'सुरक्षा',
      'LIFT': 'लिफ्ट',
      'PAINTING': 'रंगकाम',
      'APPLIANCE': 'उपकरण',
      'OTHER': 'इतर',
      'other': '$c',
    });
    return '$_temp0';
  }

  @override
  String complaintStatus(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'OPEN': 'उघडी',
      'IN_PROGRESS': 'काम सुरू',
      'RESOLVED': 'सोडवली',
      'CLOSED': 'बंद',
      'REOPENED': 'पुन्हा उघडली',
      'other': '$status',
    });
    return '$_temp0';
  }

  @override
  String get title => 'शीर्षक';

  @override
  String get describeProblem => 'समस्या सांगा';

  @override
  String get preferredVisit => 'भेटीची सोयीची वेळ (उदा. शनि 10–12)';

  @override
  String addPhotos(int count) {
    return 'फोटो जोडा ($count/5)';
  }

  @override
  String get conversation => 'संवाद';

  @override
  String get writeMessage => 'संदेश लिहा';

  @override
  String get noMessages => 'अजून संदेश नाहीत. मालक इथे उत्तर देतील.';

  @override
  String get isItFixed => 'समस्या सुटली का?';

  @override
  String get yesFixed => 'हो, सुटली';

  @override
  String get notFixed => 'नाही, पुन्हा उघडा';

  @override
  String get rateService => 'सेवेला रेटिंग द्या';

  @override
  String get feedback => 'अभिप्राय (ऐच्छिक)';

  @override
  String youRated(int rating) {
    return 'तुम्ही $rating/5 रेटिंग दिले';
  }

  @override
  String raisedOn(String date) {
    return 'नोंद $date';
  }

  @override
  String get you => 'तुम्ही';

  @override
  String get owner => 'मालक';

  @override
  String get noticesEmpty => 'अजून सूचना नाहीत';

  @override
  String get newBadge => 'नवीन';

  @override
  String get noNotifications => 'नवीन काही नाही';

  @override
  String get markAllRead => 'सर्व वाचले म्हणून खूण करा';

  @override
  String get myFlats => 'माझे फ्लॅट';

  @override
  String get family => 'कुटुंबातील सदस्य';

  @override
  String get addFamily => 'कुटुंबातील सदस्य जोडा';

  @override
  String get name => 'नाव';

  @override
  String get relation => 'नाते (उदा. पत्नी)';

  @override
  String get mobile => 'मोबाइल नंबर (10 अंक)';

  @override
  String get invalidMobile => '10 अंकी मोबाइल नंबर टाका';

  @override
  String get emailOrPhone => 'ईमेल किंवा मोबाइल नंबर जोडा';

  @override
  String get familyInvited => 'जोडले. साइन इनसाठी त्यांना खालील तपशील द्या.';

  @override
  String get familyEmpty => 'कोणतेही सदस्य जोडलेले नाहीत';

  @override
  String get familyOnlyPrimary =>
      'फक्त मुख्य भाडेकरू कुटुंबातील सदस्य जोडू शकतात.';

  @override
  String get invitePending => 'आमंत्रण बाकी';

  @override
  String get joined => 'सामील झाले';

  @override
  String get lease => 'माझा भाडेकरार';

  @override
  String get leaseStart => 'सुरुवात तारीख';

  @override
  String get leaseEnd => 'शेवटची तारीख';

  @override
  String get noEndDate => 'शेवटची तारीख नाही';

  @override
  String get monthlyRent => 'मासिक भाडे';

  @override
  String get noLease => 'सक्रिय भाडेकरार नाही';

  @override
  String get requestRenewal => 'नूतनीकरणाची विनंती';

  @override
  String get giveNotice => 'घर सोडण्याची नोटीस द्या';

  @override
  String get newEndDate => 'नवीन शेवटची तारीख';

  @override
  String get moveOutDate => 'घर सोडण्याची तारीख';

  @override
  String get pickDate => 'तारीख निवडा';

  @override
  String get noteOptional => 'टीप (ऐच्छिक)';

  @override
  String get requestSent => 'विनंती मालकाकडे पाठवली';

  @override
  String get yourRequests => 'तुमच्या विनंत्या';

  @override
  String leaseRequest(String type, String date, String status) {
    String _temp0 = intl.Intl.selectLogic(type, {
      'RENEW': 'नूतनीकरण',
      'VACATE': 'घर सोडण्याची नोटीस',
      'other': '$type',
    });
    String _temp1 = intl.Intl.selectLogic(status, {
      'PENDING': 'प्रतीक्षेत',
      'APPROVED': 'मंजूर',
      'REJECTED': 'नामंजूर',
      'other': '$status',
    });
    return '$date साठी $_temp0: $_temp1';
  }

  @override
  String get documents => 'कागदपत्रे';

  @override
  String get uploadDocument => 'कागदपत्र अपलोड करा';

  @override
  String docType(String t) {
    String _temp0 = intl.Intl.selectLogic(t, {
      'PASSPORT': 'पासपोर्ट',
      'AADHAAR': 'आधार कार्ड',
      'PAN': 'पॅन कार्ड',
      'SIGNATURE': 'सही',
      'AGREEMENT': 'करार',
      'ID_PROOF': 'ओळखपत्र',
      'POLICE_VERIFICATION': 'पोलीस पडताळणी',
      'PHOTO': 'फोटो',
      'OTHER': 'इतर',
      'other': '$t',
    });
    return '$_temp0';
  }

  @override
  String docStatus(String s) {
    String _temp0 = intl.Intl.selectLogic(s, {
      'PENDING': 'तपासणी बाकी',
      'APPROVED': 'मंजूर',
      'REJECTED': 'नामंजूर',
      'other': '$s',
    });
    return '$_temp0';
  }

  @override
  String get noDocuments => 'अजून कागदपत्रे नाहीत';

  @override
  String get deleteAccount => 'खाते हटवा';

  @override
  String get deleteConfirm =>
      'तुमचा प्रवेश आत्ता बंद होईल आणि 30 दिवसांनी तुमची वैयक्तिक माहिती काढली जाईल. हे परत करता येणार नाही.';

  @override
  String get delete => 'हटवा';

  @override
  String get myProfile => 'माझी प्रोफाइल आणि KYC';

  @override
  String get kycIntro =>
      'कृपया तुमची माहिती भरा आणि आधार, पॅन, फोटो आणि सही अपलोड करा. तुमचे मालक ती तपासतील.';

  @override
  String get yourDetails => 'तुमची माहिती';

  @override
  String get kycDocuments => 'KYC कागदपत्रे';

  @override
  String get phone => 'मोबाइल नंबर (10 अंक)';

  @override
  String get phoneInvalid => '10 अंकी मोबाइल नंबर टाका';

  @override
  String get permanentAddress => 'कायमचा पत्ता';

  @override
  String get occupation => 'व्यवसाय';

  @override
  String get membersCount => 'फ्लॅटमध्ये राहणारे लोक';

  @override
  String get emergencyName => 'आपत्कालीन संपर्काचे नाव';

  @override
  String get emergencyPhone => 'आपत्कालीन संपर्क मोबाइल';

  @override
  String get saveDetails => 'माहिती जतन करा';

  @override
  String get notUploaded => 'अजून अपलोड केले नाही';

  @override
  String get upload => 'अपलोड';

  @override
  String get replace => 'बदला';

  @override
  String get next => 'पुढे';

  @override
  String get last4 => 'शेवटचे 4 अक्षर';

  @override
  String get last4Hint =>
      'नंबरचे फक्त शेवटचे 4 अक्षर लिहा. पूर्ण नंबर कधीही जतन होत नाही.';

  @override
  String get completeProfile => 'तुमची प्रोफाइल पूर्ण करा';

  @override
  String get completeProfileBody =>
      'तुमची माहिती आणि KYC कागदपत्रे (आधार, पॅन, फोटो, सही) जोडा.';

  @override
  String get autofillAadhaar => 'आधारवरून भरा (QR स्कॅन)';

  @override
  String get autofillHint =>
      'आधारच्या QR कोड असलेल्या बाजूचा स्पष्ट फोटो अपलोड करा. तुमचे नाव, जन्मतारीख, लिंग आणि पत्ता आपोआप भरला जाईल, आणि फोटो तुमचे आधार कागदपत्र म्हणून जतन होईल.';

  @override
  String get aadhaarFilled =>
      'तुमच्या आधारवरून माहिती भरली. कृपया तपासा आणि जतन करा.';

  @override
  String get dateOfBirth => 'जन्मतारीख';

  @override
  String get gender => 'लिंग';

  @override
  String genderName(String g) {
    String _temp0 = intl.Intl.selectLogic(g, {
      'M': 'पुरुष',
      'F': 'स्त्री',
      'T': 'तृतीयपंथी',
      'other': '$g',
    });
    return '$_temp0';
  }

  @override
  String get policeVerification => 'पोलीस पडताळणी';

  @override
  String get policeStation => 'पोलीस ठाणे';

  @override
  String get optionalDocuments => 'इतर कागदपत्रे (ऐच्छिक)';

  @override
  String get dashboard => 'डॅशबोर्ड';

  @override
  String get rentPaid => 'भरलेले भाडे';

  @override
  String get totalPaid => 'एकूण भरणा';

  @override
  String get thisYear => 'या वर्षी';

  @override
  String get depositGiven => 'दिलेली अनामत';

  @override
  String get noDeposit => 'अनामत नाही';

  @override
  String ofAmount(String amount) {
    return 'ठरलेल्या $amount पैकी';
  }

  @override
  String get paymentsLast12 => 'भाडे भरणा · मागील 12 महिने';

  @override
  String get leaseAndDeposit => 'भाडेकरार आणि अनामत';

  @override
  String get depositAgreed => 'ठरलेली अनामत';

  @override
  String get depositRefunded => 'परत केलेली अनामत';

  @override
  String get depositHeld => 'मालकाकडे';

  @override
  String get noPaymentsYet => 'अजून भरणा नाही';

  @override
  String get highestMonth => 'सर्वाधिक महिना';

  @override
  String get allPaidCheck => 'सर्व भरले ✓';

  @override
  String overdueSince(String amount, String date) {
    return '$amount $date पासून थकीत';
  }

  @override
  String dueBy(String date) {
    return '$date पर्यंत भरायचे';
  }

  @override
  String nextRent(String amount, String date) {
    return 'पुढील भाडे $amount, $date रोजी';
  }

  @override
  String rentLine(String amount, String day) {
    return 'भाडे $amount · दर महिन्याच्या $day तारखेला';
  }

  @override
  String lastReceipt(String no) {
    return 'शेवटची पावती $no';
  }

  @override
  String minPart(String min) {
    return 'किमान $min किंवा पूर्ण रक्कम भरा';
  }

  @override
  String get payByUpi => 'UPI ने भरा';

  @override
  String get openUpiApp => 'UPI ॲप उघडा';

  @override
  String get upiPendingNote =>
      'पैसे भरल्यानंतर इथे स्क्रीनशॉट अपलोड करा. मालकाने मंजूर केल्यावर बिल भरलेले दिसेल.';

  @override
  String get receiptLabel => 'पावती क्र.';

  @override
  String get amountLabel => 'रक्कम';

  @override
  String get methodLabel => 'पद्धत';

  @override
  String get referenceLabel => 'संदर्भ';

  @override
  String get newBalance => 'नवीन शिल्लक';

  @override
  String get useAnotherNumber => 'दुसरा नंबर वापरा';

  @override
  String get resendCode => 'कोड पुन्हा पाठवा';

  @override
  String searchNoMatch(String q) {
    return '\"$q\" साठी काहीही सापडले नाही';
  }

  @override
  String get myAccount => 'माझे खाते';

  @override
  String get navPayments => 'भरणा';

  @override
  String get myLease => 'माझा भाडेकरार';

  @override
  String get profileSettings => 'प्रोफाइल आणि सेटिंग्ज';

  @override
  String get yourOwner => 'तुमचे मालक';

  @override
  String get raiseComplaint => 'तक्रार नोंदवा';

  @override
  String get residentRole => 'रहिवासी';

  @override
  String get searchResident => 'बिल, पावती किंवा सूचना शोधा';

  @override
  String goodMorning(String name) {
    return 'सुप्रभात, $name';
  }

  @override
  String goodAfternoon(String name) {
    return 'नमस्कार, $name';
  }

  @override
  String goodEvening(String name) {
    return 'शुभ संध्याकाळ, $name';
  }

  @override
  String amountOverdue(String amount) {
    return '$amount थकीत';
  }

  @override
  String amountBy(String amount, String date) {
    return '$date पर्यंत $amount';
  }

  @override
  String plusMaintenance(String amount) {
    return '+ $amount देखभाल';
  }

  @override
  String get securityDeposit => 'सुरक्षा ठेव';

  @override
  String heldSince(String date) {
    return '$date पासून जमा';
  }

  @override
  String get paidThisYear => 'या वर्षी भरले';

  @override
  String billsPaid(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count बिले भरली',
      one: '1 बिल भरले',
      zero: 'अजून एकही बिल भरले नाही',
    );
    return '$_temp0';
  }

  @override
  String get paidOnTime => 'वेळेवर भरले';

  @override
  String get partOrLate => 'अंशतः / उशिरा';

  @override
  String get unpaidBills => 'न भरलेली बिले';

  @override
  String get allBills => 'सर्व बिले';

  @override
  String balanceDueOn(String date) {
    return 'शिल्लक · देय $date';
  }

  @override
  String graceTill(String date) {
    return '$date पर्यंत मुदत';
  }

  @override
  String get myComplaints => 'माझ्या तक्रारी';

  @override
  String get active => 'सक्रिय';

  @override
  String daysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count दिवस बाकी',
      one: '1 दिवस बाकी',
    );
    return '$_temp0';
  }

  @override
  String get viewLease => 'भाडेकरार पहा';

  @override
  String dueAcross(String amount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count बिलांवर',
      one: '1 बिलावर',
    );
    return '$_temp0 $amount देय';
  }

  @override
  String get tabAll => 'सर्व';

  @override
  String get billColumn => 'बिल';

  @override
  String get monthColumn => 'महिना';

  @override
  String get dueColumn => 'देय';

  @override
  String get statusColumn => 'स्थिती';

  @override
  String paidByOn(String amount, String mode, String date) {
    return '$date रोजी $mode ने $amount भरले';
  }

  @override
  String get pdf => 'PDF';

  @override
  String get dateColumn => 'दिनांक';

  @override
  String get forColumn => 'कशासाठी';

  @override
  String get held => 'जमा';

  @override
  String depositNote(String date) {
    return '$date रोजी भरले · घर सोडताना थकबाकी वजा करून परत.';
  }

  @override
  String get billed => 'बिल केलेले';

  @override
  String get stillDue => 'अजून देय';

  @override
  String get paymentsTitle => 'भरणा आणि ठेव';

  @override
  String paidThisYearReceipts(String amount, int count) {
    return 'या वर्षी $amount भरले · $count पावत्या';
  }

  @override
  String openResolved(int open, int resolved) {
    return '$open उघड्या · $resolved सोडवल्या';
  }

  @override
  String get tabOpen => 'उघड्या';

  @override
  String get tabResolved => 'सोडवलेल्या';

  @override
  String get stepRaised => 'नोंदवली';

  @override
  String get stepAssigned => 'सोपवली';

  @override
  String unreadCount(int count) {
    return '$count न वाचलेल्या';
  }

  @override
  String get tabUnread => 'न वाचलेल्या';

  @override
  String get read => 'वाचले';

  @override
  String get leasePeriod => 'भाडेकराराचा कालावधी';

  @override
  String get rentDueOn => 'भाडे देय';

  @override
  String everyMonth(String day) {
    return 'दर महिन्याच्या $day';
  }

  @override
  String get gracePeriod => 'मुदत';

  @override
  String daysCount(int count) {
    return '$count दिवस';
  }

  @override
  String get yearlyIncrease => 'वार्षिक वाढ';

  @override
  String get terms => 'अटी';

  @override
  String get peopleOnLease => 'या भाडेकरारातील व्यक्ती';

  @override
  String get movingOut => 'घर सोडताय?';

  @override
  String get movingOutBody =>
      'किमान 1 महिन्याची सूचना द्या. अंतिम बिलानंतर थकबाकी वजा करून ठेव परत मिळते.';

  @override
  String get pendingReceipt => 'पावती बाकी';

  @override
  String get reversal => 'रद्द केले';

  @override
  String get onlineNotSetUp =>
      'ऑनलाइन पेमेंट सेट केलेले नाही. तुमच्या मालकाशी संपर्क करा.';

  @override
  String get pendingLabel => 'बाकी';

  @override
  String get pendingCaption => 'देय, अजून थकीत नाही';

  @override
  String get overdueCaption => 'देय तारीख + सवलतीनंतर';

  @override
  String get toPay => 'भरायचे आहे';

  @override
  String get monthlyRecord => 'मासिक पेमेंट नोंद';

  @override
  String get dueDateColumn => 'देय तारीख';

  @override
  String get paidOnColumn => 'भरल्याची तारीख';

  @override
  String get receiptColumn => 'पावती';

  @override
  String get lateTag => 'उशिरा';

  @override
  String get stPartPaid => 'अंशतः भरले';

  @override
  String get stNotPaid => 'भरले नाही';

  @override
  String get stUpcoming => 'आगामी';

  @override
  String get stNoBill => 'बिल नाही';

  @override
  String depositToPayCaption(String amount) {
    return '$amount अजून भरायचे';
  }

  @override
  String payAll(String amount) {
    return 'सर्व भरा $amount';
  }

  @override
  String get navFamily => 'कुटुंब';

  @override
  String get logout => 'लॉग आउट';

  @override
  String ownerPhoneLine(Object org, Object phone) {
    return '$org · $phone';
  }

  @override
  String noticeAuthor(Object name) {
    return '$name, मालक';
  }

  @override
  String hoursAgo(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count तासांपूर्वी',
      one: '1 तासापूर्वी',
    );
    return '$_temp0';
  }

  @override
  String get minutesAgo => 'आत्ताच';

  @override
  String get yesterday => 'काल';

  @override
  String get catGENERAL => 'सामान्य';

  @override
  String get catMAINTENANCE => 'देखभाल';

  @override
  String get catMEETING => 'बैठक';

  @override
  String get catBILLING => 'बिलिंग';

  @override
  String overdueAmount(Object amount) {
    return '$amount थकीत';
  }

  @override
  String billsPaidOnTime(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count बिले वेळेवर भरली',
      one: '1 बिल वेळेवर भरले',
      zero: 'अद्याप एकही बिल वेळेवर नाही',
    );
    return '$_temp0';
  }

  @override
  String get payTitle => 'भरणा';

  @override
  String get backToBills => '← बिलांकडे परत';

  @override
  String get howMuch => 'किती?';

  @override
  String get everythingDue => 'सर्व थकबाकी';

  @override
  String billBalanceOption(Object bill) {
    return '$bill शिल्लक';
  }

  @override
  String get otherAmount => 'इतर रक्कम';

  @override
  String otherAmountHint(Object amount) {
    return 'अंशतः भरणा, किमान $amount';
  }

  @override
  String get payWith => 'भरण्याची पद्धत';

  @override
  String get payUpiSub => 'GPay, PhonePe, Paytm';

  @override
  String get payCard => 'कार्ड';

  @override
  String get payCardSub => 'डेबिट किंवा क्रेडिट';

  @override
  String get payNetbanking => 'नेट बँकिंग';

  @override
  String get payNetbankingSub => 'सर्व प्रमुख बँका';

  @override
  String get summary => 'सारांश';

  @override
  String get flatLabel => 'फ्लॅट';

  @override
  String get payingFor => 'कशासाठी';

  @override
  String get convenienceFee => 'सुविधा शुल्क';

  @override
  String get youPay => 'तुम्ही भराल';

  @override
  String get securePayment => 'Razorpay द्वारे सुरक्षित भरणा';

  @override
  String get allPayments => '← सर्व भरणे';

  @override
  String get paymentReceipt => 'भरणा पावती';

  @override
  String get backToDashboard => 'डॅशबोर्डवर परत';

  @override
  String get paymentSuccessful => 'भरणा यशस्वी';

  @override
  String stillDueLine(Object amount, Object date) {
    return 'अजून बाकी: $amount, $date पर्यंत.';
  }

  @override
  String get paidBy => 'भरणारे';

  @override
  String get forBill => 'बिल';

  @override
  String get billMonth => 'बिलाचा महिना';

  @override
  String get balanceBefore => 'आधीची बिल शिल्लक';

  @override
  String get balanceNow => 'आताची बिल शिल्लक';

  @override
  String get downloadAllReceipts => 'सर्व पावत्या डाउनलोड करा';

  @override
  String get maintenance => 'देखभाल';

  @override
  String perMonth(Object amount) {
    return '$amount / महिना';
  }

  @override
  String get rentAgreement => 'भाडे करार';

  @override
  String monthsOf(Object done, Object total) {
    return '$total पैकी $done महिने';
  }

  @override
  String onRenewal(Object pct) {
    return 'नूतनीकरणावर $pct%';
  }

  @override
  String get fullName => 'पूर्ण नाव';

  @override
  String get nameCaseHint => 'कॅपिटल अक्षरेही जुळली पाहिजेत, उदा. Rahul Sharma';

  @override
  String familyPinTitle(String name) {
    return '$name साठी साइन इन तपशील';
  }

  @override
  String get copyDetails => 'तपशील कॉपी करा';

  @override
  String get copied => 'कॉपी झाले';

  @override
  String familyMessage(String url, String name, String phone) {
    return 'आता तुम्ही रेसिडेंट ॲपमध्ये आमचा फ्लॅट पाहू शकता: $url\nनाव: $name\nमोबाइल: $phone\nनाव अगदी असेच लिहा.';
  }

  @override
  String get detailsSaved => 'तपशील सेव्ह झाले';

  @override
  String get fixHighlighted => 'कृपया लाल केलेली फील्ड दुरुस्त करा';

  @override
  String get editDetails => 'तपशील बदला';

  @override
  String get completeKyc => 'तुमचे KYC पूर्ण करा';

  @override
  String get kycUnderReview => 'KYC ची तपासणी सुरू आहे';

  @override
  String get kycUnderReviewBody =>
      'तुमचे मालक तुमची माहिती आणि कागदपत्रे तपासत आहेत.';

  @override
  String get kycRejected => 'KYC नाकारले';

  @override
  String get kycVerified => 'KYC पडताळले ✓';

  @override
  String get fixNow => 'आता दुरुस्त करा';

  @override
  String get start => 'सुरू करा';

  @override
  String get continueLabel => 'पुढे जा';

  @override
  String get reapprovalWarning =>
      'तुमचे KYC मंजूर आहे. हे बदलल्यास मालकाची मंजुरी पुन्हा लागेल.';

  @override
  String get copyUpi => 'कॉपी';

  @override
  String get upiCopied => 'UPI ID कॉपी झाला';

  @override
  String get scanToPay =>
      'QR स्कॅन करा किंवा कोणत्याही UPI ॲपमधून या UPI ID वर पैसे भरा';

  @override
  String get iHavePaid => 'मी पैसे भरले — स्क्रीनशॉट पाठवा';

  @override
  String get uploadScreenshot => 'पेमेंटचा स्क्रीनशॉट अपलोड करा';

  @override
  String get uploadScreenshotFirst => 'आधी पेमेंटचा स्क्रीनशॉट अपलोड करा';

  @override
  String get utrLabel => 'UTR / UPI संदर्भ क्रमांक';

  @override
  String get utrHint => 'तुमच्या UPI ॲपच्या पेमेंट स्क्रीनवरील 12 अंकी क्रमांक';

  @override
  String get utrInvalid => '12 अंकी UTR लिहा';

  @override
  String get amountPaid => 'भरलेली रक्कम';

  @override
  String get sendForApproval => 'मालकाकडे मंजुरीसाठी पाठवा';

  @override
  String get proofSent => 'मालकाकडे मंजुरीसाठी पाठवले';

  @override
  String waitingForOwner(String amount) {
    return '$amount भरले · मालकाची मंजुरी बाकी';
  }

  @override
  String proofRejected(String reason) {
    return 'स्वीकारले नाही: $reason';
  }

  @override
  String get pickOneBill => 'UPI ने भरण्यासाठी एक बिल निवडा';

  @override
  String payByUpiAmount(String amount) {
    return 'UPI ने $amount भरा';
  }

  @override
  String get readingScreenshot => 'तुमचा स्क्रीनशॉट वाचला जात आहे…';

  @override
  String readOk(String details) {
    return 'स्क्रीनशॉटमधून वाचले: $details. तपासा आणि गरज असल्यास दुरुस्त करा.';
  }

  @override
  String get readFailed =>
      'स्क्रीनशॉट वाचता आला नाही — UTR आणि रक्कम स्वतः लिहा.';

  @override
  String get readNotSuccess =>
      'हा स्क्रीनशॉट पेमेंट अयशस्वी किंवा प्रलंबित दाखवतो. पैसे खात्यातून गेले असतील तरच पाठवा.';

  @override
  String get accessEnded =>
      'फ्लॅटचा तुमचा प्रवेश संपला आहे. ही चूक असल्यास, तुमच्या मालकाला पुन्हा आमंत्रण पाठवायला सांगा.';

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
  String get policeEditResubmit => 'दुरुस्त करा आणि पुन्हा सादर करा';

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
      'दिलेली माहिती खरी आणि पूर्ण आहे याची मी पुष्टी करतो/करते.';

  @override
  String get policeFilesNeeded =>
      'Upload the tenant\'s photo and the identity document scan.';

  @override
  String get policeConfirmNeeded => 'सादर करण्यासाठी घोषणेवर खूण करा.';

  @override
  String get policeSubmit => 'Submit application';

  @override
  String get policeSubmitted => 'Application submitted.';

  @override
  String get back => 'Back';

  @override
  String agr(String k) {
    String _temp0 = intl.Intl.selectLogic(k, {
      'name': 'पूर्ण नाव (आधारप्रमाणे)',
      'mobile': 'आधारशी जोडलेला मोबाइल नंबर',
      'email': 'ईमेल',
      'dateOfBirth': 'जन्मतारीख',
      'occupation': 'व्यवसाय',
      'address': 'कायमचा पत्ता',
      'aadhaarLast4': 'आधार: शेवटचे 4 अंक',
      'panLast4': 'पॅन: शेवटची 4 अक्षरे',
      'aadhaarKey': 'आधार कार्ड',
      'panKey': 'पॅन कार्ड',
      'photoKey': 'पासपोर्ट साइझ फोटो',
      'addressProofKey': 'कायमच्या पत्त्याचा पुरावा',
      'ownershipKey': 'मालकीचा पुरावा',
      'electricityKey': 'वीज बिल',
      'proofType': 'मालकी पुराव्याचा प्रकार',
      'SALE_DEED': 'खरेदीखत',
      'INDEX_II': 'इंडेक्स II',
      'TAX_RECEIPT': 'मालमत्ता कर पावती',
      'startDate': 'सुरू होण्याची तारीख',
      'endDate': 'संपण्याची तारीख',
      'months': 'कालावधी (महिने)',
      'rent': 'मासिक भाडे',
      'deposit': 'अनामत रक्कम',
      'purpose': 'उद्देश',
      'RESIDENTIAL': 'निवासी',
      'COMMERCIAL': 'व्यावसायिक',
      'lockInMonths': 'लॉक-इन (महिने)',
      'noticeMonths': 'नोटीस कालावधी (महिने)',
      'maintenance': 'मेंटेनन्स',
      'INCLUDED': 'भाड्यात समाविष्ट',
      'TENANT': 'भाडेकरू देईल',
      'NONE': 'लागू नाही',
      'maintenanceAmount': 'मासिक मेंटेनन्स',
      'WAITING_TENANT': 'तुमची माहिती बाकी',
      'SUBMITTED': 'सादर केले',
      'IN_PROCESS': 'प्रक्रियेत',
      'REGISTERED': 'नोंदणीकृत',
      'REJECTED': 'बदल हवेत',
      'CANCELLED': 'रद्द',
      'terms': 'अटी',
      'owner': 'मालक',
      'tenantPart': 'भाडेकरू',
      'witness1': 'साक्षीदार 1 (मालक)',
      'witness2': 'साक्षीदार 2 (भाडेकरू)',
      'property': 'मालमत्ता',
      'flat': 'फ्लॅट',
      'area': 'क्षेत्रफळ (चौ. फूट)',
      'required': 'आवश्यक',
      'badMobile': '10 अंकी भारतीय मोबाइल नंबर टाका',
      'badEmail': 'योग्य ईमेल टाका',
      'badLast4': 'फक्त शेवटची 4 अक्षरे टाका',
      'needFile': 'हे कागदपत्र अपलोड करा',
      'upload': 'अपलोड करा',
      'replace': 'बदला',
      'uploaded': 'अपलोड झाले',
      'fileRule': 'PDF 10 MB पर्यंत, किंवा JPG / PNG 5 MB पर्यंत',
      'imageRule': 'JPG किंवा PNG, 5 MB पर्यंत',
      'idHelp':
          'फक्त शेवटची 4 अक्षरे सेव्ह होतात. पूर्ण नंबर तुम्ही अपलोड केलेल्या कागदपत्रातून वाचला जातो.',
      'other': '$k',
    });
    return '$_temp0';
  }

  @override
  String get agreementSubtitle =>
      'मालक सुरू करतो, तुम्ही तुमची माहिती भरता आणि टीम त्याची नोंदणी करते.';

  @override
  String get agreementMainTenantOnly =>
      'फक्त या फ्लॅटचा मुख्य भाडेकरू भाडेकरार भरू शकतो.';

  @override
  String get agreementNotStarted =>
      'तुमच्या मालकाने अजून भाडेकरार सुरू केलेला नाही. सुरू झाल्यावर तुम्हाला सूचना मिळेल.';

  @override
  String get agreementYourTurn =>
      'खालील अटी पाहा, मग तुमची माहिती, एक साक्षीदार आणि तुमची कागदपत्रे जोडा.';

  @override
  String get agreementSubmittedBody =>
      'तुमची माहिती करार टीमकडे आहे. स्थिती बदलल्यावर तुम्हाला सूचना मिळेल.';

  @override
  String get agreementInProcessBody =>
      'करार टीम तुमच्या कराराची नोंदणी करत आहे.';

  @override
  String get agreementRegisteredBody =>
      'तुमचा भाडेकरार नोंदणीकृत झाला आहे. तुम्ही तो येथून कधीही डाउनलोड करू शकता.';

  @override
  String agreementRejectedTenant(String reason) {
    return 'कृपया तुमचा भाग दुरुस्त करा आणि पुन्हा सादर करा. कारण: $reason';
  }

  @override
  String agreementRejectedOwner(String reason) {
    return 'मालकाच्या दुरुस्तीची वाट पाहत आहोत. कारण: $reason';
  }

  @override
  String get agreementFill => 'माझी माहिती जोडा';

  @override
  String get agreementDownload => 'करार डाउनलोड करा';

  @override
  String get agreementSubmit => 'सादर करा';

  @override
  String get agreementSubmitted => 'करार टीमकडे पाठवले.';

  @override
  String get agreementYourDetails => 'तुमची माहिती';
}
