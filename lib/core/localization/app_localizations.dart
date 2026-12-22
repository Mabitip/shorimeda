import 'package:flutter/material.dart';

enum AppLanguage {
  amharic('am', 'አማርኛ'),
  english('en', 'English'),
  afaanOromoo('om', 'Afaan Oromo'),
  tigrinya('ti', 'ትግርኛ');

  const AppLanguage(this.code, this.label);
  final String code;
  final String label;

  static AppLanguage fromCode(String? code) {
    return AppLanguage.values.firstWhere(
      (lang) => lang.code == code,
      orElse: () => AppLanguage.english,
    );
  }
}

/// Multi-language strings for English, Amharic, Afaan Oromo, and Tigrinya.
class AppStrings {
  const AppStrings(this.language);
  final AppLanguage language;

  static AppStrings of(BuildContext context, AppLanguage lang) => AppStrings(lang);

  String _pick({
    required String en,
    required String am,
    required String om,
    required String ti,
  }) {
    switch (language) {
      case AppLanguage.amharic:
        return am;
      case AppLanguage.afaanOromoo:
        return om;
      case AppLanguage.tigrinya:
        return ti;
      case AppLanguage.english:
        return en;
    }
  }

  String get appSubtitle => _pick(
        en: 'Ethiopian Cultural Marketplace',
        am: 'የኢትዮጵያ የባህል ገበያ',
        om: 'Gabaa Aadaa Itoophiyaa',
        ti: 'ናይ ኢትዮጵያ ባህላዊ ዕዳጋ',
      );

  String get splashTagline =>
      'Rent & Shop Authentic Heritage • የባህል አልባሳትና ቁሶች መገበያያ';

  String get navHome => _pick(en: 'Home', am: 'መነሻ', om: 'Mana', ti: 'መበገሲ');
  String get navDiscover => _pick(en: 'Categories', am: 'ምድቦች', om: 'Kutaalee', ti: 'ምድባት');
  String get navSell => _pick(en: 'Sell', am: 'ሽጥ', om: 'Gurguri', ti: 'ሽይጥ');
  String get navSaved => _pick(en: 'Wishlist', am: 'ምኞት', om: 'Fedhii', ti: 'ምኞት');
  String get navAccount => _pick(en: 'Profile', am: 'መገለጫ', om: 'Eenyummaa', ti: 'መገለጺ');

  String get searchHint => _pick(
        en: 'Search authentic attire, artisans, cultural items...',
        am: 'የሀበሻ ልብሶችን፣ ጌጣጌጦችን እና የእጅ ስራዎችን ይፈልጉ...',
        om: 'Uffata aadaa, faaya fi hojii harkaa barbaadi...',
        ti: 'ናይ ሓበሻ ክዳን፣ ጌጣጌጥን ኢደ ጥበብን ድለይ...',
      );

  String get freePostsRemaining => _pick(
        en: 'Free posts remaining today',
        am: 'ዛሬ የቀሩ ነጻ ልጥፎች',
        om: 'Maxxansa bilisaa har’aa hafe',
        ti: 'ሎሚ ዝተረፉ ነጻ ምልክታታት',
      );

  String get additionalPostsNotice => _pick(
        en: 'Additional posts require wallet balance.',
        am: 'ተጨማሪ ልጥፎች የኪስ ቦርሳ ቀሪ ሂሳብ ይፈልጋሉ።',
        om: 'Maxxansi dabalataa maallaqa boorsaa barbaada.',
        ti: 'ተወሰኽቲ ምልክታታት ናይ ቦርሳ ቀሪ ሒሳብ የድልዮም።',
      );

  String get insufficientWalletMessage => _pick(
        en: 'Your wallet balance is insufficient. Please top up your wallet to continue.',
        am: 'የኪስ ቦርሳዎ ቀሪ ሂሳብ በቂ አይደለም። ለመቀጠል እባክዎ ሂሳብ ይሙሉ።',
        om: 'Maallaqni boorsaa keessanii gahaa miti. Itti fufuuf maaloo guuttadhaa.',
        ti: 'ናይ ቦርሳኹም ቀሪ ሒሳብ እኹል ኣይኮነን። ንምቕጻል በጃኹም ሒሳብ ምልኡ።',
      );

  String get offlineBanner => _pick(
        en: 'Offline mode • Showing cached data where available',
        am: 'ከኢንተርኔት ውጪ • የተቀመጠ መረጃ እየታየ ነው',
        om: 'Toora ala • Odeeffannoo kuufame agarsiisaa jira',
        ti: 'ካብ ኢንተርኔት ወጻኢ • ዝተዓቀበ ሓበሬታ ይርአ ኣሎ',
      );

  String get featuredCreators => _pick(
        en: 'Featured Creators & Boutiques',
        am: 'ተመራጭ ፈጣሪዎች እና ሱቆች',
        om: 'Uumamtootaa fi Suuqiiwwan Filatamoo',
        ti: 'ዝተመርጹ ሰራሕትን ድኳናትን',
      );

  String get shopByOccasion => _pick(
        en: 'Shop by Occasion',
        am: 'በበዓላት እና አጋጣሚዎች ይግዙ',
        om: 'Ayyaanaa fi Haalaan Biti',
        ti: 'ብበዓላትን ኣጋጣሚታትን ግዛእ',
      );

  String get curatedDiscoveries => _pick(
        en: 'Curated Discoveries',
        am: 'የተመረጡ የባህል ምርቶች',
        om: 'Oomishaalee Aadaa Filatamoo',
        ti: 'ዝተመርጹ ባህላዊ ፍርያት',
      );

  String get walletAndPayouts => _pick(
        en: 'Wallet & Payouts (ETB)',
        am: 'የኪስ ቦርሳ እና ክፍያ (ብር)',
        om: 'Boorsaa fi Kaffaltii (ETB)',
        ti: 'ቦርሳን ክፍሊትን (ETB)',
      );

  String get editProfile => _pick(
        en: 'Edit Profile',
        am: 'መገለጫ ያስተካክሉ',
        om: 'Eenyummaa Gulaali',
        ti: 'መገለጺ ኣስተኻኽል',
      );

  String get postNewItem => _pick(
        en: 'Post New Item',
        am: 'አዲስ ምርት ይለጥፉ',
        om: 'Meeshaa Haaraa Maxxansi',
        ti: 'ሓድሽ ፍርያት ለጥፍ',
      );

  // Auth & Welcome
  String get createAccount => _pick(
        en: 'Create Account',
        am: 'መለያ ይፍጠሩ',
        om: 'Herrega Uumi',
        ti: 'ኣካውንት ፍጠር',
      );
  String get login => _pick(
        en: 'Login',
        am: 'ይግቡ',
        om: 'Seeni',
        ti: 'እቶ',
      );
  String get browseAsGuest => _pick(
        en: 'Browse as Guest',
        am: 'እንደ እንግዳ ይጎብኙ',
        om: 'Keessummaa Ta’uun Daawwadhu',
        ti: 'ከም ጋሻ ርአ',
      );
  String get forgotPassword => _pick(
        en: 'Forgot Password?',
        am: 'የይለፍ ቃል ረሱ?',
        om: 'Jecha Darbii Irraanfattee?',
        ti: 'መሕለፊ ቃል ረሲዕካ?',
      );
  String get rememberMe => _pick(
        en: 'Remember me',
        am: 'አስታውሰኝ',
        om: 'Na Yaadadhu',
        ti: 'ዘክረኒ',
      );

  // Profile Dashboard Sections
  String get myShopping => _pick(
        en: 'My Shopping',
        am: 'የእኔ ግብይት',
        om: 'Bittaa Koo',
        ti: 'ናተይ ዕዳጋ',
      );
  String get mySelling => _pick(
        en: 'My Selling',
        am: 'የእኔ ሽያጭ',
        om: 'Gurgurtaa Koo',
        ti: 'ናተይ መሸጣ',
      );
  String get myWallet => _pick(
        en: 'My Wallet',
        am: 'የእኔ ኪስ ቦርሳ',
        om: 'Boorsaa Koo',
        ti: 'ናተይ ቦርሳ',
      );
  String get accountSection => _pick(
        en: 'Account',
        am: 'መለያ እና ቅንብሮች',
        om: 'Herrega',
        ti: 'ኣካውንት',
      );
  String get accountActions => _pick(
        en: 'Account Actions',
        am: 'የመለያ እርምጃዎች',
        om: 'Tarkaanfiiwwan Herregaa',
        ti: 'ስጉምትታት ኣካውንት',
      );

  String get myOrders => _pick(
        en: 'My Orders',
        am: 'ትዕዛዞቼ',
        om: 'Ajajawwan Koo',
        ti: 'ትእዛዛተይ',
      );
  String get orderTracking => _pick(
        en: 'Order Tracking',
        am: 'የትዕዛዝ ክትትል',
        om: 'Hordoffii Ajajaa',
        ti: 'ምክትታል ትእዛዝ',
      );
  String get wishlist => _pick(
        en: 'Wishlist',
        am: 'የምኞት ዝርዝር',
        om: 'Tarree Fedhii',
        ti: 'ዝርዝር ምኞት',
      );
  String get recentlyViewed => _pick(
        en: 'Recently Viewed',
        am: 'በቅርቡ የታዩ',
        om: 'Dhiyootti Kan Ilaalaman',
        ti: 'ኣብ ቀረባ ዝተራእዩ',
      );
  String get savedProducts => _pick(
        en: 'Saved Products',
        am: 'የተቀመጡ ምርቶች',
        om: 'Oomishaalee Kuufaman',
        ti: 'ዝተዓቀቡ ፍርያት',
      );
  String get myProducts => _pick(
        en: 'My Products',
        am: 'ምርቶቼ',
        om: 'Oomishaalee Koo',
        ti: 'ፍርያተይ',
      );
  String get walletBalance => _pick(
        en: 'Wallet Balance',
        am: 'የቦርሳ ቀሪ ሂሳብ',
        om: 'Haftee Boorsaa',
        ti: 'ቀሪ ሒሳብ ቦርሳ',
      );
  String get topUpWallet => _pick(
        en: 'Top Up Wallet',
        am: 'ቦርሳ ይሙሉ',
        om: 'Boorsaa Guuti',
        ti: 'ቦርሳ ምላእ',
      );
  String get transactionHistory => _pick(
        en: 'Transaction History',
        am: 'የግብይት ታሪክ',
        om: 'Seenaa Daldalaa',
        ti: 'ታሪኽ ግብይት',
      );
  String get changePassword => _pick(
        en: 'Change Password',
        am: 'የይለፍ ቃል ቀይር',
        om: 'Jecha Darbii Jijjiiri',
        ti: 'መሕለፊ ቃል ቀይር',
      );
  String get settings => _pick(
        en: 'Settings',
        am: 'ቅንብሮች',
        om: 'Qindaa’inoota',
        ti: 'ቅንብራት',
      );
  String get notifications => _pick(
        en: 'Notifications',
        am: 'ማሳወቂያዎች',
        om: 'Beeksisawwan',
        ti: 'መፍለጢታት',
      );
  String get helpAndSupport => _pick(
        en: 'Help & Support',
        am: 'እርዳታ እና ድጋፍ',
        om: 'Gargaarsa fi Deeggarsa',
        ti: 'ሓገዝን ደገፍን',
      );
  String get aboutShiromeda => _pick(
        en: 'About Shiromeda',
        am: 'ስለ ሽሮሜዳ',
        om: 'Waa’ee Shiroomedaa',
        ti: 'ብዛዕባ ሽሮሜዳ',
      );
  String get termsAndConditions => _pick(
        en: 'Terms & Conditions',
        am: 'ደንቦች እና ሁኔታዎች',
        om: 'Haalawwanii fi Dambiiwwan',
        ti: 'ውዕላትን ቅድመ ኩነታትን',
      );
  String get privacyPolicy => _pick(
        en: 'Privacy Policy',
        am: 'የግላዊነት ፖሊሲ',
        om: 'Imaammata Mateenyaa',
        ti: 'ፖሊሲ ብሕትውና',
      );
  String get logout => _pick(
        en: 'Logout',
        am: 'ውጣ',
        om: 'Ba’i',
        ti: 'ውጻእ',
      );
  String get deleteAccount => _pick(
        en: 'Delete Account',
        am: 'መለያ ሰርዝ',
        om: 'Herrega Haqi',
        ti: 'ኣካውንት ደምስስ',
      );
  String get languageTitle => _pick(
        en: 'Language',
        am: 'ቋንቋ',
        om: 'Afaan',
        ti: 'ቋንቋ',
      );
  String get themeTitle => _pick(
        en: 'Appearance',
        am: 'ገጽታ',
        om: 'Mul’ata',
        ti: 'ትርኢት',
      );
}
