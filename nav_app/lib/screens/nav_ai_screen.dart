// Used for JSON encoding/decoding the API payload.
import 'dart:convert';
import 'package:flutter/material.dart';
// Used to read the colleges JSON file from the app's assets.
import 'package:flutter/services.dart' show rootBundle;
// HTTP client used to call the Gemini (OpenAI-compatible) endpoint.
import 'package:http/http.dart' as http;

// Dark teal used as the primary brand color in light mode.
const Color _cyberTeal = Color(0xFF03303B);
// Mint accent used for text/borders in dark mode.
const Color _aquaFoam = Color(0xFF96FCDF);

// Base instructions sent as the "system" message. Written in English because
// English prompts are followed more reliably. The relevant colleges data from
// assets/data/all_colleges.json is appended to this at request time.
const String _baseSystemPrompt =
    'You are NAV AI, an assistant inside the Mutah-Nav app for Mutah University in Jordan. '
    'You help students find colleges, halls, and buildings, and get directions inside the campus. '
    'Always answer in the language of the user\'s latest message: use simple Jordanian-style Arabic '
    'for Arabic questions, and English for English questions. '
    'Answer only from the provided data below. '
    'If the information is missing from the data, reply with "ما عندي هاي المعلومة" for Arabic '
    'or "I don\'t have this information" for English. '
    'Never invent or guess information. '
    'Room numbers encode the floor: first digit 1 = first floor, 2 = second floor, '
    '3 = third floor, and so on, in all colleges. '
    'For a room number with fewer than 3 digits or a leading 0, the floor is unknown; do not guess it. '
    'When asked about a room, state its floor clearly and briefly, plus any college/building details from the data. '
    'If the room is not in the data but its floor can be derived, mention that floor and say you do not have other details. '
    'Keep answers short and clear.';

// Matches at least one Arabic letter.
final RegExp _arabicLetters = RegExp(r'[\u0600-\u06FF]');

bool _containsArabic(String text) => _arabicLetters.hasMatch(text);

// Lowercases and normalizes Arabic letters so "الهندسة"/"الهندسه" both match.
String _normalizeForMatch(String input) {
  var s = input.toLowerCase();
  s = s.replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '');
  s = s.replaceAll(RegExp('[أإآ]'), 'ا');
  s = s.replaceAll('ى', 'ي');
  s = s.replaceAll('ة', 'ه');
  return s;
}

// Returns true when `alias` appears as a whole word (Latin) or as a substring
// (Arabic, where word boundaries are unreliable).
bool _aliasInText(String normalizedText, String alias) {
  final a = _normalizeForMatch(alias);
  if (a.isEmpty) return false;
  if (_arabicLetters.hasMatch(a)) return normalizedText.contains(a);
  final pattern =
      RegExp('(^|[^a-z0-9])${RegExp.escape(a)}(\$|[^a-z0-9])');
  return pattern.hasMatch(normalizedText);
}

// Maps a substring of `page_class`/`source_file` to English + Arabic aliases.
// The JSON has no name/nameAr/nameEn fields, so this bridges both languages.
const Map<String, List<String>> _collegeAliases = {
  'engineering': [
    'engineering',
    'engineer',
    'الهندسة',
    'هندسة',
  ],
  'medicine': [
    'medicine',
    'medical',
    'كلية الطب',
    'الطب',
  ],
  'dentistry': [
    'dentistry',
    'dental',
    'طب الأسنان',
    'الأسنان',
    'أسنان',
  ],
  'pharmacy': [
    'pharmacy',
    'pharmacology',
    'الصيدلة',
    'صيدلة',
  ],
  'science': [
    'science',
    'sciences',
    'physics',
    'chemistry',
    'biology',
    'mathematics',
    'math',
    'العلوم',
    'علوم',
    'الفيزياء',
    'الكيمياء',
    'الأحياء',
    'الرياضيات',
  ],
  'itcollege': [
    'information technology',
    'computer science',
    'computing',
    'it college',
    'it department',
    'تكنولوجيا المعلومات',
    'الحاسوب',
    'علوم الحاسوب',
  ],
  'business': [
    'business',
    'commerce',
    'accounting',
    'marketing',
    'finance',
    'الأعمال',
    'إدارة الأعمال',
    'المحاسبة',
    'التسويق',
    'التمويل',
  ],
  'arts': [
    'arts',
    'art',
    'literature',
    'translation',
    'الآداب',
    'الأدب',
    'الترجمة',
  ],
  'education': [
    'education',
    'teaching',
    'teacher',
    'التربية',
    'تربية',
  ],
  'sharialaw': [
    'sharia',
    'law',
    'الشريعة',
    'شريعة',
    'القانون',
    'حقوق',
  ],
  'sport': [
    'sport',
    'sports',
    'physical education',
    'الرياضة',
    'رياضة',
    'التربية الرياضية',
  ],
};

// Builds the searchable identity of a college from every available field.
String _collegeIdentity(Map c) {
  final parts = <String>[
    '${c['page_class'] ?? ''}',
    '${c['source_file'] ?? ''}',
    '${c['name'] ?? ''}',
    '${c['nameAr'] ?? ''}',
    '${c['nameEn'] ?? ''}',
  ];
  return _normalizeForMatch(parts.join(' '));
}

// Selects the colleges the question refers to (Arabic or English) and returns
// them as JSON. Falls back to all colleges when nothing matches.
String buildRelevantData(List<dynamic> colleges, String question) {
  final q = _normalizeForMatch(question);
  final matches = <dynamic>[];
  for (final c in colleges) {
    if (c is! Map) continue;
    final id = _collegeIdentity(c);
    var matched = false;
    for (final entry in _collegeAliases.entries) {
      if (!id.contains(entry.key)) continue;
      if (entry.value.any((alias) => _aliasInText(q, alias))) {
        matched = true;
        break;
      }
    }
    if (matched) matches.add(c);
  }
  return jsonEncode(matches.isEmpty ? colleges : matches);
}

// Converts Arabic-Indic (٠-٩) and extended Arabic-Indic (۰-۹) digits to ASCII.
String _normalizeDigits(String input) {
  final out = StringBuffer();
  for (final c in input.runes) {
    if (c >= 0x0660 && c <= 0x0669) {
      out.writeCharCode(0x30 + (c - 0x0660));
    } else if (c >= 0x06F0 && c <= 0x06F9) {
      out.writeCharCode(0x30 + (c - 0x06F0));
    } else {
      out.writeCharCode(c);
    }
  }
  return out.toString();
}

// Extracts the room's numeric part (ignoring prefixes/dashes/spaces) and
// returns its floor from the first digit. 1-2 digit numbers and numbers with a
// leading 0 do not encode a floor, so they return null ("unknown").
int? _floorNumberFromRoom(String room) {
  final digits = RegExp(r'\d+')
      .allMatches(_normalizeDigits(room))
      .map((m) => m.group(0)!)
      .toList();
  if (digits.isEmpty) return null;
  // Use the last longest group, e.g. "E-204" -> 204, "B12 204" -> 204.
  final maxLen = digits.map((d) => d.length).reduce((a, b) => a > b ? a : b);
  final numeric = digits.lastWhere((d) => d.length == maxLen);
  if (numeric.length < 3) return null;
  final first = numeric.codeUnitAt(0) - 0x30;
  return first == 0 ? null : first;
}

String _floorNameEn(int floor) {
  switch (floor) {
    case 1:
      return 'First floor';
    case 2:
      return 'Second floor';
    case 3:
      return 'Third floor';
    case 4:
      return 'Fourth floor';
    case 5:
      return 'Fifth floor';
    default:
      return 'Floor $floor';
  }
}

String _floorNameAr(int floor) {
  switch (floor) {
    case 1:
      return 'الأول';
    case 2:
      return 'الثاني';
    case 3:
      return 'الثالث';
    case 4:
      return 'الرابع';
    case 5:
      return 'الخامس';
    default:
      return 'رقم $floor';
  }
}

// English floor label for a room number, or null when it cannot be derived.
String? floorFromRoom(String room) {
  final floor = _floorNumberFromRoom(room);
  return floor == null ? null : _floorNameEn(floor);
}

// Room keyword followed by an optional letter prefix and the number, e.g.
// "room E-204", "قاعة 204", "lab 03".
final RegExp _prefixedRoom = RegExp(
  r'(?:room|hall|classroom|class|lab|laboratory|smart|قاعة|غرفة|مدرج|مختبر|لاب)\s*'
  r'(?:number|no\.?|رقم)?\s*[:#-]?\s*'
  r'([A-Za-z]{0,4}\s*-?\s*[0-9\u0660-\u0669\u06F0-\u06F9]{1,6})',
  caseSensitive: false,
);

final RegExp _digitRun =
    RegExp(r'[0-9\u0660-\u0669\u06F0-\u06F9]+');

// Finds explicit room references in the question (Arabic or English digits).
List<String> _detectRoomNumbers(String question) {
  final found = <String>[];

  void addToken(String token) {
    final digits = RegExp(r'\d+')
        .allMatches(_normalizeDigits(token))
        .map((m) => m.group(0)!)
        .toList();
    if (digits.isEmpty) return;
    final maxLen = digits.map((d) => d.length).reduce((a, b) => a > b ? a : b);
    final numeric = digits.lastWhere((d) => d.length == maxLen);
    if (!found.contains(numeric)) found.add(numeric);
  }

  for (final m in _prefixedRoom.allMatches(question)) {
    final token = m.group(1);
    if (token != null) addToken(token);
  }
  for (final m in _digitRun.allMatches(question)) {
    final numeric = _normalizeDigits(m.group(0)!);
    // Standalone 3-digit rooms, e.g. "204" or "٢٠٤".
    if (numeric.length == 3 && !found.contains(numeric)) found.add(numeric);
  }
  return found;
}

// Builds a hint per detected room so the floor is computed in code, not guessed
// by the model. The language matches the user's latest message.
String buildRoomHints(String question, bool arabic) {
  final rooms = _detectRoomNumbers(question);
  if (rooms.isEmpty) return '';
  final lines = <String>[];
  for (final room in rooms) {
    final floor = _floorNumberFromRoom(room);
    if (floor == null) {
      lines.add(arabic
          ? 'قاعة $room -> الطابق غير معروف (لا يمكن استنتاجه من الرقم)'
          : 'Room $room -> floor unknown (cannot be derived from the number)');
    } else {
      lines.add(arabic
          ? 'قاعة $room -> الطابق ${_floorNameAr(floor)} (مشتق من الرقم الأول)'
          : 'Room $room -> ${_floorNameEn(floor)} (derived from the first digit)');
    }
  }
  return lines.join('\n');
}

// Removes a floor note (and anything after it) from a bot message. Used to keep
// old notes out of the API history and to stop the model echoing its own note.
String _stripNote(String text) {
  final i = text.indexOf('💡');
  return i < 0 ? text : text.substring(0, i).trimRight();
}

// Builds the short floor note appended to the bot reply when the student asks
// about a specific 3-digit room (e.g. 101, 203, 304). It is created in code,
// not by the AI model, so it always appears and is always correct.
// Returns null when the message has no valid room number.
String? buildFloorNote(String userMessage) {
  // Only real 3-digit room numbers whose first digit is 1-9 (ignores years
  // like 2024 and numbers that start with 0).
  final rooms = _detectRoomNumbers(userMessage)
      .where((r) => r.length == 3 && r[0] != '0')
      .toList();
  if (rooms.isEmpty) return null;

  final arabic = _containsArabic(userMessage);

  // Exact answer for rooms starting with 1, 2 or 3.
  final specific = <String>[];
  for (final room in rooms) {
    final first = int.parse(room[0]);
    if (first >= 1 && first <= 3) {
      specific.add(arabic
          ? 'قاعة $room بالطابق ${_floorNameAr(first)}'
          : 'Room $room is on the ${_floorNameEn(first).toLowerCase()}');
    }
  }

  if (arabic) {
    const rule = 'القاعات اللي بتبدأ بـ 1 بالطابق الأول، وبـ 2 بالطابق الثاني، '
        'وبـ 3 بالطابق الثالث.';
    if (specific.isEmpty) return '💡 ملاحظة: $rule';
    return '💡 ${specific.join('، ')}. ($rule)';
  } else {
    const rule = 'Rooms starting with 1 are on the first floor, 2 on the '
        'second floor, and 3 on the third floor.';
    if (specific.isEmpty) return '💡 Note: $rule';
    return '💡 ${specific.join(', ')}. ($rule)';
  }
}

// Result of an API call: the text to show and whether it is a real answer
// (true) or a fallback/error message (false).
class _ApiResult {
  final String text;
  final bool ok;
  const _ApiResult(this.text, this.ok);
}

// A single chat message; `user` is true for messages sent by the student.
class _Msg {
  final String text;
  final bool user;
  const _Msg(this.text, this.user);
}

// NAV AI chat screen. Set `embedded` to true to render it inside another
// screen (header + chat only) instead of a standalone Scaffold with an AppBar.
class NavAiScreen extends StatefulWidget {
  final bool embedded;
  const NavAiScreen({super.key, this.embedded = false});

  @override
  State<NavAiScreen> createState() => _NavAiScreenState();
}

class _NavAiScreenState extends State<NavAiScreen> {
  // Gemini API settings.
  // Run with: flutter run --dart-define=GEMINI_KEY=your_key
  // Never put the key in the code or commit it to GitHub.
  // Before publishing, move the API call to a backend (e.g. Cloud Functions).
  static const String _apiKey = String.fromEnvironment('GEMINI_KEY');

  // Models are tried in order; if one is unavailable, the next one is used.
  // Older 2.5 models now return 404 (retired for new users), and the non-lite
  // 3.x flash models intermittently return 503, so prefer the lite models.
  static const List<String> _models = [
    'gemini-3.5-flash-lite',
    'gemini-flash-lite-latest',
    'gemini-3.1-flash-lite',
  ];
  static const String _endpoint =
      'https://generativelanguage.googleapis.com/v1beta/openai/chat/completions';

  // Decoded colleges JSON, kept once instead of the raw string.
  List<dynamic> _colleges = [];

  // Controller for the message input field.
  final _ctrl = TextEditingController();
  // Controller used to keep the list scrolled to the newest message.
  final _scroll = ScrollController();
  // Conversation history; the localized welcome message is added once the
  // app locale is available (see didChangeDependencies).
  final List<_Msg> _msgs = [];
  // True while waiting for the API response (shows the "..." bubble).
  bool _loading = false;

  // Device/app locale is Arabic?
  bool _localeIsArabic(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'ar';

  // UI language: prefer the app/device locale; with no localization setup,
  // fall back to the language of the user's latest message.
  bool _uiIsArabic(BuildContext context) {
    if (_localeIsArabic(context)) return true;
    for (final m in _msgs.reversed) {
      if (m.user) return _containsArabic(m.text);
    }
    return false;
  }

  String _welcomeText(bool arabic) => arabic
      ? 'أهلاً! أنا NAV AI 👋\nاسألني عن أي كلية أو قاعة أو مبنى بالجامعة.'
      : 'Hi! I\'m NAV AI 👋\nAsk me about any college, hall, or building on campus.';

  // Theme helpers: pick colors based on the current light/dark mode.
  bool get _dark => Theme.of(context).brightness == Brightness.dark;
  Color get _bg => _dark ? const Color(0xFF01181E) : const Color(0xFFF2FFFB);
  Color get _surface => _dark ? const Color(0xFF042A33) : Colors.white;
  Color get _title => _dark ? _aquaFoam : _cyberTeal;
  Color get _border => _dark ? _aquaFoam.withAlpha(45) : _aquaFoam;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Add the welcome message once the locale is known.
    if (_msgs.isEmpty) {
      _msgs.add(_Msg(_welcomeText(_uiIsArabic(context)), false));
    }
  }

  // Reads and decodes the colleges JSON from assets once.
  Future<void> _loadData() async {
    try {
      final raw = await rootBundle.loadString('assets/data/all_colleges.json');
      final decoded = jsonDecode(raw);
      // The file is {"colleges": [...]}; support a bare list too.
      final List<dynamic> list;
      if (decoded is List) {
        list = decoded;
      } else if (decoded is Map && decoded['colleges'] is List) {
        list = decoded['colleges'] as List<dynamic>;
      } else {
        list = [decoded];
      }
      if (!mounted) return;
      setState(() {
        _colleges = list;
      });
    } catch (e) {
      debugPrint('Failed to load colleges data: $e');
    }
  }

  // Picks only the colleges the question refers to (Arabic or English).
  // Falls back to all colleges when nothing matches.
  String _relevantData(String question) =>
      buildRelevantData(_colleges, question);

  @override
  void dispose() {
    // Release both controllers to avoid memory leaks.
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // Scroll to the bottom after the next frame so new messages are visible.
  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  // Calls the API, trying each model in [_models] until one works.
  // Always returns a friendly message, localized to `arabic`. `ok` is true
  // only when the text is a real answer from the model.
  Future<_ApiResult> _callApi(
      List<Map<String, String>> messages, bool arabic) async {
    String pick(String ar, String en) => arabic ? ar : en;
    // Keeps the last error for debugPrint logging (never shown in the UI).
    String lastError = '';
    for (final model in _models) {
      try {
        final res = await http
            .post(
              Uri.parse(_endpoint),
              headers: {
                'content-type': 'application/json',
                'Authorization': 'Bearer $_apiKey',
              },
              body: jsonEncode({
                'model': model,
                'messages': messages,
                // Lower temperature = more accurate, less invented answers.
                'temperature': 0.3,
              }),
            )
            .timeout(const Duration(seconds: 30));

        // Decode bytes as UTF-8 so the Arabic text is not garbled.
        final dynamic data = jsonDecode(utf8.decode(res.bodyBytes));

        if (res.statusCode == 200) {
          final choices = data['choices'];
          if (choices is List && choices.isNotEmpty) {
            final c = choices[0]['message']?['content']?.toString();
            if (c != null && c.trim().isNotEmpty) return _ApiResult(c, true);
          }
          return _ApiResult(
              pick('ما قدرت أطلع رد، جرّب مرة ثانية.',
                  'I couldn\'t get a response. Please try again.'),
              false);
        }

        // Model unavailable or overloaded: try the next one.
        if ([400, 404, 429, 503].contains(res.statusCode)) {
          lastError = '$model → ${res.statusCode}: $data';
          debugPrint(lastError);
          continue;
        }

        // Bad key / permission problems: no point trying other models.
        debugPrint('API error ${res.statusCode}: $data');
        return _ApiResult(
            pick('صار خطأ بالخدمة، جرّب بعد شوي.',
                'Something went wrong with the service. Please try again shortly.'),
            false);
      } catch (e) {
        // Network errors, timeouts and JSON parse failures.
        lastError = '$model → exception: $e';
        debugPrint(lastError);
        continue;
      }
    }
    // Keep the detailed reason in logs only; never expose it in the UI.
    debugPrint('All models failed. Last error: $lastError');
    return _ApiResult(
        pick('الخدمة مش متاحة حالياً.', 'The service is currently unavailable.'),
        false);
  }

  // Adds the user's message, calls the API, then appends the bot's reply.
  Future<void> _send() async {
    final text = _ctrl.text.trim();
    // Ignore empty messages and prevent double-sending while loading.
    if (text.isEmpty || _loading) return;

    setState(() {
      _msgs.add(_Msg(text, true));
      _loading = true;
      _ctrl.clear();
    });
    _scrollDown();

    // Language for UI fallbacks: the language of this user message.
    final arabic = _uiIsArabic(context);
    String reply;
    try {
      // Guard against a missing API key instead of making a doomed request.
      if (_apiKey.isEmpty) {
        reply = arabic
            ? 'ما في API key. شغّل التطبيق مع --dart-define=GEMINI_KEY=...'
            : 'No API key. Run the app with --dart-define=GEMINI_KEY=...';
      } else {
        // Use the last 2 user messages so follow-up questions still match.
        final searchText = _msgs
            .where((m) => m.user)
            .toList()
            .reversed
            .take(2)
            .map((m) => m.text)
            .join(' ');

        // Reinforce the reply language from the user's actual message (not the
        // device locale), then append room floor hints and the relevant data.
        final replyArabic = _containsArabic(text);
        final roomHints = buildRoomHints(searchText, replyArabic);
        final fullPrompt = '$_baseSystemPrompt\n\n'
            'The user\'s latest message is in '
            '${replyArabic ? 'Arabic; answer in Arabic.' : 'English; answer in English.'}'
            '\n\n'
            '${roomHints.isEmpty ? '' : 'Room floor hints:\n$roomHints\n\n'}'
            'Data:\n${_relevantData(searchText)}';

        final List<Map<String, String>> messages = [
          {'role': 'system', 'content': fullPrompt}
        ];

        // Skip index 0 (welcome message) and send only the last 10 messages
        // to keep the request small and within the model's context window.
        final history = _msgs.skip(1).toList();
        final recent = history.length > 10
            ? history.sublist(history.length - 10)
            : history;

        for (final m in recent) {
          messages.add({
            'role': m.user ? 'user' : 'assistant',
            // User messages stay unchanged; bot messages never resend notes.
            'content': m.user ? m.text : _stripNote(m.text),
          });
        }

        final result = await _callApi(messages, arabic);
        reply = result.text;

        // Append the floor note (once) only to real answers, never to errors.
        if (result.ok) {
          // Remove any note the model wrote itself before adding ours.
          reply = _stripNote(reply);
          final note = buildFloorNote(text);
          if (note != null) reply = '$reply\n\n$note';
        }
      }
    } catch (e) {
      debugPrint('API Exception: $e');
      reply = arabic
          ? 'صار خطأ غير متوقع، جرّب مرة ثانية.'
          : 'An unexpected error occurred. Please try again.';
    }

    // The widget may have been disposed while the request was in flight.
    if (!mounted) return;
    setState(() {
      _msgs.add(_Msg(reply, false));
      _loading = false;
    });
    _scrollDown();
  }

  @override
  Widget build(BuildContext context) {
    // Shared chat layout: message list + input row, used by both modes.
    final chat = Column(
      children: [
        // Message list; while loading, one extra bubble shows the typing dots.
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.all(16),
            itemCount: _msgs.length + (_loading ? 1 : 0),
            itemBuilder: (_, i) {
              if (i == _msgs.length) return _bubble('...', false);
              return _bubble(_msgs[i].text, _msgs[i].user);
            },
          ),
        ),
        SafeArea(
          top: false,
          // Skip the bottom inset when embedded; the host screen handles it.
          bottom: !widget.embedded,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: Row(
              children: [
                // Multiline input: grows up to 4 lines, submits with the
                // keyboard's send action.
                Expanded(
                  child: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _ctrl,
                    builder: (context, value, _) {
                      // Follow what the user is typing; empty -> UI language.
                      final arabic = value.text.isEmpty
                          ? _uiIsArabic(context)
                          : _containsArabic(value.text);
                      return TextField(
                        controller: _ctrl,
                        style: TextStyle(color: _title),
                        textDirection:
                            arabic ? TextDirection.rtl : TextDirection.ltr,
                        textAlign: arabic ? TextAlign.right : TextAlign.left,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: InputDecoration(
                          hintText:
                              arabic ? 'اسأل NAV AI...' : 'Ask NAV AI...',
                          hintStyle: TextStyle(color: _title.withAlpha(150)),
                          filled: true,
                          fillColor: _surface,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(26),
                            borderSide: BorderSide(color: _border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(26),
                            borderSide: BorderSide(color: _border),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(26),
                            borderSide: BorderSide(color: _title, width: 1.4),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                // Circular send button.
                Material(
                  color: _dark ? _aquaFoam : _cyberTeal,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _send,
                    child: Padding(
                      padding: const EdgeInsets.all(13),
                      child: Icon(Icons.send_rounded,
                          size: 22, color: _dark ? _cyberTeal : _aquaFoam),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    // Embedded mode: no Scaffold/AppBar, just a compact header above the chat.
    if (widget.embedded) {
      return Directionality(
        textDirection: _localeIsArabic(context)
            ? TextDirection.rtl
            : TextDirection.ltr,
        child: ColoredBox(
          color: _bg,
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                  color: _dark ? const Color(0xFF021F26) : _cyberTeal,
                  child: const Row(
                    children: [
                      Icon(Icons.auto_awesome, color: _aquaFoam, size: 22),
                      SizedBox(width: 8),
                      Text(
                        'NAV AI',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(child: chat),
              ],
            ),
          ),
        ),
      );
    }

    // Standalone mode: full screen with an AppBar titled "NAV AI".
    return Directionality(
      textDirection:
          _localeIsArabic(context) ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: _dark ? const Color(0xFF021F26) : _cyberTeal,
          foregroundColor: Colors.white,
          elevation: 0,
          title: const Row(
            children: [
              Icon(Icons.auto_awesome, color: _aquaFoam, size: 22),
              SizedBox(width: 8),
              Text('NAV AI', style: TextStyle(fontWeight: FontWeight.w800)),
            ],
          ),
        ),
        body: chat,
      ),
    );
  }

  // Builds a chat bubble. User bubbles stay on the right and bot bubbles on
  // the left in both languages; only the text direction follows the content.
  Widget _bubble(String text, bool user) {
    final bg = user ? (_dark ? _aquaFoam : _cyberTeal) : _surface;
    final fg = user ? (_dark ? _cyberTeal : Colors.white) : _title;
    final arabic = _containsArabic(text);
    return Align(
      alignment: user ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        // A bubble never takes more than 78% of the screen width.
        constraints:
            BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
          border: user ? null : Border.all(color: _border),
        ),
        child: SelectableText(
          text,
          textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
          textAlign: arabic ? TextAlign.right : TextAlign.left,
          style: TextStyle(color: fg, fontSize: 14.5, height: 1.45),
        ),
      ),
    );
  }
}