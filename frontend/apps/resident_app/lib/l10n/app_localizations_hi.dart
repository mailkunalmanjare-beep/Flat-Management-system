// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appName => 'FlatDesk';

  @override
  String get tagline =>
      'आपके फ़्लैट के बिल, भुगतान, शिकायतें और सूचनाएँ — एक ही जगह।';

  @override
  String get genericError => 'कुछ गलत हो गया। कृपया फिर से कोशिश करें।';

  @override
  String get retry => 'फिर से कोशिश करें';

  @override
  String get required => 'ज़रूरी';

  @override
  String get cancel => 'रद्द करें';

  @override
  String get save => 'सहेजें';

  @override
  String get send => 'भेजें';

  @override
  String get close => 'बंद करें';

  @override
  String get submit => 'जमा करें';

  @override
  String get remove => 'हटाएँ';

  @override
  String get seeAll => 'सभी देखें';

  @override
  String get signOut => 'साइन आउट';

  @override
  String get language => 'भाषा';

  @override
  String get signInTitle => 'साइन इन करें';

  @override
  String get signInHint =>
      'अपना पूरा नाम ठीक वैसे ही लिखें जैसे मालिक ने सेव किया है, और अपना मोबाइल नंबर।';

  @override
  String get continueWithGoogle => 'Google से जारी रखें';

  @override
  String get or => 'या';

  @override
  String get email => 'ईमेल';

  @override
  String get invalidEmail => 'सही ईमेल डालें';

  @override
  String get sendCode => 'साइन-इन कोड भेजें';

  @override
  String codeSentTo(String email) {
    return 'हमने $email पर 6 अंकों का कोड भेजा है';
  }

  @override
  String get code => '6 अंकों का कोड';

  @override
  String get verify => 'पुष्टि करें और साइन इन करें';

  @override
  String get useAnotherEmail => 'दूसरा ईमेल इस्तेमाल करें';

  @override
  String get noInviteTitle => 'कोई आमंत्रण नहीं मिला';

  @override
  String noInviteBody(String who) {
    return 'मालिक ने अभी आपको किसी फ़्लैट की पहुँच नहीं दी है, या वह हटा दी गई है ($who)। मालिक से फिर से आमंत्रण माँगें।';
  }

  @override
  String get notResidentTitle => 'यह ऐप निवासियों के लिए है';

  @override
  String get notResidentBody =>
      'आप मालिक के रूप में साइन इन हैं। मालिक एडमिन वेबसाइट इस्तेमाल करते हैं।';

  @override
  String get tryAgain => 'फिर से कोशिश करें';

  @override
  String get navHome => 'होम';

  @override
  String get navBills => 'बिल';

  @override
  String get navComplaints => 'शिकायतें';

  @override
  String get navNotices => 'सूचनाएँ';

  @override
  String get navMore => 'और';

  @override
  String get notifications => 'नोटिफ़िकेशन';

  @override
  String get yourFlats => 'आपके फ़्लैट';

  @override
  String get primaryTenant => 'मुख्य किरायेदार';

  @override
  String get familyMember => 'परिवार का सदस्य';

  @override
  String hello(String name) {
    return 'नमस्ते, $name';
  }

  @override
  String get totalDue => 'कुल बकाया';

  @override
  String nextDue(String date) {
    return 'अगली देय तिथि: $date';
  }

  @override
  String get allPaid => 'कोई बकाया नहीं। सब भुगतान हो चुका है!';

  @override
  String get payNow => 'अभी भुगतान करें';

  @override
  String get latestNotices => 'ताज़ा सूचनाएँ';

  @override
  String get openComplaints => 'खुली शिकायतें';

  @override
  String get noNotices => 'अभी कोई सूचना नहीं';

  @override
  String get noOpenComplaints => 'कोई खुली शिकायत नहीं';

  @override
  String get tabUnpaid => 'बकाया';

  @override
  String get tabOverdue => 'समय से पार';

  @override
  String get tabPaid => 'भुगतान हो चुका';

  @override
  String get noBills => 'यहाँ कोई बिल नहीं';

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
    return 'जारी $date';
  }

  @override
  String get total => 'कुल';

  @override
  String get paid => 'भुगतान किया';

  @override
  String get balance => 'बाकी';

  @override
  String get lateFee => 'विलंब शुल्क';

  @override
  String get discount => 'छूट';

  @override
  String get downloadPdf => 'PDF डाउनलोड करें';

  @override
  String payAmount(String amount) {
    return '$amount का भुगतान करें';
  }

  @override
  String get amountToPay => 'भुगतान राशि (₹)';

  @override
  String get partialHint =>
      'आप अभी बिल का कुछ हिस्सा और बाकी बाद में चुका सकते हैं।';

  @override
  String amountTooHigh(String max) {
    return '$max तक की राशि डालें';
  }

  @override
  String get paymentDone => 'भुगतान मिल गया';

  @override
  String receiptNo(String no) {
    return 'रसीद $no';
  }

  @override
  String get downloadReceipt => 'रसीद डाउनलोड करें';

  @override
  String payOffline(String upi) {
    return 'ऑनलाइन भुगतान अभी उपलब्ध नहीं है। $upi पर UPI से भुगतान करें, मालिक इसे दर्ज कर देंगे।';
  }

  @override
  String get payOfflineNoUpi =>
      'ऑनलाइन भुगतान अभी उपलब्ध नहीं है। कृपया सीधे मालिक को भुगतान करें।';

  @override
  String get paymentHistory => 'भुगतान इतिहास';

  @override
  String get noPayments => 'अभी कोई भुगतान नहीं';

  @override
  String get deposit => 'सिक्योरिटी डिपॉज़िट';

  @override
  String depositLine(String received, String amount, String refunded) {
    return '$amount में से $received मिला · $refunded वापस';
  }

  @override
  String invoiceStatus(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'UNPAID': 'बकाया',
      'PARTIAL': 'आंशिक भुगतान',
      'PAID': 'भुगतान हो चुका',
      'OVERDUE': 'समय से पार',
      'CANCELLED': 'रद्द',
      'other': '$status',
    });
    return '$_temp0';
  }

  @override
  String get noComplaints => 'अभी कोई शिकायत नहीं';

  @override
  String get newComplaint => 'नई शिकायत';

  @override
  String get category => 'श्रेणी';

  @override
  String complaintCategory(String c) {
    String _temp0 = intl.Intl.selectLogic(c, {
      'PLUMBING': 'प्लंबिंग',
      'ELECTRICAL': 'बिजली',
      'CARPENTRY': 'बढ़ईगिरी',
      'CLEANING': 'सफ़ाई',
      'SECURITY': 'सुरक्षा',
      'LIFT': 'लिफ़्ट',
      'PAINTING': 'पेंटिंग',
      'APPLIANCE': 'उपकरण',
      'OTHER': 'अन्य',
      'other': '$c',
    });
    return '$_temp0';
  }

  @override
  String complaintStatus(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'OPEN': 'खुली',
      'IN_PROGRESS': 'काम जारी',
      'RESOLVED': 'हल हो गई',
      'CLOSED': 'बंद',
      'REOPENED': 'फिर से खोली',
      'other': '$status',
    });
    return '$_temp0';
  }

  @override
  String get title => 'शीर्षक';

  @override
  String get describeProblem => 'समस्या बताएँ';

  @override
  String get preferredVisit => 'आने का पसंदीदा समय (जैसे शनि 10–12)';

  @override
  String addPhotos(int count) {
    return 'फ़ोटो जोड़ें ($count/5)';
  }

  @override
  String get conversation => 'बातचीत';

  @override
  String get writeMessage => 'संदेश लिखें';

  @override
  String get noMessages => 'अभी कोई संदेश नहीं। मालिक यहाँ जवाब देंगे।';

  @override
  String get isItFixed => 'क्या समस्या ठीक हो गई?';

  @override
  String get yesFixed => 'हाँ, ठीक हो गई';

  @override
  String get notFixed => 'नहीं, फिर से खोलें';

  @override
  String get rateService => 'सेवा को रेटिंग दें';

  @override
  String get feedback => 'सुझाव (वैकल्पिक)';

  @override
  String youRated(int rating) {
    return 'आपने $rating/5 रेटिंग दी';
  }

  @override
  String raisedOn(String date) {
    return 'दर्ज $date';
  }

  @override
  String get you => 'आप';

  @override
  String get owner => 'मालिक';

  @override
  String get noticesEmpty => 'अभी कोई सूचना नहीं';

  @override
  String get newBadge => 'नया';

  @override
  String get noNotifications => 'कोई नया नोटिफ़िकेशन नहीं';

  @override
  String get markAllRead => 'सभी को पढ़ा हुआ करें';

  @override
  String get myFlats => 'मेरे फ़्लैट';

  @override
  String get family => 'परिवार के सदस्य';

  @override
  String get addFamily => 'परिवार का सदस्य जोड़ें';

  @override
  String get name => 'नाम';

  @override
  String get relation => 'रिश्ता (जैसे पत्नी)';

  @override
  String get mobile => 'मोबाइल नंबर (10 अंक)';

  @override
  String get invalidMobile => '10 अंकों का मोबाइल नंबर डालें';

  @override
  String get emailOrPhone => 'ईमेल या मोबाइल नंबर जोड़ें';

  @override
  String get familyInvited =>
      'जोड़ दिया। साइन इन के लिए उन्हें नीचे दिए विवरण दें।';

  @override
  String get familyEmpty => 'कोई सदस्य नहीं जोड़ा गया';

  @override
  String get familyOnlyPrimary =>
      'केवल मुख्य किरायेदार परिवार के सदस्य जोड़ सकते हैं।';

  @override
  String get invitePending => 'आमंत्रण बाकी';

  @override
  String get joined => 'जुड़ गए';

  @override
  String get lease => 'मेरा लीज़';

  @override
  String get leaseStart => 'शुरू होने की तिथि';

  @override
  String get leaseEnd => 'समाप्ति तिथि';

  @override
  String get noEndDate => 'कोई समाप्ति तिथि नहीं';

  @override
  String get monthlyRent => 'मासिक किराया';

  @override
  String get noLease => 'कोई सक्रिय लीज़ नहीं';

  @override
  String get requestRenewal => 'नवीनीकरण का अनुरोध';

  @override
  String get giveNotice => 'घर खाली करने का नोटिस दें';

  @override
  String get newEndDate => 'नई समाप्ति तिथि';

  @override
  String get moveOutDate => 'घर खाली करने की तिथि';

  @override
  String get pickDate => 'तिथि चुनें';

  @override
  String get noteOptional => 'नोट (वैकल्पिक)';

  @override
  String get requestSent => 'अनुरोध मालिक को भेजा गया';

  @override
  String get yourRequests => 'आपके अनुरोध';

  @override
  String leaseRequest(String type, String date, String status) {
    String _temp0 = intl.Intl.selectLogic(type, {
      'RENEW': 'नवीनीकरण',
      'VACATE': 'खाली करने का नोटिस',
      'other': '$type',
    });
    String _temp1 = intl.Intl.selectLogic(status, {
      'PENDING': 'प्रतीक्षा में',
      'APPROVED': 'मंज़ूर',
      'REJECTED': 'अस्वीकार',
      'other': '$status',
    });
    return '$date के लिए $_temp0: $_temp1';
  }

  @override
  String get documents => 'दस्तावेज़';

  @override
  String get uploadDocument => 'दस्तावेज़ अपलोड करें';

  @override
  String docType(String t) {
    String _temp0 = intl.Intl.selectLogic(t, {
      'PASSPORT': 'पासपोर्ट',
      'AADHAAR': 'आधार कार्ड',
      'PAN': 'पैन कार्ड',
      'SIGNATURE': 'हस्ताक्षर',
      'AGREEMENT': 'अनुबंध',
      'ID_PROOF': 'पहचान पत्र',
      'POLICE_VERIFICATION': 'पुलिस सत्यापन',
      'PHOTO': 'फ़ोटो',
      'OTHER': 'अन्य',
      'other': '$t',
    });
    return '$_temp0';
  }

  @override
  String docStatus(String s) {
    String _temp0 = intl.Intl.selectLogic(s, {
      'PENDING': 'जाँच बाकी',
      'APPROVED': 'मंज़ूर',
      'REJECTED': 'अस्वीकार',
      'other': '$s',
    });
    return '$_temp0';
  }

  @override
  String get noDocuments => 'अभी कोई दस्तावेज़ नहीं';

  @override
  String get deleteAccount => 'खाता हटाएँ';

  @override
  String get deleteConfirm =>
      'आपकी पहुँच अभी बंद हो जाएगी और 30 दिन बाद आपकी निजी जानकारी हटा दी जाएगी। इसे वापस नहीं किया जा सकता।';

  @override
  String get delete => 'हटाएँ';

  @override
  String get myProfile => 'मेरी प्रोफ़ाइल और KYC';

  @override
  String get kycIntro =>
      'कृपया अपनी जानकारी भरें और आधार, पैन, फ़ोटो और हस्ताक्षर अपलोड करें। आपके मालिक इन्हें जाँचेंगे।';

  @override
  String get yourDetails => 'आपकी जानकारी';

  @override
  String get kycDocuments => 'KYC दस्तावेज़';

  @override
  String get phone => 'मोबाइल नंबर (10 अंक)';

  @override
  String get phoneInvalid => '10 अंकों का मोबाइल नंबर डालें';

  @override
  String get permanentAddress => 'स्थायी पता';

  @override
  String get occupation => 'व्यवसाय';

  @override
  String get membersCount => 'फ़्लैट में रहने वाले लोग';

  @override
  String get emergencyName => 'आपातकालीन संपर्क का नाम';

  @override
  String get emergencyPhone => 'आपातकालीन संपर्क मोबाइल';

  @override
  String get saveDetails => 'जानकारी सहेजें';

  @override
  String get notUploaded => 'अभी अपलोड नहीं किया';

  @override
  String get upload => 'अपलोड';

  @override
  String get replace => 'बदलें';

  @override
  String get next => 'आगे';

  @override
  String get last4 => 'आख़िरी 4 अक्षर';

  @override
  String get last4Hint =>
      'नंबर के केवल आख़िरी 4 अक्षर लिखें। पूरा नंबर कभी सेव नहीं होता।';

  @override
  String get completeProfile => 'अपनी प्रोफ़ाइल पूरी करें';

  @override
  String get completeProfileBody =>
      'अपनी जानकारी और KYC दस्तावेज़ (आधार, पैन, फ़ोटो, हस्ताक्षर) जोड़ें।';

  @override
  String get autofillAadhaar => 'आधार से भरें (QR स्कैन)';

  @override
  String get autofillHint =>
      'आधार के QR कोड वाले हिस्से की साफ़ फ़ोटो अपलोड करें। आपका नाम, जन्म तिथि, लिंग और पता अपने-आप भर जाएगा, और फ़ोटो आपके आधार दस्तावेज़ के रूप में सेव होगी।';

  @override
  String get aadhaarFilled =>
      'आपके आधार से जानकारी भरी गई। कृपया जाँचें और सहेजें।';

  @override
  String get dateOfBirth => 'जन्म तिथि';

  @override
  String get gender => 'लिंग';

  @override
  String genderName(String g) {
    String _temp0 = intl.Intl.selectLogic(g, {
      'M': 'पुरुष',
      'F': 'महिला',
      'T': 'ट्रांसजेंडर',
      'other': '$g',
    });
    return '$_temp0';
  }

  @override
  String get policeVerification => 'पुलिस सत्यापन';

  @override
  String get policeStation => 'पुलिस थाना';

  @override
  String get optionalDocuments => 'अन्य दस्तावेज़ (वैकल्पिक)';

  @override
  String get dashboard => 'डैशबोर्ड';

  @override
  String get rentPaid => 'चुकाया किराया';

  @override
  String get totalPaid => 'कुल भुगतान';

  @override
  String get thisYear => 'इस साल';

  @override
  String get depositGiven => 'दी गई जमा राशि';

  @override
  String get noDeposit => 'कोई जमा राशि नहीं';

  @override
  String ofAmount(String amount) {
    return '$amount तय में से';
  }

  @override
  String get paymentsLast12 => 'किराया भुगतान · पिछले 12 महीने';

  @override
  String get leaseAndDeposit => 'लीज़ और जमा राशि';

  @override
  String get depositAgreed => 'तय जमा राशि';

  @override
  String get depositRefunded => 'लौटाई गई जमा राशि';

  @override
  String get depositHeld => 'मालिक के पास';

  @override
  String get noPaymentsYet => 'अभी कोई भुगतान नहीं';

  @override
  String get highestMonth => 'सबसे ज़्यादा महीना';

  @override
  String get allPaidCheck => 'सब भुगतान हो गया ✓';

  @override
  String overdueSince(String amount, String date) {
    return '$amount $date से बकाया';
  }

  @override
  String dueBy(String date) {
    return '$date तक देय';
  }

  @override
  String nextRent(String amount, String date) {
    return 'अगला किराया $amount, $date को';
  }

  @override
  String rentLine(String amount, String day) {
    return 'किराया $amount · हर महीने $day तारीख';
  }

  @override
  String lastReceipt(String no) {
    return 'आख़िरी रसीद $no';
  }

  @override
  String minPart(String min) {
    return 'कम से कम $min या पूरी राशि भरें';
  }

  @override
  String get payByUpi => 'UPI से भुगतान करें';

  @override
  String get openUpiApp => 'UPI ऐप खोलें';

  @override
  String get upiPendingNote =>
      'भुगतान के बाद यहाँ स्क्रीनशॉट अपलोड करें। मालिक की स्वीकृति के बाद बिल भुगतान किया हुआ दिखेगा।';

  @override
  String get receiptLabel => 'रसीद सं.';

  @override
  String get amountLabel => 'राशि';

  @override
  String get methodLabel => 'तरीका';

  @override
  String get referenceLabel => 'संदर्भ';

  @override
  String get newBalance => 'नया बकाया';

  @override
  String get useAnotherNumber => 'दूसरा नंबर इस्तेमाल करें';

  @override
  String get resendCode => 'कोड फिर से भेजें';

  @override
  String searchNoMatch(String q) {
    return '\"$q\" के लिए कुछ नहीं मिला';
  }

  @override
  String get myAccount => 'मेरा खाता';

  @override
  String get navPayments => 'भुगतान';

  @override
  String get myLease => 'मेरा किरायानामा';

  @override
  String get profileSettings => 'प्रोफ़ाइल और सेटिंग्स';

  @override
  String get yourOwner => 'आपके मालिक';

  @override
  String get raiseComplaint => 'शिकायत दर्ज करें';

  @override
  String get residentRole => 'निवासी';

  @override
  String get searchResident => 'बिल, रसीद या सूचना खोजें';

  @override
  String goodMorning(String name) {
    return 'सुप्रभात, $name';
  }

  @override
  String goodAfternoon(String name) {
    return 'नमस्ते, $name';
  }

  @override
  String goodEvening(String name) {
    return 'शुभ संध्या, $name';
  }

  @override
  String amountOverdue(String amount) {
    return '$amount बकाया';
  }

  @override
  String amountBy(String amount, String date) {
    return '$date तक $amount';
  }

  @override
  String plusMaintenance(String amount) {
    return '+ $amount रखरखाव';
  }

  @override
  String get securityDeposit => 'सुरक्षा जमा';

  @override
  String heldSince(String date) {
    return '$date से जमा';
  }

  @override
  String get paidThisYear => 'इस वर्ष भुगतान';

  @override
  String billsPaid(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count बिल भरे',
      one: '1 बिल भरा',
      zero: 'अभी तक कोई बिल नहीं भरा',
    );
    return '$_temp0';
  }

  @override
  String get paidOnTime => 'समय पर भुगतान';

  @override
  String get partOrLate => 'आंशिक / देर से';

  @override
  String get unpaidBills => 'बकाया बिल';

  @override
  String get allBills => 'सभी बिल';

  @override
  String balanceDueOn(String date) {
    return 'बकाया · देय $date';
  }

  @override
  String graceTill(String date) {
    return '$date तक छूट';
  }

  @override
  String get myComplaints => 'मेरी शिकायतें';

  @override
  String get active => 'सक्रिय';

  @override
  String daysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count दिन बाकी',
      one: '1 दिन बाकी',
    );
    return '$_temp0';
  }

  @override
  String get viewLease => 'किरायानामा देखें';

  @override
  String dueAcross(String amount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count बिलों',
      one: '1 बिल',
    );
    return '$_temp0 पर $amount बकाया';
  }

  @override
  String get tabAll => 'सभी';

  @override
  String get billColumn => 'बिल';

  @override
  String get monthColumn => 'महीना';

  @override
  String get dueColumn => 'देय';

  @override
  String get statusColumn => 'स्थिति';

  @override
  String paidByOn(String amount, String mode, String date) {
    return '$date को $mode से $amount भरे';
  }

  @override
  String get pdf => 'PDF';

  @override
  String get dateColumn => 'तारीख';

  @override
  String get forColumn => 'किसके लिए';

  @override
  String get held => 'जमा';

  @override
  String depositNote(String date) {
    return '$date को जमा · घर छोड़ने पर बकाया घटाकर वापस।';
  }

  @override
  String get billed => 'बिल किया';

  @override
  String get stillDue => 'अभी बकाया';

  @override
  String get paymentsTitle => 'भुगतान और जमा';

  @override
  String paidThisYearReceipts(String amount, int count) {
    return 'इस वर्ष $amount भरे · $count रसीदें';
  }

  @override
  String openResolved(int open, int resolved) {
    return '$open खुली · $resolved हल';
  }

  @override
  String get tabOpen => 'खुली';

  @override
  String get tabResolved => 'हल';

  @override
  String get stepRaised => 'दर्ज';

  @override
  String get stepAssigned => 'सौंपी गई';

  @override
  String unreadCount(int count) {
    return '$count अपठित';
  }

  @override
  String get tabUnread => 'अपठित';

  @override
  String get read => 'पढ़ा';

  @override
  String get leasePeriod => 'किरायानामा अवधि';

  @override
  String get rentDueOn => 'किराया देय';

  @override
  String everyMonth(String day) {
    return 'हर महीने की $day';
  }

  @override
  String get gracePeriod => 'छूट अवधि';

  @override
  String daysCount(int count) {
    return '$count दिन';
  }

  @override
  String get yearlyIncrease => 'वार्षिक वृद्धि';

  @override
  String get terms => 'शर्तें';

  @override
  String get peopleOnLease => 'इस किरायानामे के लोग';

  @override
  String get movingOut => 'घर छोड़ रहे हैं?';

  @override
  String get movingOutBody =>
      'कम से कम 1 महीने का नोटिस दें। अंतिम बिल के बाद बकाया घटाकर जमा राशि लौटाई जाती है।';

  @override
  String get pendingReceipt => 'रसीद बाकी';

  @override
  String get reversal => 'वापस लिया';

  @override
  String get onlineNotSetUp =>
      'ऑनलाइन भुगतान सेट नहीं है। अपने मालिक से संपर्क करें।';

  @override
  String get pendingLabel => 'बाकी';

  @override
  String get pendingCaption => 'देय, अभी ओवरड्यू नहीं';

  @override
  String get overdueCaption => 'देय तिथि + छूट के बाद';

  @override
  String get toPay => 'भुगतान करना है';

  @override
  String get monthlyRecord => 'मासिक भुगतान रिकॉर्ड';

  @override
  String get dueDateColumn => 'देय तिथि';

  @override
  String get paidOnColumn => 'भुगतान तिथि';

  @override
  String get receiptColumn => 'रसीद';

  @override
  String get lateTag => 'देर से';

  @override
  String get stPartPaid => 'आंशिक भुगतान';

  @override
  String get stNotPaid => 'भुगतान नहीं';

  @override
  String get stUpcoming => 'आगामी';

  @override
  String get stNoBill => 'कोई बिल नहीं';

  @override
  String depositToPayCaption(String amount) {
    return '$amount अभी देना है';
  }

  @override
  String payAll(String amount) {
    return 'सब चुकाएँ $amount';
  }

  @override
  String get navFamily => 'परिवार';

  @override
  String get logout => 'लॉग आउट';

  @override
  String ownerPhoneLine(Object org, Object phone) {
    return '$org · $phone';
  }

  @override
  String noticeAuthor(Object name) {
    return '$name, मालिक';
  }

  @override
  String hoursAgo(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count घंटे पहले',
      one: '1 घंटा पहले',
    );
    return '$_temp0';
  }

  @override
  String get minutesAgo => 'अभी';

  @override
  String get yesterday => 'कल';

  @override
  String get catGENERAL => 'सामान्य';

  @override
  String get catMAINTENANCE => 'रखरखाव';

  @override
  String get catMEETING => 'बैठक';

  @override
  String get catBILLING => 'बिलिंग';

  @override
  String overdueAmount(Object amount) {
    return '$amount बकाया';
  }

  @override
  String billsPaidOnTime(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count बिल समय पर भरे',
      one: '1 बिल समय पर भरा',
      zero: 'अभी तक कोई बिल समय पर नहीं',
    );
    return '$_temp0';
  }

  @override
  String get payTitle => 'भुगतान';

  @override
  String get backToBills => '← बिलों पर वापस';

  @override
  String get howMuch => 'कितना?';

  @override
  String get everythingDue => 'पूरा बकाया';

  @override
  String billBalanceOption(Object bill) {
    return '$bill बकाया';
  }

  @override
  String get otherAmount => 'अन्य राशि';

  @override
  String otherAmountHint(Object amount) {
    return 'आंशिक भुगतान, न्यूनतम $amount';
  }

  @override
  String get payWith => 'भुगतान का तरीका';

  @override
  String get payUpiSub => 'GPay, PhonePe, Paytm';

  @override
  String get payCard => 'कार्ड';

  @override
  String get payCardSub => 'डेबिट या क्रेडिट';

  @override
  String get payNetbanking => 'नेट बैंकिंग';

  @override
  String get payNetbankingSub => 'सभी प्रमुख बैंक';

  @override
  String get summary => 'सारांश';

  @override
  String get flatLabel => 'फ़्लैट';

  @override
  String get payingFor => 'किसके लिए';

  @override
  String get convenienceFee => 'सुविधा शुल्क';

  @override
  String get youPay => 'आप भरेंगे';

  @override
  String get securePayment => 'Razorpay द्वारा सुरक्षित भुगतान';

  @override
  String get allPayments => '← सभी भुगतान';

  @override
  String get paymentReceipt => 'भुगतान रसीद';

  @override
  String get backToDashboard => 'डैशबोर्ड पर वापस';

  @override
  String get paymentSuccessful => 'भुगतान सफल';

  @override
  String stillDueLine(Object amount, Object date) {
    return 'अभी बाकी: $amount, $date तक।';
  }

  @override
  String get paidBy => 'भुगतानकर्ता';

  @override
  String get forBill => 'बिल';

  @override
  String get billMonth => 'बिल का महीना';

  @override
  String get balanceBefore => 'पहले बिल बकाया';

  @override
  String get balanceNow => 'अब बिल बकाया';

  @override
  String get downloadAllReceipts => 'सभी रसीदें डाउनलोड करें';

  @override
  String get maintenance => 'रखरखाव';

  @override
  String perMonth(Object amount) {
    return '$amount / माह';
  }

  @override
  String get rentAgreement => 'किराया अनुबंध';

  @override
  String monthsOf(Object done, Object total) {
    return '$total में से $done महीने';
  }

  @override
  String onRenewal(Object pct) {
    return 'नवीनीकरण पर $pct%';
  }

  @override
  String get fullName => 'पूरा नाम';

  @override
  String get nameCaseHint => 'बड़े अक्षर भी मिलने चाहिए, जैसे Rahul Sharma';

  @override
  String familyPinTitle(String name) {
    return '$name के साइन इन विवरण';
  }

  @override
  String get copyDetails => 'विवरण कॉपी करें';

  @override
  String get copied => 'कॉपी हो गया';

  @override
  String familyMessage(String url, String name, String phone) {
    return 'अब आप रेज़िडेंट ऐप में हमारा फ़्लैट देख सकते हैं: $url\nनाम: $name\nमोबाइल: $phone\nनाम ठीक ऐसे ही लिखें।';
  }

  @override
  String get detailsSaved => 'विवरण सेव हो गया';

  @override
  String get fixHighlighted => 'कृपया लाल रंग वाले फ़ील्ड ठीक करें';

  @override
  String get editDetails => 'विवरण बदलें';

  @override
  String get completeKyc => 'अपना KYC पूरा करें';

  @override
  String get kycUnderReview => 'KYC की जाँच हो रही है';

  @override
  String get kycUnderReviewBody =>
      'आपके मालिक आपकी जानकारी और दस्तावेज़ जाँच रहे हैं।';

  @override
  String get kycRejected => 'KYC अस्वीकार';

  @override
  String get kycVerified => 'KYC सत्यापित ✓';

  @override
  String get fixNow => 'अभी ठीक करें';

  @override
  String get start => 'शुरू करें';

  @override
  String get continueLabel => 'आगे बढ़ें';

  @override
  String get reapprovalWarning =>
      'आपका KYC स्वीकृत है। इसे बदलने पर मालिक की स्वीकृति फिर से लगेगी।';

  @override
  String get copyUpi => 'कॉपी';

  @override
  String get upiCopied => 'UPI ID कॉपी हुई';

  @override
  String get scanToPay =>
      'QR स्कैन करें या किसी भी UPI ऐप से इस UPI ID पर भुगतान करें';

  @override
  String get iHavePaid => 'मैंने भुगतान कर दिया — स्क्रीनशॉट भेजें';

  @override
  String get uploadScreenshot => 'भुगतान का स्क्रीनशॉट अपलोड करें';

  @override
  String get uploadScreenshotFirst => 'पहले भुगतान का स्क्रीनशॉट अपलोड करें';

  @override
  String get utrLabel => 'UTR / UPI संदर्भ संख्या';

  @override
  String get utrHint => 'आपके UPI ऐप की भुगतान स्क्रीन पर 12 अंकों की संख्या';

  @override
  String get utrInvalid => '12 अंकों का UTR लिखें';

  @override
  String get amountPaid => 'भुगतान की गई राशि';

  @override
  String get sendForApproval => 'मालिक को स्वीकृति के लिए भेजें';

  @override
  String get proofSent => 'मालिक को स्वीकृति के लिए भेजा गया';

  @override
  String waitingForOwner(String amount) {
    return '$amount भुगतान · मालिक की स्वीकृति बाकी';
  }

  @override
  String proofRejected(String reason) {
    return 'स्वीकार नहीं: $reason';
  }

  @override
  String get pickOneBill => 'UPI से भुगतान के लिए एक बिल चुनें';

  @override
  String payByUpiAmount(String amount) {
    return 'UPI से $amount भुगतान करें';
  }

  @override
  String get readingScreenshot => 'आपका स्क्रीनशॉट पढ़ा जा रहा है…';

  @override
  String readOk(String details) {
    return 'स्क्रीनशॉट से पढ़ा: $details. जाँचें और ज़रूरत हो तो सुधारें।';
  }

  @override
  String get readFailed =>
      'स्क्रीनशॉट पढ़ा नहीं जा सका — UTR और राशि खुद लिखें।';

  @override
  String get readNotSuccess =>
      'यह स्क्रीनशॉट भुगतान को असफल या लंबित दिखाता है। तभी भेजें जब पैसे आपके खाते से कट गए हों।';

  @override
  String get accessEnded =>
      'फ्लैट तक आपकी पहुँच समाप्त हो गई है। अगर यह गलती है, तो अपने मालिक से दोबारा आमंत्रण भेजने को कहें।';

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
  String get policeEditResubmit => 'सुधारें और फिर से जमा करें';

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
      'मैं पुष्टि करता/करती हूँ कि दी गई जानकारी सही और पूरी है।';

  @override
  String get policeFilesNeeded =>
      'Upload the tenant\'s photo and the identity document scan.';

  @override
  String get policeConfirmNeeded => 'जमा करने के लिए घोषणा पर निशान लगाएँ।';

  @override
  String get policeSubmit => 'Submit application';

  @override
  String get policeSubmitted => 'Application submitted.';

  @override
  String get back => 'Back';

  @override
  String agr(String k) {
    String _temp0 = intl.Intl.selectLogic(k, {
      'name': 'पूरा नाम (आधार के अनुसार)',
      'mobile': 'आधार से जुड़ा मोबाइल नंबर',
      'email': 'ईमेल',
      'dateOfBirth': 'जन्म तिथि',
      'occupation': 'व्यवसाय',
      'address': 'स्थायी पता',
      'aadhaarLast4': 'आधार: आख़िरी 4 अंक',
      'panLast4': 'पैन: आख़िरी 4 अक्षर',
      'aadhaarKey': 'आधार कार्ड',
      'panKey': 'पैन कार्ड',
      'photoKey': 'पासपोर्ट साइज़ फ़ोटो',
      'addressProofKey': 'स्थायी पते का प्रमाण',
      'ownershipKey': 'मालिकाना हक का प्रमाण',
      'electricityKey': 'बिजली बिल',
      'proofType': 'मालिकाना प्रमाण का प्रकार',
      'SALE_DEED': 'सेल डीड',
      'INDEX_II': 'इंडेक्स II',
      'TAX_RECEIPT': 'प्रॉपर्टी टैक्स रसीद',
      'startDate': 'शुरू होने की तारीख',
      'endDate': 'समाप्ति की तारीख',
      'months': 'अवधि (महीने)',
      'rent': 'मासिक किराया',
      'deposit': 'जमा राशि',
      'purpose': 'उद्देश्य',
      'RESIDENTIAL': 'आवासीय',
      'COMMERCIAL': 'व्यावसायिक',
      'lockInMonths': 'लॉक-इन (महीने)',
      'noticeMonths': 'नोटिस अवधि (महीने)',
      'maintenance': 'मेंटेनेंस',
      'INCLUDED': 'किराए में शामिल',
      'TENANT': 'किराएदार देगा',
      'NONE': 'लागू नहीं',
      'maintenanceAmount': 'मासिक मेंटेनेंस',
      'WAITING_TENANT': 'आपकी जानकारी बाकी',
      'SUBMITTED': 'जमा किया गया',
      'IN_PROCESS': 'प्रक्रिया में',
      'REGISTERED': 'पंजीकृत',
      'REJECTED': 'सुधार चाहिए',
      'CANCELLED': 'रद्द',
      'terms': 'शर्तें',
      'owner': 'मालिक',
      'tenantPart': 'किराएदार',
      'witness1': 'गवाह 1 (मालिक)',
      'witness2': 'गवाह 2 (किराएदार)',
      'property': 'प्रॉपर्टी',
      'flat': 'फ्लैट',
      'area': 'क्षेत्रफल (वर्ग फुट)',
      'required': 'ज़रूरी है',
      'badMobile': '10 अंकों का भारतीय मोबाइल नंबर डालें',
      'badEmail': 'सही ईमेल डालें',
      'badLast4': 'केवल आख़िरी 4 अक्षर डालें',
      'needFile': 'यह दस्तावेज़ अपलोड करें',
      'upload': 'अपलोड करें',
      'replace': 'बदलें',
      'uploaded': 'अपलोड हो गया',
      'fileRule': 'PDF 10 MB तक, या JPG / PNG 5 MB तक',
      'imageRule': 'JPG या PNG, 5 MB तक',
      'idHelp':
          'केवल आख़िरी 4 अक्षर सेव होते हैं। पूरा नंबर आपके अपलोड किए दस्तावेज़ से पढ़ा जाता है।',
      'other': '$k',
    });
    return '$_temp0';
  }

  @override
  String get agreementSubtitle =>
      'मालिक इसे शुरू करता है, आप अपनी जानकारी देते हैं, और टीम इसे पंजीकृत करती है।';

  @override
  String get agreementMainTenantOnly =>
      'केवल इस फ्लैट का मुख्य किराएदार किराया करार भर सकता है।';

  @override
  String get agreementNotStarted =>
      'आपके मालिक ने अभी किराया करार शुरू नहीं किया है। शुरू होने पर आपको सूचना मिलेगी।';

  @override
  String get agreementYourTurn =>
      'नीचे दी गई शर्तें देखें, फिर अपनी जानकारी, एक गवाह और अपने दस्तावेज़ जोड़ें।';

  @override
  String get agreementSubmittedBody =>
      'आपकी जानकारी करार टीम के पास है। स्थिति बदलने पर आपको सूचना मिलेगी।';

  @override
  String get agreementInProcessBody => 'करार टीम आपका करार पंजीकृत कर रही है।';

  @override
  String get agreementRegisteredBody =>
      'आपका किराया करार पंजीकृत हो गया है। आप इसे यहाँ से कभी भी डाउनलोड कर सकते हैं।';

  @override
  String agreementRejectedTenant(String reason) {
    return 'कृपया अपना भाग सुधारें और फिर से जमा करें। कारण: $reason';
  }

  @override
  String agreementRejectedOwner(String reason) {
    return 'मालिक के सुधार का इंतज़ार है। कारण: $reason';
  }

  @override
  String get agreementFill => 'मेरी जानकारी जोड़ें';

  @override
  String get agreementDownload => 'करार डाउनलोड करें';

  @override
  String get agreementSubmit => 'जमा करें';

  @override
  String get agreementSubmitted => 'करार टीम को भेज दिया गया।';

  @override
  String get agreementYourDetails => 'आपकी जानकारी';
}
