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
      'Anyone can set up an organization on the owner website (FREE plan). An invite starts them on the plan you choose.';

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
    return 'Hello $name, you are invited to FlatDesk to manage your flats. Open $url and sign in with $contact (Google or mobile OTP), then finish the set-up.';
  }

  @override
  String get all => 'All';

  @override
  String get allApplications => 'All applications';

  @override
  String get approvePolice => 'Approve';

  @override
  String get approveUpload => 'Approve & upload certificate';

  @override
  String get certificate => 'Certificate';

  @override
  String get cityTown => 'Village / town / city';

  @override
  String get colony => 'Colony / locality / area';

  @override
  String get country => 'Country';

  @override
  String get dateOfBirth => 'Date of birth';

  @override
  String get dateOfLeaving => 'Date of leaving';

  @override
  String get dateOfOccupancy => 'Date of occupancy';

  @override
  String get district => 'District';

  @override
  String get familyMembers => 'Family members';

  @override
  String get firstName => 'First name';

  @override
  String get flat => 'Flat';

  @override
  String get fullNumberOnScan => '(full number: see the ID scan)';

  @override
  String get gender => 'Gender';

  @override
  String get houseNo => 'House no.';

  @override
  String get idDocument => 'Identity document';

  @override
  String get idScan => 'ID scan';

  @override
  String get lastName => 'Last name';

  @override
  String get middleName => 'Middle name';

  @override
  String get navPolice => 'Police verification';

  @override
  String get noPolice => 'No applications here.';

  @override
  String get none => 'None';

  @override
  String get occupation => 'Occupation';

  @override
  String get ownerInformation => 'Owner information';

  @override
  String get permanentAddress => 'Permanent address';

  @override
  String get personalInformation => 'Tenant: personal information';

  @override
  String get pincode => 'Pincode';

  @override
  String get policeOpsSubtitle =>
      'Submit each application on the state police portal, then approve it with the certificate or reject it with a reason.';

  @override
  String get policeStation => 'Police station';

  @override
  String get presentAddress => 'Present address (rented flat)';

  @override
  String get previousAddress => 'Previous address';

  @override
  String get purpose => 'Purpose of tenancy';

  @override
  String get rejectPolice => 'Reject';

  @override
  String get rejectPoliceBody =>
      'The tenant sees this reason and can fix the application and submit it again.';

  @override
  String get relationType => 'Relative';

  @override
  String get rentedPremises => 'Rented premises';

  @override
  String get stateName => 'State';

  @override
  String get streetName => 'Street name';

  @override
  String get submitted => 'Submitted';

  @override
  String get tehsil => 'Tehsil / block / mandal';

  @override
  String get tenantPhoto => 'Photo';

  @override
  String approvePoliceBody(String file) {
    return 'Upload \"$file\" as the police verification certificate and mark the application verified? The tenant and the owner can then download it.';
  }

  @override
  String policeStatus(String s) {
    String _temp0 = intl.Intl.selectLogic(s, {
      'SUBMITTED': 'Submitted',
      'APPROVED': 'Verified',
      'REJECTED': 'Rejected',
      'other': '$s',
    });
    return '$_temp0';
  }

  @override
  String relation(String r) {
    String _temp0 = intl.Intl.selectLogic(r, {
      'S_O': 'S/o',
      'D_O': 'D/o',
      'W_O': 'W/o',
      'C_O': 'C/o',
      'other': '$r',
    });
    return '$_temp0';
  }

  @override
  String submittedOn(String date) {
    return 'submitted $date';
  }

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
      'REJECTED': 'Rejected',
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
  String get navAgreements => 'Rent agreements';

  @override
  String get agreementsOpsSubtitle =>
      'Register each agreement on the state portal, then upload the registered copy or reject it and say who must fix it.';

  @override
  String get noAgreements => 'No rent agreements here.';

  @override
  String get allAgreements => 'All rent agreements';

  @override
  String get markInProcess => 'Mark in process';

  @override
  String get registerAgreement => 'Register & upload agreement';

  @override
  String registerAgreementBody(String file) {
    return 'Upload \"$file\" as the registered agreement? The owner and the tenant can then download it.';
  }

  @override
  String get rejectAgreement => 'Reject';

  @override
  String get rejectAgreementBody =>
      'The owner and the tenant see this reason. The person you pick can fix their part and submit again.';

  @override
  String get whoFixes => 'Who must fix it?';

  @override
  String get fixOwner => 'Owner';

  @override
  String get fixTenant => 'Tenant';

  @override
  String waitingForFix(String who) {
    return 'Waiting for: $who';
  }

  @override
  String get registeredAgreement => 'Registered agreement';

  @override
  String get ownerLogin => 'Owner login';

  @override
  String get tenantContact => 'Tenant contact';
}
