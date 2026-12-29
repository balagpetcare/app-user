/// Every word the library screens print, in one place. Bengali is written out in full; the English
/// is the same sentence, not a label translation. Bengali digits wherever a number appears.
library;

import 'models/books_models.dart';

/// Bengali numerals, used for page counts, prices and dates in the Bengali app.
String bnDigits(Object value) {
  const bn = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
  return '$value'.split('').map((c) {
    final i = int.tryParse(c);
    return i == null ? c : bn[i];
  }).join();
}

/// `1234` → "১,২৩৪" in Bengali, "1,234" in English.
String bookNumber(int value, bool bengali) {
  final raw = value.toString();
  final grouped = StringBuffer();
  for (var i = 0; i < raw.length; i++) {
    if (i > 0 && (raw.length - i) % 3 == 0) grouped.write(',');
    grouped.write(raw[i]);
  }
  final text = grouped.toString();
  return bengali ? bnDigits(text) : text;
}

/// A price in taka, digits only; the caller draws the ৳ sign.
String bookPrice(double value, bool bengali) {
  final whole = value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);
  return bengali ? bnDigits(whole) : whole;
}

String bookSize(double? mb, bool bengali) => mb == null
    ? ''
    : '${bengali ? bnDigits(mb.toStringAsFixed(1)) : mb.toStringAsFixed(1)} MB';

String bookDate(DateTime? at, bool bengali) {
  if (at == null) return '';
  const bnMonths = [
    'জানুয়ারি',
    'ফেব্রুয়ারি',
    'মার্চ',
    'এপ্রিল',
    'মে',
    'জুন',
    'জুলাই',
    'আগস্ট',
    'সেপ্টেম্বর',
    'অক্টোবর',
    'নভেম্বর',
    'ডিসেম্বর',
  ];
  const enMonths = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  final local = at.toLocal();
  final month = bengali ? bnMonths[local.month - 1] : enMonths[local.month - 1];
  return '${bengali ? bnDigits(local.day) : local.day} $month ${bengali ? bnDigits(local.year) : local.year}';
}

/// "পাতা ৯৩ / ৩০৪" — the same sentence the design uses in the continue card and my books.
String bookPageOf(int? printed, int? total, bool bengali) {
  if (printed == null || total == null) return '';
  final a = bengali ? bnDigits(printed) : '$printed';
  final b = bengali ? bnDigits(total) : '$total';
  return bengali ? 'পাতা $a / $b' : 'Page $a of $b';
}

const _words = <String, (String, String)>{
  'title': ('বইঘর', 'Book library'),
  'tagNew': ('নতুন', 'New'),
  'home': ('বইঘর', 'Library'),
  'subjects': ('বিষয়', 'Subjects'),
  'myBooks': ('আমার বই', 'My books'),
  'downloads': ('ডাউনলোড', 'Downloads'),
  'searchHint': (
    'বই, লেখক বা বিষয় খুঁজুন',
    'Search books, authors or subjects',
  ),
  'searchEmpty': ('কিছু লিখুন', 'Type to search'),
  'searchNoResult': ('কিছু পাওয়া যায়নি', 'Nothing found'),
  'books': ('বই', 'Books'),
  'authors': ('লেখক', 'Authors'),
  'inside': ('বইয়ের ভেতরে', 'Inside books'),
  'insideFound': ('বইয়ের ভেতরে পাওয়া গেছে', 'Found inside books'),
  'recent': ('আগে খোঁজা', 'Recent searches'),
  'clearRecent': ('মুছুন', 'Clear'),
  'continueReading': ('পড়া চালিয়ে যান', 'Continue reading'),
  'whereStopped': ('যেখানে থেমেছিলেন', 'Where you stopped'),
  'animalBooks': ('কোন প্রাণীর বই?', 'Books by animal'),
  'allSubjects': ('সব বিষয়', 'All subjects'),
  'newArrivals': ('নতুন এসেছে', 'New arrivals'),
  'seeAll': ('সব দেখুন', 'See all'),
  'free': ('ফ্রি', 'Free'),
  'freeBooks': ('ফ্রি বই', 'Free books'),
  'toBuy': ('কিনতে হবে', 'To buy'),
  'all': ('সব', 'All'),
  'filter': ('ফিল্টার', 'Filter'),
  'filterTitle': ('ফিল্টার ও সাজানো', 'Filter and sorting'),
  'sortBy': ('কীভাবে সাজাবেন', 'How to sort'),
  'sortNew': ('নতুন আগে', 'Newest first'),
  'sortRead': ('বেশি পড়া হয়েছে', 'Most read'),
  'sortPrice': ('কম দাম আগে', 'Lowest price'),
  'sortName': ('নামের ক্রমে', 'By name'),
  'offlineReadable': ('অফলাইনে পড়া যায়', 'Readable offline'),
  'seeBooks': ('বই দেখুন', 'See books'),
  'reset': ('মুছুন', 'Reset'),
  'author': ('লেখক', 'Author'),
  'follow': ('অনুসরণ', 'Follow'),
  'following': ('অনুসরণ করছেন', 'Following'),
  'seeDoctor': ('ডাক্তার দেখান', 'See the doctor'),
  'bio': ('পরিচিতি', 'About'),
  'authorBooks': ('লেখকের বই', "Author's books"),
  'sample': ('নমুনা পড়ুন', 'Read a sample'),
  'contents': ('সূচিপত্র', 'Contents'),
  'aboutBook': ('বইটি সম্পর্কে', 'About this book'),
  'readMore': ('পুরোটা পড়ুন', 'Read all'),
  'readLess': ('কম দেখুন', 'Show less'),
  'willLearn': ('যা জানতে পারবেন', 'What you will learn'),
  'allChapters': ('সব অধ্যায়', 'All chapters'),
  'pages': ('পাতা', 'Pages'),
  'chapters': ('অধ্যায়', 'Chapters'),
  'language': ('ভাষা', 'Language'),
  'size': ('সাইজ', 'Size'),
  'reviews': ('পাঠকের মতামত', 'Reader reviews'),
  'writeReview': ('মতামত দিন', 'Write a review'),
  'noReviews': ('এখনো কেউ মতামত দেননি।', 'No reviews yet.'),
  'buyOnceKeep': ('একবার কিনলে সব সময়', 'Buy once, keep it'),
  'buyBook': ('বইটি কিনুন', 'Buy the book'),
  'takeFree': ('বিনামূল্যে নিন', 'Get it free'),
  'takeBook': ('বইটি নিন', 'Get the book'),
  'comingSoon': ('শীঘ্রই আসছে', 'Coming soon'),
  'read': ('পড়ুন', 'Read'),
  'readNow': ('এখনই পড়ুন', 'Read now'),
  'signInToContinue': ('এটি করতে লগইন করুন', 'Sign in to continue'),
  'emergency': ('জরুরি চিকিৎসা', 'Emergency care'),
  'emergencyWhat': ('কী হয়েছে?', 'What happened?'),
  'emergencyTail': (
    'অবস্থা খারাপ হলে বই পড়ে অপেক্ষা করবেন না।',
    "Do not wait with the book if the condition is bad.",
  ),
  'emergencyCall': ('এখনই ডাক্তারের সাথে কথা বলুন', 'Talk to a doctor now'),
  'sampleEnd': ('নমুনা এখানেই শেষ', 'The sample ends here'),
  'sampleEndBody': (
    'পুরো বইটি পড়তে বইটি নিন।',
    'Take the book to read all of it.',
  ),
  'sampleEndKeep': ('একবার কিনলে সব সময় আপনার', 'Buy once, it stays yours'),
  'sampleEndOffline': (
    'ডাউনলোড করে ইন্টারনেট ছাড়াই পড়ুন',
    'Download it and read without internet',
  ),
  'sampleEndPhone': (
    'ফোন বদলালেও বই থাকবে',
    'The book stays when you change the phone',
  ),
  'tocChapter': ('অধ্যায়', 'Chapter'),
  'noContents': ('এই বইয়ে সূচি দেওয়া নেই', 'No contents listed yet'),
  'previousPage': ('আগের পাতা', 'Previous page'),
  'pageWord': ('পাতা', 'Page'),
  'pdfPage': ('পিডিএফ পাতা', 'PDF page'),
  'locked': ('বাকি বইটি নিলে খুলবে', 'Unlocks with the book'),
  'reading': ('পড়ছি', 'Reading'),
  'allBooksTab': ('সব বই', 'All books'),
  'favourite': ('পছন্দ', 'Favourites'),
  'onPhone': ('ফোনে আছে', 'On the phone'),
  'halfRead': ('অর্ধেক পড়া হয়েছে', 'Half read'),
  'started': ('শুরু করেছেন', 'Started'),
  'download': ('নামান', 'Download'),
  'downloading': ('নামছে', 'Downloading'),
  'downloadDone': ('নেমে গেছে', 'Downloaded'),
  'downloadPaused': ('থেমে আছে', 'Paused'),
  'downloadFailed': ('নামানো গেল না', 'Download failed'),
  'downloadAll': ('নামান', 'Download'),
  'pause': ('থামান', 'Pause'),
  'saveOffline': ('ফোনে নামান', 'Save on phone'),
  'downloadingPercent': ('নামছে', 'Downloading'),
  'tapToPause': ('থামাতে ছুঁয়ে দিন', 'Tap to pause'),
  'tapToResume': ('চালু করতে ছুঁয়ে দিন', 'Tap to resume'),
  'tapToRetry': ('আবার চেষ্টা করতে ছুঁয়ে দিন', 'Tap to try again'),
  'savedOnPhone': (
    'ফোনে সংরক্ষিত — ইন্টারনেট ছাড়াই পড়া যায়',
    'Saved on the phone — reads without internet',
  ),
  'removeFromPhone': ('ফোন থেকে মুছুন', 'Remove from phone'),
  'removeAsk': (
    'ফোন থেকে বইটি মুছবেন? আপনার বই আপনার কাছেই থাকবে, চাইলে আবার নামাতে পারবেন।',
    'Remove the book from this phone? It stays in your books and you can download it again.',
  ),
  'viewAllChapters': ('সব অধ্যায় দেখুন', 'See all chapters'),
  'chapterNo': ('অধ্যায়', 'Chapter'),
  'langBn': ('বাংলা', 'Bengali'),
  'langEn': ('ইংরেজি', 'English'),
  'downloadSignIn': ('নামাতে আগে সাইন ইন করুন', 'Sign in to download'),
  'resume': ('চালু করুন', 'Resume'),
  'cancel': ('বাতিল', 'Cancel'),
  'delete': ('মুছুন', 'Delete'),
  'spaceOnPhone': ('ফোনের জায়গা', 'Space on the phone'),
  'spaceUsed': ('ব্যবহার হয়েছে', 'used'),
  'wifiOnly': ('শুধু ওয়াইফাই দিয়ে নামবে', 'Download on Wi-Fi only'),
  'wifiOnlyBody': ('মোবাইল ডেটা বাঁচবে', 'Saves mobile data'),
  'offlineTitle': ('ইন্টারনেট নেই', 'No internet'),
  'offlineBody': (
    'নামানো বইগুলো এখনো পড়তে পারবেন।',
    'The books you downloaded still open.',
  ),
  'offlineCanRead': ('এখন যা পড়া যাবে', 'What you can read now'),
  'tryAgain': ('আবার চেষ্টা করুন', 'Try again'),
  'emptyMine': ('এখনো কোনো বই নেননি', "You have not taken a book yet."),
  'emptyMineBody': (
    'ফ্রি বই দিয়ে শুরু করতে পারেন।',
    'Start with a free book.',
  ),
  'seeFreeBooks': ('ফ্রি বই দেখুন', 'See free books'),
  'emptySubject': ('এই বিষয়ে এখনো বই নেই', 'No books in this subject yet'),
  'emptySubjectBody': (
    'অন্য বিষয় দেখুন বা পরে আবার আসুন।',
    'Look at another subject or come back later.',
  ),
  'loadError': ('বইটি খোলা গেল না', 'The book did not open'),
  'loadErrorBody': (
    'ইন্টারনেট দেখে আবার চেষ্টা করুন। আপনার কেনা বই ও নোট ঠিক আছে।',
    'Check the internet and try again. Your books and notes are safe.',
  ),
  'readerToc': ('সূচি', 'Contents'),
  'easyReading': ('সহজ পড়া', 'Easy reading'),
  'night': ('রাত', 'Night'),
  'day': ('দিন', 'Day'),
  'note': ('নোট', 'Notes'),
  'bookmark': ('বুকমার্ক', 'Bookmarks'),
  'noteTab': ('নোট', 'Notes'),
  'textSize': ('লেখার আকার', 'Text size'),
  'white': ('সাদা', 'White'),
  'sepia': ('হালকা', 'Warm'),
  'dark': ('রাত', 'Dark'),
  'plainFont': ('সোজা অক্ষর', 'Plain letters'),
  'bookFont': ('বইয়ের অক্ষর', 'Book letters'),
  'goToPage': ('পাতা নম্বর লিখে যান', 'Go to a page'),
  'go': ('যান', 'Go'),
  'noteColour': ('দাগের রং', 'Highlight colour'),
  'yellow': ('হলুদ', 'Yellow'),
  'green': ('সবুজ', 'Green'),
  'blue': ('নীল', 'Blue'),
  'pink': ('গোলাপি', 'Pink'),
  'noteKeep': ('রেখে দিন', 'Save'),
  'noteDelete': ('মুছুন', 'Delete'),
  'noteHint': ('নোট লিখুন', 'Write a note'),
  'searchInBook': ('বইয়ের ভেতরে খোঁজা', 'Search in the book'),
  'searchInBookHint': ('শব্দ লিখুন', 'Type a word'),
  'foundInToc': ('সূচিতে জায়গায় পাওয়া গেছে', 'places found in the contents'),
  'tocOnly': (
    'এই বইয়ের লেখা এখনো অনুমোদিত নয়, তাই শুধু সূচিতে খোঁজা হয়েছে।',
    'This book has no approved text yet, so only the contents were searched.',
  ),
  'checkout': ('বই কেনা', 'Buy the book'),
  'ebookPages': ('ই-বুক', 'E-book'),
  'howToPay': ('কীভাবে টাকা দেবেন?', 'How will you pay?'),
  'payOnline': ('অনলাইনে টাকা দিন', 'Pay online'),
  'payOnlineBody': ('বিকাশ, নগদ বা কার্ড (EPS)', 'bKash, Nagad or card (EPS)'),
  'payWallet': ('ওয়ালেট থেকে', 'From the wallet'),
  'walletBalance': ('ব্যালেন্স', 'Balance'),
  'bookPrice': ('বইয়ের দাম', 'Book price'),
  'discount': ('ছাড়', 'Discount'),
  'total': ('মোট', 'Total'),
  'payAfterOpen': (
    'টাকা দেওয়ার পর বইটি সঙ্গে সঙ্গে খুলে যাবে।',
    'The book opens right after you pay.',
  ),
  'payAmount': ('দিন', 'Pay'),
  'paidTitle': ('বইটি এখন আপনার', 'The book is yours now'),
  'paidBody': (
    '“আমার বই”-তে সব সময় পাবেন।',
    'You will always find it in “My books”.',
  ),
  'paidDownload': ('ডাউনলোড করুন', 'Download'),
  'paidSeeMine': ('আমার বই দেখুন', 'See my books'),
  'otherPhoneFurther': ('আরেকটি ফোন এগিয়ে ছিল', 'Another phone was further'),
  'useOtherPlace': ('ওই জায়গা থেকে পড়বেন?', 'Read from that place?'),
  'stayHere': ('এখানেই থাকুন', 'Stay here'),
  'goToOther': ('ওই জায়গায় যান', 'Go there'),
  'sampleBadge': ('নমুনা', 'Sample'),
  'emergencyFrom': ('থেকে', 'from'),
  'pleaseWait': ('একটু অপেক্ষা করুন', 'Please wait'),
  'copied': ('কপি হয়েছে', 'Copied'),
  'newVersion': ('নতুন সংস্করণ আছে', 'A new version is available'),
  'newVersionBody': (
    'পুরোটা নামার পর পুরোনোটা মুছে যাবে।',
    'The old one is removed when the new one is complete.',
  ),
  'update': ('নতুন সংস্করণ নামান', 'Download the new version'),
  'blockedScreenshot': (
    'এই বইয়ের পাতা স্ক্রিনশট নেওয়া যায় না।',
    'Pages of this book cannot be screenshot.',
  ),
  'myNotes': ('আমার নোট', 'My notes'),
  'noNotes': ('এখনো কোনো নোট নেই', 'No notes yet'),
  'noBookmarks': ('এখনো কোনো বুকমার্ক নেই', 'No bookmarks yet'),
  'addBookmark': ('এই পাতায় বুকমার্ক', 'Bookmark this page'),
  'removeBookmark': ('বুকমার্ক সরান', 'Remove bookmark'),
  'pageChanged': ('পাতা বদলে থাকতে পারে', 'The page may have changed'),
  'signInNeeded': ('আগে লগইন করুন', 'Sign in first'),
  'notOwned': (
    'বইটি আপনার অ্যাকাউন্টে নেই।',
    'This book is not in your account.',
  ),
};

/// Digits written in the reader's own numerals: "অধ্যায় 1" → "অধ্যায় ১" in the Bengali app.
String bookDigits(String text, bool bengali) => bengali ? bnDigits(text) : text;

/// The language code the server stores ("bn", "en") as a word.
String bookLanguage(String code, bool bengali) => switch (code.toLowerCase()) {
  'bn' || 'bn-bd' => bookWord('langBn', bengali),
  'en' || 'en-us' || 'en-gb' => bookWord('langEn', bengali),
  _ => code,
};

String bookWord(String key, bool bengali) {
  final pair = _words[key];
  if (pair == null) return key;
  return bengali ? pair.$1 : pair.$2;
}

/// Q9: the four note colours of S19, by name.
const noteColours = <String>['yellow', 'green', 'blue', 'pink'];

/// The subject kind the server sends (`ANIMAL`, `TOPIC`), as the two headings of S03.
String bookSubjectKind(String kind, bool bengali) => switch (kind) {
  'ANIMAL' => bengali ? 'প্রাণী অনুযায়ী' : 'By animal',
  'TOPIC' => bengali ? 'কাজ অনুযায়ী' : 'By purpose',
  _ => bengali ? 'অন্যান্য' : 'Other',
};

/// The sort words the filter sheet shows, mapped onto the server's own sort keys.
const booksSortOrder = <(String, String)>[
  ('new', 'sortNew'),
  ('read', 'sortRead'),
  ('price', 'sortPrice'),
  ('name', 'sortName'),
];

/// A reading position's share of the book, 0–1.
double bookPercent(ReadingProgress? progress, int? pageCount) {
  if (progress?.percent != null) return progress!.percent! / 100;
  final page = progress?.pdfPage;
  if (page == null || pageCount == null || pageCount <= 0) return 0;
  return (page / pageCount).clamp(0, 1).toDouble();
}
