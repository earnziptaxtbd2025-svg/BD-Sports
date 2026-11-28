import '../auth/division.dart';
import '../l10n/app_language.dart';

/// One of the 64 districts of Bangladesh.
class District {
  const District(this.code, this.division, this.en, this.bn);

  /// Short lower-case code, saved in the database (for example `cumilla`).
  final String code;
  final Division division;
  final String en;
  final String bn;

  String labelFor(AppLanguage language) =>
      language == AppLanguage.bangla ? bn : en;

  @override
  bool operator ==(Object other) => other is District && other.code == code;

  @override
  int get hashCode => code.hashCode;
}

/// The built-in list of districts. Upazilas and unions are too many to write by hand,
/// so the person types them.
class Districts {
  const Districts._();

  static const List<District> all = <District>[
    // ---- Dhaka (13) ----
    District('dhaka', Division.dhaka, 'Dhaka', 'ঢাকা'),
    District('faridpur', Division.dhaka, 'Faridpur', 'ফরিদপুর'),
    District('gazipur', Division.dhaka, 'Gazipur', 'গাজীপুর'),
    District('gopalganj', Division.dhaka, 'Gopalganj', 'গোপালগঞ্জ'),
    District('kishoreganj', Division.dhaka, 'Kishoreganj', 'কিশোরগঞ্জ'),
    District('madaripur', Division.dhaka, 'Madaripur', 'মাদারীপুর'),
    District('manikganj', Division.dhaka, 'Manikganj', 'মানিকগঞ্জ'),
    District('munshiganj', Division.dhaka, 'Munshiganj', 'মুন্সিগঞ্জ'),
    District('narayanganj', Division.dhaka, 'Narayanganj', 'নারায়ণগঞ্জ'),
    District('narsingdi', Division.dhaka, 'Narsingdi', 'নরসিংদী'),
    District('rajbari', Division.dhaka, 'Rajbari', 'রাজবাড়ী'),
    District('shariatpur', Division.dhaka, 'Shariatpur', 'শরীয়তপুর'),
    District('tangail', Division.dhaka, 'Tangail', 'টাঙ্গাইল'),
    // ---- Chattogram (11) ----
    District('bandarban', Division.chattogram, 'Bandarban', 'বান্দরবান'),
    District('brahmanbaria', Division.chattogram, 'Brahmanbaria', 'ব্রাহ্মণবাড়িয়া'),
    District('chandpur', Division.chattogram, 'Chandpur', 'চাঁদপুর'),
    District('chattogram', Division.chattogram, 'Chattogram', 'চট্টগ্রাম'),
    District('cumilla', Division.chattogram, 'Cumilla', 'কুমিল্লা'),
    District('coxs_bazar', Division.chattogram, "Cox's Bazar", 'কক্সবাজার'),
    District('feni', Division.chattogram, 'Feni', 'ফেনী'),
    District('khagrachhari', Division.chattogram, 'Khagrachhari', 'খাগড়াছড়ি'),
    District('lakshmipur', Division.chattogram, 'Lakshmipur', 'লক্ষ্মীপুর'),
    District('noakhali', Division.chattogram, 'Noakhali', 'নোয়াখালী'),
    District('rangamati', Division.chattogram, 'Rangamati', 'রাঙ্গামাটি'),
    // ---- Rajshahi (8) ----
    District('bogura', Division.rajshahi, 'Bogura', 'বগুড়া'),
    District('chapainawabganj', Division.rajshahi, 'Chapainawabganj', 'চাঁপাইনবাবগঞ্জ'),
    District('joypurhat', Division.rajshahi, 'Joypurhat', 'জয়পুরহাট'),
    District('naogaon', Division.rajshahi, 'Naogaon', 'নওগাঁ'),
    District('natore', Division.rajshahi, 'Natore', 'নাটোর'),
    District('pabna', Division.rajshahi, 'Pabna', 'পাবনা'),
    District('rajshahi', Division.rajshahi, 'Rajshahi', 'রাজশাহী'),
    District('sirajganj', Division.rajshahi, 'Sirajganj', 'সিরাজগঞ্জ'),
    // ---- Khulna (10) ----
    District('bagerhat', Division.khulna, 'Bagerhat', 'বাগেরহাট'),
    District('chuadanga', Division.khulna, 'Chuadanga', 'চুয়াডাঙ্গা'),
    District('jashore', Division.khulna, 'Jashore', 'যশোর'),
    District('jhenaidah', Division.khulna, 'Jhenaidah', 'ঝিনাইদহ'),
    District('khulna', Division.khulna, 'Khulna', 'খুলনা'),
    District('kushtia', Division.khulna, 'Kushtia', 'কুষ্টিয়া'),
    District('magura', Division.khulna, 'Magura', 'মাগুরা'),
    District('meherpur', Division.khulna, 'Meherpur', 'মেহেরপুর'),
    District('narail', Division.khulna, 'Narail', 'নড়াইল'),
    District('satkhira', Division.khulna, 'Satkhira', 'সাতক্ষীরা'),
    // ---- Barishal (6) ----
    District('barguna', Division.barishal, 'Barguna', 'বরগুনা'),
    District('barishal', Division.barishal, 'Barishal', 'বরিশাল'),
    District('bhola', Division.barishal, 'Bhola', 'ভোলা'),
    District('jhalokati', Division.barishal, 'Jhalokati', 'ঝালকাঠি'),
    District('patuakhali', Division.barishal, 'Patuakhali', 'পটুয়াখালী'),
    District('pirojpur', Division.barishal, 'Pirojpur', 'পিরোজপুর'),
    // ---- Sylhet (4) ----
    District('habiganj', Division.sylhet, 'Habiganj', 'হবিগঞ্জ'),
    District('moulvibazar', Division.sylhet, 'Moulvibazar', 'মৌলভীবাজার'),
    District('sunamganj', Division.sylhet, 'Sunamganj', 'সুনামগঞ্জ'),
    District('sylhet', Division.sylhet, 'Sylhet', 'সিলেট'),
    // ---- Rangpur (8) ----
    District('dinajpur', Division.rangpur, 'Dinajpur', 'দিনাজপুর'),
    District('gaibandha', Division.rangpur, 'Gaibandha', 'গাইবান্ধা'),
    District('kurigram', Division.rangpur, 'Kurigram', 'কুড়িগ্রাম'),
    District('lalmonirhat', Division.rangpur, 'Lalmonirhat', 'লালমনিরহাট'),
    District('nilphamari', Division.rangpur, 'Nilphamari', 'নীলফামারী'),
    District('panchagarh', Division.rangpur, 'Panchagarh', 'পঞ্চগড়'),
    District('rangpur', Division.rangpur, 'Rangpur', 'রংপুর'),
    District('thakurgaon', Division.rangpur, 'Thakurgaon', 'ঠাকুরগাঁও'),
    // ---- Mymensingh (4) ----
    District('jamalpur', Division.mymensingh, 'Jamalpur', 'জামালপুর'),
    District('mymensingh', Division.mymensingh, 'Mymensingh', 'ময়মনসিংহ'),
    District('netrokona', Division.mymensingh, 'Netrokona', 'নেত্রকোনা'),
    District('sherpur', Division.mymensingh, 'Sherpur', 'শেরপুর'),
  ];

  /// The districts of one division.
  static List<District> of(Division division) =>
      all.where((district) => district.division == division).toList();

  /// The district with this code, or null.
  static District? byCode(String? code) {
    if (code == null) {
      return null;
    }
    for (final district in all) {
      if (district.code == code) {
        return district;
      }
    }
    return null;
  }
}
