import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

final language = ValueNotifier(const Locale('en'));
final db = FirebaseFirestore.instance;
User get me => FirebaseAuth.instance.currentUser!;
DocumentReference<Map<String, dynamic>> get personal =>
    db.collection('users').doc(me.uid);
String tr(BuildContext c, String key) {
  final lang = Localizations.localeOf(c).languageCode;
  final words = translations[key];
  return words == null || lang == 'en' ? key : words[lang == 'ur' ? 0 : 1];
}

const translations = <String, List<String>>{
  'Close friends': ['قریبی دوست', 'करीबी दोस्त'],
  'Only me': ['صرف میں', 'केवल मैं'],
  'Expires': ['اختتام', 'समाप्ति'],
  'New message': ['نیا پیغام', 'नया संदेश'],
  'At event time': ['مقررہ وقت پر', 'कार्यक्रम के समय'],
  '1 hour before': ['ایک گھنٹہ پہلے', 'एक घंटे पहले'],
  '2 hours before': ['دو گھنٹے پہلے', 'दो घंटे पहले'],
  'Custom': ['اپنی مرضی سے', 'अपना समय'],
  'Remind me': ['مجھے یاد دلائیں', 'मुझे याद दिलाएँ'],
  'Edit': ['ترمیم', 'संपादित करें'],
  'No account was found for that email address.': [
    'یہ ای میل رجسٹرڈ نہیں ہے۔',
    'इस ईमेल से कोई खाता नहीं मिला।',
  ],
  'Choose a reminder time in the future.': [
    'آنے والے وقت کا انتخاب کریں۔',
    'भविष्य का समय चुनें।',
  ],
  'Enter a positive number of minutes or zero.': [
    'منٹ کی درست تعداد درج کریں۔',
    'शून्य या उससे अधिक मिनट दर्ज करें।',
  ],
  'This email already has an account. Try logging in.': [
    'اس ای میل پر اکاؤنٹ موجود ہے۔ لاگ ان کریں۔',
    'इस ईमेल से खाता पहले से है। लॉग इन करें।',
  ],
  'Too many attempts. Please try again later.': [
    'کچھ دیر بعد دوبارہ کوشش کریں۔',
    'कुछ देर बाद फिर कोशिश करें।',
  ],
  'Invite code copied.': ['دعوتی کوڈ کاپی ہو گیا', 'आमंत्रण कोड कॉपी हुआ।'],
  'Link copied': ['لنک کاپی ہو گیا', 'लिंक कॉपी हुआ'],
  'Attach file': ['فائل منسلک کریں', 'फ़ाइल जोड़ें'],
  'Profile photo updated.': [
    'پروفائل تصویر بدل گئی',
    'प्रोफ़ाइल फ़ोटो बदल गई।',
  ],
  'Account created. Please login to continue.': [
    'اکاؤنٹ بن گیا۔ لاگ ان کریں۔',
    'खाता बन गया। लॉग इन करें।',
  ],
  'Password reset email sent.': [
    'پاس ورڈ بدلنے کی ای میل بھیج دی گئی',
    'पासवर्ड रीसेट ईमेल भेजा गया।',
  ],
  'Enter your account email first.': [
    'پہلے اپنا ای میل درج کریں',
    'पहले अपना ईमेल दर्ज करें।',
  ],
  'Use at least 3 characters.': [
    'کم از کم تین حروف لکھیں',
    'कम से कम तीन अक्षर लिखें।',
  ],
  'Please enter at least 4 characters.': [
    'کم از کم چار حروف لکھیں',
    'कम से कम चार अक्षर लिखें।',
  ],
  'Enter a valid invite code.': [
    'درست دعوتی کوڈ درج کریں',
    'सही आमंत्रण कोड दर्ज करें।',
  ],
  'Enter a valid email address.': [
    'درست ای میل درج کریں',
    'सही ईमेल पता दर्ज करें।',
  ],
  'Profile photos are optional. A default avatar will be used.': [
    'پروفائل تصویر اختیاری ہے۔',
    'प्रोफ़ाइल फ़ोटो वैकल्पिक है।',
  ],
  'Chats': ['چیٹس', 'चैट'],
  'Stories': ['اسٹوریز', 'स्टोरी'],
  'Calendar': ['کیلنڈر', 'कैलेंडर'],
  'Notes': ['نوٹس', 'नोट्स'],
  'Profile': ['پروفائل', 'प्रोफ़ाइल'],
  'Change photo': ['تصویر بدلیں', 'फ़ोटो बदलें'],
  'New folder': ['نیا فولڈر', 'नया फ़ोल्डर'],
  'New note': ['نیا نوٹ', 'नया नोट'],
  'Save': ['محفوظ کریں', 'सहेजें'],
  'Cancel': ['منسوخ', 'रद्द करें'],
  'Continue': ['جاری رکھیں', 'जारी रखें'],
  'New story': ['نئی اسٹوری', 'नई स्टोरी'],
  'Audience': ['ناظرین منتخب کریں', 'दर्शक चुनें'],
  'Viewers': ['دیکھنے والے', 'देखने वाले'],
  'New reminder': ['نئی یاد دہانی', 'नया रिमाइंडर'],
  'Title': ['عنوان', 'शीर्षक'],
  'Message': ['پیغام', 'संदेश'],
  'Photo': ['تصویر', 'फ़ोटो'],
  'Camera': ['کیمرہ', 'कैमरा'],
  'Document': ['دستاویز', 'दस्तावेज़'],
  'Voice message': ['صوتی پیغام', 'वॉइस संदेश'],
  'Send': ['بھیجیں', 'भेजें'],
  'Login': ['لاگ ان', 'लॉग इन'],
  'Signup': ['رجسٹر', 'साइन अप'],
  'Password': ['پاس ورڈ', 'पासवर्ड'],
  'Email Address': ['ای میل', 'ईमेल पता'],
  'Username': ['نام', 'नाम'],
  'Forgot password?': ['پاس ورڈ بھول گئے؟', 'पासवर्ड भूल गए?'],
  'Chat': ['چیٹ', 'चैट'],
  'Group': ['گروپ', 'समूह'],
  'Join group': ['گروپ میں شامل ہوں', 'समूह से जुड़ें'],
  'Logout': ['لاگ آؤٹ', 'लॉग आउट'],
  'Invite code': ['دعوتی کوڈ', 'आमंत्रण कोड'],
  'Group name': ['گروپ کا نام', 'समूह का नाम'],
  'Email address': ['ای میل', 'ईमेल पता'],
  'New group': ['نیا گروپ', 'नया समूह'],
  'New chat': ['نئی چیٹ', 'नई चैट'],
  'Close': ['بند کریں', 'बंद करें'],
  'Members': ['ارکان', 'सदस्य'],
  'Add member': ['رکن شامل کریں', 'सदस्य जोड़ें'],
  'Copy invite link': ['دعوتی لنک کاپی کریں', 'आमंत्रण लिंक कॉपी करें'],
  'Days': ['دن', 'दिन'],
  'Caption': ['کیپشن', 'कैप्शन'],
  'Publish': ['شائع کریں', 'प्रकाशित करें'],
  'Minutes before': ['کتنے منٹ پہلے', 'कितने मिनट पहले'],
  'Write a note': ['نوٹ لکھیں', 'नोट लिखें'],
  'No stories yet': ['ابھی کوئی اسٹوری نہیں', 'अभी कोई स्टोरी नहीं'],
  'No folders yet': ['ابھی کوئی فولڈر نہیں', 'अभी कोई फ़ोल्डर नहीं'],
  'No notes yet': ['ابھی کوئی نوٹ نہیں', 'अभी कोई नोट नहीं'],
  'No reminders': ['کوئی یاد دہانی نہیں', 'कोई रिमाइंडर नहीं'],
  'No views yet': ['ابھی کسی نے نہیں دیکھا', 'अभी किसी ने नहीं देखा'],
  'Selected people': ['منتخب افراد', 'चुने हुए लोग'],
  'My story': ['میری اسٹوری', 'मेरी स्टोरी'],
  'Start a chat or join a group': [
    'چیٹ شروع کریں یا گروپ میں شامل ہوں',
    'चैट शुरू करें या समूह से जुड़ें',
  ],
  'No messages yet': ['کوئی پیغام نہیں', 'अभी कोई संदेश नहीं'],
  'No messages yet.': ['کوئی پیغام نہیں', 'अभी कोई संदेश नहीं।'],
  'Delete': ['حذف کریں', 'हटाएँ'],
  'Record': ['ریکارڈ کریں', 'रिकॉर्ड करें'],
  'Admin': ['منتظم', 'ऐडमिन'],
  'Your email or password is incorrect.': [
    'ای میل یا پاس ورڈ غلط ہے',
    'ईमेल या पासवर्ड गलत है।',
  ],
  'Email or password is incorrect.': [
    'ای میل یا پاس ورڈ غلط ہے',
    'ईमेल या पासवर्ड गलत है।',
  ],
  'Please enter a valid email address.': [
    'درست ای میل درج کریں',
    'मान्य ईमेल पता दर्ज करें।',
  ],
  'Password must be at least 6 characters long.': [
    'پاس ورڈ کم از کم چھ حروف کا ہو',
    'पासवर्ड कम से कम छह अक्षरों का हो।',
  ],
};

class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});
  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: 'Language / اردو / हिन्दी',
    icon: const Icon(Icons.language),
    onSelected: (v) async {
      language.value = Locale(v);
      await (await SharedPreferences.getInstance()).setString('language', v);
    },
    itemBuilder: (_) => const [
      PopupMenuItem(value: 'en', child: Text('English')),
      PopupMenuItem(value: 'ur', child: Text('اردو')),
      PopupMenuItem(value: 'hi', child: Text('हिन्दी')),
    ],
  );
}

Future<String?> ask(
  BuildContext c,
  String title, {
  String initial = '',
  int lines = 1,
}) {
  var value = initial;
  return showDialog<String>(
    context: c,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      title: Text(tr(ctx, title)),
      content: TextFormField(
        initialValue: initial,
        autofocus: true,
        keyboardType: title == 'Minutes before' ? TextInputType.number : null,
        maxLines: lines,
        maxLength: lines == 1 ? 180 : 12000,
        onChanged: (v) => value = v,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(tr(ctx, 'Cancel')),
        ),
        FilledButton(
          onPressed: () {
            if (value.trim().isNotEmpty) Navigator.pop(ctx, value.trim());
          },
          child: Text(tr(ctx, 'Save')),
        ),
      ],
    ),
  );
}

Future<void> guarded(BuildContext c, Future<void> Function() action) async {
  try {
    await action();
  } catch (e) {
    if (c.mounted) {
      ScaffoldMessenger.of(c).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              c,
              e is FormatException
                  ? e.message
                  : e is StateError
                  ? e.message
                  : e.toString(),
            ),
          ),
        ),
      );
    }
  }
}

typedef RowDoc = QueryDocumentSnapshot<Map<String, dynamic>>;

class Records extends StatelessWidget {
  const Records(this.query, this.empty, this.row, {super.key});
  final Query<Map<String, dynamic>> query;
  final String empty;
  final Widget Function(BuildContext, RowDoc) row;
  @override
  Widget build(BuildContext c) => StreamBuilder(
    stream: query.snapshots(),
    builder: (c, s) {
      if (s.hasError) return Center(child: Text(s.error.toString()));
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      final docs = s.data!.docs;
      return docs.isEmpty
          ? Center(child: Text(tr(c, empty)))
          : ListView.separated(
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: docs.length,
              separatorBuilder: (_, __) => const Divider(height: 1, indent: 56),
              itemBuilder: (ctx, i) => row(ctx, docs[i]),
            );
    },
  );
}
